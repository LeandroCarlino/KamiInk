extends ArenaController


func _ready() -> void:
	scroll_index = 1
	fog_density = 0.014
	player_spawn = Vector3(0.0, 0.0, 10.5)
	super._ready()


func _build_arena_geometry() -> void:
	_create_rect_boundaries(16.0, 15.0)

	var floor_mat := SumiBuilder.create_textured_ground_material(SumiTextures.get_flagstone_texture(), Vector2(8.0, 8.0))
	var pillar_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_DARK, SumiBuilder.INK_BLACK, 0.30, 0.12, false, 0.0, true, 0.025)
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.25, 0.08, false, 0.0, true, 0.022)

	add_child(SumiBuilder.make_box(Vector3(36.0, 0.5, 34.0), floor_mat, Vector3(0.0, -0.25, 0.0)))

	# Giant curved Torii arches framing the courtyard
	var north_torii := SumiBuilder.build_torii_gate(1.55, true)
	north_torii.position = Vector3(0.0, 0.0, -14.5)
	add_child(north_torii)

	var west_torii := SumiBuilder.build_torii_gate(1.25, false)
	west_torii.position = Vector3(-14.0, 0.0, 0.0)
	west_torii.rotation_degrees.y = 90.0
	add_child(west_torii)

	var east_torii := SumiBuilder.build_torii_gate(1.25, false)
	east_torii.position = Vector3(14.0, 0.0, 0.0)
	east_torii.rotation_degrees.y = 90.0
	add_child(east_torii)

	# Sculpted temple pillars with lotus stone pedestals & lanterns
	var ped_prof := PackedVector2Array([Vector2(0.70, 0.0), Vector2(0.62, 0.32), Vector2(0.44, 0.52)])
	var ped_mesh := MeshSculptor.build_lathe(ped_prof, 12)
	for px in [-7.5, 7.5]:
		for pz in [-6.5, 6.5]:
			add_child(SumiBuilder.make_mesh(ped_mesh, black_mat, Vector3(px, 0.0, pz)))
			add_child(SumiBuilder.make_cylinder(0.32, 0.40, 4.6, 12, pillar_mat, Vector3(px, 2.75, pz)))
			var lantern := SumiBuilder.build_stone_lantern()
			lantern.position = Vector3(px + (1.2 if px > 0.0 else -1.2), 0.0, pz)
			add_child(lantern)

	var tree_left := SumiBuilder.build_cherry_tree(1.35)
	tree_left.position = Vector3(-14.5, 0.0, -13.0)
	add_child(tree_left)

	var tree_right := SumiBuilder.build_cherry_tree(1.35)
	tree_right.position = Vector3(14.5, 0.0, -13.0)
	add_child(tree_right)

	var sun := SumiBuilder.build_crimson_sun(24.0)
	sun.position = Vector3(-22.0, 14.0, -55.0)
	add_child(sun)

	for rx in [-7.5, 0.0, 7.5]:
		var ray := SumiBuilder.create_god_ray(18.0, 4.2, -24.0)
		ray.position = Vector3(rx, 8.5, -10.5)
		add_child(ray)


func _configure_waves() -> void:
	_waves = [
		[
			{"type": "ashigaru", "pos": Vector3(-5.0, 0.0, -6.0)},
			{"type": "ashigaru", "pos": Vector3(5.0, 0.0, -6.0)},
			{"type": "archer", "pos": Vector3(0.0, 0.0, -10.5)}
		],
		[
			{"type": "oni", "pos": Vector3(0.0, 0.0, -8.0)},
			{"type": "ashigaru", "pos": Vector3(-8.5, 0.0, 0.0)},
			{"type": "archer", "pos": Vector3(9.5, 0.0, -9.0)}
		],
		[
			{"type": "oni", "pos": Vector3(-5.0, 0.0, -7.5)},
			{"type": "kitsune", "pos": Vector3(6.5, 0.0, -6.5)},
			{"type": "ashigaru", "pos": Vector3(-8.0, 0.0, 4.0)},
			{"type": "archer", "pos": Vector3(9.0, 0.0, 4.0)}
		]
	]
