shader_type spatial;
render_mode diffuse_toon, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.16, 0.16, 0.18, 1.0);
uniform vec4 shadow_color : source_color = vec4(0.065, 0.065, 0.075, 1.0);
uniform vec4 outline_color : source_color = vec4(0.05, 0.05, 0.06, 1.0);
uniform float rim_width : hint_range(0.0, 1.0) = 0.28;
uniform float rim_light_strength : hint_range(0.0, 1.0) = 0.42;
uniform vec4 rim_light_color : source_color = vec4(0.949, 0.925, 0.882, 1.0);
uniform float paper_grain_strength : hint_range(0.0, 0.35) = 0.08;
uniform float brush_scale : hint_range(1.0, 40.0) = 14.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(0.851, 0.086, 0.169, 1.0);
uniform float unlit_mix : hint_range(0.0, 1.0) = 0.0;

uniform bool use_texture = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_grain = world_pos.xz * brush_scale + world_pos.y * vec2(3.7, 7.1);
	float grain = value_noise(uv_grain * 1.2) * 0.65 + value_noise(uv_grain * 4.2) * 0.35;
	float stroke = value_noise(vec2(world_pos.x * 2.2 + world_pos.z * 2.2, world_pos.y * 8.5));
	float paper_mod = ((grain * 0.6 + stroke * 0.4) - 0.5) * 2.0 * paper_grain_strength;

	vec3 src_col = base_color.rgb;
	if (use_texture) {
		vec4 tex_col = texture(albedo_tex, UV * uv_scale);
		src_col = mix(src_col, tex_col.rgb * base_color.rgb * 1.12, tex_col.a);
	}

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.5);
	float ink_rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.14, fresnel);

	vec3 tinted_base = clamp(src_col + vec3(paper_mod), 0.0, 1.0);
	vec3 final_col = mix(tinted_base, outline_color.rgb, ink_rim * 0.72);

	// Warm parchment rim highlight so dark silhouettes read crisply
	float highlight_rim = pow(1.0 - ndotv, 3.2) * rim_light_strength * (1.0 - unlit_mix);
	final_col = mix(final_col, rim_light_color.rgb, clamp(highlight_rim * 0.45, 0.0, 0.55));
	final_col = mix(final_col, flash_color.rgb, clamp(flash_amount, 0.0, 1.0));

	ALBEDO = final_col;
	EMISSION = mix(final_col * unlit_mix, flash_color.rgb * 1.2, clamp(flash_amount, 0.0, 1.0));
	ROUGHNESS = 0.92;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * ATTENUATION;
	float band1 = smoothstep(-0.22, 0.05, ndotl);
	float band2 = smoothstep(0.32, 0.58, ndotl);
	float wash = mix(0.42, 0.86, band1) + band2 * 0.24;
	vec3 shadow_ratio = shadow_color.rgb / max(base_color.rgb, vec3(0.03));
	vec3 lit_tint = mix(shadow_ratio, vec3(1.12), clamp(wash, 0.0, 1.1));
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lit_tint * (1.0 - unlit_mix);
}
