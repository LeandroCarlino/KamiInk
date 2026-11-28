extends Node3D

const HUD_SCENE: PackedScene = preload("res://scenes/UI/HUD.tscn")

var _title_backdrop: Node3D
var _title_scarf: Array[MeshInstance3D] = []
var _title_mist: Node3D
var _title_time: float = 0.0
var _world_container: Node3D
var _hud: HUD

var _menu_layer: CanvasLayer
var _title_panel: Control
var _best_stats_label: Label
var _end_panel: PanelContainer
var _end_title: Label
var _end_summary: Label
var _end_primary_btn: Button
var _end_menu_btn: Button
var _is_victory_state: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_world_container = Node3D.new()
	add_child(_world_container)

	_hud = HUD_SCENE.instantiate() as HUD
	add_child(_hud)
	_hud.seal_chosen.connect(_on_seal_chosen)
	_hud.return_to_menu_requested.connect(_return_to_title)

	_build_title_backdrop()
	_build_menu_ui()
	_show_title_menu()
	AudioManager.start_ambient_music()


func _process(delta: float) -> void:
	if _title_backdrop.visible:
		_title_time += delta * 5.2
		for i in range(_title_scarf.size()):
			var seg := _title_scarf[i]
			seg.position.x = sin(_title_time - float(i) * 0.75) * (0.07 + float(i) * 0.03)
			seg.rotation_degrees.z = sin(_title_time - float(i) * 0.7) * 8.0
		if _title_mist:
			_title_mist.rotate_y(delta * 0.03)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if GameManager.is_in_run and not _end_panel.visible:
			_hud.toggle_pause(false)
			get_viewport().set_input_as_handled()


func _build_title_backdrop() -> void:
	_title_backdrop = Node3D.new()
	add_child(_title_backdrop)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#DFD5C3")
	sky_mat.sky_horizon_color = SumiBuilder.PAPER
	sky_mat.ground_bottom_color = Color("#D6CBB8")
	sky_mat.ground_horizon_color = SumiBuilder.PAPER
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#F0E9DC")
	env.ambient_light_energy = 0.90
	env.fog_enabled = true
	env.fog_light_color = SumiBuilder.PAPER
	env.fog_density = 0.012
	env.fog_sky_affect = 0.35
	world_env.environment = env
	_title_backdrop.add_child(world_env)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40.0, -30.0, 0.0)
	light.light_energy = 1.15
	_title_backdrop.add_child(light)

	var cam := Camera3D.new()
	_title_backdrop.add_child(cam)
	cam.position = Vector3(1.25, 1.85, 4.10)
	cam.look_at(Vector3(-0.35, 1.35, -4.0), Vector3.UP)
	cam.make_current()

	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.28, 0.1, false, 0.0, true, 0.026)
	var dark_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_DARK, SumiBuilder.INK_BLACK, 0.30, 0.09, false, 0.0, true, 0.026)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material(false, true)

	# Jagged sculpted Sumi-e cliff ledge
	var cliff := SumiBuilder.make_mesh(MeshSculptor.build_jagged_cliff(8.0, 5.5, 2.4, 44), black_mat, Vector3(0.2, -1.2, 0.5))
	_title_backdrop.add_child(cliff)

	# Sculpted Blender Kuro silhouette facing the crimson sun & mountains
	var kuro_scene: PackedScene = load("res://assets/models/kuro.glb") as PackedScene
	if kuro_scene:
		var kuro := kuro_scene.instantiate() as Node3D
		kuro.position = Vector3(0.45, 0.0, 0.25)
		kuro.rotation_degrees.y = 16.0
		_title_backdrop.add_child(kuro)
		var blade_mat := SumiBuilder.create_sumi_material(SumiBuilder.PAPER, SumiBuilder.INK_CHARCOAL, 0.35, 0.02, false, 0.45, true, 0.012)
		var anim := SumiBuilder.apply_sumi_to_glb_scene(kuro, {
			"Kuro_InkDark": dark_mat,
			"Kuro_InkBlack": black_mat,
			"Kuro_Crimson": crimson_mat,
			"Kuro_Blade": blade_mat
		})
		if anim and anim.has_animation("Idle"):
			var idle_anim := anim.get_animation("Idle")
			idle_anim.loop_mode = Animation.LOOP_LINEAR
			anim.play("Idle")

	# 3-layer Sumi-e mountain horizon, drifting mist, glowing crimson sun & gnarled cherry tree
	_title_backdrop.add_child(SumiBuilder.build_mountain_horizon())
	_title_mist = SumiBuilder.create_mist_layer(16.0, 10)
	_title_backdrop.add_child(_title_mist)

	var sun := SumiBuilder.build_crimson_sun(20.0)
	sun.position = Vector3(-2.8, 5.0, -45.0)
	_title_backdrop.add_child(sun)

	var tree := SumiBuilder.build_cherry_tree(1.42)
	tree.position = Vector3(-3.3, -0.25, -1.9)
	_title_backdrop.add_child(tree)

	var petals := SumiBuilder.create_petal_emitter(Vector3(12.0, 4.0, 10.0), 70)
	petals.position = Vector3(0.0, 4.5, -1.0)
	_title_backdrop.add_child(petals)


