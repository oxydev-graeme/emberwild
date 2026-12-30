class_name Atmosphere
extends Node3D
## Sun, moon, sky, fog, rain, snow, ambience and music.
var world: World
var env: Environment
var sky: ShaderMaterial
var sun: DirectionalLight3D
var rain: CPUParticles3D
var snow: CPUParticles3D
var motes: CPUParticles3D
var flash := 0.0
var next_bolt := 6.0
var temp := 15.0
var cold_here := 0.0
var danger := 0.0
var under := false
var sky_t := 0.0
var tm := 0.0
var sky_sun: DirectionalLight3D   # the same sun for the mirror camera, without shadows
var mirror: Mirror
var blur := MotionBlur.new()
var graded := {}
var sky_wait := 0.0

func _ready() -> void:
	sky = Mats.sm("sky", {sky_tex = load("res://art/sky.hdr")})
	var s := Sky.new(); s.sky_material = sky; s.radiance_size = Sky.RADIANCE_SIZE_128; s.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .04; env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.volumetric_fog_length = 110; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_anisotropy = .55; env.volumetric_fog_ambient_inject = .12; env.volumetric_fog_sky_affect = .35
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	if RenderingServer.get_rendering_device(): var co := Compositor.new(); co.compositor_effects = [blur]; we.compositor = co
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 130; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = .08; sun.directional_shadow_split_2 = .22; sun.directional_shadow_split_3 = .5; sun.directional_shadow_blend_splits = false
	sun.shadow_bias = .05; sun.shadow_normal_bias = 1.6; sun.directional_shadow_fade_start = .85; add_child(sun)
	sun.layers = Mirror.MAIN; sky_sun = DirectionalLight3D.new(); sky_sun.layers = Mirror.VIEW; add_child(sky_sun)
	mirror = Mirror.new(); mirror.world = world; mirror.src = env; add_child(mirror); Mats.m.water.set_shader_parameter("mirror_tex", mirror.get_texture())
	rain = _fall(700, 1.1, Vector3(1.2, -22, .6), Vector2(.02, .75), Mats.particle("soft", Color(.75, .82, .92, .4), false, false), 1)
	snow = _fall(1100, 6.0, Vector3(.9, -2.3, .5), Vector2(.075, .075), Mats.particle("soft", Color(1, 1, 1, .9)), 0)
	motes = CPUParticles3D.new(); motes.amount = 60; motes.lifetime = 7; motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; motes.emission_box_extents = Vector3(18, 3, 18); motes.gravity = Vector3.ZERO; motes.initial_velocity_min = .2; motes.initial_velocity_max = .7; motes.spread = 180
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(.3, Color.WHITE); g.add_point(.7, Color.WHITE); motes.color_ramp = g
	var q := QuadMesh.new(); q.size = Vector2(.07, .07); q.material = Mats.particle("soft", Color(.8, 1, .35), true); motes.mesh = q; add_child(motes)
	Settings.changed.connect(quality); quality()

