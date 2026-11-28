class_name Player
extends CharacterBody3D

signal died

enum State { IDLE, RUN, ATTACK_1, ATTACK_2, ATTACK_3, PARRY, DASH, ULTIMATE, HURT, DEAD }

const MOVE_SPEED := 9.2
const DASH_SPEED := 22.5
const DASH_DURATION := 0.22
const PARRY_WINDOW := 0.25
const PARRY_COOLDOWN := 0.34
const ULTIMATE_REAL_DURATION := 2.5

var state: State = State.IDLE
var max_hp: float = 100.0
var hp: float = 100.0
var ink: float = 25.0
var max_ink: float = 100.0

var _facing: Vector3 = Vector3.FORWARD
var _state_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _dash_cooldown: float = 0.0
var _parry_cooldown: float = 0.0
var _combo_window: float = 0.0
var _buffered_attack: bool = false
var _hit_enemies_this_swing: Array[int] = []
var _attack_hit_applied: bool = false
var _invuln_timer: float = 0.0
var _ultimate_real_timer: float = 0.0
var _marked_enemies: Array[Node3D] = []
var _trauma: float = 0.0
var _scarf_time: float = 0.0
var _stride_time: float = 0.0

var _model_root: Node3D
var _anim_player: AnimationPlayer
var _current_anim: String = ""
var _torso_pivot: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _weapon_pivot: Node3D
var _body_mat: ShaderMaterial
var _scarf_segments: Array[MeshInstance3D] = []
var _parry_glint: Node3D
var _camera: Camera3D
var _cam_base_offset := Vector3(0.0, 12.2, 10.6)
var _cam_look_ahead := Vector3.ZERO
var _fov_punch: float = 0.0
var _using_gamepad: bool = false
var _dash_trail_accum: float = 0.0
var _dash_charges: int = 1
var _attack_hold_time: float = 0.0
var _is_charging_slash: bool = false
var _charge_ready_notified: bool = false
var _next_attack_charged: bool = false
var _footstep_timer: float = 0.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 3

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.44
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	_build_kuro_model()
	_setup_camera()

	hp = GameManager.player_hp
	max_hp = GameManager.player_max_hp
	ink = GameManager.player_ink
	GameManager.update_player_vitals(hp, max_hp, ink)


