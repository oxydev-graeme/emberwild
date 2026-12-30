class_name Mats
extends RefCounted
## Shared materials. set_world() feeds the world textures to every one of them.
static var m := {}
static var noise: Texture2D
static var tex_cache := {}

static func tex(n: String) -> Texture2D:
	if not tex_cache.has(n):
		var t: Texture2D = load("res://art/%s.png" % n)
		var img := t.get_image()
		if img == null: return t
		if img.is_compressed(): img.decompress()
		img.generate_mipmaps()
		tex_cache[n] = ImageTexture.create_from_image(img)
	return tex_cache[n]

static func sm(shader: String, p := {}) -> ShaderMaterial:
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/%s.gdshader" % shader); s.set_meta("base", s.shader)
	s.set_shader_parameter("noise_tex", tex("noise"))
	for k: String in p: s.set_shader_parameter(k, p[k])
	return s

static func init() -> void:
	if m.size(): return
	m.terrain = sm("terrain")
	m.water = sm("water")
	m.terrain.set_shader_parameter("soil_tex", tex("map_soil")); m.terrain.set_shader_parameter("rock_tex", tex("map_rock")); m.terrain.set_shader_parameter("sand_tex", tex("map_sand"))
	m.prop = sm("prop", {grain_tex = tex("map_bark"), stone_tex = tex("map_rock")})
	m.body = sm("prop", {snow_scale = 0.0, grain_tex = tex("map_hide"), stone_tex = tex("map_hide"), map_scale = 1.6, map_depth = .8, skin = .6})
	m.view = sm("prop", {snow_scale = 0.0, clip = 0.25, grain_tex = tex("map_hide"), stone_tex = tex("map_hide"), map_scale = 5.0, map_depth = .45, metal = 1.0, skin = 1.0})
	m.grass = sm("grass")
	m.grass_far = sm("grass", {spacing = 1.45, side = 100, inner = 27.0, size = 1.75})
	m.oak = sm("leaf", {tex = tex("leaf_broad"), blossom = 0.0})
	m.birch = sm("leaf", {tex = tex("leaf_broad"), col_a = Vector3(.2, .27, .05), col_b = Vector3(.3, .34, .08), aut_a = Vector3(.68, .42, .04), aut_b = Vector3(.6, .3, .03), blossom = 1.0})
	m.pine = sm("leaf", {tex = tex("leaf_pine"), col_a = Vector3(.045, .1, .055), col_b = Vector3(.075, .135, .055), deciduous = 0.0, sway = .07})
	m.willow = sm("leaf", {tex = tex("leaf_willow"), col_a = Vector3(.12, .17, .04), col_b = Vector3(.19, .22, .06), aut_a = Vector3(.45, .33, .05), aut_b = Vector3(.35, .26, .06), sway = .2})
	m.palm = sm("leaf", {tex = tex("leaf_palm"), col_a = Vector3(.11, .2, .04), col_b = Vector3(.17, .25, .06), deciduous = 0.0, sway = .16})
	m.bush = sm("leaf", {tex = tex("leaf_broad"), col_a = Vector3(.07, .14, .04), col_b = Vector3(.12, .2, .05), aut_a = Vector3(.32, .08, .03), aut_b = Vector3(.36, .2, .04), sway = .05})
	m.fern = sm("leaf", {tex = tex("fern"), col_a = Vector3(.09, .17, .035), col_b = Vector3(.14, .23, .05), aut_a = Vector3(.36, .18, .04), aut_b = Vector3(.3, .2, .05), sway = .08})
	m.flower = sm("leaf", {tex = tex("flower"), col_a = Vector3(.75, .62, .9), col_b = Vector3(.95, .8, .4), aut_a = Vector3(.7, .4, .2), aut_b = Vector3(.8, .5, .2), sway = .07})
	for k: Array in [["oak", "leaf_broad"], ["birch", "leaf_broad"], ["bush", "leaf_broad"], ["pine", "leaf_pine"], ["willow", "leaf_willow"], ["palm", "leaf_palm"], ["fern", "fern"]]:
		m[k[0]].set_shader_parameter("map_tex", tex("map_" + k[1])); m[k[0]].set_shader_parameter("mapped", 1.0)
	m.ghost = StandardMaterial3D.new()
	m.ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.ghost.albedo_color = Color(.3, 1, .5, .4)
	m.ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

## Pushes the graphics sliders to the shaders. Costly parts are compiled in only while they are on.
static var variants := {}
static func quality() -> void:
	var v: Dictionary = Settings.v
	for k: String in ["detail", "normal", "rough", "ao", "sss"]: RenderingServer.global_shader_parameter_set("g_" + k, float(v[k]))
	for k: Array in [["prop", "SSS", v.sss > 0], ["body", "SSS", v.sss > 0], ["view", "SSS", v.sss > 0], ["terrain", "SSS", v.sss > 0], ["water", "PLANAR", v.mirror > 0]]:
		var s: ShaderMaterial = m[k[0]]; var base: Shader = s.get_meta("base"); var want := base
		if k[2]:
			if not variants.has(base):
				var n := Shader.new(); n.code = base.code.replace("#include", "#define %s\n#include" % k[1]); variants[base] = n
			want = variants[base]
		if s.shader != want: s.shader = want
	m.water.set_shader_parameter("mirror_amt", v.mirror); m.water.set_shader_parameter("sky_lit", 1.0 if v.hdri > 0 else 0.0)

static func particle(texture: String, col: Color, add := false, billboard := true) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_texture = tex(texture); s.albedo_color = col
	s.vertex_color_use_as_albedo = true
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.disable_receive_shadows = true
	if add: s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		s.billboard_keep_scale = true
	return s

static func set_world(g: WorldGen) -> Array:
	var ht := ImageTexture.create_from_image(Image.create_from_data(g.N, g.N, false, Image.FORMAT_RF, g.h.to_byte_array()))
	var bt := ImageTexture.create_from_image(Image.create_from_data(g.N / 2, g.N / 2, false, Image.FORMAT_RGBA8, g.bio))
	var mi := Image.create_from_data(g.N / 2, g.N / 2, false, Image.FORMAT_R8, g.mask)
	mi.resize(g.N, g.N, Image.INTERPOLATE_BILINEAR)
	mi.convert(Image.FORMAT_RG8)
	var mt := ImageTexture.create_from_image(mi)
	for k: String in m:
		if m[k] is ShaderMaterial:
			m[k].set_shader_parameter("height_tex", ht)
			m[k].set_shader_parameter("bio_tex", bt)
			m[k].set_shader_parameter("mask_tex", mt)
	return [mi, mt]
