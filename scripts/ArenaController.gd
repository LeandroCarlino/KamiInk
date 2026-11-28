class_name ArenaController
extends Node3D

signal scroll_cleared
signal player_died

const PLAYER_SCENE: PackedScene = preload("res://scenes/Player.tscn")
const ASHIGARU_SCENE: PackedScene = preload("res://scenes/Enemies/Ashigaru.tscn")
const ARCHER_SCENE: PackedScene = preload("res://scenes/Enemies/PaperArcher.tscn")
const ONI_SCENE: PackedScene = preload("res://scenes/Enemies/CharcoalOni.tscn")
const KITSUNE_SCENE: PackedScene = preload("res://scenes/Enemies/SpectralKitsune.tscn")
const SHOGUN_SCENE: PackedScene = preload("res://scenes/Enemies/InkShogunBoss.tscn")

var scroll_index: int = 0
var bounds_half_extents := Vector2(18.0, 14.0)
var circular_radius: float = 0.0
var fog_density: float = 0.014
var player_spawn := Vector3(0.0, 0.0, 7.0)

var _player: Player
var _sun_light: DirectionalLight3D
var _petals: CPUParticles3D
var _mist_layer: Node3D
var _waves: Array[Array] = []
var _current_wave: int = 0
var _alive_enemies: int = 0
var _cleared: bool = false


func _ready() -> void:
	_setup_environment()
	_build_arena_geometry()
	_spawn_player()
	_configure_waves()

	GameManager.settings_changed.connect(_apply_quality_settings)
	_apply_quality_settings()

	AudioManager.start_ambient_music()
	AudioManager.play_sfx("taiko_boom", 0.03, 0.5)
	_start_next_wave_delayed(1.4)


func _process(delta: float) -> void:
	if _mist_layer:
		_mist_layer.rotate_y(delta * 0.025)


func _setup_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#DFD5C3")
	sky_mat.sky_horizon_color = SumiBuilder.PAPER
	sky_mat.ground_bottom_color = Color("#D6CBB8")
	sky_mat.ground_horizon_color = SumiBuilder.PAPER
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#F0E9DC")
	env.ambient_light_energy = 0.92
	env.fog_enabled = true
	env.fog_light_color = SumiBuilder.PAPER
	env.fog_density = fog_density
	env.fog_sky_affect = 0.35
	world_env.environment = env
	add_child(world_env)

	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	_sun_light.light_color = Color("#FFF9ED")
	_sun_light.light_energy = 1.18
	_sun_light.shadow_enabled = GameManager.high_quality
	add_child(_sun_light)

	# 3-layer Sumi-e mountain silhouettes + drifting atmospheric mist
	add_child(SumiBuilder.build_mountain_horizon())
	_mist_layer = SumiBuilder.create_mist_layer(23.0, 12)
	add_child(_mist_layer)

	_petals = SumiBuilder.create_petal_emitter(Vector3(bounds_half_extents.x * 2.0, 5.0, bounds_half_extents.y * 2.0), 80)
	_petals.position = Vector3(0.0, 7.0, 0.0)
	add_child(_petals)


func _apply_quality_settings() -> void:
	if _sun_light:
		_sun_light.shadow_enabled = GameManager.high_quality
	if _petals:
		_petals.amount = 80 if GameManager.high_quality else 24


func _build_arena_geometry() -> void:
	pass


func _configure_waves() -> void:
	pass


func _spawn_player() -> void:
	_player = PLAYER_SCENE.instantiate() as Player
	add_child(_player)
	_player.global_position = player_spawn
	_player.died.connect(_on_player_died)


func _on_player_died() -> void:
	player_died.emit()


func _add_boundary_wall(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	body.add_child(col)
	body.position = pos
	add_child(body)


func _create_rect_boundaries(half_x: float, half_z: float) -> void:
	bounds_half_extents = Vector2(half_x, half_z)
	_add_boundary_wall(Vector3(0.0, 1.5, -half_z - 0.6), Vector3(half_x * 2.0 + 2.0, 4.0, 1.2))
	_add_boundary_wall(Vector3(0.0, 1.5, half_z + 0.6), Vector3(half_x * 2.0 + 2.0, 4.0, 1.2))
	_add_boundary_wall(Vector3(-half_x - 0.6, 1.5, 0.0), Vector3(1.2, 4.0, half_z * 2.0 + 2.0))
	_add_boundary_wall(Vector3(half_x + 0.6, 1.5, 0.0), Vector3(1.2, 4.0, half_z * 2.0 + 2.0))


func clamp_position(pos: Vector3) -> Vector3:
	if circular_radius > 0.1:
		var flat := Vector2(pos.x, pos.z)
		if flat.length() > circular_radius:
			flat = flat.normalized() * circular_radius
		return Vector3(flat.x, pos.y, flat.y)
	return Vector3(
		clampf(pos.x, -bounds_half_extents.x + 0.6, bounds_half_extents.x - 0.6),
		pos.y,
		clampf(pos.z, -bounds_half_extents.y + 0.6, bounds_half_extents.y - 0.6)
	)


func _start_next_wave_delayed(delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree() or _cleared:
		return
	_spawn_current_wave()


func _spawn_current_wave() -> void:
	if _current_wave >= _waves.size():
		_cleared = true
		GameManager.boss_bar_visible.emit(false)
		scroll_cleared.emit()
		return

	_on_wave_started(_current_wave)
	var entries: Array = _waves[_current_wave]
	_alive_enemies = 0
	for entry in entries:
		var enemy_type: String = entry["type"]
		var pos: Vector3 = entry["pos"]
		var enemy := _instantiate_enemy(enemy_type)
		if enemy:
			add_child(enemy)
			enemy.global_position = pos
			enemy.died.connect(_on_enemy_died)
			_alive_enemies += 1
			SumiBuilder.spawn_ink_burst(self, pos + Vector3(0.0, 0.8, 0.0), 12, false)
	GameManager.wave_updated.emit(_current_wave + 1, _waves.size(), _alive_enemies)


func _on_wave_started(_wave_idx: int) -> void:
	pass


func _instantiate_enemy(enemy_type: String) -> EnemyBase:
	match enemy_type:
		"ashigaru":
			return ASHIGARU_SCENE.instantiate() as EnemyBase
		"archer":
			return ARCHER_SCENE.instantiate() as EnemyBase
		"oni":
			return ONI_SCENE.instantiate() as EnemyBase
		"kitsune":
			return KITSUNE_SCENE.instantiate() as EnemyBase
		"shogun":
			return SHOGUN_SCENE.instantiate() as EnemyBase
	return null


func _on_enemy_died(_enemy: EnemyBase) -> void:
	_alive_enemies = maxi(_alive_enemies - 1, 0)
	GameManager.wave_updated.emit(_current_wave + 1, _waves.size(), _alive_enemies)
	if _alive_enemies == 0 and not _cleared:
		_current_wave += 1
		if _current_wave >= _waves.size():
			_cleared = true
			AudioManager.play_sfx("scroll_clear", 0.02, 0.5)
			GameManager.callout_requested.emit("¡PERGAMINO PURIFICADO!", SumiBuilder.INK_BLACK)
			await get_tree().create_timer(1.2).timeout
			if is_inside_tree():
				scroll_cleared.emit()
		else:
			_start_next_wave_delayed(1.15)