static func build_kuro_visual_rig(
		body_mat: ShaderMaterial,
		black_mat: ShaderMaterial,
		crimson_mat: ShaderMaterial
) -> Dictionary:
	var root := Node3D.new()

	# Grounded ink contact shadow
	root.add_child(SumiBuilder.create_contact_shadow(0.75))

	# Distinct animated legs inside hakama
	var leg_pts := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.25, 0.02), Vector3(0.0, -0.52, -0.02)])
	var leg_r := PackedFloat32Array([0.11, 0.09, 0.075])
	var leg_mesh := MeshSculptor.build_swept_tube(leg_pts, leg_r, 8)

	var left_leg := Node3D.new()
	left_leg.position = Vector3(-0.14, 0.56, 0.0)
	left_leg.add_child(SumiBuilder.make_mesh(leg_mesh, black_mat))
	root.add_child(left_leg)

	var right_leg := Node3D.new()
	right_leg.position = Vector3(0.14, 0.56, 0.0)
	right_leg.add_child(SumiBuilder.make_mesh(leg_mesh, black_mat))
	root.add_child(right_leg)

	# Upper body pivot for dynamic leaning & breathing
	var torso := Node3D.new()
	torso.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(torso)

	# Pleated Hakama lower skirt (smooth lathe with 10 cloth pleats)
	var hakama_prof := PackedVector2Array([
		Vector2(0.42, -0.56), Vector2(0.38, -0.28), Vector2(0.28, -0.04), Vector2(0.21, 0.12)
	])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(hakama_prof, 20, 10, 0.065), body_mat))

	# Draped Haori jacket torso
	var haori_prof := PackedVector2Array([
		Vector2(0.23, 0.06), Vector2(0.26, 0.24), Vector2(0.29, 0.46),
		Vector2(0.24, 0.62), Vector2(0.13, 0.68)
	])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(haori_prof, 16, 4, 0.03), body_mat))

	# Crimson waist obi sash + knot
	var obi_prof := PackedVector2Array([
		Vector2(0.24, 0.06), Vector2(0.26, 0.14), Vector2(0.24, 0.20)
	])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(obi_prof, 14), crimson_mat))

	# Shoulder mantle
	var shoulder_pts := PackedVector3Array([
		Vector3(-0.34, 0.56, 0.0), Vector3(-0.18, 0.62, 0.0),
		Vector3(0.0, 0.63, 0.0), Vector3(0.18, 0.62, 0.0), Vector3(0.34, 0.56, 0.0)
	])
	var shoulder_r := PackedFloat32Array([0.10, 0.13, 0.14, 0.13, 0.10])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(shoulder_pts, shoulder_r, 8), black_mat))

	# Left draped kimono sleeve/arm
	var arm_pts := PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(-0.08, -0.22, -0.06), Vector3(-0.10, -0.44, -0.14)])
	var arm_r := PackedFloat32Array([0.10, 0.12, 0.07])
	var left_arm := Node3D.new()
	left_arm.position = Vector3(-0.30, 0.56, 0.0)
	left_arm.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(arm_pts, arm_r, 8), body_mat))
	torso.add_child(left_arm)

	# Faceless ink head + neck
	var head_prof := PackedVector2Array([
		Vector2(0.09, 0.66), Vector2(0.15, 0.74), Vector2(0.17, 0.84),
		Vector2(0.14, 0.93), Vector2(0.01, 0.96)
	])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(head_prof, 14), black_mat))

	# Sculpted curved drooping kasa ronin hat
	var kasa_prof := PackedVector2Array([
		Vector2(0.68, 0.84), Vector2(0.56, 0.92), Vector2(0.38, 1.00),
		Vector2(0.18, 1.07), Vector2(0.05, 1.13), Vector2(0.01, 1.15)
	])
	var kasa := SumiBuilder.make_mesh(MeshSculptor.build_lathe(kasa_prof, 22), black_mat, Vector3(0.0, 0.0, -0.02), Vector3(5.0, 0.0, 0.0))
	torso.add_child(kasa)

	# Curved scabbard (saya) on left hip
	var saya_pts := PackedVector3Array([Vector3(0.0, 0.0, 0.35), Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.12, -0.52)])
	var saya_r := PackedFloat32Array([0.032, 0.036, 0.032])
	torso.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(saya_pts, saya_r, 6), black_mat, Vector3(-0.32, 0.16, 0.12), Vector3(-16.0, 8.0, 0.0)))

	# Weapon pivot + sculpted curved Katana
	var weapon_pivot := Node3D.new()
	weapon_pivot.position = Vector3(0.31, 0.42, -0.06)
	torso.add_child(weapon_pivot)

	var arm_r_pts := PackedVector3Array([Vector3(0.0, 0.14, 0.06), Vector3(0.02, 0.02, -0.04), Vector3(0.0, 0.0, -0.14)])
	var arm_r_rad := PackedFloat32Array([0.095, 0.095, 0.065])
	weapon_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(arm_r_pts, arm_r_rad, 8), body_mat))
	weapon_pivot.add_child(SumiBuilder.make_cylinder(0.032, 0.032, 0.32, 8, black_mat, Vector3(0.0, 0.0, -0.16), Vector3(90.0, 0.0, 0.0)))
	weapon_pivot.add_child(SumiBuilder.make_cylinder(0.095, 0.095, 0.028, 12, crimson_mat, Vector3(0.0, 0.0, -0.32), Vector3(90.0, 0.0, 0.0)))

	var blade_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.INK_CHARCOAL, 0.42, 0.02, false, 0.42, true, 0.012)
	weapon_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_curved_blade(1.24, 0.075, 0.10), blade_mat, Vector3(0.0, 0.0, -0.32)))

	# Tapered 6-segment crimson scarf
	var scarf_segs: Array[MeshInstance3D] = []
	for i in range(6):
		var w := 0.24 - float(i) * 0.028
		var seg := SumiBuilder.make_box(Vector3(w, 0.045, 0.32), crimson_mat)
		seg.position = Vector3(0.0, 0.64 - float(i) * 0.06, 0.22 + float(i) * 0.24)
		torso.add_child(seg)
		scarf_segs.append(seg)

	return {
		"root": root,
		"torso": torso,
		"left_leg": left_leg,
		"right_leg": right_leg,
		"left_arm": left_arm,
		"weapon_pivot": weapon_pivot,
		"scarf": scarf_segs
	}


func _build_kuro_model() -> void:
	_body_mat = SumiBuilder.create_sumi_material(SumiBuilder.INK_DARK, SumiBuilder.INK_BLACK, 0.30, 0.08, true, 0.0, true, 0.026)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.06, false, 0.0, true, 0.024)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material(false, true)
	var blade_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.INK_CHARCOAL, 0.42, 0.02, false, 0.42, true, 0.012)

	var kuro_glb := load("res://assets/models/kuro.glb") as PackedScene
	if kuro_glb:
		_model_root = Node3D.new()
		_model_root.add_child(SumiBuilder.create_contact_shadow(0.75))
		var mesh_scene := kuro_glb.instantiate() as Node3D
		_model_root.add_child(mesh_scene)
		_anim_player = SumiBuilder.apply_sumi_to_glb_scene(mesh_scene, {
			"Kuro_InkDark": _body_mat,
			"Kuro_InkBlack": black_mat,
			"Kuro_Crimson": crimson_mat,
			"Kuro_Blade": blade_mat
		})
		if _anim_player:
			for loop_name in ["Idle", "Run", "Dash", "Ultimate"]:
				if _anim_player.has_animation(loop_name):
					_anim_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
		add_child(_model_root)
		_parry_glint = Node3D.new()
		_parry_glint.position = Vector3(0.0, 1.15, -0.62)
		_parry_glint.visible = false
		_parry_glint.add_child(SumiBuilder.make_box(Vector3(1.15, 0.07, 0.07), crimson_mat))
		_parry_glint.add_child(SumiBuilder.make_box(Vector3(0.07, 0.65, 0.07), crimson_mat))
		_model_root.add_child(_parry_glint)
		_play_anim("Idle", 0.0)
	else:
		var rig := build_kuro_visual_rig(_body_mat, black_mat, crimson_mat)
		_model_root = rig["root"]
		_torso_pivot = rig["torso"]
		_left_leg = rig["left_leg"]
		_right_leg = rig["right_leg"]
		_left_arm = rig["left_arm"]
		_weapon_pivot = rig["weapon_pivot"]
		_scarf_segments = rig["scarf"]
		add_child(_model_root)
		_parry_glint = Node3D.new()
		_parry_glint.position = Vector3(0.0, 0.48, -0.58)
		_parry_glint.visible = false
		_parry_glint.add_child(SumiBuilder.make_box(Vector3(1.15, 0.07, 0.07), crimson_mat))
		_parry_glint.add_child(SumiBuilder.make_box(Vector3(0.07, 0.65, 0.07), crimson_mat))
		_torso_pivot.add_child(_parry_glint)


