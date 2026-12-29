shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
varying vec3 wp;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz;
	w.y = ground_h(w.xz) + VERTEX.y;
	wp = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0, 1, 0);
}
void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	vec3 n = ground_n(p, 1.6);
	vec4 nz = texture(noise_tex, p * 0.021);
	vec4 nd = texture(noise_tex, p * 0.17);
	vec4 b = texture(bio_tex, wuv(p));
	float mac = texture(noise_tex, p * 0.0035).a;
	float slope = 1.0 - n.y;
	vec3 grass = grass_col(b, p) * (0.72 + nd.g * 0.5);
	vec3 dirt = mix(vec3(0.13, 0.085, 0.05), vec3(0.075, 0.065, 0.04), b.r) * (0.7 + nd.a * 0.6);
	float g = clamp(1.0 - b.r - b.g - b.b - b.a, 0.0, 1.0);
	vec3 c = mix(grass, dirt, smoothstep(0.5, 0.72, nz.a + b.r * 0.15 + b.g * 0.1) * 0.85);
	// Redreach sand and banded rock
	vec3 sand = mix(vec3(0.5, 0.235, 0.105), vec3(0.6, 0.32, 0.15), mac) * (0.85 + nd.a * 0.25);
	sand *= 1.0 - 0.12 * smoothstep(0.3, 0.7, sin(p.x * 1.3 + p.y * 2.1 + nz.r * 22.0) * 0.5 + 0.5);
	float band = texture(noise_tex, vec2(wp.y * 0.021 + nz.r * 0.02, 0.3)).r;
	vec3 strata = mix(vec3(0.3, 0.105, 0.05), vec3(0.56, 0.29, 0.15), smoothstep(0.3, 0.7, band));
	vec3 rock = mix(vec3(0.14, 0.135, 0.13), vec3(0.25, 0.24, 0.225), nd.a) * (0.75 + nz.b * 0.45);
	rock = mix(rock, strata * (0.8 + nd.a * 0.4), b.b);
	c = mix(c, sand, smoothstep(0.25, 0.75, b.b + (nz.a - 0.5) * 0.5));
	float rk = smoothstep(0.17, 0.3, slope + (nz.a - 0.5) * 0.16 + b.a * 0.05);
	c = mix(c, rock, rk);
	// shore
	float shore = smoothstep(2.6, 1.0, wp.y + (nz.a - 0.5) * 1.6);
	vec3 beach = mix(vec3(0.52, 0.41, 0.26), vec3(0.12, 0.095, 0.055), clamp(b.r * 1.4 + step(0.8, texture(mask_tex, wuv(p)).r) * 0.75, 0.0, 1.0)) * (0.85 + nd.a * 0.3);
	c = mix(c, beach, shore * (1.0 - rk * 0.6));
	c *= mix(1.0, 0.55, smoothstep(0.35, 0.0, wp.y));
	float sn = snow_at(wp, b, nz.a) * smoothstep(0.42, 0.24, slope);
	c *= 1.0 - g_wet * 0.35 * (1.0 - sn);
	c = mix(c, vec3(0.78, 0.83, 0.9) * (0.92 + nd.g * 0.1), sn);
	float bump = (1.0 - smoothstep(10.0, 70.0, dist)) * (0.5 + rk * 1.6) * (1.0 - sn * 0.7);
	if (bump > 0.01) {
		float e = 0.05;
		float a0 = texture(noise_tex, p * 0.17).a;
		n = normalize(n + vec3(a0 - texture(noise_tex, (p + vec2(e * 3.0, 0)) * 0.17).a, 0.0, a0 - texture(noise_tex, (p + vec2(0, e * 3.0)) * 0.17).a) * bump * 5.0);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.55, g_wet * (1.0 - sn));
	SPECULAR = 0.25;
}
