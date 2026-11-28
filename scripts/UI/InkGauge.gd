class_name InkGauge
extends Control

var ratio: float = 0.0
var _pulse: float = 0.0


func set_ink_ratio(val: float) -> void:
	ratio = clampf(val, 0.0, 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	if ratio >= 0.999:
		_pulse += delta * 5.5
		queue_redraw()
	elif _pulse != 0.0:
		_pulse = 0.0


func _draw() -> void:
	var center := size * 0.5
	var r := minf(size.x, size.y) * 0.39

	# Parchment backing disc
	draw_circle(center, r + 6.0, Color(0.949, 0.925, 0.882, 0.92))
	draw_arc(center, r, 0.0, TAU, 48, Color(0.08, 0.08, 0.09, 0.25), 9.0, true)

	# Brush ink progress arc
	if ratio > 0.005:
		var start_ang := -PI * 0.5
		var end_ang := start_ang + TAU * ratio
		var col := SumiBuilder.CRIMSON if ratio >= 0.999 else SumiBuilder.INK_BLACK
		var width := 10.0 + (sin(_pulse) * 2.0 if ratio >= 0.999 else 0.0)
		draw_arc(center, r, start_ang, end_ang, 48, col, width, true)

	# Outer ink ring border
	draw_arc(center, r + 6.0, 0.0, TAU, 48, SumiBuilder.INK_BLACK, 2.5, true)

	var font := ThemeDB.fallback_font
	if font:
		var label := "Q" if ratio >= 0.999 else "%d%%" % int(round(ratio * 100.0))
		var col := SumiBuilder.CRIMSON if ratio >= 0.999 else SumiBuilder.INK_BLACK
		var fsize := 24 if ratio >= 0.999 else 16
		var txt_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, center + Vector2(-txt_size.x * 0.5, txt_size.y * 0.32), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)
