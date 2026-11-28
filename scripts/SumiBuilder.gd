class_name SumiBuilder
extends RefCounted

const PAPER := Color("#F2ECE1")
const PAPER_SHADOW := Color("#C9C0B2")
const INK_BLACK := Color("#141416")
const INK_DARK := Color("#232328")
const INK_CHARCOAL := Color("#3A3A40")
const CRIMSON := Color("#D9162B")
const CRIMSON_SHADOW := Color("#7A0B17")

static var _sumi_shader: Shader = preload("res://shaders/sumi_e_surface.gdshader")
static var _outline_shader: Shader = preload("res://shaders/sumi_e_outline.gdshader")
static var _shared_materials: Dictionary = {}
static var _outline_pass_cache: Dictionary = {}


static func _get_outline_pass(thickness: float = 0.024) -> ShaderMaterial:
	var key := "%.3f" % thickness
	if _outline_pass_cache.has(key):
		return _outline_pass_cache[key]
	var om := ShaderMaterial.new()
	om.shader = _outline_shader
	om.set_shader_parameter("outline_color", Color(0.05, 0.05, 0.06, 1.0))
	om.set_shader_parameter("outline_thickness", thickness)
	_outline_pass_cache[key] = om
	return om


static func create_sumi_material(
		base_col: Color,
		shadow_col: Color = INK_BLACK,
		rim_width: float = 0.28,
		grain: float = 0.08,
		unique: bool = false,
		unlit_mix: float = 0.0,
		with_outline: bool = false,
		outline_thickness: float = 0.024
) -> ShaderMaterial:
	var key := "%s|%s|%.2f|%.2f|%.2f|%s|%.3f" % [
		base_col.to_html(), shadow_col.to_html(), rim_width, grain, unlit_mix, str(with_outline), outline_thickness
	]
	if not unique and _shared_materials.has(key):
		return _shared_materials[key]
	var mat := ShaderMaterial.new()
	mat.shader = _sumi_shader
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("shadow_color", shadow_col)
	mat.set_shader_parameter("outline_color", INK_BLACK)
	mat.set_shader_parameter("rim_width", rim_width)
	mat.set_shader_parameter("rim_light_strength", 0.45 if with_outline else 0.15)
	mat.set_shader_parameter("paper_grain_strength", grain)
	mat.set_shader_parameter("unlit_mix", unlit_mix)
	if with_outline:
		mat.next_pass = _get_outline_pass(outline_thickness)
	if not unique:
		_shared_materials[key] = mat
	return mat


static func create_unlit_crimson_material(unique: bool = false, with_outline: bool = false) -> ShaderMaterial:
	return create_sumi_material(CRIMSON, CRIMSON_SHADOW, 0.20, 0.04, unique, 0.72, with_outline, 0.018)


static func create_textured_ground_material(tex: Texture2D, uv_scale: Vector2 = Vector2(4.0, 4.0), tint: Color = Color("#F0E9DC")) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _sumi_shader
	mat.set_shader_parameter("base_color", tint)
	mat.set_shader_parameter("shadow_color", PAPER_SHADOW)
	mat.set_shader_parameter("rim_width", 0.0)
	mat.set_shader_parameter("rim_light_strength", 0.0)
	mat.set_shader_parameter("paper_grain_strength", 0.06)
	mat.set_shader_parameter("unlit_mix", 0.14)
	mat.set_shader_parameter("use_texture", true)
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("uv_scale", uv_scale)
	return mat


static func create_paper_ground_material() -> ShaderMaterial:
	return create_textured_ground_material(SumiTextures.get_flagstone_texture(), Vector2(6.0, 6.0))


