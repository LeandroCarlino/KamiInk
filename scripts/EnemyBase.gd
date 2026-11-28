class_name EnemyBase
extends CharacterBody3D

signal died(enemy: EnemyBase)

@export var max_hp: float = 65.0
@export var move_speed: float = 4.5
@export var body_radius: float = 0.48

var hp: float = 65.0
var is_stunned: bool = false
var is_dead: bool = false
var _stun_timer: float = 0.0
var _parry_window_active: bool = false
var _knockback_vel: Vector3 = Vector3.ZERO
var _flash_timer: float = 0.0

var _model_root: Node3D
var _body_mat: ShaderMaterial
var _telegraph_glint: Node3D
var _stun_halo: MeshInstance3D
var _iaijutsu_mark: Node3D
var _player_ref: Player


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4 # Layer 3: Enemies
	collision_mask = 1 | 2 | 4
	hp = max_hp

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	add_child(col)

	_model_root = Node3D.new()
	add_child(_model_root)
	_model_root.add_child(SumiBuilder.create_contact_shadow(body_radius * 1.55))

	_body_mat = SumiBuilder.create_sumi_material(SumiBuilder.INK_DARK, SumiBuilder.INK_BLACK, 0.28, 0.09, true, 0.0, true, 0.025)
	_build_visuals()
	_build_indicators()


func _build_visuals() -> void:
	pass


func _build_indicators() -> void:
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	_telegraph_glint = Node3D.new()
	_telegraph_glint.position = Vector3(0.0, 2.2, 0.0)
	_telegraph_glint.visible = false
	_telegraph_glint.add_child(SumiBuilder.make_box(Vector3(1.05, 0.14, 0.14), crimson_mat))
	_telegraph_glint.add_child(SumiBuilder.make_box(Vector3(0.14, 1.05, 0.14), crimson_mat))
	add_child(_telegraph_glint)

	_stun_halo = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.56
	torus.rings = 18
	torus.ring_segments = 6
	_stun_halo.mesh = torus
	_stun_halo.material_override = crimson_mat
	_stun_halo.position = Vector3(0.0, 2.35, 0.0)
	_stun_halo.visible = false
	add_child(_stun_halo)

	_iaijutsu_mark = Node3D.new()
	_iaijutsu_mark.position = Vector3(0.0, 2.6, 0.0)
	_iaijutsu_mark.visible = false
	_iaijutsu_mark.add_child(SumiBuilder.make_box(Vector3(1.05, 0.15, 0.15), crimson_mat, Vector3.ZERO, Vector3(0.0, 0.0, 45.0)))
	_iaijutsu_mark.add_child(SumiBuilder.make_box(Vector3(1.05, 0.15, 0.15), crimson_mat, Vector3.ZERO, Vector3(0.0, 0.0, -45.0)))
	add_child(_iaijutsu_mark)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and not _parry_window_active:
			_body_mat.set_shader_parameter("flash_amount", 0.0)

	if _telegraph_glint.visible:
		_telegraph_glint.rotate_z(delta * 8.5)

	if _iaijutsu_mark.visible:
		_iaijutsu_mark.rotate_y(delta * 4.0)

	if is_stunned:
		_stun_timer -= delta
		_stun_halo.rotate_y(delta * 5.0)
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 22.0 * delta)
		velocity = _knockback_vel
		move_and_slide()
		global_position.y = 0.0
		if _stun_timer <= 0.0:
			is_stunned = false
			_stun_halo.visible = false
		return

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Player

	_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 26.0 * delta)
	_process_ai(delta)


func _process_ai(_delta: float) -> void:
	pass


func set_telegraph(active: bool, parryable: bool = true) -> void:
	_parry_window_active = active and parryable
	_telegraph_glint.visible = active
	if active:
		_body_mat.set_shader_parameter("flash_color", SumiBuilder.CRIMSON)
		_body_mat.set_shader_parameter("flash_amount", 0.58)
	elif _flash_timer <= 0.0:
		_body_mat.set_shader_parameter("flash_amount", 0.0)


func is_parryable_now() -> bool:
	return _parry_window_active and not is_dead and not is_stunned


func apply_stun(duration: float) -> void:
	if is_dead:
		return
	set_telegraph(false, false)
	is_stunned = true
	_stun_timer = duration
	_stun_halo.visible = true
	_on_stunned()


func _on_stunned() -> void:
	pass


func mark_for_iaijutsu(marked: bool) -> void:
	if _iaijutsu_mark:
		_iaijutsu_mark.visible = marked


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO, heavy: bool = false) -> void:
	if is_dead:
		return
	var final_dmg := amount * (2.0 if is_stunned else 1.0)
	hp -= final_dmg
	_knockback_vel = knockback * (0.45 if body_radius > 0.7 else 1.0)

	_flash_timer = 0.12
	_body_mat.set_shader_parameter("flash_color", SumiBuilder.PAPER if not is_stunned else SumiBuilder.CRIMSON)
	_body_mat.set_shader_parameter("flash_amount", 0.92)

	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), 12 if heavy else 7, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 0.9 if heavy else 0.55, is_stunned)

	_on_damaged(final_dmg)

	if hp <= 0.0:
		_die()


func _on_damaged(_dmg: float) -> void:
	pass


func _die() -> void:
	is_dead = true
	set_telegraph(false, false)
	GameManager.register_kill()
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.9, 0.0), 22, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 1.5, true)
	died.emit(self)
	queue_free()


func _face_target(target_pos: Vector3, delta: float, turn_speed: float = 10.0) -> Vector3:
	var to_t := target_pos - global_position
	to_t.y = 0.0
	if to_t.length_squared() < 0.001:
		return Vector3.FORWARD
	var dir := to_t.normalized()
	var target_yaw := atan2(-dir.x, -dir.z)
	_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
	return dir
