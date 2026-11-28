class_name Ashigaru
extends EnemyBase

enum AIState { CHASE, WINDUP, LUNGE, RECOVER }

var _ai_state: AIState = AIState.CHASE
var _timer: float = 0.0
var _lunge_dir: Vector3 = Vector3.FORWARD
var _hit_done: bool = false
var _spear_pivot: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _stride_t: float = 0.0
var _thrust_guide: MeshInstance3D


func _ready() -> void:
	max_hp = 55.0
	move_speed = 5.4
	body_radius = 0.44
	super._ready()


func _build_visuals() -> void:
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.28, 0.08, false, 0.0, true, 0.022)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	# Legs
	var leg_mesh := MeshSculptor.build_swept_tube(
		PackedVector3Array([Vector3(0, 0, 0), Vector3(0, -0.25, 0.02), Vector3(0, -0.52, 0)]),
		PackedFloat32Array([0.095, 0.08, 0.065]), 7
	)
	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.13, 0.54, 0.0)
	_left_leg.add_child(SumiBuilder.make_mesh(leg_mesh, black_mat))
	_model_root.add_child(_left_leg)

	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.13, 0.54, 0.0)
	_right_leg.add_child(SumiBuilder.make_mesh(leg_mesh, black_mat))
	_model_root.add_child(_right_leg)

	# Flared Ashigaru skirt armor (kusazuri) + cuirass (do)
	var body_prof := PackedVector2Array([
		Vector2(0.32, 0.48), Vector2(0.24, 0.72), Vector2(0.22, 0.85),
		Vector2(0.27, 1.15), Vector2(0.22, 1.28), Vector2(0.11, 1.35)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(body_prof, 14, 6, 0.04), _body_mat))

	# Head + curved war jingasa helmet
	_model_root.add_child(SumiBuilder.make_sphere(0.15, black_mat, Vector3(0.0, 1.44, 0.0)))
	var jingasa_prof := PackedVector2Array([
		Vector2(0.56, 1.50), Vector2(0.42, 1.56), Vector2(0.22, 1.63), Vector2(0.02, 1.70)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(jingasa_prof, 18), black_mat))
	# Glowing crimson eyes
	_model_root.add_child(SumiBuilder.make_box(Vector3(0.16, 0.035, 0.05), crimson_mat, Vector3(0.0, 1.44, -0.14)))

	# Spear arm + Yari spear with crimson tassel
	_spear_pivot = Node3D.new()
	_spear_pivot.position = Vector3(0.28, 1.06, 0.0)
	_model_root.add_child(_spear_pivot)
	_spear_pivot.add_child(SumiBuilder.make_cylinder(0.028, 0.032, 2.5, 8, black_mat, Vector3(0.0, 0.0, -0.75), Vector3(90.0, 0.0, 0.0)))
	var tip_prof := PackedVector2Array([Vector2(0.045, 0.0), Vector2(0.06, 0.14), Vector2(0.005, 0.46)])
	_spear_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(tip_prof, 6), crimson_mat, Vector3(0.0, 0.0, -1.96), Vector3(-90.0, 0.0, 0.0)))
	_spear_pivot.add_child(SumiBuilder.make_cylinder(0.08, 0.04, 0.16, 8, crimson_mat, Vector3(0.0, -0.06, -1.85)))

	_thrust_guide = SumiBuilder.make_box(Vector3(0.28, 0.02, 3.6), crimson_mat, Vector3(0.0, 0.05, -2.0))
	_thrust_guide.visible = false
	_model_root.add_child(_thrust_guide)


func _on_stunned() -> void:
	_ai_state = AIState.RECOVER
	_timer = 0.2
	_spear_pivot.position.z = 0.0
	if _thrust_guide:
		_thrust_guide.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 11.0)

	match _ai_state:
		AIState.CHASE:
			_stride_t += delta * 13.0
			_left_leg.rotation_degrees.x = sin(_stride_t) * 32.0
			_right_leg.rotation_degrees.x = -sin(_stride_t) * 32.0
			if dist > 2.85:
				velocity = dir * move_speed + _knockback_vel
			else:
				_ai_state = AIState.WINDUP
				_timer = 0.48
				_lunge_dir = dir
				_hit_done = false
				_thrust_guide.visible = true
				set_telegraph(true, true)
			move_and_slide()
			global_position.y = 0.0

		AIState.WINDUP:
			_timer -= delta
			_spear_pivot.position.z = lerpf(_spear_pivot.position.z, 0.48, 10.0 * delta)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_thrust_guide.visible = false
				_ai_state = AIState.LUNGE
				_timer = 0.22

		AIState.LUNGE:
			_timer -= delta
			_spear_pivot.position.z = -0.68
			velocity = _lunge_dir * 13.5 + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if not _hit_done and global_position.distance_to(_player_ref.global_position) <= 2.3:
				_hit_done = true
				_player_ref.receive_hit(16.0, global_position, true, self)
			if _timer <= 0.0:
				set_telegraph(false, false)
				_ai_state = AIState.RECOVER
				_timer = 0.65

		AIState.RECOVER:
			_timer -= delta
			_spear_pivot.position.z = lerpf(_spear_pivot.position.z, 0.0, 8.0 * delta)
			_left_leg.rotation_degrees.x = lerpf(_left_leg.rotation_degrees.x, 0.0, 10.0 * delta)
			_right_leg.rotation_degrees.x = lerpf(_right_leg.rotation_degrees.x, 0.0, 10.0 * delta)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.CHASE
