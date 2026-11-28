shader_type spatial;
render_mode cull_front, unshaded;

uniform vec4 outline_color : source_color = vec4(0.055, 0.055, 0.065, 1.0);
uniform float outline_thickness : hint_range(0.0, 0.12) = 0.024;

void vertex() {
	float wobble = 0.85 + 0.28 * sin(VERTEX.y * 14.0 + VERTEX.x * 11.0 + VERTEX.z * 9.0);
	vec3 n = length(NORMAL) > 0.0001 ? normalize(NORMAL) : normalize(VERTEX);
	VERTEX += n * (outline_thickness * wobble);
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
