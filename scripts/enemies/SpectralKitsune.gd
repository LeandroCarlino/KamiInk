class_name SpectralKitsune
extends EnemyBase

enum AIState { SKIRMISH, TELEGRAPH_CAST, TELEPORT, RECOVER }

var _ai_state: AIState = AIState.SKIRMISH
var _timer: float = 0.9
var _orbit_sign: float = 1.0
var _hover_t: float = 0.0
var _tails: Array[Node3D] = []


func _ready() -> void:
	max_hp = 72.0
	move_speed = 6.2
	body_radius = 0.44
	orb_drop_chance = 1.0
	super._ready()
	_orbit_sign = 1.0 if randf() > 0.5 else -1.0


func _build_visuals() -> void:
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.26, 0.07, false, 0.0, true, 0.022)
	var mask_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.PAPER_SHADOW, 0.35, 0.04, false, 0.25, true, 0.018)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material(false, true)

	# Flared floating shrine kimono
	var robe_prof := PackedVector2Array([
		Vector2(0.42, 0.14), Vector2(0.32, 0.55), Vector2(0.20, 1.05),
		Vector2(0.24, 1.32), Vector2(0.11, 1.44)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(robe_prof, 16, 6, 0.05), _body_mat))
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(PackedVector2Array([Vector2(0.22, 0.94), Vector2(0.24, 1.06)]), 14), crimson_mat))

	# Tapered fox mask with snout & swept ears
	var mask_pts := PackedVector3Array([Vector3(0.0, 1.56, 0.06), Vector3(0.0, 1.54, -0.10), Vector3(0.0, 1.48, -0.27)])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(mask_pts, PackedFloat32Array([0.16, 0.14, 0.03]), 8), mask_mat))
	_model_root.add_child(SumiBuilder.make_box(Vector3(0.16, 0.035, 0.06), crimson_mat, Vector3(0.0, 1.54, -0.17)))

	for s in [-1.0, 1.0]:
		var ear_pts := PackedVector3Array([Vector3(s * 0.09, 1.62, 0.0), Vector3(s * 0.15, 1.82, 0.04), Vector3(s * 0.19, 1.96, 0.10)])
		_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(ear_pts, PackedFloat32Array([0.07, 0.045, 0.012]), 6), black_mat))

	# 3 sinuous curved ink tails with crimson tips
	for i in range(-1, 2):
		var tail_pivot := Node3D.new()
		tail_pivot.position = Vector3(float(i) * 0.12, 0.52, 0.22)
		tail_pivot.rotation_degrees.y = float(i) * 26.0
		_model_root.add_child(tail_pivot)

		var t_pts := PackedVector3Array([
			Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.12, 0.36),
			Vector3(float(i) * 0.14, 0.42, 0.72), Vector3(float(i) * 0.18, 0.78, 0.88)
		])
		var t_r := PackedFloat32Array([0.07, 0.12, 0.14, 0.04])
		tail_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(t_pts, t_r, 8), black_mat))
		tail_pivot.add_child(SumiBuilder.make_sphere(0.08, crimson_mat, Vector3(float(i) * 0.18, 0.78, 0.88)))
		_tails.append(tail_pivot)


func _on_stunned() -> void:
	_ai_state = AIState.RECOVER
	_timer = 0.3


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 14.0)

	_hover_t += delta * 4.2
	_model_root.position.y = 0.14 + sin(_hover_t) * 0.10
	for i in range(_tails.size()):
		_tails[i].rotation_degrees.z = sin(_hover_t * 1.4 + float(i) * 1.1) * 12.0

	match _ai_state:
		AIState.SKIRMISH:
			_timer -= delta
			var tangent := dir.cross(Vector3.UP) * _orbit_sign
			var radial := dir if dist > 9.5 else (-dir if dist < 5.5 else Vector3.ZERO)
			velocity = (tangent * 0.8 + radial * 0.6).normalized() * move_speed + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if _timer <= 0.0:
				_ai_state = AIState.TELEGRAPH_CAST
				_timer = 0.46
				set_telegraph(true, true)

		AIState.TELEGRAPH_CAST:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				set_telegraph(false, false)
				_cast_curved_orbs(dir)
				_ai_state = AIState.TELEPORT
				_timer = 0.45

		AIState.TELEPORT:
			_timer -= delta
			if _timer <= 0.0:
				_blink_around_player()
				_ai_state = AIState.RECOVER
				_timer = 0.65

		AIState.RECOVER:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.SKIRMISH
				_timer = randf_range(0.7, 1.3)


func _cast_curved_orbs(dir: Vector3) -> void:
	AudioManager.play_sfx("slash_2", 0.08, -3.0)
	for side in [-1.0, 1.0]:
		var orb := InkProjectile.new()
		var launch_dir := dir.rotated(Vector3.UP, side * 0.32)
		orb.setup(global_position + Vector3(0.0, 1.0, 0.0), launch_dir, 12.5, 16.0, false, true, false, -side * 0.65)
		get_parent().add_child(orb)


func _blink_around_player() -> void:
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.9, 0.0), 14, false)
	var angle := randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(6.5, 9.5)
	var dest := _player_ref.global_position + offset
	var arena := get_parent()
	if arena and arena.has_method("clamp_position"):
		dest = arena.clamp_position(dest)
	global_position = Vector3(dest.x, 0.0, dest.z)
	_orbit_sign = -_orbit_sign
	SumiBuilder.spawn_ink_burst(get_parent(), global_position + Vector3(0.0, 0.9, 0.0), 14, true)
