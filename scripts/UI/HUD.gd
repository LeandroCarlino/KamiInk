class_name HUD
extends CanvasLayer

signal seal_chosen
signal return_to_menu_requested

const VIGNETTE_SHADER: Shader = preload("res://shaders/paper_vignette.gdshader")

var _vignette_mat: ShaderMaterial
var _gameplay_root: Control
var _hp_fill: ColorRect
var _hp_label: Label
var _ink_gauge: InkGauge
var _seals_label: Label
var _scroll_label: Label
var _stats_label: Label
var _wave_label: Label
var _combo_panel: PanelContainer
var _combo_label: Label
var _dash_label: Label
var _iaijutsu_bar_bg: ColorRect
var _iaijutsu_bar_fill: ColorRect
var _top_bar: ColorRect
var _bottom_bar: ColorRect
var _wipe_rect: ColorRect

var _haiku_panel: PanelContainer
var _haiku_title: Label
var _haiku_body: Label

var _tutorial_panel: PanelContainer
var _tutorial_label: Label
var _callout_label: Label

var _boss_panel: PanelContainer
var _boss_name_label: Label
var _boss_fill: ColorRect

var _seal_overlay: ColorRect
var _seal_cards_box: HBoxContainer

var _pause_overlay: ColorRect
var _music_slider: HSlider
var _sfx_slider: HSlider
var _mute_check: CheckBox
var _shake_check: CheckBox
var _quality_btn: Button
var _menu_return_btn: Button
var _resume_btn: Button

var _tutorial_serial: int = 0
var _callout_serial: int = 0
var _opened_from_title: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_build_ui()

	GameManager.stats_updated.connect(_refresh_vitals)
	GameManager.iaijutsu_visual_changed.connect(_on_iaijutsu_visual)
	GameManager.callout_requested.connect(show_callout)
	GameManager.tutorial_hint_requested.connect(show_tutorial_hint)
	GameManager.boss_hp_changed.connect(_on_boss_hp_changed)
	GameManager.boss_bar_visible.connect(_on_boss_bar_visible)
	GameManager.combo_changed.connect(_on_combo_changed)
	GameManager.wave_updated.connect(_on_wave_updated)
	GameManager.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
	GameManager.iaijutsu_timer_changed.connect(_on_iaijutsu_timer_changed)
	GameManager.letterbox_requested.connect(_on_letterbox_requested)

	set_gameplay_visible(false)
	_refresh_vitals()


func _process(delta: float) -> void:
	if _vignette_mat:
		if GameManager.is_in_run and GameManager.player_hp > 0.0 and GameManager.player_hp <= GameManager.player_max_hp * 0.30:
			var pulse := 0.45 + 0.35 * sin(Time.get_ticks_msec() * 0.008)
			_vignette_mat.set_shader_parameter("low_hp_pulse", pulse)
		else:
			_vignette_mat.set_shader_parameter("low_hp_pulse", 0.0)
	if _gameplay_root.visible and GameManager.is_in_run:
		_stats_label.text = "%s  •  Parries: %d" % [GameManager.format_time(GameManager.run_time), GameManager.perfect_parries]


func _make_ink_panel_style(bg: Color = SumiBuilder.PAPER, border: Color = SumiBuilder.INK_BLACK, border_w: int = 3) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(14)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	return sb