static func make_mesh(mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	return mi


static func make_box(size: Vector3, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return make_mesh(mesh, mat, pos, rot_deg)


static func make_cylinder(top_r: float, bottom_r: float, height: float, radial_segs: int, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = radial_segs
	mesh.rings = 1
	return make_mesh(mesh, mat, pos, rot_deg)


static func make_sphere(radius: float, mat: Material, pos: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 8
	return make_mesh(mesh, mat, pos, Vector3.ZERO, scale_vec)


static func create_contact_shadow(radius: float = 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.0, radius * 2.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = SumiTextures.get_contact_shadow_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = mat
	mi.mesh = quad
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(0.0, 0.03, 0.0)
	return mi


static func create_god_ray(height: float = 16.0, width: float = 3.8, angle_z: float = -22.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(width, height)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(0.98, 0.95, 0.88, 0.11)
	quad.material = mat
	mi.mesh = quad
	mi.rotation_degrees.z = angle_z
	return mi


static func build_torii_gate(scale_factor: float = 1.0, crimson_accent: bool = false) -> Node3D:
	var root := Node3D.new()
	var pillar_mat := create_sumi_material(INK_DARK, INK_BLACK, 0.30, 0.10, false, 0.0, true, 0.03)
	var black_mat := create_sumi_material(INK_BLACK, INK_BLACK, 0.25, 0.06, false, 0.0, true, 0.025)
	var top_mat := create_sumi_material(CRIMSON, CRIMSON_SHADOW, 0.28, 0.06, false, 0.12, true, 0.03) if crimson_accent else black_mat

	# Tapered slight inward-leaning pillars (korobi) + stone pedestals (kamebara)
	for side: float in [-1.0, 1.0]:
		var px: float = side * 2.55
		var base_prof := PackedVector2Array([
			Vector2(0.58, 0.0), Vector2(0.54, 0.32), Vector2(0.42, 0.58), Vector2(0.36, 0.72)
		])
		root.add_child(make_mesh(MeshSculptor.build_lathe(base_prof, 12), black_mat, Vector3(px, 0.0, 0.0)))
		root.add_child(make_cylinder(0.29, 0.38, 5.7, 12, pillar_mat, Vector3(px * 0.96, 3.35, 0.0), Vector3(0.0, 0.0, side * 2.2)))

	# Lower tie beam (nuki) with protruding tenons
	root.add_child(make_box(Vector3(6.6, 0.30, 0.34), pillar_mat, Vector3(0.0, 4.65, 0.0)))
	# Center strut + calligraphy plaque (gakuzuka)
	root.add_child(make_box(Vector3(0.52, 0.95, 0.28), black_mat, Vector3(0.0, 5.22, 0.0)))
	var plaque_mat := create_unlit_crimson_material(false, true)
	root.add_child(make_box(Vector3(0.46, 0.64, 0.14), plaque_mat, Vector3(0.0, 5.20, 0.18)))

	# Secondary lintel (shimaki)
	var shimaki_pts := PackedVector3Array([
		Vector3(-3.7, 5.72, 0.0), Vector3(-1.8, 5.65, 0.0), Vector3(0.0, 5.62, 0.0),
		Vector3(1.8, 5.65, 0.0), Vector3(3.7, 5.72, 0.0)
	])
	var shimaki_r := PackedFloat32Array([0.18, 0.22, 0.23, 0.22, 0.18])
	root.add_child(make_mesh(MeshSculptor.build_swept_tube(shimaki_pts, shimaki_r, 6, 1.35), pillar_mat))

	# Upturned curved top lintel (kasagi)
	var kasagi_pts := PackedVector3Array([
		Vector3(-4.45, 6.45, 0.0), Vector3(-3.1, 6.08, 0.0), Vector3(-1.4, 5.95, 0.0),
		Vector3(0.0, 5.92, 0.0),
		Vector3(1.4, 5.95, 0.0), Vector3(3.1, 6.08, 0.0), Vector3(4.45, 6.45, 0.0)
	])
	var kasagi_r := PackedFloat32Array([0.24, 0.29, 0.31, 0.32, 0.31, 0.29, 0.24])
	root.add_child(make_mesh(MeshSculptor.build_swept_tube(kasagi_pts, kasagi_r, 6, 1.45), top_mat))

	root.scale = Vector3.ONE * scale_factor
	return root


static func build_stone_lantern() -> Node3D:
	var root := Node3D.new()
	var stone_mat := create_sumi_material(INK_CHARCOAL, INK_BLACK, 0.30, 0.14, false, 0.0, true, 0.02)
	var glow_mat := create_unlit_crimson_material()

	# Sculpted pedestal & post
	var post_prof := PackedVector2Array([
		Vector2(0.46, 0.0), Vector2(0.42, 0.20), Vector2(0.24, 0.38),
		Vector2(0.18, 0.45), Vector2(0.16, 1.38), Vector2(0.38, 1.55), Vector2(0.36, 1.66)
	])
	root.add_child(make_mesh(MeshSculptor.build_lathe(post_prof, 8), stone_mat))

	# Firebox (hibukuro)
	root.add_child(make_box(Vector3(0.36, 0.44, 0.36), glow_mat, Vector3(0.0, 1.90, 0.0)))
	for c in [Vector3(-0.18, 1.90, -0.18), Vector3(0.18, 1.90, -0.18), Vector3(-0.18, 1.90, 0.18), Vector3(0.18, 1.90, 0.18)]:
		root.add_child(make_box(Vector3(0.07, 0.48, 0.07), stone_mat, c))

	# Curved pagoda roof (kasa) + jewel finial (hoju)
	var roof_prof := PackedVector2Array([
		Vector2(0.68, 2.12), Vector2(0.44, 2.24), Vector2(0.24, 2.38),
		Vector2(0.12, 2.48), Vector2(0.14, 2.58), Vector2(0.01, 2.74)
	])
	root.add_child(make_mesh(MeshSculptor.build_lathe(roof_prof, 6), stone_mat))
	return root


static func build_cherry_tree(scale_factor: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var trunk_mat := create_sumi_material(INK_BLACK, INK_BLACK, 0.25, 0.12, false, 0.0, true, 0.025)
	var blossom_mat := create_sumi_material(CRIMSON, CRIMSON_SHADOW, 0.26, 0.08, false, 0.22, true, 0.02)
	var deep_blossom := create_sumi_material(Color("#A81022"), CRIMSON_SHADOW, 0.28, 0.09, false, 0.10)

	# Gnarled twisted main trunk
	var trunk_pts := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0), Vector3(0.12, 0.9, 0.08), Vector3(-0.14, 1.9, -0.05),
		Vector3(0.18, 2.85, 0.12), Vector3(0.52, 3.65, 0.22)
	])
	var trunk_r := PackedFloat32Array([0.44, 0.34, 0.27, 0.21, 0.13])
	root.add_child(make_mesh(MeshSculptor.build_swept_tube(trunk_pts, trunk_r, 9), trunk_mat))

	# Sweeping secondary boughs
	var b1_pts := PackedVector3Array([
		Vector3(-0.08, 2.1, 0.0), Vector3(-0.75, 2.75, -0.25), Vector3(-1.55, 3.35, -0.45), Vector3(-2.15, 3.65, -0.35)
	])
	var b1_r := PackedFloat32Array([0.21, 0.16, 0.11, 0.06])
	root.add_child(make_mesh(MeshSculptor.build_swept_tube(b1_pts, b1_r, 8), trunk_mat))

	var b2_pts := PackedVector3Array([
		Vector3(0.16, 2.65, 0.10), Vector3(0.85, 3.15, 0.35), Vector3(1.55, 3.55, 0.50), Vector3(2.05, 3.72, 0.32)
	])
	var b2_r := PackedFloat32Array([0.18, 0.13, 0.09, 0.05])
	root.add_child(make_mesh(MeshSculptor.build_swept_tube(b2_pts, b2_r, 8), trunk_mat))

	# Painterly layered blossom clusters (no plain spheres!)
	var c1 := MeshSculptor.build_foliage_cluster(11, Vector3(1.55, 0.72, 1.25))
	var c2 := MeshSculptor.build_foliage_cluster(22, Vector3(1.40, 0.68, 1.20))
	var c3 := MeshSculptor.build_foliage_cluster(33, Vector3(1.25, 0.62, 1.15))
	root.add_child(make_mesh(c1, blossom_mat, Vector3(-1.55, 3.72, -0.35)))
	root.add_child(make_mesh(c2, blossom_mat, Vector3(1.45, 3.85, 0.35)))
	root.add_child(make_mesh(c3, deep_blossom, Vector3(0.15, 4.18, 0.08)))
	root.add_child(make_mesh(c3, blossom_mat, Vector3(0.65, 3.65, -0.55), Vector3(8.0, 42.0, -5.0), Vector3(0.85, 0.85, 0.85)))

	root.scale = Vector3.ONE * scale_factor
	return root


static func build_ink_rock(size_scale: float = 1.0) -> Node3D:
	var root := Node3D.new()
	var rock_mat := create_sumi_material(INK_CHARCOAL, INK_BLACK, 0.34, 0.16, false, 0.0, true, 0.024)
	var m1 := MeshSculptor.build_foliage_cluster(55, Vector3(1.3, 0.85, 1.05))
	var m2 := MeshSculptor.build_foliage_cluster(66, Vector3(0.9, 0.65, 0.85))
	root.add_child(make_mesh(m1, rock_mat, Vector3(0.0, 0.45, 0.0)))
	root.add_child(make_mesh(m2, rock_mat, Vector3(0.85, 0.32, 0.35), Vector3(5.0, 35.0, -10.0)))
	root.scale = Vector3.ONE * size_scale
	return root


static func build_crimson_sun(radius: float = 28.0) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = CRIMSON
	mat.disable_fog = true
	mi.material_override = mat
	root.add_child(mi)

	# Atmospheric parchment-crimson outer halo ring
	var halo := MeshInstance3D.new()
	var h_mesh := SphereMesh.new()
	h_mesh.radius = radius * 1.16
	h_mesh.height = radius * 2.32
	h_mesh.radial_segments = 32
	h_mesh.rings = 16
	halo.mesh = h_mesh
	var h_mat := StandardMaterial3D.new()
	h_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	h_mat.albedo_color = Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.18)
	h_mat.disable_fog = true
	halo.material_override = h_mat
	root.add_child(halo)
	return root


static func build_mountain_horizon() -> Node3D:
	var root := Node3D.new()
	# 3 layered atmospheric Sumi-e mountain ranges fading into parchment mist
	var near_mat := create_sumi_material(Color("#2D2C31"), INK_BLACK, 0.15, 0.08, false, 0.45)
	var mid_mat := create_sumi_material(Color("#6A6664"), Color("#4B4848"), 0.10, 0.06, false, 0.65)
	var far_mat := create_sumi_material(Color("#B4ACA0"), Color("#999084"), 0.05, 0.04, false, 0.80)

	root.add_child(make_mesh(MeshSculptor.build_mountain_ring(46.0, -5.0, 4.5, 13.5, 48, 17), near_mat))
	root.add_child(make_mesh(MeshSculptor.build_mountain_ring(76.0, -6.0, 9.0, 23.0, 56, 31), mid_mat))
	root.add_child(make_mesh(MeshSculptor.build_mountain_ring(112.0, -7.0, 15.0, 34.0, 64, 59), far_mat))
	return root


static func create_mist_layer(radius: float = 22.0, count: int = 12) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = SumiTextures.get_mist_cloud_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.62)

	var quad := QuadMesh.new()
	quad.size = Vector2(14.0, 5.5)
	quad.material = mat

	for i in range(count):
		var ang := (float(i) / float(count)) * TAU
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.position = Vector3(cos(ang) * radius, randf_range(0.5, 2.8), sin(ang) * radius)
		root.add_child(mi)
	return root


static func create_petal_emitter(area_size: Vector3 = Vector3(28.0, 4.0, 28.0), amount: int = 80) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount if GameManager.high_quality else maxi(amount / 3, 14)
	p.lifetime = 5.5
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = area_size * 0.5
	p.direction = Vector3(-0.35, -1.0, 0.2)
	p.spread = 32.0
	p.gravity = Vector3(-0.35, -0.62, 0.18)
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.angular_velocity_min = -180.0
	p.angular_velocity_max = 180.0
	p.scale_amount_min = 0.22
	p.scale_amount_max = 0.36

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = SumiTextures.get_sakura_petal_texture()
	quad.material = mat
	p.mesh = quad
	return p


static func spawn_ink_burst(parent: Node, world_pos: Vector3, count: int = 18, include_crimson: bool = true) -> void:
	if not is_instance_valid(parent):
		return
	var actual_count := count if GameManager.high_quality else maxi(count / 2, 6)
	_spawn_one_shot_particles(parent, world_pos, actual_count, INK_BLACK, 5.8, 0.45)
	if include_crimson:
		_spawn_one_shot_particles(parent, world_pos + Vector3(0, 0.15, 0), maxi(actual_count / 2, 4), CRIMSON, 7.2, 0.5)


static func _spawn_one_shot_particles(parent: Node, world_pos: Vector3, count: int, col: Color, speed: float, lifetime: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = count
	p.lifetime = lifetime
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 82.0
	p.gravity = Vector3(0.0, -14.0, 0.0)
	p.initial_velocity_min = speed * 0.55
	p.initial_velocity_max = speed * 1.25
	p.scale_amount_min = 0.24
	p.scale_amount_max = 0.52

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = SumiTextures.get_ink_drop_texture()
	mat.albedo_color = col
	quad.material = mat
	p.mesh = quad

	parent.add_child(p)
	p.global_position = world_pos
	p.emitting = true
	p.get_tree().create_timer(lifetime + 0.35).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free()
	)


static func spawn_ink_splatter(parent: Node, world_pos: Vector3, radius: float = 1.1, is_crimson: bool = false) -> void:
	if not is_instance_valid(parent):
		return
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(radius * 2.2, radius * 2.2)
	mi.mesh = quad

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = SumiTextures.get_ink_drop_texture()
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(CRIMSON.r, CRIMSON.g, CRIMSON.b, 0.82) if is_crimson else Color(INK_BLACK.r, INK_BLACK.g, INK_BLACK.b, 0.78)
	mi.material_override = mat

	parent.add_child(mi)
	mi.global_position = Vector3(world_pos.x, 0.025 + randf_range(0.0, 0.01), world_pos.z)
	mi.rotation_degrees.x = -90.0
	mi.rotation.y = randf() * TAU
	mi.scale = Vector3(randf_range(0.75, 1.35), 1.0, randf_range(0.75, 1.35))

	var tw := mi.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.2)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)


