class_name FloatingText
extends Label3D

var _elapsed: float = 0.0
var _duration: float = 0.72
var _vel: Vector3 = Vector3(0.0, 2.4, 0.0)


static func spawn(
		parent: Node,
		world_pos: Vector3,
		label_text: String,
		col: Color = Color("#F2ECE1"),
		scale_mult: float = 1.0
) -> void:
	if not is_instance_valid(parent):
		return
	var ft := FloatingText.new()
	ft.text = label_text
	ft.font_size = int(34.0 * scale_mult)
	ft.pixel_size = 0.011
	ft.modulate = col
	ft.outline_modulate = SumiBuilder.INK_BLACK
	ft.outline_size = 10
	ft.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ft.no_depth_test = true
	ft.render_priority = 12
	ft._vel = Vector3(randf_range(-0.65, 0.65), 2.5 * scale_mult, randf_range(-0.4, 0.4))
	parent.add_child(ft)
	ft.global_position = world_pos


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_elapsed += real_dt
	global_position += _vel * real_dt
	_vel.y = maxf(_vel.y - 4.2 * real_dt, 0.25)

	var t := clampf(_elapsed / _duration, 0.0, 1.0)
	if t < 0.18:
		var pop := lerpf(0.6, 1.18, t / 0.18)
		scale = Vector3.ONE * pop
	else:
		scale = Vector3.ONE * lerpf(1.18, 0.95, (t - 0.18) / 0.82)

	if t > 0.55:
		var fade := 1.0 - ((t - 0.55) / 0.45)
		modulate.a = clampf(fade, 0.0, 1.0)
		outline_modulate.a = clampf(fade, 0.0, 1.0)

	if t >= 1.0:
		queue_free()