func _style_button(btn: Button, primary: bool = false) -> void:
	var normal := _make_ink_panel_style(SumiBuilder.CRIMSON if primary else SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 2)
	var hover := _make_ink_panel_style(Color("#F02A40") if primary else SumiBuilder.INK_CHARCOAL, SumiBuilder.CRIMSON, 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", SumiBuilder.PAPER)
	btn.add_theme_color_override("font_hover_color", SumiBuilder.PAPER)
	btn.add_theme_font_size_override("font_size", 18)


func _build_ui() -> void:
	# Fullscreen rice-paper & Iaijutsu shader layer
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 15
	add_child(fx_layer)
	var fx_rect := ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VIGNETTE_SHADER
	fx_rect.material = _vignette_mat
	fx_layer.add_child(fx_rect)

	_gameplay_root = Control.new()
	_gameplay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameplay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_gameplay_root)

	# Top-left: Health bar + Seals
	var tl_box := VBoxContainer.new()
	tl_box.position = Vector2(26, 22)
	tl_box.add_theme_constant_override("separation", 8)
	_gameplay_root.add_child(tl_box)

	var hp_frame := PanelContainer.new()
	hp_frame.custom_minimum_size = Vector2(290, 34)
	hp_frame.add_theme_stylebox_override("panel", _make_ink_panel_style(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 2))
	var hp_sb := hp_frame.get_theme_stylebox("panel") as StyleBoxFlat
	hp_sb.set_content_margin_all(4)
	tl_box.add_child(hp_frame)

	var hp_holder := Control.new()
	hp_holder.custom_minimum_size = Vector2(280, 24)
	hp_frame.add_child(hp_holder)

	_hp_fill = ColorRect.new()
	_hp_fill.color = SumiBuilder.CRIMSON
	_hp_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(_hp_fill)

	_hp_label = Label.new()
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_color_override("font_color", SumiBuilder.PAPER)
	_hp_label.add_theme_font_size_override("font_size", 14)
	hp_holder.add_child(_hp_label)

	_seals_label = Label.new()
	_seals_label.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_seals_label.add_theme_font_size_override("font_size", 15)
	tl_box.add_child(_seals_label)

	# Bottom-left: Ink Gauge (Iaijutsu)
	var bl_box := VBoxContainer.new()
	bl_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_box.offset_left = 26
	bl_box.offset_top = -132
	bl_box.offset_right = 150
	bl_box.offset_bottom = -18
	_gameplay_root.add_child(bl_box)

	_ink_gauge = InkGauge.new()
	_ink_gauge.custom_minimum_size = Vector2(92, 92)
	bl_box.add_child(_ink_gauge)

	var ink_sub := Label.new()
	ink_sub.text = "TINTA [Q]"
	ink_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ink_sub.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	ink_sub.add_theme_font_size_override("font_size", 13)
	bl_box.add_child(ink_sub)

	_dash_label = Label.new()
	_dash_label.position = Vector2(138, -56)
	_dash_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_dash_label.offset_left = 138
	_dash_label.offset_top = -54
	_dash_label.offset_right = 278
	_dash_label.offset_bottom = -28
	_dash_label.text = "DASH LISTO"
	_dash_label.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_dash_label.add_theme_font_size_override("font_size", 13)
	_gameplay_root.add_child(_dash_label)

	# Iaijutsu active duration bar (top center)
	_iaijutsu_bar_bg = ColorRect.new()
	_iaijutsu_bar_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_iaijutsu_bar_bg.offset_left = -160
	_iaijutsu_bar_bg.offset_top = 28
	_iaijutsu_bar_bg.offset_right = 160
	_iaijutsu_bar_bg.offset_bottom = 38
	_iaijutsu_bar_bg.color = SumiBuilder.INK_BLACK
	_iaijutsu_bar_bg.visible = false
	_gameplay_root.add_child(_iaijutsu_bar_bg)
	_iaijutsu_bar_fill = ColorRect.new()
	_iaijutsu_bar_fill.color = SumiBuilder.CRIMSON
	_iaijutsu_bar_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iaijutsu_bar_bg.add_child(_iaijutsu_bar_fill)

	# Top-right: Scroll title, timer & pause button
	var tr_box := VBoxContainer.new()
	tr_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_box.offset_left = -360
	tr_box.offset_top = 20
	tr_box.offset_right = -26
	tr_box.offset_bottom = 120
	tr_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_gameplay_root.add_child(tr_box)

	_scroll_label = Label.new()
	_scroll_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_scroll_label.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_scroll_label.add_theme_font_size_override("font_size", 19)
	tr_box.add_child(_scroll_label)

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_label.add_theme_color_override("font_color", SumiBuilder.INK_CHARCOAL)
	_stats_label.add_theme_font_size_override("font_size", 14)
	tr_box.add_child(_stats_label)

	_wave_label = Label.new()
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wave_label.add_theme_color_override("font_color", SumiBuilder.CRIMSON)
	_wave_label.add_theme_font_size_override("font_size", 15)
	tr_box.add_child(_wave_label)

	var pause_row := HBoxContainer.new()
	pause_row.alignment = BoxContainer.ALIGNMENT_END
	tr_box.add_child(pause_row)
	var pause_btn := Button.new()
	pause_btn.text = "Pausa [Esc]"
	pause_btn.custom_minimum_size = Vector2(118, 32)
	_style_button(pause_btn, false)
	pause_btn.add_theme_font_size_override("font_size", 13)
	pause_btn.pressed.connect(func(): toggle_pause(false))
	pause_row.add_child(pause_btn)

	# Combo & Style Rank badge (right side)
	_combo_panel = PanelContainer.new()
	_combo_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_combo_panel.offset_left = -220
	_combo_panel.offset_top = -36
	_combo_panel.offset_right = -26
	_combo_panel.offset_bottom = 36
	_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_panel.add_theme_stylebox_override("panel", _make_ink_panel_style(Color(0.08, 0.08, 0.09, 0.90), SumiBuilder.CRIMSON, 2))
	_combo_panel.visible = false
	_gameplay_root.add_child(_combo_panel)
	_combo_label = Label.new()
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.add_theme_color_override("font_color", SumiBuilder.PAPER)
	_combo_label.add_theme_font_size_override("font_size", 22)
	_combo_panel.add_child(_combo_label)

	# Haiku Intro Banner (top center)
	_haiku_panel = PanelContainer.new()
	_haiku_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_haiku_panel.offset_left = -290
	_haiku_panel.offset_top = 74
	_haiku_panel.offset_right = 290
	_haiku_panel.offset_bottom = 176
	_haiku_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_haiku_panel.add_theme_stylebox_override("panel", _make_ink_panel_style(Color(0.949, 0.925, 0.882, 0.94), SumiBuilder.INK_BLACK, 3))
	_haiku_panel.visible = false
	_gameplay_root.add_child(_haiku_panel)

	var haiku_v := VBoxContainer.new()
	haiku_v.alignment = BoxContainer.ALIGNMENT_CENTER
	_haiku_panel.add_child(haiku_v)
	_haiku_title = Label.new()
	_haiku_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_haiku_title.add_theme_color_override("font_color", SumiBuilder.CRIMSON)
	_haiku_title.add_theme_font_size_override("font_size", 22)
	haiku_v.add_child(_haiku_title)
	_haiku_body = Label.new()
	_haiku_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_haiku_body.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_haiku_body.add_theme_font_size_override("font_size", 16)
	haiku_v.add_child(_haiku_body)

	# Combat Callout
	_callout_label = Label.new()
	_callout_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_callout_label.offset_left = -240
	_callout_label.offset_top = 186
	_callout_label.offset_right = 240
	_callout_label.offset_bottom = 228
	_callout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_label.add_theme_font_size_override("font_size", 28)
	_callout_label.visible = false
	_gameplay_root.add_child(_callout_label)

	# Tutorial Hint Bar
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tutorial_panel.offset_left = -330
	_tutorial_panel.offset_top = -124
	_tutorial_panel.offset_right = 330
	_tutorial_panel.offset_bottom = -82
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.add_theme_stylebox_override("panel", _make_ink_panel_style(Color(0.08, 0.08, 0.09, 0.88), SumiBuilder.CRIMSON, 2))
	_tutorial_panel.visible = false
	_gameplay_root.add_child(_tutorial_panel)
	_tutorial_label = Label.new()
	_tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_label.add_theme_color_override("font_color", SumiBuilder.PAPER)
	_tutorial_label.add_theme_font_size_override("font_size", 15)
	_tutorial_panel.add_child(_tutorial_label)

	# Boss Health Bar (Bottom Center)
	_boss_panel = PanelContainer.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_panel.offset_left = -310
	_boss_panel.offset_top = -72
	_boss_panel.offset_right = 310
	_boss_panel.offset_bottom = -20
	_boss_panel.add_theme_stylebox_override("panel", _make_ink_panel_style(SumiBuilder.INK_BLACK, SumiBuilder.CRIMSON, 2))
	_boss_panel.visible = false
	_gameplay_root.add_child(_boss_panel)

	var boss_v := VBoxContainer.new()
	_boss_panel.add_child(boss_v)
	_boss_name_label = Label.new()
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_color_override("font_color", SumiBuilder.PAPER)
	_boss_name_label.add_theme_font_size_override("font_size", 14)
	boss_v.add_child(_boss_name_label)
	var boss_bar_bg := ColorRect.new()
	boss_bar_bg.color = Color(0.2, 0.2, 0.22)
	boss_bar_bg.custom_minimum_size = Vector2(580, 12)
	boss_v.add_child(boss_bar_bg)
	_boss_fill = ColorRect.new()
	_boss_fill.color = SumiBuilder.CRIMSON
	_boss_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	boss_bar_bg.add_child(_boss_fill)

	_build_seal_overlay()
	_build_pause_overlay()
	_build_cinematic_layers()


