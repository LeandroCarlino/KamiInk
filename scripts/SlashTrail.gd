class_name SlashTrail
extends Node3D

const SLASH_SHADER: Shader = preload("res://shaders/ink_slash.gdshader")

var _mat: ShaderMaterial
var _elapsed: float = 0.0
var _duration: float = 0.35
var _linger: float = 0.15


static func spawn_arc(
		parent: Node,
		origin: Vector3,
		forward_dir: Vector3,
		arc_deg: float = 130.0,
		radius: float = 2.4,
		width: float = 1.15,
		tilt_deg: float = 24.0,
		duration: float = 0.30,
		crimson_accent: float = 0.55,
		reverse_dir: bool = false
) -> SlashTrail:
	if not is_instance_valid(parent):
		return null
	var trail := SlashTrail.new()
	trail._duration = duration
	trail._linger = 0.14
	parent.add_child(trail)

	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	flat_fwd = flat_fwd.normalized()

	trail.global_position = origin + Vector3(0.0, 1.05, 0.0)
	trail.rotation.y = atan2(-flat_fwd.x, -flat_fwd.z)
	trail.rotation_degrees.z = tilt_deg

	var mesh := _build_arc_mesh(arc_deg, radius, width, reverse_dir)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	trail._mat = ShaderMaterial.new()
	trail._mat.shader = SLASH_SHADER
	trail._mat.set_shader_parameter("ink_color", SumiBuilder.INK_BLACK)
	trail._mat.set_shader_parameter("accent_color", SumiBuilder.CRIMSON)
	trail._mat.set_shader_parameter("accent_mix", crimson_accent)
	trail._mat.set_shader_parameter("progress", 0.0)
	trail._mat.set_shader_parameter("alpha_fade", 1.0)
	mi.material_override = trail._mat
	trail.add_child(mi)
	return trail


static func spawn_lunge_pierce(
		parent: Node,
		origin: Vector3,
		forward_dir: Vector3,
		length: float = 4.6,
		duration: float = 0.65
) -> SlashTrail:
	if not is_instance_valid(parent):
		return null
	var trail := SlashTrail.new()
	trail._duration = 0.18
	trail._linger = duration
	parent.add_child(trail)

	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	flat_fwd = flat_fwd.normalized()

	trail.global_position = origin + Vector3(0.0, 1.0, 0.0)
	trail.rotation.y = atan2(-flat_fwd.x, -flat_fwd.z)

	var mi := MeshInstance3D.new()
	mi.mesh = _build_ribbon_mesh(length, 0.82)
	trail._mat = ShaderMaterial.new()
	trail._mat.shader = SLASH_SHADER
	trail._mat.set_shader_parameter("ink_color", SumiBuilder.INK_BLACK)
	trail._mat.set_shader_parameter("accent_color", SumiBuilder.CRIMSON)
	trail._mat.set_shader_parameter("accent_mix", 0.78)
	trail._mat.set_shader_parameter("progress", 0.0)
	trail._mat.set_shader_parameter("alpha_fade", 1.0)
	mi.material_override = trail._mat
	trail.add_child(mi)

	# Add crossed tilted blade ribbon for dramatic 3D ink brushstroke
	var mi2 := MeshInstance3D.new()
	mi2.mesh = _build_ribbon_mesh(length * 0.92, 0.58)
	mi2.rotation_degrees.z = 78.0
	mi2.material_override = trail._mat
	trail.add_child(mi2)

	SumiBuilder.spawn_ink_burst(parent, origin + flat_fwd * (length * 0.55) + Vector3(0.0, 0.9, 0.0), 14, true)
	return trail


func _process(delta: float) -> void:
	_elapsed += delta
	var sweep_t: float = clampf(_elapsed / maxf(_duration, 0.01), 0.0, 1.0)
	_mat.set_shader_parameter("progress", sweep_t)
	if _elapsed > _duration:
		var fade_t: float = (_elapsed - _duration) / maxf(_linger, 0.01)
		_mat.set_shader_parameter("alpha_fade", clampf(1.0 - fade_t, 0.0, 1.0))
		if fade_t >= 1.0:
			queue_free()


static func _build_arc_mesh(arc_deg: float, radius: float, width: float, reverse_dir: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 20
	var half_arc := deg_to_rad(arc_deg) * 0.5
	var inner_r := maxf(radius - width * 0.5, 0.3)
	var outer_r := radius + width * 0.5

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for i in range(segments + 1):
		var u := float(i) / float(segments)
		var ang := lerpf(-half_arc, half_arc, 1.0 - u if reverse_dir else u)
		# Forward is -Z in Godot 3D
		var dir := Vector3(sin(ang), 0.0, -cos(ang))
		verts.append(dir * inner_r)
		uvs.append(Vector2(u, 0.0))
		verts.append(dir * outer_r)
		uvs.append(Vector2(u, 1.0))

	for i in range(segments):
		var idx := i * 2
		st.set_uv(uvs[idx])
		st.add_vertex(verts[idx])
		st.set_uv(uvs[idx + 1])
		st.add_vertex(verts[idx + 1])
		st.set_uv(uvs[idx + 2])
		st.add_vertex(verts[idx + 2])

		st.set_uv(uvs[idx + 1])
		st.add_vertex(verts[idx + 1])
		st.set_uv(uvs[idx + 3])
		st.add_vertex(verts[idx + 3])
		st.set_uv(uvs[idx + 2])
		st.add_vertex(verts[idx + 2])

	st.generate_normals()
	return st.commit()


static func _build_ribbon_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 10
	var half_w := width * 0.5
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	for i in range(segments + 1):
		var u := float(i) / float(segments)
		var z := -u * length
		var wave := sin(u * PI * 1.5) * 0.14
		verts.append(Vector3(-half_w + wave, 0.0, z))
		uvs.append(Vector2(u, 0.0))
		verts.append(Vector3(half_w + wave, 0.0, z))
		uvs.append(Vector2(u, 1.0))

	for i in range(segments):
		var idx := i * 2
		st.set_uv(uvs[idx])
		st.add_vertex(verts[idx])
		st.set_uv(uvs[idx + 1])
		st.add_vertex(verts[idx + 1])
		st.set_uv(uvs[idx + 2])
		st.add_vertex(verts[idx + 2])

		st.set_uv(uvs[idx + 1])
		st.add_vertex(verts[idx + 1])
		st.set_uv(uvs[idx + 3])
		st.add_vertex(verts[idx + 3])
		st.set_uv(uvs[idx + 2])
		st.add_vertex(verts[idx + 2])

	st.generate_normals()
	return st.commit()
