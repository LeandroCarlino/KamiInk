extends ArenaController


func _ready() -> void:
	scroll_index = 2
	fog_density = 0.025
	player_spawn = Vector3(0.0, 0.0, 11.0)
	super._ready()


func _build_arena_geometry() -> void:
	_create_rect_boundaries(16.5, 16.5)

	var floor_mat := SumiBuilder.create_textured_ground_material(SumiTextures.get_bamboo_ground_texture(), Vector2(8.0, 8.0))
	add_child(SumiBuilder.make_box(Vector3(38.0, 0.5, 38.0), floor_mat, Vector3(0.0, -0.25, 0.0)))

	# 28 segmented destructible bamboo stalks inside the misty grove
	var rng := RandomNumberGenerator.new()
	rng.seed = 4072
	for i in range(28):
		var bx := rng.randf_range(-13.5, 13.5)
		var bz := rng.randf_range(-13.5, 9.0)
		if Vector2(bx, bz - player_spawn.z).length() < 3.2:
			continue
		var bamboo := DestructibleBamboo.new()
		bamboo.position = Vector3(bx, 0.0, bz)
		add_child(bamboo)

	# Outer organic bamboo forest border with segmented culms
	var stalk_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.28, 0.12, false, 0.0, true, 0.02)
	var culm_prof := PackedVector2Array([
		Vector2(0.20, 0.0), Vector2(0.18, 2.2), Vector2(0.21, 2.26), Vector2(0.17, 2.32),
		Vector2(0.16, 4.6), Vector2(0.19, 4.66), Vector2(0.14, 4.72), Vector2(0.12, 7.6)
	])
	var culm_mesh := MeshSculptor.build_lathe(culm_prof, 8)
	for i in range(34):
		var ang := (float(i) / 34.0) * TAU
		var r := rng.randf_range(17.5, 21.5)
		add_child(SumiBuilder.make_mesh(culm_mesh, stalk_mat, Vector3(cos(ang) * r, 0.0, sin(ang) * r), Vector3(rng.randf_range(-4.0, 4.0), 0.0, rng.randf_range(-4.0, 4.0))))

	for rp in [Vector3(-12.0, 0.0, -12.0), Vector3(12.0, 0.0, -11.0), Vector3(-11.0, 0.0, 11.0)]:
		var rock := SumiBuilder.build_ink_rock(1.4)
		rock.position = rp
		add_child(rock)

	for ray_pos in [Vector3(-6.0, 8.0, -6.0), Vector3(5.5, 8.0, -3.5), Vector3(0.0, 8.0, 4.0)]:
		var ray := SumiBuilder.create_god_ray(17.0, 3.6, -20.0)
		ray.position = ray_pos
		add_child(ray)


func _configure_waves() -> void:
	_waves = [
		[
			{"type": "kitsune", "pos": Vector3(-5.5, 0.0, -5.0)},
			{"type": "ashigaru", "pos": Vector3(5.5, 0.0, -5.0)},
			{"type": "archer", "pos": Vector3(0.0, 0.0, -11.0)}
		],
		[
			{"type": "oni", "pos": Vector3(0.0, 0.0, -7.5)},
			{"type": "kitsune", "pos": Vector3(-8.0, 0.0, -3.5)},
			{"type": "kitsune", "pos": Vector3(8.0, 0.0, -3.5)}
		],
		[
			{"type": "oni", "pos": Vector3(-6.0, 0.0, -8.0)},
			{"type": "oni", "pos": Vector3(6.0, 0.0, -8.0)},
			{"type": "kitsune", "pos": Vector3(0.0, 0.0, -12.0)},
			{"type": "archer", "pos": Vector3(-10.0, 0.0, 0.0)}
		]
	]
