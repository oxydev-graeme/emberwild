global uniform float g_snow;
global uniform float g_autumn;
global uniform float g_spring;
global uniform float g_leaf;
global uniform float g_wet;
global uniform float g_freeze;
global uniform float g_wind;
global uniform vec3 g_player;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform sampler2D bio_tex : filter_linear, repeat_disable;
uniform sampler2D mask_tex : filter_linear, repeat_disable; // r island, g no grass
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
const float WN = 1024.0;
const float WSTEP = 2.5;
const float WHALF = 1278.75;
vec2 wuv(vec2 p) { return ((p + WHALF) / WSTEP + 0.5) / WN; }
float ground_h(vec2 p) { return textureLod(height_tex, wuv(p), 0.0).r; }
vec3 ground_n(vec2 p, float e) {
	return normalize(vec3(ground_h(p - vec2(e, 0)) - ground_h(p + vec2(e, 0)), 2.0 * e, ground_h(p - vec2(0, e)) - ground_h(p + vec2(0, e))));
}
float hash21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
// 0..1 how much snow lies on flat ground here
float snow_at(vec3 p, vec4 b, float n) {
	float base = b.g * 0.62 + b.a * smoothstep(58.0, 90.0, p.y) * 1.3 + g_snow * (1.25 - b.b * 0.75) * smoothstep(-0.2, 1.4, p.y);
	return clamp(smoothstep(0.35, 0.65, base + (n - 0.5) * 0.7), 0.0, 1.0);
}
vec3 grass_col(vec4 b, vec2 p) {
	float g = clamp(1.0 - b.r - b.g - b.b - b.a, 0.0, 1.0);
	float m = texture(noise_tex, p * 0.004).a;
	vec3 green = mix(vec3(0.115, 0.19, 0.035), vec3(0.2, 0.25, 0.055), m);
	green = mix(green, vec3(0.12, 0.25, 0.04), g_spring * 0.6);
	green = mix(green, mix(vec3(0.33, 0.21, 0.05), vec3(0.24, 0.19, 0.05), m), g_autumn * 0.8);
	vec3 c = green * g + vec3(0.115, 0.135, 0.045) * b.r + vec3(0.13, 0.17, 0.075) * b.g + vec3(0.36, 0.25, 0.1) * b.b + vec3(0.17, 0.19, 0.075) * b.a;
	return mix(c, vec3(0.27, 0.23, 0.12), g_snow * 0.6);
}