func _play_anim(anim_name: String, blend: float = 0.08, speed: float = 1.0) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, blend, speed)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.25):
		_using_gamepad = true
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		_using_gamepad = false


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.far = 260.0
	add_child(_camera)
	_camera.position = _cam_base_offset
	_camera.look_at(Vector3.ZERO, Vector3.UP)
	_camera.make_current()


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	var max_dash_cd := 0.48 if GameManager.has_seal("fluid_shadow") else 0.85
	var max_charges := 2 if GameManager.has_seal("double_step") else 1
	if _dash_charges < max_charges:
		if _dash_cooldown > 0.0:
			_dash_cooldown = maxf(_dash_cooldown - real_delta, 0.0)
		if _dash_cooldown <= 0.0:
			_dash_charges += 1
			if _dash_charges < max_charges:
				_dash_cooldown = max_dash_cd
	var dash_ready_ratio := 1.0 if _dash_charges > 0 else (1.0 - clampf(_dash_cooldown / max_dash_cd, 0.0, 1.0))
	GameManager.dash_cooldown_changed.emit(dash_ready_ratio)
	if _parry_cooldown > 0.0:
		_parry_cooldown = maxf(_parry_cooldown - real_delta, 0.0)
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(_invuln_timer - real_delta, 0.0)
	if _combo_window > 0.0:
		_combo_window = maxf(_combo_window - delta, 0.0)

	_update_camera(real_delta)
	_update_scarf(real_delta)

	match state:
		State.IDLE, State.RUN:
			_process_locomotion(delta)
			_check_combat_inputs()
		State.ATTACK_1, State.ATTACK_2, State.ATTACK_3:
			_process_attack(delta)
		State.PARRY:
			_process_parry(real_delta)
		State.DASH:
			_process_dash(real_delta)
		State.ULTIMATE:
			_process_ultimate(real_delta)
		State.HURT:
			_state_timer -= delta
			velocity = velocity.move_toward(Vector3.ZERO, 28.0 * delta)
			move_and_slide()
			if _state_timer <= 0.0:
				state = State.IDLE


func _process_locomotion(delta: float) -> void:
	var move_dir := _get_move_input_vector()
	if move_dir.length_squared() > 0.01:
		state = State.RUN
		velocity.x = move_dir.x * MOVE_SPEED
		velocity.z = move_dir.z * MOVE_SPEED
		_facing = _facing.slerp(move_dir, clampf(16.0 * delta, 0.0, 1.0)).normalized()
	else:
		state = State.IDLE
		velocity.x = move_toward(velocity.x, 0.0, 48.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 48.0 * delta)

	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0
	_orient_model_to_facing(delta, 18.0)

	var speed_ratio := clampf(Vector2(velocity.x, velocity.z).length() / MOVE_SPEED, 0.0, 1.0)
	if speed_ratio > 0.15:
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = 0.27
			var s_idx := GameManager.current_scroll_index
			var step_sfx := "step_wood" if s_idx == 0 else ("step_leaves" if s_idx == 2 else "step_stone")
			AudioManager.play_sfx(step_sfx, 0.10, -7.0)
	else:
		_footstep_timer = 0.05

	if _anim_player:
		if speed_ratio > 0.08:
			_play_anim("Run", 0.08, lerpf(0.9, 1.25, speed_ratio))
		else:
			_play_anim("Idle", 0.12, 1.0)
	elif _torso_pivot:
		if speed_ratio > 0.08:
			_stride_time += delta * 12.5
			var swing := sin(_stride_time) * 34.0 * speed_ratio
			_left_leg.rotation_degrees.x = swing
			_right_leg.rotation_degrees.x = -swing
			_left_arm.rotation_degrees.x = -swing * 0.65
			_torso_pivot.position.y = 0.72 + absf(cos(_stride_time)) * 0.06 * speed_ratio
			_torso_pivot.rotation_degrees.x = lerpf(_torso_pivot.rotation_degrees.x, -12.0 * speed_ratio, 12.0 * delta)
		else:
			_stride_time += delta * 2.4
			_left_leg.rotation_degrees.x = lerpf(_left_leg.rotation_degrees.x, 0.0, 12.0 * delta)
			_right_leg.rotation_degrees.x = lerpf(_right_leg.rotation_degrees.x, 0.0, 12.0 * delta)
			_left_arm.rotation_degrees.x = lerpf(_left_arm.rotation_degrees.x, 6.0, 10.0 * delta)
			_torso_pivot.position.y = 0.72 + sin(_stride_time) * 0.018
			_torso_pivot.rotation_degrees.x = lerpf(_torso_pivot.rotation_degrees.x, -3.0, 10.0 * delta)

		_torso_pivot.rotation_degrees.y = lerpf(_torso_pivot.rotation_degrees.y, 0.0, 12.0 * delta)
		_weapon_pivot.rotation_degrees = Vector3(
			lerpf(-10.0, -24.0, speed_ratio),
			lerpf(-25.0, -45.0, speed_ratio),
			lerpf(12.0, 26.0, speed_ratio)
		)


