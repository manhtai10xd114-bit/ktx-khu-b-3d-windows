shader_type sky;

uniform float day_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 night_top : source_color = vec3(0.055, 0.062, 0.125);
uniform vec3 night_hor : source_color = vec3(0.145, 0.140, 0.225);
uniform vec3 day_top   : source_color = vec3(0.18, 0.48, 0.88);
uniform vec3 day_hor   : source_color = vec3(0.72, 0.85, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	v += 0.55 * noise2(p);
	v += 0.30 * noise2(p * 2.1 + 4.3);
	v += 0.15 * noise2(p * 4.3 + 9.1);
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);

	vec3 top_c = mix(night_top, day_top, day_mix);
	vec3 hor_c = mix(night_hor, day_hor, day_mix);
	vec3 col = mix(hor_c, top_c, pow(h, 0.52));

	// Subtle horizon city light glow & wispy twilight clouds (matches reference night sky!)
	if (dir.y > -0.05) {
		vec2 cp = dir.xz / (max(dir.y, 0.06) + 0.18);
		float cl = fbm(cp * 0.55 + vec2(TIME * 0.004, TIME * 0.002));
		float cloud_mask = smoothstep(0.42, 0.78, cl) * smoothstep(0.0, 0.25, h) * smoothstep(0.65, 0.12, h);
		vec3 cloud_c = mix(vec3(0.24, 0.22, 0.30), vec3(0.95, 0.96, 0.98), day_mix);
		col = mix(col, cloud_c, cloud_mask * mix(0.45, 0.72, day_mix));
	}

	// Crisp twinkling stars in night sky
	if (day_mix < 0.75 && dir.y > 0.08) {
		vec2 sp = floor(dir.xz / (dir.y + 0.25) * 145.0);
		float st = hash21(sp);
		if (st > 0.9945) {
			float tw = 0.65 + 0.35 * sin(TIME * 2.4 + st * 90.0);
			float star_vis = (1.0 - day_mix) * smoothstep(0.08, 0.30, dir.y) * tw;
			col += vec3(0.85, 0.90, 1.0) * star_vis * 1.15;
		}
	}

	// Soft ground hemisphere below horizon
	if (dir.y < 0.0) {
		col = mix(hor_c, vec3(0.04, 0.045, 0.075), clamp(-dir.y * 5.0, 0.0, 1.0));
	}

	COLOR = col;
}
