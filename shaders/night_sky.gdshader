shader_type sky;

// sky_mode: 0.0 = Night LED Twilight, 0.5 = Blue-Hour Cloudy Dusk (Xcons Archviz), 1.0 = Soft Overcast Daylight
uniform float sky_mode : hint_range(0.0, 1.0) = 0.0;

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

float fbm4(vec2 p) {
	float v = 0.0;
	v += 0.50 * noise2(p);
	v += 0.27 * noise2(p * 2.07 + 4.3);
	v += 0.14 * noise2(p * 4.21 + 9.1);
	v += 0.09 * noise2(p * 8.43 + 15.7);
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);

	// 3 calibrated photographic sky palettes (never HDR-blown-out!)
	vec3 n_top = vec3(0.055, 0.070, 0.135);
	vec3 n_hor = vec3(0.145, 0.160, 0.245);

	vec3 b_top = vec3(0.20, 0.27, 0.42);   // Xcons Blue-Hour zenith
	vec3 b_hor = vec3(0.56, 0.62, 0.72);   // Soft cool twilight horizon

	vec3 d_top = vec3(0.24, 0.48, 0.80);   // Balanced Saigon daylight
	vec3 d_hor = vec3(0.68, 0.76, 0.84);

	vec3 top_c;
	vec3 hor_c;
	if (sky_mode < 0.5) {
		float f = sky_mode * 2.0;
		top_c = mix(n_top, b_top, f);
		hor_c = mix(n_hor, b_hor, f);
	} else {
		float f = (sky_mode - 0.5) * 2.0;
		top_c = mix(b_top, d_top, f);
		hor_c = mix(b_hor, d_hor, f);
	}

	vec3 col = mix(hor_c, top_c, pow(h, 0.54));

	// Realistic layered architectural clouds (rich dramatic soft clouds in Blue-Hour & Daylight!)
	if (dir.y > -0.02) {
		vec2 cp = dir.xz / (max(dir.y, 0.055) + 0.14);
		float cl1 = fbm4(cp * 0.62 + vec2(TIME * 0.004, TIME * 0.002));
		float cl2 = fbm4(cp * 1.35 - vec2(TIME * 0.006, 0.0) + 3.1);
		float cloud_d = smoothstep(0.36, 0.76, cl1 * 0.72 + cl2 * 0.28);
		float fade = smoothstep(0.0, 0.18, h) * smoothstep(0.88, 0.16, h);

		vec3 c_dark = mix(vec3(0.11, 0.13, 0.21), vec3(0.32, 0.38, 0.50), clamp(sky_mode * 2.0, 0.0, 1.0));
		vec3 c_lit  = mix(vec3(0.22, 0.24, 0.34), vec3(0.76, 0.80, 0.88), clamp(sky_mode * 1.8, 0.0, 1.0));
		if (sky_mode > 0.5) {
			float f = (sky_mode - 0.5) * 2.0;
			c_dark = mix(c_dark, vec3(0.62, 0.68, 0.76), f);
			c_lit  = mix(c_lit,  vec3(0.92, 0.94, 0.96), f);
		}
		vec3 cloud_c = mix(c_dark, c_lit, smoothstep(0.35, 0.75, cl2));
		float cloud_amt = mix(0.42, 0.78, clamp(sky_mode * 2.0, 0.0, 1.0));
		col = mix(col, cloud_c, cloud_d * fade * cloud_amt);
	}

	// Crisp subtle stars in Night mode only
	if (sky_mode < 0.35 && dir.y > 0.10) {
		vec2 sp = floor(dir.xz / (dir.y + 0.25) * 145.0);
		float st = hash21(sp);
		if (st > 0.9948) {
			float tw = 0.68 + 0.32 * sin(TIME * 2.2 + st * 90.0);
			float star_vis = (1.0 - sky_mode / 0.35) * smoothstep(0.10, 0.32, dir.y) * tw;
			col += vec3(0.82, 0.88, 1.0) * star_vis * 0.85;
		}
	}

	if (dir.y < 0.0) {
		col = mix(hor_c, hor_c * 0.28, clamp(-dir.y * 5.0, 0.0, 1.0));
	}

	COLOR = col;
}
