class_name InkShogunBoss
extends EnemyBase

enum BossState { STALK, COMBO_WINDUP, COMBO_SLASH, WAVE_CAST, BRUSH_CALLIGRAPHY, RECOVER }

var phase: int = 1
var _boss_state: BossState = BossState.STALK
var _timer: float = 0.8
var _combo_step: int = 0
var _strike_dir: Vector3 = Vector3.FORWARD
var _hit_done: bool = false
var _katana_pivot: Node3D
var _brush_lines: Array[Dictionary] = []
var _stride_t: float = 0.0


func _ready() -> void:
	max_hp = 650.0
	move_speed = 5.2
	body_radius = 0.72
	show_overhead_hp = false
	orb_drop_chance = 0.0
	super._ready()
	GameManager.boss_bar_visible.emit(true)
	GameManager.boss_hp_changed.emit(hp, max_hp, "EL SHOGUN DE TINTA", phase)


func _build_visuals() -> void:
	var armor_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.28, 0.10, false, 0.0, true, 0.03)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material(false, true)
	var plate_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.30, 0.12, false, 0.0, true, 0.025)

	# Armored legs
	var leg_mesh := MeshSculptor.build_swept_tube(
		PackedVector3Array([Vector3(0, 0, 0), Vector3(0, -0.35, 0.03), Vector3(0, -0.68, 0)]),
		PackedFloat32Array([0.18, 0.15, 0.12]), 8
	)
	_model_root.add_child(SumiBuilder.make_mesh(leg_mesh, armor_mat, Vector3(-0.24, 0.68, 0.0)))
	_model_root.add_child(SumiBuilder.make_mesh(leg_mesh, armor_mat, Vector3(0.24, 0.68, 0.0)))

	# Multi-tiered Oyoroi Shogun silhouette (pleated hakama + armored chest)
	var shogun_prof := PackedVector2Array([
		Vector2(0.56, 0.28), Vector2(0.46, 0.75), Vector2(0.38, 1.05),
		Vector2(0.48, 1.48), Vector2(0.52, 1.78), Vector2(0.28, 1.94), Vector2(0.16, 2.02)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(shogun_prof, 18, 8, 0.05), _body_mat))
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(PackedVector2Array([Vector2(0.42, 1.02), Vector2(0.44, 1.15)]), 14), crimson_mat))

	# Curved Sode shoulder pauldrons
	for s in [-1.0, 1.0]:
		var sode_pts := PackedVector3Array([
			Vector3(s * 0.42, 1.88, 0.0), Vector3(s * 0.68, 1.72, 0.0), Vector3(s * 0.76, 1.38, 0.0)
		])
		_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(sode_pts, PackedFloat32Array([0.16, 0.22, 0.18]), 6, 1.4), plate_mat))

	# Flowing crimson war cape on back
	var cape_pts := PackedVector3Array([Vector3(0.0, 1.85, 0.28), Vector3(0.0, 1.15, 0.48), Vector3(0.0, 0.35, 0.72)])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(cape_pts, PackedFloat32Array([0.36, 0.48, 0.56]), 6, 1.6), crimson_mat))

	# Kabuto helmet + neck guard (shikoro) + sweeping crimson kuwagata crescent horns
	_model_root.add_child(SumiBuilder.make_sphere(0.24, armor_mat, Vector3(0.0, 2.12, 0.0)))
	var kabuto_prof := PackedVector2Array([
		Vector2(0.46, 2.04), Vector2(0.36, 2.16), Vector2(0.27, 2.30), Vector2(0.14, 2.40), Vector2(0.02, 2.44)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(kabuto_prof, 18), armor_mat))
	_model_root.add_child(SumiBuilder.make_box(Vector3(0.24, 0.05, 0.06), crimson_mat, Vector3(0.0, 2.10, -0.24)))

	for s in [-1.0, 1.0]:
		var crest_pts := PackedVector3Array([
			Vector3(0.0, 2.30, -0.25), Vector3(s * 0.36, 2.48, -0.26), Vector3(s * 0.62, 2.86, -0.20)
		])
		_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(crest_pts, PackedFloat32Array([0.055, 0.045, 0.012]), 6), crimson_mat))

	# Great curved Odachi
	_katana_pivot = Node3D.new()
	_katana_pivot.position = Vector3(0.58, 1.44, -0.15)
	_model_root.add_child(_katana_pivot)
	_katana_pivot.add_child(SumiBuilder.make_cylinder(0.04, 0.04, 0.45, 8, armor_mat, Vector3(0.0, 0.0, -0.18), Vector3(90.0, 0.0, 0.0)))
	_katana_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_curved_blade(2.25, 0.11, 0.22), crimson_mat, Vector3(0.0, 0.0, -0.40)))


func _on_damaged(_dmg: float) -> void:
	if phase == 1 and hp <= max_hp * 0.5 and hp > 0.0:
		phase = 2
		move_speed = 6.6
		AudioManager.play_sfx("taiko_boom", 0.02, 2.0)
		GameManager.callout_requested.emit("FASE II — PINCEL CORRUPTO", SumiBuilder.CRIMSON)
		SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 1.2, 0.0), 30, true)
	GameManager.boss_hp_changed.emit(hp, max_hp, "EL SHOGUN DE TINTA", phase)


func _on_stunned() -> void:
	_boss_state = BossState.RECOVER
	_timer = 0.25