static func spawn_slash_scar(parent: Node, world_pos: Vector3, dir: Vector3, length: float = 3.2) -> void:
	if not is_instance_valid(parent):
		return
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.18, length)
	mi.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = Color(INK_BLACK.r, INK_BLACK.g, INK_BLACK.b, 0.85)
	mi.material_override = mat
	parent.add_child(mi)

	var flat := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat.length_squared() < 0.001:
		flat = Vector3.FORWARD
	mi.global_position = Vector3(world_pos.x, 0.03, world_pos.z) + flat * (length * 0.4)
	mi.rotation.y = atan2(-flat.x, -flat.z)
	mi.rotation_degrees.x = -90.0

	var tw := mi.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
	)


static func apply_sumi_to_glb_scene(root: Node, mat_map: Dictionary) -> AnimationPlayer:
	var anim_player: AnimationPlayer = null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n := stack.pop_back() as Node
		if n is AnimationPlayer:
			anim_player = n as AnimationPlayer
		elif n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				for s_idx in range(mi.mesh.get_surface_count()):
					var orig := mi.mesh.surface_get_material(s_idx)
					if orig and mat_map.has(orig.resource_name):
						mi.set_surface_override_material(s_idx, mat_map[orig.resource_name])
		for child in n.get_children():
			stack.append(child)
	return anim_player