func quality() -> void:
	var q: int = Settings.v.quality
	var v: Dictionary = Settings.v
	env.ssao_enabled = v.ao > 0; env.ssao_intensity = 1.7 * v.ao; env.ssao_radius = v.ao_radius; env.ssao_light_affect = .12; env.ssao_ao_channel_affect = .5
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM][q], true, .5, 1 if q < 2 else 2, 50, 200)
	RenderingServer.sub_surface_scattering_set_quality([RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW, RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM][q])
	RenderingServer.environment_set_volumetric_fog_volume_size([48, 64, 96][q], [48, 64, 64][q])
	env.volumetric_fog_enabled = v.vol > 0
	mirror.detail = v.mirror_res if v.mirror > 0 else 0.0
	blur.amount = v.blur; blur.enabled = v.blur > 0
	env.tonemap_exposure = v.exposure
	var g := {}
	for k: String in Settings.GRADE: if k != "exposure": g[k] = v[k]
	if g != graded: graded = g; env.adjustment_color_correction = Grade.lut(g)
	Mats.quality(); _sky_light(); _mist(); sky_wait = 0
	sun.directional_shadow_max_distance = [70.0, 120.0, 180.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
	if world.grass.size(): world.apply_quality()

## The HDR sky lights the island and shows in shiny things. Off, or underground, falls back to one flat colour.
func _sky_light() -> void:
	var on: bool = Settings.v.hdri > 0 and not under
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if on else Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = lerpf(.12, .7, smoothstep(-.1, .3, Clock.sun_height()))   # a real night sky is too dark to play by
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if on else Environment.REFLECTION_SOURCE_DISABLED
	sky.set_shader_parameter("hdri", Settings.v.hdri)

func _mist() -> void:
	var k: float = Settings.v.vol; var low := smoothstep(.55, .0, absf(Clock.sun_height()))
	if under: env.volumetric_fog_density = .022 * k; env.volumetric_fog_albedo = Color(.8, .85, .95); return
	env.volumetric_fog_albedo = Color(.94, .96, 1)
	env.volumetric_fog_density = k * (.0032 + low * .0042 + Clock.fog * .02 + Clock.rain * .004)
	sun.light_volumetric_fog_energy = 1.0 + low * .7

func _fall(n: int, life: float, vel: Vector3, size: Vector2, mat: Material, align: int) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.amount = n; p.lifetime = life; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; p.emission_box_extents = Vector3(17, 5, 17)
	p.direction = vel.normalized(); p.initial_velocity_min = vel.length() * .85; p.initial_velocity_max = vel.length() * 1.15; p.gravity = Vector3.ZERO; p.spread = 2 if align else 14
	p.local_coords = false; p.preprocess = life
	if align: p.particle_flag_align_y = true
	var q := QuadMesh.new(); q.size = size; q.material = mat
	if align: (mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	p.mesh = q; p.emitting = false; add_child(p); return p

func set_under(u: bool) -> void:
	under = u; sun.visible = not u
	env.background_mode = Environment.BG_COLOR if u else Environment.BG_SKY
	env.background_color = Color.BLACK
	_sky_light(); _mist()

func smp(c: Array, x: float) -> Color:
	x = clampf(x, 0, 1) * (c.size() - 1); var i := mini(int(x), c.size() - 2)
	return (c[i] as Color).lerp(c[i + 1], x - i)

func _process(dt: float) -> void:
	tm += dt
	var pp := Game.player.global_position if Game.player else Vector3.ZERO
	var gp := Game.surface if under else pp
	var b := world.gen.bw(gp.x, gp.z)
	var sh := Clock.sun_height(); var night := Clock.night(); var cl := Clock.cloud
	var red := 1.0 if Clock.is_red_moon() else 0.0
	temp = Clock.season_temp() + sh * 5.0 - b.g * 11.0 - b.a * 7.0 + b.b * 11.0 * (1.0 if sh > 0 else -.6) - maxf(0, gp.y - 25.0) * .11 - Clock.rain * 4.0 - Clock.storm * 2.0
	cold_here = clampf((2.5 - temp) / 3.0, 0, 1)
	if under:
		env.ambient_light_color = Color(.38, .42, .55); env.ambient_light_energy = .27
		env.fog_light_color = Color(.02, .022, .03); env.fog_density = .035; env.fog_light_energy = 1
		rain.emitting = false; snow.emitting = false; motes.emitting = false
		_audio(dt, b, 1.0, true); return
	# palette, by sun height
	var x := (sh + .3) / 1.0
	var top := smp([Color(.006, .011, .032), Color(.03, .055, .15), Color(.1, .2, .42), Color(.11, .28, .6), Color(.1, .3, .68), Color(.1, .3, .7)], x)
	var hor := smp([Color(.018, .028, .058), Color(.2, .15, .2), Color(.82, .47, .27), Color(.7, .68, .64), Color(.6, .72, .82), Color(.58, .73, .86)], x)
	var sc := smp([Color(.5, .2, .1), Color(1, .36, .12), Color(1, .55, .25), Color(1, .82, .6), Color(1, .94, .82), Color(1, .96, .88)], x)
	var grey := Color(.36, .39, .43) * clampf(sh * 1.6 + .22, .03, 1.0)
	top = top.lerp(grey * .75, cl * .8); hor = hor.lerp(grey * 1.15, cl * .75)
	hor = hor.lerp(Color(.78, .52, .32) * maxf(sh + .2, .05), b.b * .35 * (1 - night))
	if red > 0: top = top.lerp(Color(.07, .008, .012), night); hor = hor.lerp(Color(.17, .025, .02), night)
	var L := Clock.daylen(); var ang := (Clock.hour - Clock.sunrise()) / L * PI
	var sd := Vector3(cos(ang), sin(ang) * .85, sin(ang) * .5 + .12).normalized()
	var na := fposmod(Clock.hour - Clock.sunset(), 24.0) / (24.0 - L) * PI
	var md := Vector3(cos(na), sin(na) * .8 + .06, -sin(na) * .55 + .1).normalized()
	flash = maxf(0.0, flash - dt * 4.0)
	top += Color(.5, .55, .7) * flash; hor += Color(.5, .55, .7) * flash
	# the panorama was baked with the sun at azimuth 0, so the clouds drift round with it
	var turn := atan2(sd.z, sd.x) if Clock.sun_height() > 0 or na <= 0 or na >= PI else lerpf(PI - .12, TAU + .12, na / PI)
	sky_wait -= dt
	if sky_wait <= 0.0 or flash > 0.0: sky_wait = .1; for k: Array in [["turn", turn], ["sun_dir", sd], ["moon_dir", md], ["top", Vector3(top.r, top.g, top.b)], ["hor", Vector3(hor.r, hor.g, hor.b)], ["sun_col", Vector3(sc.r, sc.g, sc.b)], ["night", night], ["cloud", cl], ["red", red], ["aurora", Clock.snow_cover * (1 - cl) + b.g * .7 * (1 - cl)], ["t", tm]]: sky.set_shader_parameter(k[0], k[1])
	var day := sh > -.06
	var ld := sd if day else md
	if absf(ld.y) < .05: ld.y = .05; ld = ld.normalized()
	sun.look_at_from_position(Vector3.ZERO, -ld, Vector3.RIGHT if absf(ld.y) > .98 else Vector3.UP)
	if day: sun.light_color = sc; sun.light_energy = 2.5 * smoothstep(-.06, .22, sh) * (1.0 - cl * .78)
	else: sun.light_color = Color(.5, .64, 1).lerp(Color(1, .22, .13), red); sun.light_energy = .7 * smoothstep(.0, .25, md.y) * smoothstep(-.06, -.2, sh) * (1.0 - cl * .7)
	sky_sun.global_basis = sun.global_basis; sky_sun.light_color = sun.light_color; sky_sun.light_energy = sun.light_energy; sky_sun.visible = sun.visible
	_mist()
	var amb := hor.lerp(top, .45)
	env.ambient_light_color = Color(amb.r, amb.g, amb.b).lerp(Color(.92, .97, 1.1) * maxf(amb.get_luminance(), .1), .68)
	env.ambient_light_energy = lerpf(1.35, 3.4, smoothstep(.25, -.12, sh)) * (1.0 - red * .25) + flash * 2.0
	if Settings.v.hdri > 0:
		_sky_light(); env.ambient_light_energy *= Settings.v.hdri * lerpf(1.25, 1.0, smoothstep(-.1, .3, sh))
	env.fog_light_color = hor; env.fog_light_energy = 1.0
	RenderingServer.global_shader_parameter_set("g_fog", Vector3(hor.r, hor.g, hor.b))
	env.fog_density = .00055 + Clock.fog * .0125 + Clock.rain * .0022 + b.r * .0022 + night * .0006 + cold_here * Clock.rain * .006
	env.fog_sun_scatter = .22 * (1 - cl) * (1 - night)
	# precipitation
	var cam := get_viewport().get_camera_3d(); var cp := cam.global_position if cam else pp
	var wetb := Clock.rain * (1.0 - b.b * .6)
	rain.position = cp + Vector3(0, 9, 0); snow.position = cp + Vector3(0, 6, 0)
	rain.emitting = wetb > .12 and cold_here < .6 and not Game.sheltered; snow.emitting = (wetb > .12 and cold_here >= .6 or cold_here > .5 and Clock.cloud > .5) and not Game.sheltered
	motes.position = cp; motes.emitting = night > .6 and temp > 8 and b.g + b.b < .4 and Clock.rain < .1
	if Clock.storm > .5:
		next_bolt -= dt
		if next_bolt < 0:
			next_bolt = randf_range(5, 16); flash = 1.0
			get_tree().create_timer(randf_range(.4, 2.5)).timeout.connect(func() -> void: Sfx.play("thunder", randf_range(-8, 0), 1, .2))
	_audio(dt, b, night, false)

func _audio(dt: float, b: Color, night: float, u: bool) -> void:
	if not Game.playing: return
	var pp := Game.player.global_position
	var sea := 0.0
	if not u: sea = smoothstep(.75, .25, world.gen.imask(pp.x, pp.z)) * smoothstep(25, 4, pp.y)
	var ins := .45 if Game.sheltered else 1.0; var calm := (1 - Clock.rain) * (1.0 - Clock.snow_cover * .8)
	Sfx.amb("wind", 0.0 if u else (.12 + Clock.wind * .5 + b.a * .25 + smoothstep(50, 110, pp.y) * .3) * ins, dt)
	Sfx.amb("rain", 0.0 if u or cold_here > .6 else Clock.rain * .8 * ins, dt)
	Sfx.amb("waves", sea * .7, dt)
	Sfx.amb("birds", 0.0 if u else (1 - night) * calm * (1 - b.b * .8) * (1 - b.a * .6) * .55 * ins, dt)
	Sfx.amb("night", 0.0 if u else night * calm * (1 - b.g) * .5 * ins, dt)
	Sfx.amb("cave", .7 if u else 0.0, dt)
	var f := world.near_fire(pp)
	Sfx.amb("fire", clampf(f, 0, 1) * .8, dt)
	danger = maxf(0.0, danger - dt * .15)
	if Game.hearth == 1 or danger > .5: Sfx.set_music("music_fight")
	elif u: Sfx.set_music("music_deep")
	elif danger < .05: Sfx.set_music("music_night" if night > .5 else "music_day")
