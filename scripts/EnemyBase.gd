class_name EnemyBase
extends CharacterBody3D

signal died(enemy: EnemyBase)

@export var max_hp: float = 65.0
@export var max_posture: float = 60.0
@export var move_speed: float = 4.5
@export var body_radius: float = 0.48
@export var orb_drop_chance: float = 0.35
@export var show_overhead_hp: bool = true

var hp: float = 65.0
var posture: float = 0.0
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
var _hp_bar_root: Node3D
var _hp_fill_mesh: MeshInstance3D
var _execute_prompt: Label3D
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

	if show_overhead_hp:
		_hp_bar_root = Node3D.new()
		_hp_bar_root.position = Vector3(0.0, 2.02 if body_radius < 0.65 else 2.55, 0.0)
		_hp_bar_root.visible = false
		add_child(_hp_bar_root)

		var bg_q := QuadMesh.new()
		bg_q.size = Vector2(1.08, 0.13)
		var bg_m := StandardMaterial3D.new()
		bg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bg_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		bg_m.no_depth_test = true
		bg_m.albedo_color = SumiBuilder.INK_BLACK
		bg_q.material = bg_m
		_hp_bar_root.add_child(SumiBuilder.make_mesh(bg_q, bg_m))

		var fill_q := QuadMesh.new()
		fill_q.size = Vector2(1.0, 0.085)
		var fill_m := StandardMaterial3D.new()
		fill_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fill_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fill_m.no_depth_test = true
		fill_m.albedo_color = SumiBuilder.CRIMSON
		fill_q.material = fill_m
		_hp_fill_mesh = SumiBuilder.make_mesh(fill_q, fill_m, Vector3(0.0, 0.0, 0.01))
		_hp_bar_root.add_child(_hp_fill_mesh)

	_execute_prompt = Label3D.new()
	_execute_prompt.text = "[E] 斬"
	_execute_prompt.font_size = 38
	_execute_prompt.pixel_size = 0.012
	_execute_prompt.modulate = SumiBuilder.CRIMSON
	_execute_prompt.outline_modulate = SumiBuilder.INK_BLACK
	_execute_prompt.outline_size = 10
	_execute_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_execute_prompt.no_depth_test = true
	_execute_prompt.position = Vector3(0.0, 2.75 if body_radius < 0.65 else 3.25, 0.0)
	_execute_prompt.visible = false
	add_child(_execute_prompt)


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
			if _execute_prompt:
				_execute_prompt.visible = false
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
	GameManager.release_attack_token(get_instance_id())
	set_telegraph(false, false)
	is_stunned = true
	_stun_timer = duration
	_stun_halo.visible = true
	if _execute_prompt:
		_execute_prompt.visible = true
	FloatingText.spawn(get_parent(), global_position + Vector3(0.0, 2.25, 0.0), "¡ATURDIDO!", SumiBuilder.CRIMSON, 1.05)
	_on_stunned()


func is_executable() -> bool:
	return is_stunned and not is_dead


func clear_stun() -> void:
	is_stunned = false
	_stun_timer = 0.0
	if _stun_halo:
		_stun_halo.visible = false
	if _execute_prompt:
		_execute_prompt.visible = false


func add_posture_damage(amount: float) -> void:
	if is_dead or is_stunned:
		return
	var mult := 1.5 if GameManager.has_seal("iron_posture") else 1.0
	posture += amount * mult
	if posture >= max_posture:
		posture = 0.0
		apply_stun(3.0)


func _on_stunned() -> void:
	pass


func mark_for_iaijutsu(marked: bool) -> void:
	if _iaijutsu_mark:
		_iaijutsu_mark.visible = marked


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO, heavy: bool = false) -> void:
	if is_dead:
		return
	var was_stunned := is_stunned
	var final_dmg := amount * (2.0 if was_stunned else 1.0) * GameManager.get_player_damage_dealt_mult()
	hp -= final_dmg
	_knockback_vel = knockback * (0.45 if body_radius > 0.7 else 1.0)

	GameManager.register_hit_combo()
	_flash_timer = 0.12
	_body_mat.set_shader_parameter("flash_color", SumiBuilder.PAPER if not was_stunned else SumiBuilder.CRIMSON)
	_body_mat.set_shader_parameter("flash_amount", 0.92)

	if _hp_bar_root and _hp_fill_mesh and hp > 0.0:
		_hp_bar_root.visible = true
		var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		_hp_fill_mesh.scale.x = ratio

	var dmg_txt := "%d%s" % [int(round(final_dmg)), "!" if (was_stunned or heavy) else ""]
	var dmg_col := SumiBuilder.CRIMSON if (was_stunned or heavy) else SumiBuilder.PAPER
	FloatingText.spawn(get_parent(), global_position + Vector3(0.0, 1.85, 0.0), dmg_txt, dmg_col, 1.18 if was_stunned else (1.05 if heavy else 0.90))

	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), 12 if heavy else 7, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 0.9 if heavy else 0.55, was_stunned)

	_on_damaged(final_dmg)

	if hp <= 0.0:
		_die()


func _on_damaged(_dmg: float) -> void:
	pass


func _die() -> void:
	is_dead = true
	GameManager.release_attack_token(get_instance_id())
	set_telegraph(false, false)
	GameManager.register_kill()
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.9, 0.0), 22, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 1.5, true)
	if randf() <= orb_drop_chance and is_instance_valid(get_parent()):
		var orb := SpiritOrb.new()
		get_parent().add_child(orb)
		orb.global_position = Vector3(global_position.x, 0.0, global_position.z)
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