func _check_combat_inputs() -> void:
	if Input.is_action_just_pressed("execute"):
		var exec_target := _find_executable_enemy()
		if exec_target:
			_perform_execution(exec_target)
			return
	if Input.is_action_just_pressed("ultimate") and ink >= max_ink:
		_is_charging_slash = false
		_enter_ultimate()
		return
	if Input.is_action_just_pressed("dash") and _dash_charges > 0:
		_is_charging_slash = false
		_enter_dash()
		return
	if Input.is_action_just_pressed("parry") and _parry_cooldown <= 0.0:
		_is_charging_slash = false
		_enter_parry()
		return
	if Input.is_action_just_pressed("attack"):
		_is_charging_slash = true
		_attack_hold_time = 0.0
		_charge_ready_notified = false
		_start_attack(State.ATTACK_1)
		return


func _start_attack(attack_state: State, from_dash: bool = false, is_charged: bool = false) -> void:
	state = attack_state
	_next_attack_charged = is_charged
	_buffered_attack = false
	_attack_hit_applied = false
	_hit_enemies_this_swing.clear()

	var aim := _get_cursor_aim_dir()
	if aim.length_squared() > 0.01:
		_facing = aim
	# Soft-lock magnetism toward best enemy in aim cone
	var best_dot := 0.45
	var best_dir := _facing
	for enemy_node in get_tree().get_nodes_in_group("enemies"):
		var enemy := enemy_node as Node3D
		if not is_instance_valid(enemy):
			continue
		var to_e := enemy.global_position - global_position
		to_e.y = 0.0
		var d := to_e.length()
		if d > 0.25 and d <= 4.6:
			var n_dir := to_e / d
			var dt := _facing.dot(n_dir)
			if dt > best_dot:
				best_dot = dt
				best_dir = n_dir
	_facing = best_dir
	_model_root.rotation.y = atan2(-_facing.x, -_facing.z)

	match attack_state:
		State.ATTACK_1:
			_state_timer = 0.23
			_combo_window = 0.42
			_play_anim("Attack1", 0.04, 1.55)
			AudioManager.play_sfx("slash_1", 0.07)
			SlashTrail.spawn_arc(get_parent(), global_position, _facing, 125.0, 2.5 if from_dash else 2.35, 1.12 if from_dash else 1.05, 32.0, 0.24, 0.72 if from_dash else 0.42, false)
			velocity = _facing * (14.5 if from_dash else 9.5)
		State.ATTACK_2:
			_state_timer = 0.25
			_combo_window = 0.44
			_play_anim("Attack2", 0.04, 1.55)
			AudioManager.play_sfx("slash_2", 0.07)
			SlashTrail.spawn_arc(get_parent(), global_position, _facing, 155.0, 2.65, 1.25, -10.0, 0.26, 0.55, true)
			velocity = _facing * 8.5
		State.ATTACK_3:
			_state_timer = 0.36
			_combo_window = 0.0
			_play_anim("Attack3", 0.04, 1.4)
			AudioManager.play_sfx("slash_3", 0.06, 1.5)
			SlashTrail.spawn_lunge_pierce(get_parent(), global_position, _facing, 4.8, 0.65)
			SlashTrail.spawn_arc(get_parent(), global_position + _facing * 1.1, _facing, 90.0, 2.5, 1.1, 65.0, 0.28, 0.82, false)
			SumiBuilder.spawn_slash_scar(get_parent(), global_position, _facing, 4.2)
			velocity = _facing * 16.5
			if GameManager.has_seal("crimson_edge"):
				_fire_crimson_edge_wave()


func _process_attack(delta: float) -> void:
	_state_timer -= delta
	velocity = velocity.move_toward(Vector3.ZERO, 36.0 * delta)
	move_and_slide()
	global_position.y = 0.0

	if Input.is_action_just_pressed("execute"):
		var exec_target := _find_executable_enemy()
		if exec_target:
			_is_charging_slash = false
			_perform_execution(exec_target)
			return
	if Input.is_action_just_pressed("dash") and _dash_charges > 0:
		_is_charging_slash = false
		_enter_dash()
		return
	if Input.is_action_just_pressed("parry") and _parry_cooldown <= 0.0:
		_is_charging_slash = false
		_enter_parry()
		return

	if _is_charging_slash and Input.is_action_pressed("attack"):
		_attack_hold_time += delta
		if _attack_hold_time >= 0.34 and not _charge_ready_notified:
			_charge_ready_notified = true
			_flash_body(SumiBuilder.CRIMSON, 0.14)
			AudioManager.play_sfx("sheathe_click", 0.04, -2.0)
	elif _is_charging_slash and Input.is_action_just_released("attack"):
		_is_charging_slash = false
		if _charge_ready_notified:
			_start_attack(State.ATTACK_3, false, true)
			return

	if Input.is_action_just_pressed("attack") and state != State.ATTACK_3:
		_buffered_attack = true
		_is_charging_slash = true
		_attack_hold_time = 0.0
		_charge_ready_notified = false

	var t := 1.0 - clampf(_state_timer / 0.28, 0.0, 1.0)
	if _torso_pivot and _weapon_pivot:
		match state:
			State.ATTACK_1:
				_torso_pivot.rotation_degrees = Vector3(-14.0, lerpf(32.0, -35.0, t), 0.0)
				_weapon_pivot.rotation_degrees = Vector3(-12.0, lerpf(65.0, -85.0, t), 34.0)
			State.ATTACK_2:
				_torso_pivot.rotation_degrees = Vector3(-12.0, lerpf(-40.0, 42.0, t), 0.0)
				_weapon_pivot.rotation_degrees = Vector3(-5.0, lerpf(-95.0, 95.0, t), -14.0)
			State.ATTACK_3:
				_torso_pivot.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
				_weapon_pivot.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				_weapon_pivot.position.z = lerpf(-0.06, -0.52, sin(t * PI))

	if not _attack_hit_applied and t >= 0.22:
		_attack_hit_applied = true
		_perform_melee_hitcheck()

	if _state_timer <= 0.0:
		if _weapon_pivot:
			_weapon_pivot.position = Vector3(0.31, 0.42, -0.06)
		if _torso_pivot:
			_torso_pivot.rotation_degrees = Vector3.ZERO
		if _buffered_attack:
			if state == State.ATTACK_1:
				_start_attack(State.ATTACK_2)
				return
			elif state == State.ATTACK_2:
				_start_attack(State.ATTACK_3)
				return
		state = State.IDLE


