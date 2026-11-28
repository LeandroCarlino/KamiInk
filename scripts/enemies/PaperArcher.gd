class_name PaperArcher
extends EnemyBase

enum AIState { POSITION, AIM, RECOVER }

var _ai_state: AIState = AIState.POSITION
var _timer: float = 0.8
var _aim_dir: Vector3 = Vector3.FORWARD
var _anim_player: AnimationPlayer
var _current_anim: String = ""
var _aim_line: MeshInstance3D


func _ready() -> void:
	max_hp = 42.0
	max_posture = 35.0
	move_speed = 4.0
	body_radius = 0.42
	super._ready()


func _build_visuals() -> void:
	var paper_robe := SumiBuilder.create_sumi_material(SumiBuilder.INK_CHARCOAL, SumiBuilder.INK_BLACK, 0.30, 0.12, false, 0.0, true, 0.022)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.08, false, 0.0, true, 0.02)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	var glb := load("res://assets/models/archer.glb") as PackedScene
	if glb:
		var inst := glb.instantiate() as Node3D
		_model_root.add_child(inst)
		_anim_player = SumiBuilder.apply_sumi_to_glb_scene(inst, {
			"Yokai_Body": _body_mat,
			"Yokai_Black": black_mat,
			"Yokai_Paper": paper_robe,
			"Yokai_Crimson": crimson_mat
		})
		if _anim_player:
			for ln in ["Idle", "Walk", "Stunned"]:
				if _anim_player.has_animation(ln):
					_anim_player.get_animation(ln).loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0)

	_aim_line = SumiBuilder.make_box(Vector3(0.045, 0.02, 14.0), crimson_mat, Vector3(0.0, 1.05, -7.4))
	_aim_line.visible = false
	_model_root.add_child(_aim_line)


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
	_timer = 0.3
	_play_anim("Stunned", 0.06, 1.0)
	if _aim_line:
		_aim_line.visible = false


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 9.0)

	match _ai_state:
		AIState.POSITION:
			_timer -= delta
			_play_anim("Walk", 0.1, 1.0)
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
			if _timer <= 0.0 and dist <= 16.5 and GameManager.request_attack_token(get_instance_id()):
				_ai_state = AIState.AIM
				_timer = 0.62
				_aim_line.visible = true
				_play_anim("Aim", 0.06, 1.0)
				set_telegraph(true, true)

		AIState.AIM:
			_timer -= delta
			_aim_dir = dir
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_aim_line.visible = false
				set_telegraph(false, false)
				GameManager.release_attack_token(get_instance_id())
				_shoot_arrow()
				_ai_state = AIState.RECOVER
				_timer = 1.25

		AIState.RECOVER:
			_timer -= delta
			_play_anim("Idle", 0.1, 1.0)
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
