shader_type spatial;
render_mode unshaded, blend_mix;

uniform vec4 ink_color : source_color = vec4(0.075, 0.075, 0.085, 0.94);
uniform vec4 ripple_color : source_color = vec4(0.89, 0.85, 0.78, 0.55);
uniform float flow_speed = 0.42;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 uv = UV * vec2(12.0, 26.0);
	uv.y -= TIME * flow_speed;
	float n1 = noise2d(uv + vec2(sin(uv.y * 0.4) * 0.6, 0.0));
	float n2 = noise2d(uv * 2.3 - vec2(0.0, TIME * flow_speed * 0.7));
	float ripple = smoothstep(0.62, 0.78, n1 * 0.65 + n2 * 0.35);

	vec3 col = mix(ink_color.rgb, ripple_color.rgb, ripple * ripple_color.a);
	ALBEDO = col;
	ALPHA = ink_color.a;
}
