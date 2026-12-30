shader_type spatial;
render_mode cull_disabled, depth_draw_always;
#include "res://shaders/common.gdshaderinc"
global uniform vec3 g_fog;
uniform float sky_lit = 1.0;
#ifdef PLANAR
uniform sampler2D mirror_tex : filter_linear, repeat_disable, hint_default_black;
uniform float mirror_amt = 1.0;
#endif
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wp.xz;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float depth = -ground_h(p);
	vec4 b = texture(bio_tex, wuv(p));
	float fresh = smoothstep(0.7, 0.85, texture(mask_tex, wuv(p)).r);
	float t = TIME;
	float amp = mix(0.32, 0.09, fresh) * (0.5 + g_wind) * mix(1.0, 0.25, smoothstep(60.0, 700.0, dist));
	vec2 u1 = p * 0.028 + vec2(t * 0.011, t * 0.007); vec2 u2 = p * 0.075 - vec2(t * 0.013, -t * 0.017);
	float e = 0.004;
	float h0 = texture(noise_tex, u1).a + texture(noise_tex, u2).a * 0.5;
	float hx = texture(noise_tex, u1 + vec2(e, 0)).a + texture(noise_tex, u2 + vec2(e, 0)).a * 0.5;
	float hz = texture(noise_tex, u1 + vec2(0, e)).a + texture(noise_tex, u2 + vec2(0, e)).a * 0.5;
	vec3 n = normalize(vec3((h0 - hx) * amp * 30.0, 1.0, (h0 - hz) * amp * 30.0));
	vec3 deep = mix(vec3(0.008, 0.05, 0.075), vec3(0.012, 0.045, 0.045), fresh);
	vec3 shal = mix(vec3(0.05, 0.22, 0.22), vec3(0.05, 0.12, 0.09), fresh);
	deep = mix(deep, vec3(0.022, 0.028, 0.012), b.r); shal = mix(shal, vec3(0.05, 0.055, 0.022), b.r);
	vec3 c = mix(shal, deep, smoothstep(0.0, 5.0, depth));
	float a = clamp(0.35 + depth * 0.32, 0.0, 0.97);
	float lap = depth + sin(t * 0.7 + p.x * 0.05 + p.y * 0.04) * 0.14;
	float foam = smoothstep(0.42, 0.05, lap) * smoothstep(0.35, 0.62, texture(noise_tex, p * 0.13 + t * 0.012).g + 0.18) * (1.0 - fresh * 0.75);
	c = mix(c, vec3(0.75, 0.82, 0.84), foam); a = max(a, foam * 0.85);
	float ice = smoothstep(0.35, 0.65, g_freeze * 1.2 - (1.0 - fresh) * 2.0 - b.b + texture(noise_tex, p * 0.03).a * 0.2);
	float crack = smoothstep(0.1, 0.0, texture(noise_tex, p * 0.035).b);
	vec3 icec = mix(vec3(0.38, 0.52, 0.6), vec3(0.75, 0.83, 0.9), max(crack, smoothstep(0.4, 0.65, texture(noise_tex, p * 0.02).a)));
	c = mix(c, icec, ice); a = mix(a, 0.96, ice);
	n = normalize(mix(n, vec3(0, 1, 0), ice * 0.9));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fr = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	ALBEDO = c;
	RIM = 0.0;
	EMISSION = g_fog * fr * 0.5 * (1.0 - foam) * (1.0 - sky_lit);
#ifdef PLANAR
	// ripples bend the mirror image, more so close up
	vec2 bend = n.xz * vec2(0.09, 0.14) * mix(1.0, 0.35, smoothstep(10.0, 250.0, dist));
	vec2 ruv = clamp(vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + bend, vec2(0.002), vec2(0.998));
	vec3 mir = min(textureLod(mirror_tex, ruv, 0.0).rgb, vec3(12.0));
	EMISSION *= 1.0 - mirror_amt;
	RADIANCE = vec4(mir, clamp(mirror_amt, 0.0, 1.0));
	a = max(a, mirror_amt * 0.55 * smoothstep(0.02, 0.3, depth));
#endif
	ALPHA = mix(a, 1.0, fr * 0.6);
	ROUGHNESS = mix(0.09, 0.3, ice); SPECULAR = 0.55; METALLIC = 0.0;
}
