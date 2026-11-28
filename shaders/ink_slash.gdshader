shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec4 ink_color : source_color = vec4(0.065, 0.065, 0.075, 1.0);
uniform vec4 accent_color : source_color = vec4(0.88, 0.09, 0.17, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float accent_mix : hint_range(0.0, 1.0) = 0.55;
uniform float alpha_fade : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float u = UV.x;
	float v = UV.y;

	float bristles = noise2d(vec2(u * 12.0, v * 36.0));
	float fine = noise2d(vec2(u * 30.0 + 4.2, v * 64.0));
	float sweep_head = smoothstep(progress + 0.16, progress - 0.10, u);
	float sweep_tail = smoothstep(progress - 0.88, progress - 0.18, u);

	float edge_dist = abs(v - 0.5) * 2.0;
	float taper = sin(clamp(u, 0.0, 1.0) * 3.14159265);
	float brush_body = smoothstep(0.98 * taper + bristles * 0.28, 0.16, edge_dist);

	// Razor-sharp inner brush core + feathered dry-brush outer edge
	float inner_core = smoothstep(0.48 * taper, 0.08, edge_dist);
	float dry_feather = smoothstep(0.25, 0.85, bristles * 0.65 + fine * 0.35);
	float shaped = mix(brush_body * dry_feather, brush_body, inner_core);

	float dissolve_noise = noise2d(vec2(u * 20.0, v * 20.0)) * 0.65 + fine * 0.35;
	float dissolve_mask = smoothstep(1.0 - alpha_fade - 0.18, 1.0 - alpha_fade + 0.10, dissolve_noise + (1.0 - edge_dist) * 0.38);

	float alpha = shaped * sweep_head * (1.0 - sweep_tail * 0.42) * dissolve_mask * alpha_fade;
	float red_edge = smoothstep(0.38, 0.88, edge_dist + bristles * 0.25) * accent_mix;
	vec3 col = mix(ink_color.rgb, accent_color.rgb, clamp(red_edge, 0.0, 1.0));

	ALBEDO = col;
	EMISSION = accent_color.rgb * clamp(red_edge * 0.85, 0.0, 0.9) * alpha;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