func _build_menu_ui() -> void:
	_menu_layer = CanvasLayer.new()
	_menu_layer.layer = 18
	add_child(_menu_layer)

	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_layer.add_child(_title_panel)

	var left_v := VBoxContainer.new()
	left_v.position = Vector2(72, 130)
	left_v.custom_minimum_size = Vector2(440, 460)
	left_v.add_theme_constant_override("separation", 14)
	_title_panel.add_child(left_v)

	var kanji_tag := Label.new()
	kanji_tag.text = "神墨  •  FILO DEL PERGAMINO"
	kanji_tag.add_theme_color_override("font_color", SumiBuilder.CRIMSON)
	kanji_tag.add_theme_font_size_override("font_size", 18)
	left_v.add_child(kanji_tag)

	var title_lbl := Label.new()
	title_lbl.text = "KAMI INK"
	title_lbl.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	title_lbl.add_theme_font_size_override("font_size", 68)
	left_v.add_child(title_lbl)

	var lore_lbl := Label.new()
	lore_lbl.text = "Cuatro pergaminos corruptos. Una katana de tinta viva.\nDesvía el acero enemigo en rojo carmesí y reclama el pincel."
	lore_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	lore_lbl.add_theme_color_override("font_color", SumiBuilder.INK_CHARCOAL)
	lore_lbl.add_theme_font_size_override("font_size", 16)
	left_v.add_child(lore_lbl)

	var play_btn := Button.new()
	play_btn.name = "PlayButton"
	play_btn.text = "DESENVAINAR (HISTORIA)"
	play_btn.custom_minimum_size = Vector2(300, 50)
	_style_menu_button(play_btn, true)
	play_btn.pressed.connect(func(): _start_new_run(false))
	left_v.add_child(play_btn)

	var endless_btn := Button.new()
	endless_btn.text = "PERGAMINO ETERNO (INFINITO)"
	endless_btn.custom_minimum_size = Vector2(300, 44)
	_style_menu_button(endless_btn, false)
	endless_btn.pressed.connect(func(): _start_new_run(true))
	left_v.add_child(endless_btn)

	var diff_btn := Button.new()
	diff_btn.name = "DiffButton"
	diff_btn.custom_minimum_size = Vector2(300, 40)
	_style_menu_button(diff_btn, false)
	diff_btn.pressed.connect(func():
		GameManager.difficulty = "kensei" if GameManager.difficulty == "ronin" else "ronin"
		GameManager.save_data()
		_refresh_diff_button()
	)
	left_v.add_child(diff_btn)

	var opts_btn := Button.new()
	opts_btn.text = "OPCIONES"
	opts_btn.custom_minimum_size = Vector2(300, 40)
	_style_menu_button(opts_btn, false)
	opts_btn.pressed.connect(func(): _hud.toggle_pause(true))
	left_v.add_child(opts_btn)

	_best_stats_label = Label.new()
	_best_stats_label.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_best_stats_label.add_theme_font_size_override("font_size", 14)
	left_v.add_child(_best_stats_label)

	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -250
	_end_panel.offset_top = -170
	_end_panel.offset_right = 250
	_end_panel.offset_bottom = 170
	var sb := StyleBoxFlat.new()
	sb.bg_color = SumiBuilder.PAPER
	sb.border_color = SumiBuilder.INK_BLACK
	sb.set_border_width_all(4)
	sb.set_content_margin_all(26)
	_end_panel.add_theme_stylebox_override("panel", sb)
	_end_panel.visible = false
	_menu_layer.add_child(_end_panel)

	var ev := VBoxContainer.new()
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	ev.add_theme_constant_override("separation", 16)
	_end_panel.add_child(ev)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 32)
	ev.add_child(_end_title)

	_end_summary = Label.new()
	_end_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_summary.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_end_summary.add_theme_font_size_override("font_size", 17)
	ev.add_child(_end_summary)

	_end_primary_btn = Button.new()
	_style_menu_button(_end_primary_btn, true)
	_end_primary_btn.pressed.connect(_on_end_primary_pressed)
	ev.add_child(_end_primary_btn)

	_end_menu_btn = Button.new()
	_end_menu_btn.text = "MENÚ PRINCIPAL"
	_style_menu_button(_end_menu_btn, false)
	_end_menu_btn.pressed.connect(_return_to_title)
	ev.add_child(_end_menu_btn)


