global uniform float g_snow;
global uniform float g_autumn;
global uniform float g_spring;
global uniform float g_leaf;
global uniform float g_wet;
global uniform float g_freeze;
global uniform float g_wind;
global uniform vec3 g_player;
// strengths from Settings, graphics
global uniform float g_detail;
global uniform float g_normal;
global uniform float g_rough;
global uniform float g_ao;
global uniform float g_sss;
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
// ---- procedural noise ----
float gnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}
float hash31(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float gnoise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec2 p) {
	float a = 0.5; float s = 0.0;
	for (int i = 0; i < 4; i++) { s += a * gnoise(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p; a *= 0.5; }
	return s / 0.9375;
}
float fbm3(vec3 p) { return gnoise3(p) * 0.57 + gnoise3(p * 2.03 + 7.1) * 0.29 + gnoise3(p * 4.1 + 3.7) * 0.14; }
// ---- surface maps: rg normal, b roughness, a occlusion ----
// samples from three sides; `d` collects the push on the normal
vec4 tri_map(sampler2D t, vec3 p, vec3 dx, vec3 dy, vec3 n, out vec3 d) {
	vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	vec4 x = textureGrad(t, p.zy, dx.zy, dy.zy);
	vec4 y = textureGrad(t, p.xz, dx.xz, dy.xz);
	vec4 z = textureGrad(t, p.xy, dx.xy, dy.xy);
	vec2 a = x.rg * 2.0 - 1.0; vec2 b = y.rg * 2.0 - 1.0; vec2 c = z.rg * 2.0 - 1.0;
	d = vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(c.x, c.y, 0.0) * w.z;
	return x * w.x + y * w.y + z * w.z;
}
// ---- planar reflection ----
// the mirror camera alone sees layer 19; lift what is under water up to the surface so it cannot block the view
bool mirrored(uint layers) { return (layers & 262144u) != 0u; }
