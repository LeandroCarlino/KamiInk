class_name CharcoalOni
extends EnemyBase

enum AIState { ADVANCE, WINDUP, SLAM, RECOVER }

var _ai_state: AIState = AIState.ADVANCE
var _timer: float = 0.0
var _club_pivot: Node3D
var _stride_t: float = 0.0
var _slam_danger_disc: MeshInstance3D


func _ready() -> void:
	max_hp = 145.0
	move_speed = 2.85
	body_radius = 0.78
	orb_drop_chance = 1.0
	super._ready()


func _build_visuals() -> void:
	var charcoal_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.30, 0.16, false, 0.0, true, 0.03)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.12, false, 0.0, true, 0.028)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	# Muscular Oni legs
	var leg_mesh := MeshSculptor.build_swept_tube(
		PackedVector3Array([Vector3(0, 0, 0), Vector3(0, -0.35, 0.04), Vector3(0, -0.72, -0.02)]),
		PackedFloat32Array([0.22, 0.18, 0.15]), 8
	)
	_model_root.add_child(SumiBuilder.make_mesh(leg_mesh, charcoal_mat, Vector3(-0.30, 0.72, 0.0)))
	_model_root.add_child(SumiBuilder.make_mesh(leg_mesh, charcoal_mat, Vector3(0.30, 0.72, 0.0)))

	# Broad hunched Oni torso + tattered loincloth
	var torso_prof := PackedVector2Array([
		Vector2(0.56, 0.56), Vector2(0.46, 0.85), Vector2(0.58, 1.32),
		Vector2(0.66, 1.65), Vector2(0.44, 1.88), Vector2(0.18, 1.96)
	])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(torso_prof, 16, 5, 0.05), _body_mat))
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(PackedVector2Array([Vector2(0.52, 0.82), Vector2(0.54, 0.96)]), 14), crimson_mat))

	# Broad shoulder boulders + muscular left arm
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_foliage_cluster(88, Vector3(0.32, 0.28, 0.30)), charcoal_mat, Vector3(-0.68, 1.62, 0.0)))
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_foliage_cluster(89, Vector3(0.32, 0.28, 0.30)), charcoal_mat, Vector3(0.68, 1.62, 0.0)))
	var l_arm_pts := PackedVector3Array([Vector3(0, 0, 0), Vector3(-0.14, -0.42, -0.08), Vector3(-0.16, -0.82, -0.22)])
	_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(l_arm_pts, PackedFloat32Array([0.19, 0.16, 0.14]), 8), charcoal_mat, Vector3(-0.68, 1.56, 0.0)))

	# Sculpted fierce horned Oni head & swept curved horns
	var head_mesh := MeshSculptor.build_foliage_cluster(91, Vector3(0.32, 0.34, 0.32))
	_model_root.add_child(SumiBuilder.make_mesh(head_mesh, black_mat, Vector3(0.0, 2.04, -0.06)))
	_model_root.add_child(SumiBuilder.make_box(Vector3(0.28, 0.06, 0.08), crimson_mat, Vector3(0.0, 2.06, -0.34)))

	for s in [-1.0, 1.0]:
		var horn_pts := PackedVector3Array([
			Vector3(s * 0.14, 2.24, -0.08),
			Vector3(s * 0.26, 2.48, -0.14),
			Vector3(s * 0.22, 2.74, -0.04)
		])
		_model_root.add_child(SumiBuilder.make_mesh(MeshSculptor.build_swept_tube(horn_pts, PackedFloat32Array([0.085, 0.055, 0.015]), 7), crimson_mat))

	# Studded tapered Kanabo iron club
	_club_pivot = Node3D.new()
	_club_pivot.position = Vector3(0.75, 1.56, 0.0)
	_model_root.add_child(_club_pivot)
	var club_prof := PackedVector2Array([
		Vector2(0.07, 0.0), Vector2(0.09, 0.55), Vector2(0.22, 1.45),
		Vector2(0.26, 2.10), Vector2(0.18, 2.32), Vector2(0.01, 2.38)
	])
	_club_pivot.add_child(SumiBuilder.make_mesh(MeshSculptor.build_lathe(club_prof, 10, 8, 0.14), black_mat, Vector3(0.0, 0.1, -0.25), Vector3(26.0, 0.0, 0.0)))

	var disc := CylinderMesh.new()
	disc.top_radius = 2.25
	disc.bottom_radius = 2.25
	disc.height = 0.02
	disc.radial_segments = 24
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.albedo_color = Color(SumiBuilder.CRIMSON.r, SumiBuilder.CRIMSON.g, SumiBuilder.CRIMSON.b, 0.34)
	_slam_danger_disc = SumiBuilder.make_mesh(disc, disc_mat, Vector3(0.0, 0.05, -1.4))
	_slam_danger_disc.visible = false
	_model_root.add_child(_slam_danger_disc)


func _on_stunned() -> void:
	_ai_state = AIState.RECOVER
	_timer = 0.4
	_club_pivot.rotation_degrees = Vector3.ZERO
	if _slam_danger_disc:
		_slam_danger_disc.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 5.5)

	match _ai_state:
		AIState.ADVANCE:
			_stride_t += delta * 6.5
			_model_root.position.y = absf(sin(_stride_t)) * 0.07
			_model_root.rotation_degrees.z = sin(_stride_t) * 3.5
			if dist > 3.6:
				velocity = dir * move_speed + _knockback_vel
			else:
				_ai_state = AIState.WINDUP
				_timer = 0.78
				_slam_danger_disc.visible = true
				set_telegraph(true, true)
			move_and_slide()
			global_position.y = 0.0

		AIState.WINDUP:
			_timer -= delta
			_club_pivot.rotation_degrees.x = lerpf(_club_pivot.rotation_degrees.x, 55.0, 6.0 * delta)
			var pulse := 0.85 + 0.20 * sin(Time.get_ticks_msec() * 0.025)
			_slam_danger_disc.scale = Vector3(pulse, 1.0, pulse)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_slam_danger_disc.visible = false
				_ai_state = AIState.SLAM
				_timer = 0.16

		AIState.SLAM:
			_timer -= delta
			_club_pivot.rotation_degrees.x = lerpf(_club_pivot.rotation_degrees.x, -85.0, 24.0 * delta)
			if _timer <= 0.0:
				set_telegraph(false, false)
				_trigger_ground_slam()
				_ai_state = AIState.RECOVER
				_timer = 1.15

		AIState.RECOVER:
			_timer -= delta
			_club_pivot.rotation_degrees.x = lerpf(_club_pivot.rotation_degrees.x, 0.0, 5.0 * delta)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.ADVANCE


func _trigger_ground_slam() -> void:
	AudioManager.play_sfx("shockwave", 0.05, 1.5)
	var impact_pos := global_position + (-_model_root.global_transform.basis.z) * 1.4
	SumiBuilder.spawn_ink_burst(get_parent(), impact_pos + Vector3(0.0, 0.25, 0.0), 20, false)
	SumiBuilder.spawn_ink_splatter(get_parent(), impact_pos, 1.8, false)

	if is_instance_valid(_player_ref) and _player_ref.global_position.distance_to(impact_pos) <= 2.3:
		_player_ref.receive_hit(24.0, global_position, true, self)

	var ring := ShockwaveRing.new()
	ring.setup(impact_pos, false, 8.2, 0.85, 22.0)
	get_parent().add_child(ring)