func _build_cinematic_layers() -> void:
	_top_bar = ColorRect.new()
	_top_bar.color = SumiBuilder.INK_BLACK
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 0.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)

	_bottom_bar = ColorRect.new()
	_bottom_bar.color = SumiBuilder.INK_BLACK
	_bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar.offset_top = 0.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom_bar)

	_wipe_rect = ColorRect.new()
	_wipe_rect.color = Color(SumiBuilder.INK_BLACK.r, SumiBuilder.INK_BLACK.g, SumiBuilder.INK_BLACK.b, 0.0)
	_wipe_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wipe_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wipe_rect)


func play_scroll_transition() -> void:
	if not _wipe_rect:
		return
	_wipe_rect.color.a = 0.92
	var tw := create_tween()
	tw.tween_property(_wipe_rect, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _build_seal_overlay() -> void:
	_seal_overlay = ColorRect.new()
	_seal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_seal_overlay.color = Color(0.07, 0.07, 0.08, 0.72)
	_seal_overlay.visible = false
	add_child(_seal_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_seal_overlay.add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	center.add_child(v)

	var title := Label.new()
	title.text = "ELIGE UN SELLO CARMESÍ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", SumiBuilder.PAPER)
	title.add_theme_font_size_override("font_size", 32)
	v.add_child(title)

	_seal_cards_box = HBoxContainer.new()
	_seal_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_seal_cards_box.add_theme_constant_override("separation", 24)
	v.add_child(_seal_cards_box)


func _build_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.07, 0.07, 0.08, 0.78)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 420)
	panel.add_theme_stylebox_override("panel", _make_ink_panel_style(SumiBuilder.PAPER, SumiBuilder.INK_BLACK, 4))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var heading := Label.new()
	heading.text = "PAUSA Y OPCIONES"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	heading.add_theme_font_size_override("font_size", 26)
	v.add_child(heading)

	_music_slider = _add_slider_row(v, "Música", GameManager.music_volume)
	_sfx_slider = _add_slider_row(v, "Efectos (SFX)", GameManager.sfx_volume)

	_mute_check = CheckBox.new()
	_mute_check.text = "Silenciar Audio (Mute)"
	_mute_check.button_pressed = GameManager.muted
	_mute_check.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_mute_check.toggled.connect(func(_b): _commit_settings())
	v.add_child(_mute_check)

	_shake_check = CheckBox.new()
	_shake_check.text = "Vibración de Cámara (Camera Shake)"
	_shake_check.button_pressed = GameManager.camera_shake_enabled
	_shake_check.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_shake_check.toggled.connect(func(_b): _commit_settings())
	v.add_child(_shake_check)

	_quality_btn = Button.new()
	_style_button(_quality_btn, false)
	_quality_btn.pressed.connect(func():
		GameManager.high_quality = not GameManager.high_quality
		_sync_settings_ui()
		_commit_settings()
	)
	v.add_child(_quality_btn)

	_resume_btn = Button.new()
	_resume_btn.text = "Continuar"
	_style_button(_resume_btn, true)
	_resume_btn.pressed.connect(close_pause)
	v.add_child(_resume_btn)

	_menu_return_btn = Button.new()
	_menu_return_btn.text = "Volver al Menú Principal"
	_style_button(_menu_return_btn, false)
	_menu_return_btn.pressed.connect(func():
		close_pause()
		return_to_menu_requested.emit()
	)
	v.add_child(_menu_return_btn)
	_sync_settings_ui()


