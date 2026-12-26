shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform vec3 deep_color : source_color = vec3(0.02, 0.08, 0.12);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.18, 0.22);
uniform float water_roughness : hint_range(0.01, 0.5) = 0.05;
uniform float wave_strength : hint_range(0.0, 0.4) = 0.09;
uniform float flow_speed : hint_range(0.0, 3.0) = 0.55;
uniform float neon_shimmer : hint_range(0.0, 1.5) = 0.55;

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz;
	float t = TIME * flow_speed;

	float w1 = sin(p.x * 0.65 + t * 1.9) * cos(p.y * 0.58 - t * 1.5);
	float w2 = sin(p.x * 1.85 - p.y * 1.42 + t * 2.7) * 0.52;
	float w3 = cos(p.x * 3.40 + p.y * 2.95 - t * 3.5) * 0.26;
	float w4 = sin(length(p - vec2(0.0, -318.0)) * 2.1 - TIME * 4.2) * 0.45 * smoothstep(26.0, 2.0, length(p - vec2(0.0, -318.0)));

	vec3 n = normalize(vec3((w1 + w2 + w3 + w4) * wave_strength, 1.0, (w2 - w1 - w3 + w4) * wave_strength));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.2);
	ALBEDO = mix(deep_color, shallow_color, clamp(0.35 + fres * 0.65, 0.0, 1.0));
	METALLIC = 0.35;
	ROUGHNESS = water_roughness;
	SPECULAR = 0.85;

	// Subtle neon cyan & magenta shimmer reflected across Hồ Bán Nguyệt night ripples
	float d_bridge = abs(wp.x);
	float d_lotus = length(wp.xz - vec2(0.0, -318.0));
	float cyan_ref = smoothstep(26.0, 2.0, d_bridge) * smoothstep(55.0, 5.0, abs(wp.z + 318.0));
	float pink_ref = smoothstep(32.0, 2.0, d_lotus);
	float spark = 0.55 + 0.45 * abs(w1 + w2);
	EMISSION = (vec3(0.08, 0.72, 0.62) * cyan_ref * 0.28 + vec3(0.88, 0.22, 0.65) * pink_ref * 0.35) * spark * neon_shimmer;
}
