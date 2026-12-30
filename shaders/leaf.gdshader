shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/common.gdshaderinc"
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D map_tex : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform float mapped = 0.0;
uniform vec3 col_a = vec3(0.12, 0.2, 0.04);
uniform vec3 col_b = vec3(0.2, 0.28, 0.06);
uniform vec3 aut_a = vec3(0.5, 0.17, 0.03);
uniform vec3 aut_b = vec3(0.55, 0.33, 0.05);
uniform float deciduous = 1.0;
uniform float sway = 0.12;
uniform float blossom = 0.0;
varying vec3 wp;
varying float rnd;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	rnd = hash21(floor(o.xz * 7.0) * 0.137);
	float keep = step(COLOR.r, mix(1.0, g_leaf, deciduous) + rnd * 0.05);
	VERTEX = mix(COLOR.a * VERTEX * 0.0, VERTEX, keep);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * (1.1 + g_wind);
	float gust = 0.5 + 0.5 * sin(t * 0.45 + dot(w.xz, vec2(0.05, 0.036)));
	vec3 s = vec3(sin(t * 1.7 + w.x * 0.6 + w.y * 0.7 + COLOR.g * 6.0), 0.6 * sin(t * 2.1 + w.z * 0.8), cos(t * 1.4 + w.z * 0.6 + COLOR.g * 5.0));
	w += s * sway * (0.25 + g_wind * gust * 1.4) * COLOR.b;
	if (mirrored(CAMERA_VISIBLE_LAYERS)) { w.y = max(w.y, 0.0); }
	wp = w;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec4 t = texture(tex, UV);
	float lod = textureQueryLod(tex, UV).x;
	ALPHA = clamp(t.a * (1.0 + max(lod, 0.0) * 0.16), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	vec3 c = mix(col_a, col_b, clamp(rnd * 0.7 + COLOR.g * 0.5, 0.0, 1.0));
	vec3 au = mix(aut_a, aut_b, fract(rnd * 3.7 + COLOR.g * 0.3));
	c = mix(c, au, smoothstep(rnd * 0.5, rnd * 0.5 + 0.45, g_autumn) * deciduous);
	c = mix(c, vec3(0.75, 0.42, 0.47), blossom * g_spring * step(0.45, rnd) * 0.85);
	c *= 0.45 + dot(t.rgb, vec3(0.333)) * 1.25;
	vec4 b = texture(bio_tex, wuv(wp.xz));
	vec3 n = normalize(NORMAL);
	if (!FRONT_FACING) { n = -n; }
	vec3 up = (VIEW_MATRIX * vec4(0, 1, 0, 0)).xyz;
	float sn = snow_at(wp, b, texture(noise_tex, wp.xz * 0.2 + wp.y * 0.13).a) * smoothstep(-0.3, 0.7, dot(NORMAL, up)) * 0.85;
	c = mix(c, vec3(0.78, 0.83, 0.9), sn);
	vec4 m = mapped > 0.5 ? texture(map_tex, UV) : vec4(0.5, 0.5, 0.5, 1.0);
	NORMAL = normalize(NORMAL);
	vec2 mn = (m.rg * 2.0 - 1.0) * g_normal * mapped;
	if (dot(mn, mn) > 0.0001) {
		// no tangents on the cards, so build them from the screen
		vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec2 ux = dFdx(UV); vec2 uy = dFdy(UV);
		vec3 a = cross(py, NORMAL); vec3 e = cross(NORMAL, px);
		vec3 T = a * ux.x + e * uy.x; vec3 B = a * ux.y + e * uy.y;
		float k = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
		NORMAL = normalize(NORMAL + (T * mn.x + B * mn.y) * k * 0.8);
	}
	float mot = 1.0 + (gnoise3(wp * 1.7) - 0.5) * 0.5 * g_detail;
	ALBEDO = c * mot;
	BACKLIGHT = c * 0.75 * g_sss * mix(1.0, 0.35 + m.b * 1.5, mapped);
	ROUGHNESS = clamp(0.8 + (m.b - 0.6) * 0.5 * g_rough - g_wet * 0.25, 0.2, 1.0);
	SPECULAR = 0.2;
	AO = mix(1.0, m.a, min(g_ao, 1.0)); AO_LIGHT_AFFECT = 0.3;
}