func _style_menu_button(btn: Button, crimson: bool) -> void:
	var n := StyleBoxFlat.new()
	n.bg_color = SumiBuilder.CRIMSON if crimson else SumiBuilder.INK_BLACK
	n.border_color = SumiBuilder.INK_BLACK
	n.set_border_width_all(2)
	n.set_content_margin_all(10)
	var h := StyleBoxFlat.new()
	h.bg_color = Color("#F02A40") if crimson else SumiBuilder.INK_CHARCOAL
	h.border_color = SumiBuilder.CRIMSON
	h.set_border_width_all(2)
	h.set_content_margin_all(10)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_color_override("font_color", SumiBuilder.PAPER)
	btn.add_theme_font_size_override("font_size", 18)


func _show_title_menu() -> void:
	GameManager.end_run()
	_clear_loaded_scroll()
	_title_backdrop.visible = true
	for c in _title_backdrop.get_children():
		if c is Camera3D:
			(c as Camera3D).make_current()
	_title_panel.visible = true
	_end_panel.visible = false
	_hud.set_gameplay_visible(false)

	if GameManager.victories > 0 or GameManager.best_endless_wave > 0:
		_best_stats_label.text = "Victorias: %d  •  Tiempo: %s  •  Combo: %d  •  Infinito: Oleada %d" % [
			GameManager.victories,
			GameManager.format_time(GameManager.best_time),
			GameManager.best_combo,
			GameManager.best_endless_wave
		]
	else:
		_best_stats_label.text = "WASD/Stick: Mover | Clic Izq/X: Atacar (Mantén: Rompeguardia) | Der/B: Parry | E: Ejecutar"
	_refresh_diff_button()
	var play_btn := _title_panel.find_child("PlayButton", true, false) as Button
	if play_btn:
		play_btn.call_deferred("grab_focus")


func _refresh_diff_button() -> void:
	var diff_btn := _title_panel.find_child("DiffButton", true, false) as Button
	if diff_btn:
		diff_btn.text = "DIFICULTAD: KENSEI (LETAL)" if GameManager.difficulty == "kensei" else "DIFICULTAD: RONIN (NORMAL)"


func _start_new_run(endless: bool = false) -> void:
	AudioManager.play_sfx("sheathe_click", 0.02, 2.0)
	GameManager.reset_run(endless)
	_title_panel.visible = false
	_end_panel.visible = false
	_title_backdrop.visible = false
	_hud.set_gameplay_visible(true)
	if endless:
		_load_endless_scroll()
	else:
		_load_scroll(0)


func _load_endless_scroll() -> void:
	_hud.play_scroll_transition()
	_clear_loaded_scroll()
	GameManager.current_scroll_index = 4
	var packed := load("res://scenes/Arenas/Scroll5_Endless.tscn") as PackedScene
	if packed:
		var arena := packed.instantiate()
		_world_container.add_child(arena)
		arena.player_died.connect(_on_player_died)
		arena.endless_seal_milestone.connect(func(): _hud.show_seal_selection())
	_hud.show_scroll_haiku({
		"roman": "∞",
		"title": "Pergamino Eterno",
		"haiku_1": "Oleadas sin fin emergen de la tinta oscura;",
		"haiku_2": "solo el filo incansable permanece."
	})


