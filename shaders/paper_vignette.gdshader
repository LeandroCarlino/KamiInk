shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.035;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.30;
uniform float bloom_strength : hint_range(0.0, 1.0) = 0.32;
uniform float low_hp_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float iaijutsu_amount : hint_range(0.0, 1.0) = 0.0;
uniform float invert_flash : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.23);
	return fract(p.x * p.y);
}

vec3 crimson_sample(vec2 uv) {
	vec3 s = texture(screen_texture, uv).rgb;
	float redness = clamp((s.r - max(s.g, s.b)) * 1.9, 0.0, 1.0);
	float bright = smoothstep(0.55, 0.85, s.r);
	return s * redness * bright;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec4 src = texture(screen_texture, uv);
	vec3 col = src.rgb;

	// Lightweight 5-tap selective crimson bloom (WebGL2 friendly)
	if (bloom_strength > 0.005) {
		vec2 px = vec2(0.0032, 0.0055);
		vec3 glow = crimson_sample(uv + vec2(px.x, 0.0))
			+ crimson_sample(uv - vec2(px.x, 0.0))
			+ crimson_sample(uv + vec2(0.0, px.y))
			+ crimson_sample(uv - vec2(0.0, px.y))
			+ crimson_sample(uv);
		col += (glow * 0.2) * bloom_strength;
	}

	// Subtle rice paper texture
	float fiber_h = hash21(floor(uv * vec2(420.0, 180.0)));
	float fiber_v = hash21(floor(uv * vec2(160.0, 460.0)) + 13.7);
	float paper = (fiber_h * 0.5 + fiber_v * 0.5 - 0.5) * grain_strength;
	col += vec3(paper, paper * 0.95, paper * 0.85);

	// Dramatic Iaijutsu high-contrast Sumi-e / brief invert flash
	if (iaijutsu_amount > 0.001) {
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float redness = clamp((col.r - max(col.g, col.b)) * 2.2, 0.0, 1.0);
		float stark = smoothstep(0.32, 0.62, lum);
		vec3 mono = mix(vec3(0.055, 0.055, 0.065), vec3(0.95, 0.93, 0.89), stark);
		vec3 inverted = vec3(1.0) - mono;
		mono = mix(mono, inverted, clamp(invert_flash, 0.0, 1.0));
		vec3 iai_col = mix(mono, vec3(0.88, 0.09, 0.17), redness * 0.9);
		col = mix(col, iai_col, iaijutsu_amount);
	}

	// Ink vignette & low HP crimson pulse
	vec2 centered = uv - vec2(0.5);
	float dist = length(centered * vec2(1.15, 1.0));
	float vig = smoothstep(0.38, 0.88, dist);
	col = mix(col, vec3(0.078, 0.078, 0.086), vig * vignette_strength);

	if (low_hp_pulse > 0.001) {
		float blood_edge = smoothstep(0.34, 0.82, dist) * low_hp_pulse;
		col = mix(col, vec3(0.851, 0.086, 0.169), clamp(blood_edge * 0.62, 0.0, 0.65));
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
