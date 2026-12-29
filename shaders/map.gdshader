shader_type canvas_item;
uniform sampler2D fog_tex : filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float n = texture(noise_tex, UV * 3.0).a;
	float f = smoothstep(0.25, 0.6, texture(fog_tex, UV).r + (n - 0.5) * 0.35);
	vec3 paper = vec3(0.13, 0.15, 0.155) * (0.8 + n * 0.4);
	COLOR = vec4(mix(paper, c.rgb, f), 1.0);
}
