class_name SpectralKitsune
extends EnemyBase

enum AIState { SKIRMISH, TELEGRAPH_CAST, TELEPORT, RECOVER }

var _ai_state: AIState = AIState.SKIRMISH
var _timer: float = 0.9
var _orbit_sign: float = 1.0
var _anim_player: AnimationPlayer
var _current_anim: String = ""


func _ready() -> void:
	max_hp = 72.0
	max_posture = 55.0
	move_speed = 6.2
	body_radius = 0.44
	orb_drop_chance = 1.0
	super._ready()
	_orbit_sign = 1.0 if randf() > 0.5 else -1.0


func _build_visuals() -> void:
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.26, 0.07, false, 0.0, true, 0.022)
	var mask_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.PAPER_SHADOW, 0.35, 0.04, false, 0.25, true, 0.018)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material(false, true)

	var glb := load("res://assets/models/kitsune.glb") as PackedScene
	if glb:
		var inst := glb.instantiate() as Node3D
		_model_root.add_child(inst)
		_anim_player = SumiBuilder.apply_sumi_to_glb_scene(inst, {
			"Yokai_Body": _body_mat,
			"Yokai_Black": black_mat,
			"Yokai_Mask": mask_mat,
			"Yokai_Crimson": crimson_mat
		})
		if _anim_player:
			for ln in ["Float", "Stunned"]:
				if _anim_player.has_animation(ln):
					_anim_player.get_animation(ln).loop_mode = Animation.LOOP_LINEAR
		_play_anim("Float", 0.0)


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


func _process_ai(delta: float) -> void:
	if not is_instance_valid(_player_ref):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	var dir := _face_target(_player_ref.global_position, delta, 14.0)

	match _ai_state:
		AIState.SKIRMISH:
			_timer -= delta
			_play_anim("Float", 0.1, 1.0)
			var tangent := dir.cross(Vector3.UP) * _orbit_sign
			var radial := dir if dist > 9.5 else (-dir if dist < 5.5 else Vector3.ZERO)
			velocity = (tangent * 0.8 + radial * 0.6).normalized() * move_speed + _knockback_vel
			move_and_slide()
			global_position.y = 0.0
			if _timer <= 0.0 and GameManager.request_attack_token(get_instance_id()):
				_ai_state = AIState.TELEGRAPH_CAST
				_timer = 0.46
				_play_anim("Cast", 0.06, 1.0)
				set_telegraph(true, true)

		AIState.TELEGRAPH_CAST:
			_timer -= delta
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				set_telegraph(false, false)
				GameManager.release_attack_token(get_instance_id())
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
			_play_anim("Float", 0.1, 1.0)
			velocity = _knockback_vel
			move_and_slide()
			if _timer <= 0.0:
				_ai_state = AIState.SKIRMISH
				_timer = randf_range(0.7, 1.3)


func _cast_curved_orbs(dir: Vector3) -> void:
	AudioManager.play_sfx("slash_2", 0.08, -3.0)
	for side: float in [-1.0, 1.0]:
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
