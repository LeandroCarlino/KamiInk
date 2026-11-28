class_name Ashigaru
extends EnemyBase

enum AIState { CHASE, WINDUP, LUNGE, RECOVER }

var _ai_state: AIState = AIState.CHASE
var _timer: float = 0.0
var _lunge_dir: Vector3 = Vector3.FORWARD
var _hit_done: bool = false
var _anim_player: AnimationPlayer
var _current_anim: String = ""
var _thrust_guide: MeshInstance3D
var _flank_sign: float = 1.0


func _ready() -> void:
	max_hp = 55.0
	max_posture = 45.0
	move_speed = 5.4
	body_radius = 0.44
	_flank_sign = 1.0 if randf() > 0.5 else -1.0
	super._ready()


func _build_visuals() -> void:
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.28, 0.08, false, 0.0, true, 0.022)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	var glb := load("res://assets/models/ashigaru.glb") as PackedScene
	if glb:
		var inst := glb.instantiate() as Node3D
		_model_root.add_child(inst)
		_anim_player = SumiBuilder.apply_sumi_to_glb_scene(inst, {
			"Yokai_Body": _body_mat,
			"Yokai_Black": black_mat,
			"Yokai_Crimson": crimson_mat
		})
		if _anim_player:
			for ln in ["Idle", "Run", "Stunned"]:
				if _anim_player.has_animation(ln):
					_anim_player.get_animation(ln).loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0)

	_thrust_guide = SumiBuilder.make_box(Vector3(0.28, 0.02, 3.6), crimson_mat, Vector3(0.0, 0.05, -2.0))
	_thrust_guide.visible = false
	_model_root.add_child(_thrust_guide)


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
	_timer = 0.2
	_play_anim("Stunned", 0.06, 1.0)
	if _thrust_guide:
		_thrust_guide.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 11.0)

	match _ai_state:
		AIState.CHASE:
			_play_anim("Run", 0.08, 1.0)
			if dist > 3.1:
				velocity = dir * move_speed + _knockback_vel
			elif GameManager.request_attack_token(get_instance_id()):
				_ai_state = AIState.WINDUP
				_timer = 0.48
				_lunge_dir = dir
				_hit_done = false
				_thrust_guide.visible = true
				_play_anim("Windup", 0.06, 1.2)
				set_telegraph(true, true)
			else:
				# Flank around Kuro while waiting for attack token
				var tangent := dir.cross(Vector3.UP) * _flank_sign
				velocity = tangent * (move_speed * 0.72) + _knockback_vel
			move_and_slide()
			global_position.y = 0.0

		AIState.WINDUP:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_thrust_guide.visible = false
				_ai_state = AIState.LUNGE
				_timer = 0.22
				_play_anim("Lunge", 0.04, 1.3)

		AIState.LUNGE:
			_timer -= delta
			velocity = _lunge_dir * 13.5 + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if not _hit_done and global_position.distance_to(_player_ref.global_position) <= 2.3:
				_hit_done = true
				_player_ref.receive_hit(16.0, global_position, true, self)
			if _timer <= 0.0:
				set_telegraph(false, false)
				GameManager.release_attack_token(get_instance_id())
				_ai_state = AIState.RECOVER
				_timer = 0.65

		AIState.RECOVER:
			_timer -= delta
			_play_anim("Idle", 0.1, 1.0)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.CHASE