func _perform_melee_hitcheck() -> void:
	var reach := 3.2 if state != State.ATTACK_3 else (5.0 if _next_attack_charged else 4.6)
	var min_dot := -0.15 if state == State.ATTACK_2 else 0.15
	var base_dmg := 22.0
	var posture_dmg := 18.0
	if state == State.ATTACK_2:
		base_dmg = 28.0
		posture_dmg = 24.0
	elif state == State.ATTACK_3:
		base_dmg = 65.0 if _next_attack_charged else 45.0
		posture_dmg = 75.0 if _next_attack_charged else 42.0

	if GameManager.has_seal("sakura_wind"):
		_fire_sakura_petals()

	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if enemy.get_instance_id() in _hit_enemies_this_swing:
			continue
		var to_enemy: Vector3 = enemy.global_position - global_position
		to_enemy.y = 0.0
		var dist := to_enemy.length()
		if dist > reach:
			continue
		if dist > 0.85 and _facing.dot(to_enemy.normalized()) < min_dot:
			continue
		_hit_enemies_this_swing.append(enemy.get_instance_id())
		if enemy.has_method("take_damage"):
			var kb_force := 6.5 if state != State.ATTACK_3 else 12.5
			var kb_dir := to_enemy.normalized() if dist > 0.05 else _facing
			if enemy.has_method("add_posture_damage"):
				enemy.add_posture_damage(posture_dmg)
			enemy.take_damage(base_dmg, kb_dir * kb_force, state == State.ATTACK_3)
			hit_any = true
			_gain_ink(12.0 if state != State.ATTACK_3 else 18.0)

	for bamboo in get_tree().get_nodes_in_group("destructible"):
		if not is_instance_valid(bamboo):
			continue
		var to_b: Vector3 = bamboo.global_position - global_position
		to_b.y = 0.0
		if to_b.length() <= reach + 0.4 and bamboo.has_method("slice_cut"):
			bamboo.slice_cut(_facing)

	if hit_any:
		AudioManager.play_sfx("enemy_hit", 0.08)
		add_trauma(0.18 if state != State.ATTACK_3 else 0.34)
		GameManager.trigger_hitstop(0.035)


func _fire_crimson_edge_wave() -> void:
	var proj := InkProjectile.new()
	proj.setup(global_position + _facing * 1.1 + Vector3(0.0, 0.9, 0.0), _facing, 22.0, 32.0, true, false, true)
	get_parent().add_child(proj)


func _enter_parry() -> void:
	state = State.PARRY
	_state_timer = PARRY_WINDOW
	_parry_glint.visible = true
	var aim := _get_cursor_aim_dir()
	if aim.length_squared() > 0.01:
		_facing = aim
	_model_root.rotation.y = atan2(-_facing.x, -_facing.z)
	_play_anim("Parry", 0.03, 1.0)
	if _torso_pivot and _weapon_pivot:
		_torso_pivot.rotation_degrees = Vector3(8.0, -24.0, 0.0)
		_weapon_pivot.rotation_degrees = Vector3(12.0, 82.0, -45.0)
	velocity = Vector3.ZERO


func _process_parry(real_delta: float) -> void:
	_state_timer -= real_delta
	var parried_something := false

	for proj in get_tree().get_nodes_in_group("ink_projectiles"):
		if not is_instance_valid(proj) or proj.from_player or not proj.parryable:
			continue
		if proj.global_position.distance_to(global_position + Vector3(0.0, 0.9, 0.0)) <= 2.8:
			proj.reflect(_facing)
			parried_something = true

	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_parryable_now") and enemy.is_parryable_now():
			if enemy.global_position.distance_to(global_position) <= 4.3:
				enemy.apply_stun(2.6)
				parried_something = true

	if parried_something:
		_on_perfect_parry_triggered()
		return

	if _state_timer <= 0.0:
		_parry_glint.visible = false
		if _torso_pivot:
			_torso_pivot.rotation_degrees = Vector3.ZERO
		_parry_cooldown = PARRY_COOLDOWN
		state = State.IDLE