func _add_slider_row(parent: VBoxContainer, label_txt: String, initial: float) -> HSlider:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(150, 0)
	lbl.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	h.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = initial
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(_v): _commit_settings())
	h.add_child(sl)
	return sl


func _sync_settings_ui() -> void:
	_music_slider.set_value_no_signal(GameManager.music_volume)
	_sfx_slider.set_value_no_signal(GameManager.sfx_volume)
	_mute_check.set_pressed_no_signal(GameManager.muted)
	_shake_check.set_pressed_no_signal(GameManager.camera_shake_enabled)
	_quality_btn.text = "Calidad Gráfica: ALTA (Sombras + Pétalos)" if GameManager.high_quality else "Calidad Gráfica: BAJA (Rendimiento Web)"


func _commit_settings() -> void:
	GameManager.apply_settings(
		_music_slider.value,
		_sfx_slider.value,
		_mute_check.button_pressed,
		_shake_check.button_pressed,
		GameManager.high_quality
	)


func set_gameplay_visible(vis: bool) -> void:
	_gameplay_root.visible = vis
	if not vis:
		_boss_panel.visible = false
		_seal_overlay.visible = false


func show_scroll_haiku(scroll_info: Dictionary) -> void:
	_scroll_label.text = "PERGAMINO %s — %s" % [scroll_info["roman"], scroll_info["title"]]
	_haiku_title.text = "PERGAMINO %s: %s" % [scroll_info["roman"], scroll_info["title"].to_upper()]
	_haiku_body.text = "%s\n%s" % [scroll_info["haiku_1"], scroll_info["haiku_2"]]
	_haiku_panel.visible = true
	_haiku_panel.modulate.a = 1.0
	if not GameManager.is_endless_mode:
		AudioManager.play_haiku_voice(GameManager.current_scroll_index)
	var tw := create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(_haiku_panel, "modulate:a", 0.0, 0.7)
	tw.tween_callback(func(): _haiku_panel.visible = false)