func _die() -> void:
	_clear_brush_warnings()
	GameManager.boss_bar_visible.emit(false)
	super._die()


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 9.0)
	var speed_mult := 1.28 if phase == 2 else 1.0

	match _boss_state:
		BossState.STALK:
			_timer -= delta
			_stride_t += delta * 8.0
			_model_root.position.y = absf(sin(_stride_t)) * 0.06
			velocity = dir * move_speed + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if dist <= 3.6:
				_combo_step = 0
				_start_combo_windup(dir, speed_mult)
			elif _timer <= 0.0:
				if phase == 2 and randf() < 0.55:
					_start_brush_calligraphy()
				else:
					_boss_state = BossState.WAVE_CAST
					_timer = 0.50 / speed_mult
					_strike_dir = dir
					set_telegraph(true, true)

		BossState.COMBO_WINDUP:
			_timer -= delta
			_katana_pivot.rotation_degrees = Vector3(15.0, 80.0 if _combo_step == 0 else -80.0, 20.0)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_boss_state = BossState.COMBO_SLASH
				_timer = 0.22
				_hit_done = false
				AudioManager.play_sfx("slash_3", 0.05)
				SlashTrail.spawn_arc(get_parent(), global_position, _strike_dir, 145.0, 3.2, 1.35, 18.0 if _combo_step == 0 else -18.0, 0.24, 0.85, _combo_step == 1)

		BossState.COMBO_SLASH:
			_timer -= delta
			_katana_pivot.rotation_degrees = Vector3(0.0, -85.0 if _combo_step == 0 else 85.0, 0.0)
			velocity = _strike_dir * 12.5 + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if not _hit_done and global_position.distance_to(_player_ref.global_position) <= 3.3:
				_hit_done = true
				_player_ref.receive_hit(22.0, global_position, true, self)
			if _timer <= 0.0:
				set_telegraph(false, false)
				if _combo_step == 0:
					_combo_step = 1
					_start_combo_windup(dir, speed_mult)
				else:
					_boss_state = BossState.RECOVER
					_timer = 0.72 / speed_mult

		BossState.WAVE_CAST:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				set_telegraph(false, false)
				_cast_shogun_waves(_strike_dir)
				_boss_state = BossState.RECOVER
				_timer = 0.85 / speed_mult

		BossState.BRUSH_CALLIGRAPHY:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_detonate_brush_lines()
				_boss_state = BossState.RECOVER
				_timer = 0.9

		BossState.RECOVER:
			_timer -= delta
			_katana_pivot.rotation_degrees = Vector3(-15.0, -30.0, 15.0)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_boss_state = BossState.STALK
				_timer = 1.45 / speed_mult


func _start_combo_windup(dir: Vector3, speed_mult: float) -> void:
	_boss_state = BossState.COMBO_WINDUP
	_timer = (0.46 if _combo_step == 0 else 0.36) / speed_mult
	_strike_dir = dir
	set_telegraph(true, true)


func _cast_shogun_waves(dir: Vector3) -> void:
	AudioManager.play_sfx("slash_3", 0.05, 1.0)
	var angles := [0.0] if phase == 1 else [-0.28, 0.0, 0.28]
	for ang in angles:
		var wave := InkProjectile.new()
		wave.setup(global_position + Vector3(0.0, 0.95, 0.0), dir.rotated(Vector3.UP, ang), 16.5, 22.0, false, true, true)
		get_parent().add_child(wave)


func _start_brush_calligraphy() -> void:
	_boss_state = BossState.BRUSH_CALLIGRAPHY
	_timer = 0.95
	_clear_brush_warnings()
	AudioManager.play_sfx("taiko_boom", 0.05, -2.0)

	var crimson_mat := SumiBuilder.create_unlit_crimson_material()
	var center := _player_ref.global_position
	for i in range(2):
		var angle := randf() * PI
		var line_pos := Vector3(center.x, 0.06, center.z)
		var warn := SumiBuilder.make_box(Vector3(24.0, 0.05, 1.35), crimson_mat, line_pos, Vector3(0.0, rad_to_deg(angle), 0.0))
		get_parent().add_child(warn)
		_brush_lines.append({"node": warn, "pos": line_pos, "angle": angle})


func _detonate_brush_lines() -> void:
	AudioManager.play_sfx("iaijutsu_burst", 0.06, -1.0)
	var dir_up := Vector3.UP
	for item in _brush_lines:
		var warn_node: Node3D = item["node"]
		var pos: Vector3 = item["pos"]
		var angle: float = item["angle"]
		var line_dir := Vector3(cos(angle), 0.0, -sin(angle)).normalized()
		SlashTrail.spawn_lunge_pierce(get_parent(), pos - line_dir * 11.0, line_dir, 22.0, 0.45)

		if is_instance_valid(_player_ref):
			var rel := _player_ref.global_position - pos
			rel.y = 0.0
			var perp := absf(rel.dot(line_dir.cross(dir_up)))
			if perp <= 1.2 and rel.length() <= 12.5:
				_player_ref.receive_hit(26.0, pos, false, null)

		if is_instance_valid(warn_node):
			warn_node.queue_free()
	_brush_lines.clear()


func _clear_brush_warnings() -> void:
	for item in _brush_lines:
		var n: Node3D = item.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_brush_lines.clear()