func _on_perfect_parry_triggered() -> void:
	_parry_glint.visible = false
	if _torso_pivot:
		_torso_pivot.rotation_degrees = Vector3.ZERO
	_parry_cooldown = 0.05
	state = State.IDLE
	_invuln_timer = 0.35
	_fov_punch = 7.0

	AudioManager.play_sfx("parry_clang", 0.03, 2.5)
	GameManager.register_parry()
	GameManager.trigger_hitstop(0.08)
	add_trauma(0.55)
	_gain_ink(30.0)
	_flash_body(SumiBuilder.CRIMSON, 0.16)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + _facing * 1.1 + Vector3(0.0, 1.1, 0.0), 20, true)
	_spawn_parry_clash_flare()
	GameManager.callout_requested.emit("¡PARRY PERFECTO!", SumiBuilder.CRIMSON)

	if GameManager.has_seal("masters_reflection"):
		heal(max_hp * 0.15)
		var ring := ShockwaveRing.new()
		ring.setup(global_position, true, 5.2, 0.38, 38.0)
		get_parent().add_child(ring)


func _fire_sakura_petals() -> void:
	for side: float in [-0.20, 0.20]:
		var petal := InkProjectile.new()
		petal.setup(global_position + Vector3(0.0, 0.95, 0.0), _facing.rotated(Vector3.UP, side), 18.5, 14.0, true, false, false)
		get_parent().add_child(petal)


func _find_executable_enemy() -> EnemyBase:
	var best: EnemyBase = null
	var best_d := 4.4
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node) or not (node is EnemyBase):
			continue
		var eb := node as EnemyBase
		if eb.is_executable():
			var d := global_position.distance_to(eb.global_position)
			if d < best_d:
				best_d = d
				best = eb
	return best


func _perform_execution(target: EnemyBase) -> void:
	var to_t := target.global_position - global_position
	to_t.y = 0.0
	if to_t.length_squared() > 0.01:
		_facing = to_t.normalized()
	_model_root.rotation.y = atan2(-_facing.x, -_facing.z)
	global_position = target.global_position - _facing * 1.45
	global_position.y = 0.0
	_clamp_inside_arena()

	_invuln_timer = 0.55
	_fov_punch = 10.0
	add_trauma(0.65)
	AudioManager.play_sfx("execute_kill", 0.03, 2.0)
	GameManager.trigger_hitstop(0.065)
	GameManager.callout_requested.emit("¡EJECUCIÓN!", SumiBuilder.CRIMSON)
	SlashTrail.spawn_lunge_pierce(get_parent(), global_position, _facing, 4.0, 0.6)
	SumiBuilder.spawn_slash_scar(get_parent(), global_position, _facing, 3.6)

	var heal_amt := 25.0 if GameManager.has_seal("iron_posture") else 15.0
	heal(heal_amt)
	_gain_ink(25.0)

	var exec_dmg := 150.0 if target is InkShogunBoss else 999.0
	target.clear_stun()
	target.take_damage(exec_dmg, _facing * 10.0, true)


func _enter_dash() -> void:
	state = State.DASH
	_state_timer = DASH_DURATION
	_invuln_timer = DASH_DURATION + 0.06
	_dash_charges = maxi(_dash_charges - 1, 0)
	if _dash_cooldown <= 0.0:
		_dash_cooldown = 0.48 if GameManager.has_seal("fluid_shadow") else 0.85
	_dash_trail_accum = 0.0

	var move_dir := _get_move_input_vector()
	if move_dir.length_squared() > 0.01:
		_dash_dir = move_dir
	else:
		_dash_dir = _facing
	_facing = _dash_dir
	_model_root.rotation.y = atan2(-_facing.x, -_facing.z)
	_parry_glint.visible = false
	_play_anim("Dash", 0.04, 1.0)

	AudioManager.play_sfx("dash_whoosh", 0.07)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.6, 0.0), 12, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 0.95, false)

	if GameManager.has_seal("fluid_shadow"):
		var clone := InkClone.new()
		get_parent().add_child(clone)
		clone.global_position = global_position


func _process_dash(real_delta: float) -> void:
	_state_timer -= real_delta
	_model_root.scale = Vector3(0.65, 0.72, 1.35)
	velocity = _dash_dir * DASH_SPEED
	global_position += velocity * real_delta
	global_position.y = 0.0
	_clamp_inside_arena()

	_dash_trail_accum += real_delta
	if _dash_trail_accum >= 0.055:
		_dash_trail_accum = 0.0
		SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 0.65, false)

	if _state_timer <= DASH_DURATION * 0.65 and Input.is_action_just_pressed("attack"):
		_model_root.scale = Vector3.ONE
		_start_attack(State.ATTACK_1, true)
		return

	if _state_timer <= 0.0:
		_model_root.scale = Vector3.ONE
		velocity = _dash_dir * 4.0
		state = State.IDLE


func _enter_ultimate() -> void:
	state = State.ULTIMATE
	_ultimate_real_timer = ULTIMATE_REAL_DURATION
	_marked_enemies.clear()
	_invuln_timer = ULTIMATE_REAL_DURATION + 0.5
	ink = 0.0
	GameManager.update_player_vitals(hp, max_hp, ink)
	GameManager.set_iaijutsu_slowmo(true)
	_play_anim("Ultimate", 0.05, 1.0)
	AudioManager.play_sfx("taiko_boom", 0.02, 1.0)
	GameManager.callout_requested.emit("CORTE DEL ENVAINE", SumiBuilder.CRIMSON)


