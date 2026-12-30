#[compute]
#version 450
// Motion blur along the engine's velocity buffer. pass 0 blurs into a spare image, pass 1 copies it back.
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D vel;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst;
layout(push_constant, std430) uniform P {
	vec4 r0; vec4 r1; vec4 r2; // this camera to last camera, for sky pixels
	vec2 proj; vec2 prev_proj;
	vec2 size; float amount; float copy;
} p;
vec2 motion(vec2 uv) {
	vec2 v = textureLod(vel, uv, 0.0).xy;
	if (v.x > -0.99) return v;
	vec3 d = vec3((uv * 2.0 - 1.0) * vec2(1, -1) / p.proj, -1.0);
	vec3 q = vec3(dot(p.r0.xyz, d), dot(p.r1.xyz, d), dot(p.r2.xyz, d));
	if (q.z > -0.01) return vec2(0);
	return (q.xy / -q.z * p.prev_proj * vec2(1, -1)) * 0.5 + 0.5 - uv;
}
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(p.size.x) || px.y >= int(p.size.y)) return;
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec4 c = textureLod(src, uv, 0.0);
	if (p.copy > 0.5) { imageStore(dst, px, c); return; }
	vec2 v = motion(uv) * p.amount;
	float l = length(v);
	v *= min(1.0, 0.06 / max(l, 1e-6));
	float pix = length(v * p.size);
	if (pix > 1.0) {
		float j = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715)))) - 0.5;
		float w = 1.0;
		for (int i = 0; i < 8; i++) {
			vec2 s = uv + v * ((float(i) + 0.5 + j) / 8.0 - 0.5);
			if (s.x < 0.0 || s.y < 0.0 || s.x > 1.0 || s.y > 1.0) continue;
			// things that keep still on screen, such as the held item, must not smear outwards
			float k = clamp(length(motion(s)) * p.amount / max(l, 1e-6), 0.0, 1.0);
			c += vec4(min(textureLod(src, s, 0.0).rgb, vec3(30.0)), 1.0) * k; w += k;
		}
		c /= w;
	}
	imageStore(dst, px, vec4(c.rgb, 1.0));
}
