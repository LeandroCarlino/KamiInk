class_name MeshSculptor
extends RefCounted


static func build_lathe(
		profile: PackedVector2Array,
		segs: int = 16,
		pleat_count: int = 0,
		pleat_amp: float = 0.0
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var ring_count := profile.size()
	for r in range(ring_count - 1):
		var p0 := profile[r]
		var p1 := profile[r + 1]
		var v0 := float(r) / float(ring_count - 1)
		var v1 := float(r + 1) / float(ring_count - 1)

		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var a0 := u0 * TAU
			var a1 := u1 * TAU

			var mod0 := 1.0
			var mod1 := 1.0
			if pleat_count > 0 and pleat_amp > 0.0:
				mod0 += sin(a0 * float(pleat_count)) * pleat_amp
				mod1 += sin(a1 * float(pleat_count)) * pleat_amp

			var r00 := p0.x * mod0
			var r01 := p0.x * mod1
			var r10 := p1.x * mod0
			var r11 := p1.x * mod1

			var v00 := Vector3(cos(a0) * r00, p0.y, sin(a0) * r00)
			var v01 := Vector3(cos(a1) * r01, p0.y, sin(a1) * r01)
			var v10 := Vector3(cos(a0) * r10, p1.y, sin(a0) * r10)
			var v11 := Vector3(cos(a1) * r11, p1.y, sin(a1) * r11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(v00)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(v01)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(v10)

			st.set_uv(Vector2(u1, v0))
			st.add_vertex(v01)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(v11)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(v10)

	st.index()
	st.generate_normals()
	return st.commit()


static func build_swept_tube(
		points: PackedVector3Array,
		radii: PackedFloat32Array,
		segs: int = 10,
		flat_x: float = 1.0
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var count := points.size()
	var rings: Array[PackedVector3Array] = []

	var prev_tangent := Vector3.UP
	var prev_normal := Vector3.RIGHT
	for i in range(count):
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == count - 1:
			tangent = (points[i] - points[i - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = prev_tangent

		var normal: Vector3
		if i == 0:
			var ref := Vector3.RIGHT if absf(tangent.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
			normal = tangent.cross(ref).normalized()
		else:
			var rot := Quaternion(prev_tangent, tangent)
			normal = (rot * prev_normal).normalized()
		var binormal := tangent.cross(normal).normalized()
		prev_tangent = tangent
		prev_normal = normal

		var ring := PackedVector3Array()
		var r := radii[i] if i < radii.size() else radii[radii.size() - 1]
		for s in range(segs):
			var ang := (float(s) / float(segs)) * TAU
			var offset := (normal * (cos(ang) * flat_x) + binormal * sin(ang)) * r
			ring.append(points[i] + offset)
		rings.append(ring)

	for i in range(count - 1):
		var u_row0 := float(i) / float(count - 1)
		var u_row1 := float(i + 1) / float(count - 1)
		for s in range(segs):
			var ns := (s + 1) % segs
			var a := rings[i][s]
			var b := rings[i][ns]
			var c := rings[i + 1][s]
			var d := rings[i + 1][ns]

			st.set_uv(Vector2(float(s) / float(segs), u_row0))
			st.add_vertex(a)
			st.set_uv(Vector2(float(s + 1) / float(segs), u_row0))
			st.add_vertex(b)
			st.set_uv(Vector2(float(s) / float(segs), u_row1))
			st.add_vertex(c)

			st.set_uv(Vector2(float(s + 1) / float(segs), u_row0))
			st.add_vertex(b)
			st.set_uv(Vector2(float(s + 1) / float(segs), u_row1))
			st.add_vertex(d)
			st.set_uv(Vector2(float(s) / float(segs), u_row1))
			st.add_vertex(c)

	st.index()
	st.generate_normals()
	return st.commit()


static func build_curved_blade(length: float = 1.25, width: float = 0.08, curve: float = 0.11) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var slices := 12
	var rings: Array[PackedVector3Array] = []
	for i in range(slices + 1):
		var t := float(i) / float(slices)
		var z := -t * length
		var y_curve := (t * t) * curve
		var w := width * (1.0 - pow(t, 3.5) * 0.85)
		var thick := 0.016 * (1.0 - t * 0.72)

		var ring := PackedVector3Array()
		ring.append(Vector3(0.0, y_curve + w * 0.55, z))     # sharp edge
		ring.append(Vector3(thick, y_curve, z))              # right ridge
		ring.append(Vector3(0.0, y_curve - w * 0.45, z))     # spine
		ring.append(Vector3(-thick, y_curve, z))             # left ridge
		rings.append(ring)

	for i in range(slices):
		for s in range(4):
			var ns := (s + 1) % 4
			var a := rings[i][s]
			var b := rings[i][ns]
			var c := rings[i + 1][s]
			var d := rings[i + 1][ns]
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(c)
			st.add_vertex(b)
			st.add_vertex(d)
			st.add_vertex(c)

	st.index()
	st.generate_normals()
	return st.commit()


static func build_foliage_cluster(seed_val: int, scale_vec: Vector3 = Vector3.ONE) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 14
	sphere.rings = 8
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 1.35

	var displaced := PackedVector3Array()
	displaced.resize(verts.size())
	for i in range(verts.size()):
		var v := verts[i]
		var n := noise.get_noise_3dv(v * 1.4)
		var p := v * (0.88 + n * 0.34)
		p.x *= scale_vec.x
		p.y *= scale_vec.y
		p.z *= scale_vec.z
		displaced[i] = p

	for idx in indices:
		st.add_vertex(displaced[idx])

	st.index()
	st.generate_normals()
	return st.commit()


static func build_mountain_ring(
		radius: float,
		base_y: float,
		height_min: float,
		height_max: float,
		segments: int = 56,
		seed_val: int = 123
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.085
	noise.fractal_octaves = 3

	var top_ring := PackedVector3Array()
	var bot_ring := PackedVector3Array()
	for i in range(segments + 1):
		var u := float(i) / float(segments)
		var ang := u * TAU
		var nx := cos(ang) * 14.0
		var nz := sin(ang) * 14.0
		var ridge := absf(noise.get_noise_2d(nx, nz))
		var h := lerpf(height_min, height_max, clampf(ridge * 1.65, 0.0, 1.0))
		top_ring.append(Vector3(cos(ang) * radius, base_y + h, sin(ang) * radius))
		bot_ring.append(Vector3(cos(ang) * (radius + 6.0), base_y - 2.0, sin(ang) * (radius + 6.0)))

	for i in range(segments):
		var t0 := top_ring[i]
		var t1 := top_ring[i + 1]
		var b0 := bot_ring[i]
		var b1 := bot_ring[i + 1]
		st.add_vertex(b0)
		st.add_vertex(t0)
		st.add_vertex(b1)
		st.add_vertex(t0)
		st.add_vertex(t1)
		st.add_vertex(b1)

	st.index()
	st.generate_normals()
	return st.commit()


static func build_jagged_cliff(width: float = 9.0, depth: float = 6.5, height: float = 2.4, seed_val: int = 44) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var box := BoxMesh.new()
	box.size = Vector3(width, height, depth)
	box.subdivide_width = 5
	box.subdivide_height = 2
	box.subdivide_depth = 5
	var arrays := box.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = 0.35

	var displaced := PackedVector3Array()
	displaced.resize(verts.size())
	for i in range(verts.size()):
		var v := verts[i]
		var n := noise.get_noise_3dv(v)
		if v.y < height * 0.35:
			v.x += n * 0.9
			v.z += n * 0.9
		else:
			v.y += n * 0.22
		displaced[i] = v

	for idx in indices:
		st.add_vertex(displaced[idx])

	st.index()
	st.generate_normals()
	return st.commit()