func show_callout(text: String, col: Color) -> void:
	_callout_serial += 1
	var sid := _callout_serial
	_callout_label.text = text
	_callout_label.add_theme_color_override("font_color", col)
	_callout_label.visible = true
	_callout_label.modulate.a = 1.0
	await get_tree().create_timer(1.25, true, false, true).timeout
	if is_inside_tree() and sid == _callout_serial:
		_callout_label.visible = false


func show_tutorial_hint(text: String, duration: float) -> void:
	_tutorial_serial += 1
	var sid := _tutorial_serial
	_tutorial_label.text = text
	_tutorial_panel.visible = true
	await get_tree().create_timer(duration, true, false, true).timeout
	if is_inside_tree() and sid == _tutorial_serial:
		_tutorial_panel.visible = false


func show_seal_selection() -> void:
	for child in _seal_cards_box.get_children():
		child.queue_free()

	var choices := GameManager.get_available_seal_choices(3)
	for seal in choices:
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(260, 310)
		card.add_theme_stylebox_override("panel", _make_ink_panel_style(SumiBuilder.PAPER, SumiBuilder.CRIMSON, 3))
		_seal_cards_box.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 12)
		card.add_child(cv)

		var kanji := Label.new()
		kanji.text = seal["kanji"]
		kanji.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kanji.add_theme_color_override("font_color", SumiBuilder.CRIMSON)
		kanji.add_theme_font_size_override("font_size", 56)
		cv.add_child(kanji)

		var name_lbl := Label.new()
		name_lbl.text = seal["name"]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
		name_lbl.add_theme_font_size_override("font_size", 21)
		cv.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = seal["description"]
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.custom_minimum_size = Vector2(220, 88)
		desc_lbl.add_theme_color_override("font_color", SumiBuilder.INK_CHARCOAL)
		desc_lbl.add_theme_font_size_override("font_size", 14)
		cv.add_child(desc_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "IMPRIMIR SELLO"
		_style_button(pick_btn, true)
		var seal_id: String = seal["id"]
		pick_btn.pressed.connect(func():
			_seal_overlay.visible = false
			GameManager.add_seal(seal_id)
			AudioManager.play_sfx("seal_pick", 0.03, 1.5)
			seal_chosen.emit()
		)
		cv.add_child(pick_btn)

	_seal_overlay.visible = true
	if _seal_cards_box.get_child_count() > 0:
		for node in _seal_cards_box.get_child(0).get_children():
			for sub in node.get_children():
				if sub is Button:
					(sub as Button).call_deferred("grab_focus")
					break


func toggle_pause(from_title: bool = false) -> void:
	if _seal_overlay.visible:
		return
	if _pause_overlay.visible:
		close_pause()
	else:
		_opened_from_title = from_title
		_sync_settings_ui()
		_menu_return_btn.visible = not from_title
		_pause_overlay.visible = true
		if _resume_btn:
			_resume_btn.call_deferred("grab_focus")
		if not from_title:
			get_tree().paused = true


func close_pause() -> void:
	_pause_overlay.visible = false
	get_tree().paused = false


func _refresh_vitals() -> void:
	if not _hp_fill:
		return
	var ratio := clampf(GameManager.player_hp / maxf(GameManager.player_max_hp, 1.0), 0.0, 1.0)
	_hp_fill.anchor_right = ratio
	_hp_label.text = "%d / %d" % [int(ceilf(GameManager.player_hp)), int(GameManager.player_max_hp)]
	_ink_gauge.set_ink_ratio(GameManager.player_ink / maxf(GameManager.player_max_ink, 1.0))

	if GameManager.active_seals.is_empty():
		_seals_label.text = "Sellos: Ninguno"
	else:
		var names: Array[String] = []
		for sid in GameManager.active_seals:
			if GameManager.SEALS.has(sid):
				names.append("[%s %s]" % [GameManager.SEALS[sid]["kanji"], GameManager.SEALS[sid]["name"]])
		_seals_label.text = "Sellos: " + "  ".join(names)


func _on_iaijutsu_visual(amount: float, invert_flash: float) -> void:
	if _vignette_mat:
		_vignette_mat.set_shader_parameter("iaijutsu_amount", amount)
		_vignette_mat.set_shader_parameter("invert_flash", invert_flash)


func _on_boss_bar_visible(vis: bool) -> void:
	if _boss_panel:
		_boss_panel.visible = vis


func _on_boss_hp_changed(cur_hp: float, m_hp: float, b_name: String, phase: int) -> void:
	_boss_name_label.text = "%s  —  FASE %s" % [b_name, "II" if phase == 2 else "I"]
	_boss_fill.anchor_right = clampf(cur_hp / maxf(m_hp, 1.0), 0.0, 1.0)


func _on_combo_changed(count: int, rank_title: String, rank_kanji: String) -> void:
	if not _combo_panel:
		return
	if count <= 1:
		_combo_panel.visible = false
		return
	_combo_panel.visible = true
	_combo_label.text = "x%d  %s %s" % [count, rank_kanji, rank_title]
	_combo_label.add_theme_color_override("font_color", SumiBuilder.CRIMSON if count >= 10 else SumiBuilder.PAPER)


func _on_wave_updated(current_wave: int, total_waves: int, enemies_left: int) -> void:
	if _wave_label:
		if GameManager.is_endless_mode:
			_wave_label.text = "Oleada %d (∞)  •  Yokai: %d" % [current_wave, enemies_left]
		else:
			_wave_label.text = "Oleada %d/%d  •  Yokai: %d" % [current_wave, total_waves, enemies_left]


func _on_dash_cooldown_changed(ready_ratio: float) -> void:
	if not _dash_label:
		return
	if ready_ratio >= 0.99:
		_dash_label.text = "DASH x2 LISTO" if GameManager.has_seal("double_step") else "DASH LISTO"
		_dash_label.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	else:
		_dash_label.text = "DASH %d%%" % int(ready_ratio * 100.0)
		_dash_label.add_theme_color_override("font_color", SumiBuilder.INK_CHARCOAL)


func _on_iaijutsu_timer_changed(remaining_ratio: float) -> void:
	if not _iaijutsu_bar_bg:
		return
	_iaijutsu_bar_bg.visible = remaining_ratio > 0.005
	_iaijutsu_bar_fill.anchor_right = clampf(remaining_ratio, 0.0, 1.0)


func _on_letterbox_requested(active: bool) -> void:
	if not _top_bar or not _bottom_bar:
		return
	var target_h := 56.0 if active else 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_top_bar, "offset_bottom", target_h, 0.22).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_bottom_bar, "offset_top", -target_h, 0.22).set_trans(Tween.TRANS_QUAD)