func _process_ultimate(real_delta: float) -> void:
	_ultimate_real_timer -= real_delta
	GameManager.iaijutsu_timer_changed.emit(clampf(_ultimate_real_timer / ULTIMATE_REAL_DURATION, 0.0, 1.0))
	var invert_t := clampf((_ultimate_real_timer - (ULTIMATE_REAL_DURATION - 0.22)) / 0.22, 0.0, 1.0)
	GameManager.iaijutsu_visual_changed.emit(1.0, invert_t)

	var move_dir := _get_move_input_vector()
	if move_dir.length_squared() > 0.01:
		_facing = _facing.slerp(move_dir, clampf(16.0 * real_delta, 0.0, 1.0)).normalized()
		global_position += move_dir * (MOVE_SPEED * 1.45) * real_delta
		global_position.y = 0.0
		_clamp_inside_arena()
		_orient_model_to_facing(real_delta, 20.0)

	if _torso_pivot and _weapon_pivot:
		_torso_pivot.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		_weapon_pivot.rotation_degrees = Vector3(15.0, -70.0, 65.0)

	var cursor_pos := _get_cursor_world_point()
	for enemy_node in get_tree().get_nodes_in_group("enemies"):
		var enemy := enemy_node as Node3D
		if not is_instance_valid(enemy) or enemy in _marked_enemies:
			continue
		var near_player: bool = enemy.global_position.distance_to(global_position) <= 4.0
		var near_cursor: bool = enemy.global_position.distance_to(cursor_pos) <= 3.0
		if near_player or near_cursor:
			_marked_enemies.append(enemy)
			if enemy.has_method("mark_for_iaijutsu"):
				enemy.mark_for_iaijutsu(true)
			AudioManager.play_sfx("slash_1", 0.1, -3.0)

	if _ultimate_real_timer <= 0.0 or (Input.is_action_just_pressed("ultimate") and _ultimate_real_timer < ULTIMATE_REAL_DURATION - 0.25):
		_execute_iaijutsu_finish()


func _execute_iaijutsu_finish() -> void:
	AudioManager.play_sfx("sheathe_click", 0.02, 3.0)
	GameManager.set_iaijutsu_slowmo(false)

	if _marked_enemies.is_empty():
		for enemy_node in get_tree().get_nodes_in_group("enemies"):
			var enemy := enemy_node as Node3D
			if is_instance_valid(enemy) and enemy.global_position.distance_to(global_position) <= 8.5:
				_marked_enemies.append(enemy)

	AudioManager.play_sfx("iaijutsu_burst", 0.03, 2.0)
	add_trauma(0.85)
	SlashTrail.spawn_arc(get_parent(), global_position, _facing, 340.0, 3.8, 1.5, 12.0, 0.35, 0.9, false)

	for enemy in _marked_enemies:
		if not is_instance_valid(enemy):
			continue
		if enemy.has_method("mark_for_iaijutsu"):
			enemy.mark_for_iaijutsu(false)
		var dir := (enemy.global_position - global_position).normalized()
		SlashTrail.spawn_lunge_pierce(get_parent(), enemy.global_position - dir * 2.0, dir, 4.2, 0.55)
		SumiBuilder.spawn_slash_scar(get_parent(), enemy.global_position - dir * 1.5, dir, 3.6)
		SumiBuilder.spawn_ink_burst(get_parent(), enemy.global_position + Vector3(0.0, 1.0, 0.0), 22, true)
		SumiBuilder.spawn_ink_splatter(get_parent(), enemy.global_position, 1.6, true)
		if enemy.has_method("take_damage"):
			enemy.take_damage(125.0, dir * 12.0, true)

	_marked_enemies.clear()
	if _torso_pivot:
		_torso_pivot.rotation_degrees = Vector3.ZERO
	state = State.IDLE


func receive_hit(amount: float, attacker_pos: Vector3, parryable: bool, source_node: Node = null) -> bool:
	if state == State.DEAD:
		return false

	if state == State.PARRY and parryable:
		if source_node is InkProjectile:
			(source_node as InkProjectile).reflect(_facing)
		elif is_instance_valid(source_node) and source_node.has_method("apply_stun"):
			source_node.apply_stun(2.6)
		_on_perfect_parry_triggered()
		return true

	if _invuln_timer > 0.0 or state == State.DASH or state == State.ULTIMATE:
		return false

	hp = maxf(hp - amount * GameManager.get_player_damage_taken_mult(), 0.0)
	GameManager.reset_combo()
	GameManager.update_player_vitals(hp, max_hp, ink)
	AudioManager.play_sfx("player_hurt", 0.05)
	_flash_body(SumiBuilder.CRIMSON, 0.20)
	add_trauma(0.42)
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), 12, true)
	SumiBuilder.spawn_ink_splatter(get_parent(), global_position, 1.0, true)

	if hp <= 0.0:
		state = State.DEAD
		GameManager.reset_time_scale()
		_parry_glint.visible = false
		died.emit()
		return false

	state = State.HURT
	_state_timer = 0.16
	_invuln_timer = 0.45
	_parry_glint.visible = false
	var kb_dir := (global_position - attacker_pos)
	kb_dir.y = 0.0
	velocity = kb_dir.normalized() * 8.0
	return false


func heal(amount: float) -> void:
	hp = minf(hp + amount, max_hp)
	GameManager.update_player_vitals(hp, max_hp, ink)


func gain_spirit_ink(amount: float) -> void:
	_gain_ink(amount)


