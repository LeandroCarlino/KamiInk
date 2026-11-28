class_name CharcoalOni
extends EnemyBase

enum AIState { ADVANCE, WINDUP, SLAM, RECOVER }

var _ai_state: AIState = AIState.ADVANCE
var _timer: float = 0.0
var _anim_player: AnimationPlayer
var _current_anim: String = ""
var _slam_danger_disc: MeshInstance3D


func _ready() -> void:
	max_hp = 145.0
	max_posture = 90.0
	move_speed = 2.85
	body_radius = 0.78
	orb_drop_chance = 1.0
	super._ready()


func _build_visuals() -> void:
	var charcoal_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.30, 0.16, false, 0.0, true, 0.03)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.12, false, 0.0, true, 0.028)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	var glb := load("res://assets/models/oni.glb") as PackedScene
	if glb:
		var inst := glb.instantiate() as Node3D
		_model_root.add_child(inst)
		_anim_player = SumiBuilder.apply_sumi_to_glb_scene(inst, {
			"Yokai_Body": _body_mat,
			"Yokai_Black": black_mat,
			"Yokai_Charcoal": charcoal_mat,
			"Yokai_Crimson": crimson_mat
		})
		if _anim_player:
			for ln in ["Idle", "Walk", "Stunned"]:
				if _anim_player.has_animation(ln):
					_anim_player.get_animation(ln).loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0)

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


func _play_anim(anim_name: String, blend: float = 0.08, speed: float = 1.0) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	if _current_anim == anim_name and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return
	_current_anim = anim_name
	_anim_player.play(anim_name, blend, speed)


func _on_stunned() -> void:
	_ai_state = AIState.RECOVER
	_timer = 0.4
	_play_anim("Stunned", 0.06, 1.0)
	if _slam_danger_disc:
		_slam_danger_disc.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 5.5)

	match _ai_state:
		AIState.ADVANCE:
			_play_anim("Walk", 0.1, 1.0)
			if dist > 3.6:
				velocity = dir * move_speed + _knockback_vel
			elif GameManager.request_attack_token(get_instance_id()):
				_ai_state = AIState.WINDUP
				_timer = 0.78
				_slam_danger_disc.visible = true
				_play_anim("Windup", 0.08, 1.0)
				set_telegraph(true, true)
			else:
				velocity = dir.cross(Vector3.UP) * (move_speed * 0.6) + _knockback_vel
			move_and_slide()
			global_position.y = 0.0

		AIState.WINDUP:
			_timer -= delta
			var pulse := 0.85 + 0.20 * sin(Time.get_ticks_msec() * 0.025)
			_slam_danger_disc.scale = Vector3(pulse, 1.0, pulse)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_slam_danger_disc.visible = false
				_ai_state = AIState.SLAM
				_timer = 0.16
				_play_anim("Slam", 0.04, 1.4)

		AIState.SLAM:
			_timer -= delta
			if _timer <= 0.0:
				set_telegraph(false, false)
				GameManager.release_attack_token(get_instance_id())
				_trigger_ground_slam()
				_ai_state = AIState.RECOVER
				_timer = 1.15

		AIState.RECOVER:
			_timer -= delta
			_play_anim("Idle", 0.12, 1.0)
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
