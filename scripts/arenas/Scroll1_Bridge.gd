extends ArenaController


func _ready() -> void:
	scroll_index = 0
	fog_density = 0.013
	player_spawn = Vector3(-11.0, 0.0, 0.0)
	super._ready()


func _build_arena_geometry() -> void:
	_create_rect_boundaries(17.5, 6.2)

	var bridge_mat := SumiBuilder.create_textured_ground_material(SumiTextures.get_bridge_wood_texture(), Vector2(12.0, 4.0))
	var rail_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_DARK, SumiBuilder.INK_BLACK, 0.30, 0.10, false, 0.0, true, 0.02)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.08, false, 0.0, true, 0.02)
	var crimson_mat := SumiBuilder.create_sumi_material(SumiBuilder.CRIMSON, SumiBuilder.CRIMSON_SHADOW, 0.25, 0.08, false, 0.15, true, 0.018)

	# Textured wooden bridge deck + dark ink trim beams
	add_child(SumiBuilder.make_box(Vector3(38.0, 0.6, 13.4), bridge_mat, Vector3(0.0, -0.3, 0.0)))
	add_child(SumiBuilder.make_box(Vector3(38.4, 0.35, 0.45), black_mat, Vector3(0.0, -0.08, -6.65)))
	add_child(SumiBuilder.make_box(Vector3(38.4, 0.35, 0.45), black_mat, Vector3(0.0, -0.08, 6.65)))

	# Traditional bridge railings with giboshi post finials & stone lanterns
	for z_side in [-6.4, 6.4]:
		add_child(SumiBuilder.make_box(Vector3(38.0, 0.18, 0.22), crimson_mat, Vector3(0.0, 0.92, z_side)))
		add_child(SumiBuilder.make_box(Vector3(38.0, 0.14, 0.16), rail_mat, Vector3(0.0, 0.50, z_side)))
		for x in range(-16, 17, 8):
			add_child(SumiBuilder.make_box(Vector3(0.30, 1.15, 0.30), black_mat, Vector3(float(x), 0.52, z_side)))
			add_child(SumiBuilder.make_sphere(0.18, crimson_mat, Vector3(float(x), 1.18, z_side)))
			var lantern := SumiBuilder.build_stone_lantern()
			lantern.position = Vector3(float(x), 0.0, z_side + (1.25 if z_side > 0.0 else -1.25))
			add_child(lantern)

	# Entrance Torii gate on far right end of bridge
	var torii := SumiBuilder.build_torii_gate(1.35, true)
	torii.position = Vector3(18.5, 0.0, 0.0)
	torii.rotation_degrees.y = 90.0
	add_child(torii)

	# Gnarled cherry blossom trees & rocks framing the bridge
	var tree_positions := [
		Vector3(-14.0, -1.2, -10.8),
		Vector3(0.0, -1.0, -11.8),
		Vector3(14.0, -1.2, -10.4),
		Vector3(-9.0, -1.2, 10.8),
		Vector3(10.0, -1.2, 10.6)
	]
	for tp in tree_positions:
		var tree := SumiBuilder.build_cherry_tree(1.45)
		tree.position = tp
		add_child(tree)

	for rp in [Vector3(-18.5, -1.2, -8.5), Vector3(17.5, -1.2, 9.0)]:
		var rock := SumiBuilder.build_ink_rock(1.6)
		rock.position = rp
		add_child(rock)

	var sun := SumiBuilder.build_crimson_sun(22.0)
	sun.position = Vector3(44.0, 12.0, -34.0)
	add_child(sun)

	# Flowing Sumi-e ink river beneath the bridge
	var river := MeshInstance3D.new()
	var river_plane := PlaneMesh.new()
	river_plane.size = Vector2(96.0, 74.0)
	river.mesh = river_plane
	var river_mat := ShaderMaterial.new()
	river_mat.shader = preload("res://shaders/ink_water.gdshader")
	river.material_override = river_mat
	river.position = Vector3(0.0, -2.8, 0.0)
	add_child(river)


func _configure_waves() -> void:
	_waves = [
		[
			{"type": "ashigaru", "pos": Vector3(5.0, 0.0, -2.0)},
			{"type": "ashigaru", "pos": Vector3(6.5, 0.0, 2.2)}
		],
		[
			{"type": "ashigaru", "pos": Vector3(9.0, 0.0, -2.5)},
			{"type": "archer", "pos": Vector3(13.0, 0.0, 2.4)},
			{"type": "ashigaru", "pos": Vector3(9.0, 0.0, 2.5)}
		],
		[
			{"type": "ashigaru", "pos": Vector3(-8.0, 0.0, -2.5)},
			{"type": "ashigaru", "pos": Vector3(9.5, 0.0, 0.0)},
			{"type": "archer", "pos": Vector3(13.5, 0.0, -3.0)},
			{"type": "archer", "pos": Vector3(13.5, 0.0, 3.0)}
		]
	]


func _on_wave_started(wave_idx: int) -> void:
	match wave_idx:
		0:
			GameManager.tutorial_hint_requested.emit("WASD: Mover  •  Clic Izq: Combo de Katana  •  Espacio: Dash", 7.0)
		1:
			GameManager.tutorial_hint_requested.emit("Clic Der: PARRY PERFECTO cuando el enemigo brille en ROJO", 7.5)
		2:
			GameManager.tutorial_hint_requested.emit("Barra de Tinta llena -> Pulsa Q: Corte del Envaine (Iaijutsu)", 7.5)