func _load_scroll(index: int) -> void:
	_hud.play_scroll_transition()
	_clear_loaded_scroll()
	GameManager.current_scroll_index = index
	var info := GameManager.SCROLL_DATA[index]
	var packed := load(info["scene_path"]) as PackedScene
	if packed:
		var arena := packed.instantiate() as ArenaController
		_world_container.add_child(arena)
		arena.scroll_cleared.connect(_on_scroll_cleared)
		arena.player_died.connect(_on_player_died)
	_hud.show_scroll_haiku(info)


func _clear_loaded_scroll() -> void:
	for child in _world_container.get_children():
		child.queue_free()


func _on_scroll_cleared() -> void:
	if GameManager.current_scroll_index < GameManager.SCROLL_DATA.size() - 1:
		_hud.show_seal_selection()
	else:
		_show_victory_screen()


func _on_seal_chosen() -> void:
	if GameManager.is_endless_mode:
		var p := get_tree().get_first_node_in_group("player") as Player
		if is_instance_valid(p):
			p.heal(25.0)
		else:
			GameManager.player_hp = minf(GameManager.player_hp + 25.0, GameManager.player_max_hp)
			GameManager.update_player_vitals(GameManager.player_hp, GameManager.player_max_hp, GameManager.player_ink)
		for child in _world_container.get_children():
			if child.has_method("resume_next_wave"):
				child.resume_next_wave()
		return
	var next_idx := GameManager.current_scroll_index + 1
	if next_idx < GameManager.SCROLL_DATA.size():
		GameManager.player_hp = minf(GameManager.player_hp + 25.0, GameManager.player_max_hp)
		GameManager.update_player_vitals(GameManager.player_hp, GameManager.player_max_hp, GameManager.player_ink)
		_load_scroll(next_idx)


func _on_player_died() -> void:
	GameManager.reset_time_scale()
	_is_victory_state = false
	_end_title.text = "TINTA CAÍDA"
	_end_title.add_theme_color_override("font_color", SumiBuilder.CRIMSON)
	if GameManager.is_endless_mode:
		_end_summary.text = "Caíste en la Oleada %d del Pergamino Eterno.\nYokai purificados: %d  •  Parries: %d  •  Combo máx.: %d" % [
			GameManager.endless_wave,
			GameManager.enemies_slain,
			GameManager.perfect_parries,
			GameManager.max_combo
		]
		_end_primary_btn.text = "REINTENTAR INFINITO"
	else:
		_end_summary.text = "El pergamino te ha consumido en el Pergamino %s.\nYokai purificados: %d  •  Parries: %d  •  Combo máx.: %d" % [
			GameManager.SCROLL_DATA[GameManager.current_scroll_index]["roman"],
			GameManager.enemies_slain,
			GameManager.perfect_parries,
			GameManager.max_combo
		]
		_end_primary_btn.text = "REINTENTAR PERGAMINO"
	_end_panel.visible = true
	_end_primary_btn.call_deferred("grab_focus")


func _show_victory_screen() -> void:
	GameManager.record_victory()
	GameManager.end_run()
	_is_victory_state = true
	_end_title.text = "¡SELLO RESTAURADO!"
	_end_title.add_theme_color_override("font_color", SumiBuilder.INK_BLACK)
	_end_summary.text = "El Shogun de Tinta ha sido borrado del lienzo.\nTiempo: %s  •  Parries: %d  •  Combo máx.: %d  •  Yokai: %d" % [
		GameManager.format_time(GameManager.run_time),
		GameManager.perfect_parries,
		GameManager.max_combo,
		GameManager.enemies_slain
	]
	_end_primary_btn.text = "NUEVA PARTIDA"
	_end_panel.visible = true
	_end_primary_btn.call_deferred("grab_focus")


func _on_end_primary_pressed() -> void:
	_end_panel.visible = false
	if _is_victory_state:
		_start_new_run(false)
	elif GameManager.is_endless_mode:
		_start_new_run(true)
	else:
		GameManager.player_hp = GameManager.player_max_hp
		GameManager.player_ink = 25.0
		GameManager.update_player_vitals(GameManager.player_hp, GameManager.player_max_hp, GameManager.player_ink)
		_load_scroll(GameManager.current_scroll_index)


func _return_to_title() -> void:
	get_tree().paused = false
	_show_title_menu()
