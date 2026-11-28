class_name PaperArcher
extends EnemyBase

enum AIState { POSITION, AIM, RECOVER }

var _ai_state: AIState = AIState.POSITION
var _timer: float = 0.8
var _aim_dir: Vector3 = Vector3.FORWARD
var _bow_pivot: Node3D
var _bob_t: float = 0.0
var _aim_line: MeshInstance3D


func _ready() -> void:
	max_hp = 42.0
	move_speed = 4.0
	body_radius = 0.42
	super._ready()


func _build_visuals() -> void:
	var paper_robe := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.30, 0.12, false, 0.0, true, 0.022)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.08, false, 0.0, true, 0.02)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	# Pleated shrine-archer cloak silhouette
	var cloak_prof := PackedVector2Array([
		Vector2(0.36, 0.08), Vector2(0.30, 0.55), Vector2(0.24, 1.05),
		Vector2(0.22, 1.24), Vector2(0.11, 1.34)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(cloak_prof, 16, 8, 0.045), _body_mat))

	# Paper origami cowl hood + crimson mask eye slit
	var hood_prof := PackedVector2Array([
		Vector2(0.20, 1.32), Vector2(0.19, 1.46), Vector2(0.14, 1.62), Vector2(0.02, 1.76)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(hood_prof, 6), paper_robe, Vector3(0.0, 0.0, 0.04), Vector3(-12.0, 0.0, 0.0)))
	_model_root.add_child(SumiBuilder.make_box(Vector3(0.16, 0.04, 0.06), crimson_mat, Vector3(0.0, 1.44, -0.15)))

	# Quiver on back
	_model_root.add_child(SumiBuilder.make_cylinder(0.08, 0.06, 0.65, 8, black_mat, Vector3(0.15, 1.15, 0.22), Vector3(15.0, 0.0, -18.0)))

	# Sculpted asymmetrical curved Japanese Yumi longbow
	_bow_pivot = Node3D.new()
	_bow_pivot.position = Vector3(-0.30, 1.05, -0.25)
	_model_root.add_child(_bow_pivot)
	var bow_pts := PackedVector3Array([
		Vector3(0.0, -0.78, 0.22), Vector3(0.0, -0.35, -0.12),
		Vector3(0.0, 0.05, -0.20), Vector3(0.0, 0.55, -0.08), Vector3(0.0, 0.96, 0.26)
	])
	var bow_r := PackedFloat32Array([0.022, 0.036, 0.042, 0.036, 0.020])
	_bow_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(bow_pts, bow_r, 8), black_mat))
	# Bowstring + nocked crimson arrow
	_bow_pivot.add_child(SumiBuilder.make_cylinder(0.008, 0.008, 1.72, 4, paper_robe, Vector3(0.0, 0.08, 0.22)))
	_bow_pivot.add_child(SumiBuilder.make_cylinder(0.018, 0.018, 0.85, 6, crimson_mat, Vector3(0.0, 0.02, -0.18), Vector3(90.0, 0.0, 0.0)))

	_aim_line = SumiBuilder.make_box(Vector3(0.045, 0.02, 14.0), crimson_mat, Vector3(0.0, 1.05, -7.4))
	_aim_line.visible = false
	_model_root.add_child(_aim_line)


func _on_stunned() -> void:
	_ai_state = AIState.RECOVER
	_timer = 0.3
	if _aim_line:
		_aim_line.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 9.0)
	_bob_t += delta * 5.0

	match _ai_state:
		AIState.POSITION:
			_timer -= delta
			var desired_vel := Vector3.ZERO
			if dist < 7.5:
				desired_vel = -dir * move_speed
			elif dist > 13.0:
				desired_vel = dir * move_speed
			else:
				desired_vel = dir.cross(Vector3.UP) * (move_speed * 0.65)
			velocity = desired_vel + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			_model_root.position.y = absf(sin(_bob_t)) * 0.05
			if _timer <= 0.0 and dist <= 16.5:
				_ai_state = AIState.AIM
				_timer = 0.62
				_aim_line.visible = true
				set_telegraph(true, true)

		AIState.AIM:
			_timer -= delta
			_aim_dir = dir
			_bow_pivot.rotation_degrees.z = lerpf(_bow_pivot.rotation_degrees.z, -12.0, 8.0 * delta)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_aim_line.visible = false
				set_telegraph(false, false)
				_shoot_arrow()
				_ai_state = AIState.RECOVER
				_timer = 1.25

		AIState.RECOVER:
			_timer -= delta
			_bow_pivot.rotation_degrees.z = lerpf(_bow_pivot.rotation_degrees.z, 0.0, 8.0 * delta)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.POSITION
				_timer = 0.75


func _shoot_arrow() -> void:
	var arrow := InkProjectile.new()
	arrow.setup(global_position + _aim_dir * 0.8 + Vector3(0.0, 1.05, 0.0), _aim_dir, 17.5, 16.0, false, true, false)
	get_parent().add_child(arrow)
	AudioManager.play_sfx("slash_1", 0.08, -4.0)
