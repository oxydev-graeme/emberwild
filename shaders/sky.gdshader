shader_type sky;
uniform vec3 sun_dir = vec3(0, 1, 0);
uniform vec3 moon_dir = vec3(0, -1, 0);
uniform vec3 top = vec3(0.1, 0.3, 0.7);
uniform vec3 hor = vec3(0.6, 0.7, 0.8);
uniform vec3 sun_col = vec3(1.0, 0.9, 0.7);
uniform float night = 0.0;
uniform float cloud = 0.3;
uniform float red = 0.0;
uniform float aurora = 0.0;
uniform float t = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
float h(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	vec3 d = EYEDIR;
	float y = max(d.y, 0.0);
	vec3 c = mix(hor, top, pow(smoothstep(0.0, 0.75, y), 0.55));
	float s = max(dot(d, sun_dir), 0.0);
	float low = 1.0 - smoothstep(0.0, 0.4, abs(sun_dir.y));
	c += sun_col * (pow(s, 6.0) * 0.28 * low + pow(s, 90.0) * 0.35) * (1.0 - cloud * 0.7) * (1.0 - night);
	c += sun_col * smoothstep(0.99965, 0.99985, s) * 9.0 * (1.0 - cloud * 0.8);
	if (night > 0.01) {
		vec3 q = floor(d * 210.0);
		float st = h(q);
		vec3 f = fract(d * 210.0) - 0.5;
		c += vec3(0.9, 0.95, 1.0) * step(0.9972, st) * smoothstep(0.4, 0.05, length(f)) * night * (0.5 + 0.5 * sin(t * 2.0 + st * 9000.0)) * smoothstep(0.0, 0.25, y) * 1.4;
		float mw = texture(noise_tex, d.xz / (d.y + 0.6) * 0.35).a;
		c += vec3(0.05, 0.055, 0.09) * smoothstep(0.35, 0.0, abs(d.x * 0.8 + d.z * 0.6 + (mw - 0.5) * 0.4)) * mw * night * smoothstep(0.05, 0.4, y);
		float m = dot(d, moon_dir);
		vec3 mc = mix(vec3(0.85, 0.9, 1.0), vec3(1.0, 0.16, 0.07), red);
		float disc = smoothstep(0.99905, 0.9992, m);
		c = mix(c, mc * (0.75 + 0.45 * texture(noise_tex, d.xy * 5.0).a), disc * night);
		c += mc * (pow(max(m, 0.0), 220.0) * 0.3 + pow(max(m, 0.0), 14.0) * 0.06) * night;
		if (aurora > 0.01 && d.y > 0.05) {
			vec2 u = d.xz / (d.y + 0.25);
			float w = texture(noise_tex, u * 0.09 + t * 0.002).a;
			float r = pow(max(0.0, 1.0 - abs(u.y * 0.6 + (w - 0.5) * 4.0 + 0.6)), 3.0);
			float ray = 0.5 + 0.5 * texture(noise_tex, vec2(u.x * 0.6 + t * 0.006, 0.4)).r;
			c += mix(vec3(0.05, 0.75, 0.38), vec3(0.4, 0.12, 0.7), smoothstep(0.2, 0.9, d.y)) * r * ray * aurora * night * 0.8;
		}
	}
	if (d.y > 0.01) {
		vec2 u = d.xz / (d.y + 0.12) * 0.13;
		float n = texture(noise_tex, u + t * 0.0009).a * 0.65 + texture(noise_tex, u * 2.7 - t * 0.0013).a * 0.35;
		float k = smoothstep(0.72 - cloud * 0.5, 0.95 - cloud * 0.42, n);
		vec3 lit = mix(hor * 1.12 + sun_col * 0.16 * (1.0 - night), hor * 0.62, smoothstep(0.35, 0.95, n) * (0.4 + cloud * 0.6));
		lit += sun_col * pow(s, 10.0) * 0.45 * (1.0 - night) * (1.0 - cloud * 0.6);
		c = mix(c, lit, k * smoothstep(0.01, 0.18, d.y) * 0.92);
	}
	c = mix(hor, c, smoothstep(-0.02, 0.09, d.y));
	COLOR = c;
}
