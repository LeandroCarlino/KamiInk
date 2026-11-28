extends ArenaController


func _ready() -> void:
	scroll_index = 3
	circular_radius = 15.8
	fog_density = 0.015
	player_spawn = Vector3(0.0, 0.0, 10.5)
	super._ready()


func _build_arena_geometry() -> void:
	bounds_half_extents = Vector2(16.0, 16.0)
	var floor_mat := SumiBuilder.create_textured_ground_material(SumiTextures.get_sanctuary_enso_texture(), Vector2(1.0, 1.0))
	var black_mat := SumiBuilder.create_sumi_material(SumiBuilder.INK_BLACK, SumiBuilder.INK_BLACK, 0.30, 0.10, false, 0.0, true, 0.024)
	var crimson_mat := SumiBuilder.create_unlit_crimson_material()

	# Circular sanctuary platform with giant hand-painted Zen Enso circle
	var disc := CylinderMesh.new()
	disc.top_radius = 16.4
	disc.bottom_radius = 17.0
	disc.height = 0.6
	disc.radial_segments = 40
	add_child(SumiBuilder.make_mesh(disc, floor_mat, Vector3(0.0, -0.3, 0.0)))
	add_child(SumiBuilder.make_cylinder(16.7, 16.7, 0.14, 40, black_mat, Vector3(0.0, -0.06, 0.0)))

	# Subtle crimson sacred seal ring
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 6.2
	torus.outer_radius = 6.45
	torus.rings = 40
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = crimson_mat
	ring.position = Vector3(0.0, 0.02, 0.0)
	ring.scale = Vector3(1.0, 0.12, 1.0)
	add_child(ring)

	# Giant painted crimson sun & halo on the horizon
	var sun := SumiBuilder.build_crimson_sun(30.0)
	sun.position = Vector3(0.0, 13.0, -56.0)
	add_child(sun)

	# Rising crimson ember sparks around the Sanctuary
	var embers := CPUParticles3D.new()
	embers.amount = 42 if GameManager.high_quality else 16
	embers.lifetime = 4.2
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(15.0, 0.5, 15.0)
	embers.direction = Vector3(0.0, 1.0, 0.0)
	embers.spread = 18.0
	embers.gravity = Vector3(0.0, 0.45, 0.0)
	embers.initial_velocity_min = 0.8
	embers.initial_velocity_max = 1.9
	embers.scale_amount_min = 0.08
	embers.scale_amount_max = 0.16
	var e_quad := QuadMesh.new()
	e_quad.size = Vector2(1.0, 1.0)
	var e_mat := StandardMaterial3D.new()
	e_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	e_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	e_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	e_mat.albedo_texture = SumiTextures.get_ink_drop_texture()
	e_mat.albedo_color = SumiBuilder.CRIMSON
	e_quad.material = e_mat
	embers.mesh = e_quad
	embers.position = Vector3(0.0, 0.2, 0.0)
	add_child(embers)

	# Broken shrine pillars + lanterns around the Sanctuary
	for i in range(8):
		var ang := (float(i) / 8.0) * TAU + 0.35
		var p := Vector3(cos(ang) * 15.2, 0.0, sin(ang) * 15.2)
		var h := 3.4 if i % 2 == 0 else 2.0
		add_child(SumiBuilder.make_cylinder(0.32, 0.44, h, 10, black_mat, p + Vector3(0.0, h * 0.5, 0.0)))
		if i % 2 == 0:
			var lantern := SumiBuilder.build_stone_lantern()
			lantern.position = p * 0.88
			add_child(lantern)


func _configure_waves() -> void:
	_waves = [
		[
			{"type": "shogun", "pos": Vector3(0.0, 0.0, -8.0)}
		]
	]
