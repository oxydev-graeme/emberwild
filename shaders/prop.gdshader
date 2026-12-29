shader_type spatial;
#include "common.gdshaderinc"
instance uniform float flash = 0.0;
uniform float snow_scale = 1.0;
uniform float clip = 1.0;
uniform float fade_near = 0.0;
varying vec3 wp;
varying vec3 wn;
varying vec3 lp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	lp = VERTEX;
	if (clip < 1.0) { Z_CLIP_SCALE = clip; }
}
void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.75));
	float n1 = texture(noise_tex, lp.xy * vec2(0.9, 0.35) + lp.z * 0.41).a;
	float n2 = texture(noise_tex, lp.zy * vec2(1.7, 0.6) + lp.x * 0.7).g;
	c *= 0.68 + n1 * 0.4 + n2 * 0.25;
	float sn = 0.0;
	if (snow_scale > 0.0) {
		vec4 b = texture(bio_tex, wuv(wp.xz));
		sn = snow_at(wp, b, n1) * smoothstep(0.35, 0.75, wn.y + (n1 - 0.5) * 0.4) * snow_scale;
		c *= 1.0 - g_wet * 0.3;
	}
	c = mix(c, vec3(0.8, 0.85, 0.92), sn);
	ALBEDO = mix(c, vec3(0.9, 0.25, 0.12), flash * 0.6);
	EMISSION = pow(COLOR.rgb, vec3(2.2)) * (1.0 - COLOR.a) * 5.0 + vec3(0.6, 0.1, 0.02) * flash;
	ROUGHNESS = 0.86 - g_wet * 0.3 * snow_scale;
	SPECULAR = 0.3;
}
