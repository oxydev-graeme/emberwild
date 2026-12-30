shader_type spatial;
#include "res://shaders/common.gdshaderinc"
instance uniform float flash = 0.0;
uniform float snow_scale = 1.0;
uniform float clip = 1.0;
uniform float fade_near = 0.0;
uniform float map_scale = 0.7;   // repeats per metre
uniform float map_depth = 1.0;
uniform float metal = 0.0;       // grey parts are metal rather than stone
uniform float skin = 0.0;
uniform sampler2D grain_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D stone_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
varying vec3 ln;
varying flat vec3 ax;
varying flat vec3 ay;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	lp = VERTEX; ln = NORMAL;
	ax = normalize(MODEL_MATRIX[0].xyz); ay = normalize(MODEL_MATRIX[1].xyz);
	if (snow_scale > 0.0 && mirrored(CAMERA_VISIBLE_LAYERS) && wp.y < 0.0) {
		wp.y = 0.0; VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
	if (clip < 1.0) { Z_CLIP_SCALE = clip; }
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.75));
	float n1 = texture(noise_tex, lp.xy * vec2(0.9, 0.35) + lp.z * 0.41).a;
	float n2 = texture(noise_tex, lp.zy * vec2(1.7, 0.6) + lp.x * 0.7).g;
	c *= 0.68 + n1 * 0.4 + n2 * 0.25;
	float hi = max(COLOR.r, max(COLOR.g, COLOR.b)); float lo = min(COLOR.r, min(COLOR.g, COLOR.b));
	float grey = smoothstep(0.24, 0.12, (hi - lo) / max(hi, 0.01));
	float solid = smoothstep(0.7, 1.0, COLOR.a);
	// procedural stains and, out of doors, moss
	float pn = 0.5;
	if (g_detail > 0.0) {
		pn = fbm3(lp * 2.3 * map_scale / 0.7 + ax * 5.0);
		c *= 1.0 + (pn - 0.5) * 0.9 * g_detail;
	}
	// surface maps
	vec4 m = vec4(0.5, 0.5, 0.5, 1.0); vec3 push = vec3(0.0);
	float near = 1.0 - smoothstep(35.0, 90.0, length(VERTEX));
	if (near > 0.0 && g_normal + g_rough + g_ao > 0.0) {
		vec3 q = lp * map_scale; vec3 dx = dFdx(q); vec3 dy = dFdy(q);
		if (grey > 0.5) { m = tri_map(stone_tex, q * 0.6, dx * 0.6, dy * 0.6, normalize(ln), push); }
		else { m = tri_map(grain_tex, q, dx, dy, normalize(ln), push); }
		m = mix(vec4(0.5, 0.5, 0.5, 1.0), m, near * solid);
		push *= near * solid * g_normal * map_depth;
	}
	float sn = 0.0;
	if (snow_scale > 0.0) {
		vec4 b = texture(bio_tex, wuv(wp.xz));
		sn = snow_at(wp, b, n1) * smoothstep(0.35, 0.75, wn.y + (n1 - 0.5) * 0.4) * snow_scale;
		float moss = smoothstep(0.5, 0.68, pn + wn.y * 0.12) * smoothstep(0.1, 0.8, wn.y + (m.a - 0.7) * -0.6) * (1.0 - b.b) * (1.0 - b.g * 0.5) * solid * min(g_detail, 1.0);
		c = mix(c, vec3(0.075, 0.115, 0.025) * (0.7 + n2 * 0.7), moss * 0.7);
		c *= 1.0 - g_wet * 0.3;
	}
	c = mix(c, vec3(0.8, 0.85, 0.92), sn);
	ALBEDO = mix(c, vec3(0.9, 0.25, 0.12), flash * 0.6);
	EMISSION = pow(COLOR.rgb, vec3(2.2)) * (1.0 - COLOR.a) * 5.0 + vec3(0.6, 0.1, 0.02) * flash;
	float mt = metal * grey * solid;
	if (dot(push, push) > 0.00001) {
		vec3 wpush = ax * push.x + ay * push.y + cross(ax, ay) * push.z;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wpush, 0.0)).xyz * (1.0 - sn * 0.75) * (1.0 - mt * 0.6));
	}
	ROUGHNESS = clamp(mix(0.84, 0.42, mt) + (m.b - 0.5) * 0.7 * g_rough * (1.0 - sn) - g_wet * 0.35 * snow_scale, 0.12, 1.0);
	METALLIC = mt * 0.65;
	SPECULAR = 0.35;
	AO = mix(1.0, m.a, min(g_ao, 1.0) * (1.0 - sn)); AO_LIGHT_AFFECT = 0.35;
#ifdef SSS
	float flesh = skin * (1.0 - grey) * solid * smoothstep(0.35, 0.6, COLOR.r);
	SSS_STRENGTH = clamp(max(flesh * 0.55, sn * 0.35) * g_sss, 0.0, 1.0);
	BACKLIGHT = c * vec3(1.0, 0.35, 0.2) * flesh * 0.35 * g_sss;
#endif
}
