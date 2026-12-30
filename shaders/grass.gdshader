shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "res://shaders/common.gdshaderinc"
uniform float spacing = 0.6;
uniform int side = 110;
uniform float inner = 0.0;
uniform float size = 1.0;
varying vec3 col;
varying float hgt;
void vertex() {
	ivec2 g = ivec2(INSTANCE_ID % side, INSTANCE_ID / side) - side / 2;
	vec2 cell = floor(g_player.xz / spacing) + vec2(g);
	float r1 = hash21(cell * 0.713 + 3.1);
	float r2 = hash21(cell * 0.391 + 17.7);
	vec2 p = (cell + vec2(r1, r2)) * spacing;
	float d = distance(p, g_player.xz);
	float R = spacing * float(side) * 0.5;
	vec4 b = textureLod(bio_tex, wuv(p), 0.0);
	vec2 mk = textureLod(mask_tex, wuv(p), 0.0).rg;
	float y = ground_h(p);
	float g0 = clamp(1.0 - b.r - b.g - b.b - b.a, 0.0, 1.0);
	float nz = textureLod(noise_tex, p * 0.021, 0.0).a;
	float dens = g0 * 1.05 + b.r * 0.85 + b.g * 0.42 + b.b * 0.13 + b.a * 0.55 * smoothstep(80.0, 55.0, y);
	dens *= smoothstep(0.62, 0.45, nz) * 0.75 + 0.3;
	dens *= smoothstep(1.2, 2.8, y + b.r * 1.3) * (1.0 - mk.g);
	vec3 gn = ground_n(p, 2.0);
	dens *= smoothstep(0.76, 0.86, gn.y);
	float sn = snow_at(vec3(p.x, y, p.y), b, nz);
	dens *= 1.0 - sn * 0.72;
	float s = step(r2 * 0.95 + 0.02, dens) * smoothstep(R, R * 0.8, d) * smoothstep(inner * 0.85, inner, d + 0.001 + step(inner, 0.001));
	float big = (0.55 + r1 * 0.75) * size * (0.7 + nz * 0.7) * (1.0 + b.r * 0.5) * (1.0 - g_snow * 0.3);
	float a = r1 * 6.283;
	vec3 v = VERTEX;
	v.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xz;
	v *= s * big;
	hgt = UV.y;
	float t = TIME * (1.2 + g_wind);
	float gust = sin(t + p.x * 0.16 + p.y * 0.11) * 0.5 + 0.5;
	v.xz += vec2(0.8, 0.55) * hgt * hgt * big * s * (0.06 + g_wind * 0.34 * gust + 0.04 * sin(t * 3.7 + r1 * 20.0));
	vec2 away = p - g_player.xz;
	float push = smoothstep(1.1, 0.2, d) * hgt;
	v.xz += normalize(away + 0.001) * push * 0.35; v.y *= 1.0 - push * 0.6;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(vec3(p.x, y - 0.03, p.y) + v, 1.0)).xyz;
	NORMAL = normalize(mix(gn, vec3(0, 1, 0), 0.5));
	col = grass_col(b, p) * (0.85 + r2 * 0.5);
	col = mix(col, vec3(0.75, 0.8, 0.88), sn * 0.55 * hgt);
}
void fragment() {
	ALBEDO = col * mix(0.5, 1.55, hgt);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	NORMAL = normalize(NORMAL);
	BACKLIGHT = col * 0.6 * g_sss * hgt;
	AO = mix(1.0, 0.35 + 0.65 * smoothstep(0.0, 0.7, hgt), min(g_ao, 1.0)); AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = 0.9; SPECULAR = 0.1;
}