func _spawn_parry_clash_flare() -> void:
	if not is_instance_valid(get_parent()):
		return
	var flare := Node3D.new()
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()
	var paper_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.PAPER, 0.0, 0.0, false, 0.95)
	flare.add_child(SumiBuilder.make_box(Vector3(1.8, 0.10, 0.10), crimson_mat, Vector3.ZERO, Vector3(0.0, 0.0, 35.0)))
	flare.add_child(SumiBuilder.make_box(Vector3(1.8, 0.10, 0.10), crimson_mat, Vector3.ZERO, Vector3(0.0, 0.0, -35.0)))
	flare.add_child(SumiBuilder.make_sphere(0.30, paper_mat))
	get_parent().add_child(flare)
	flare.global_position = global_position + _facing * 0.95 + Vector3(0.0, 1.12, 0.0)
	flare.rotation.y = atan2(-_facing.x, -_facing.z)
	var tw := flare.create_tween()
	tw.set_parallel(true)
	tw.tween_property(flare, "scale", Vector3(1.65, 1.65, 1.65), 0.16)
	tw.tween_property(flare, "rotation_degrees:z", 90.0, 0.16)
	tw.chain().tween_callback(func():
		if is_instance_valid(flare):
			flare.queue_free()
	)


func _gain_ink(amount: float) -> void:
	var mult := 1.4 if GameManager.has_seal("endless_ink") else 1.0
	ink = minf(ink + amount * mult, max_ink)
	GameManager.update_player_vitals(hp, max_hp, ink)


func add_trauma(amount: float) -> void:
	if GameManager.camera_shake_enabled:
		_trauma = minf(_trauma + amount, 1.0)


func _update_camera(real_delta: float) -> void:
	if not _camera:
		return
	var cursor_pt := _get_cursor_world_point()
	var offset_to_cursor := (cursor_pt - global_position)
	offset_to_cursor.y = 0.0
	if offset_to_cursor.length() > 10.0:
		offset_to_cursor = offset_to_cursor.normalized() * 10.0
	var target_look := offset_to_cursor * 0.24
	_cam_look_ahead = _cam_look_ahead.lerp(target_look, clampf(7.5 * real_delta, 0.0, 1.0))

	var shake_offset := Vector3.ZERO
	if _trauma > 0.001:
		var shake := _trauma * _trauma * 0.65
		shake_offset = Vector3(randf_range(-shake, shake), randf_range(-shake * 0.6, shake * 0.6), randf_range(-shake, shake))
		_trauma = maxf(_trauma - real_delta * 2.1, 0.0)

	if _fov_punch > 0.001:
		_fov_punch = move_toward(_fov_punch, 0.0, real_delta * 28.0)
	_camera.fov = 44.0 - _fov_punch
	_camera.position = _cam_base_offset + _cam_look_ahead + shake_offset
	_camera.look_at(global_position + _cam_look_ahead * 0.65 + Vector3(0.0, 0.9, 0.0), Vector3.UP)


func _update_scarf(real_delta: float) -> void:
	_scarf_time += real_delta * 7.5
	var speed := Vector2(velocity.x, velocity.z).length()
	var stretch := clampf(speed / MOVE_SPEED, 0.0, 1.3)
	for i in range(_scarf_segments.size()):
		var seg := _scarf_segments[i]
		var wave := sin(_scarf_time - float(i) * 0.85) * (0.06 + stretch * 0.09)
		seg.position.x = wave
		seg.position.y = 0.64 - float(i) * (0.065 - stretch * 0.028)
		seg.position.z = 0.22 + float(i) * (0.24 + stretch * 0.08)
		seg.rotation_degrees.x = -12.0 - stretch * 22.0 + wave * 45.0


func _get_move_input_vector() -> Vector3:
	var x := Input.get_axis("move_left", "move_right")
	var z := Input.get_axis("move_forward", "move_back")
	var v := Vector3(x, 0.0, z)
	return v.normalized() if v.length_squared() > 0.001 else Vector3.ZERO


func _get_cursor_world_point() -> Vector3:
	if not _camera or not is_inside_tree():
		return global_position + _facing * 4.0
	var vp := get_viewport()
	if not vp:
		return global_position + _facing * 4.0
	var mouse_pos := vp.get_mouse_position()
	var ray_orig := _camera.project_ray_origin(mouse_pos)
	var ray_dir := _camera.project_ray_normal(mouse_pos)
	var ground_plane := Plane(Vector3.UP, 0.8)
	var hit: Variant = ground_plane.intersects_ray(ray_orig, ray_dir)
	if hit is Vector3:
		return hit as Vector3
	return global_position + _facing * 4.0


func _get_cursor_aim_dir() -> Vector3:
	if _using_gamepad:
		var rx := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
		var r_vec := Vector3(rx, 0.0, ry)
		if r_vec.length() > 0.28:
			return r_vec.normalized()
		var move_v := _get_move_input_vector()
		if move_v.length_squared() > 0.01:
			return move_v
		return _facing
	var pt := _get_cursor_world_point()
	var dir := pt - global_position
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.01 else _facing


func _orient_model_to_facing(delta: float, turn_speed: float) -> void:
	var target_yaw := atan2(-_facing.x, -_facing.z)
	_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _flash_body(col: Color, duration: float) -> void:
	if not _body_mat:
		return
	_body_mat.set_shader_parameter("flash_color", col)
	_body_mat.set_shader_parameter("flash_amount", 0.9)
	var tw := create_tween()
	tw.tween_property(_body_mat, "shader_parameter/flash_amount", 0.0, duration)


func _clamp_inside_arena() -> void:
	var arena := get_parent()
	if arena and arena.has_method("clamp_position"):
		global_position = arena.clamp_position(global_position)
