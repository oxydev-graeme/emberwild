class_name MotionBlur
extends CompositorEffect
## Runs shaders/blur.glsl on the finished 3D image, before tone mapping and upscaling. Render thread only.
var amount := 0.0
var rd: RenderingDevice
var shader: RID
var pipe: RID
var samp: RID
var last_xf := Transform3D()
var last_proj := Vector2.ONE
var last_frame := -9

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true
	enabled = false

func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	shader = rd.shader_create_from_spirv((load("res://shaders/blur.glsl") as RDShaderFile).get_spirv())
	pipe = rd.compute_pipeline_create(shader)
	var s := RDSamplerState.new(); s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	samp = rd.sampler_create(s)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and rd:
		for r: RID in [shader, samp]: if r.is_valid(): rd.free_rid(r)

func _tex(t: RID, b: int) -> RDUniform:
	var u := RDUniform.new(); u.binding = b; u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.add_id(samp); u.add_id(t); return u

func _render_callback(_t: int, data: RenderData) -> void:
	if rd == null: _setup()
	var sb := data.get_render_scene_buffers() as RenderSceneBuffersRD; var sd := data.get_render_scene_data()
	if rd == null or sb == null or sd == null or not pipe.is_valid(): return
	var size := sb.get_internal_size()
	if size.x < 8 or size.y < 8: return
	var xf := sd.get_cam_transform(); var pr := sd.get_cam_projection(); var pj := Vector2(absf(pr.x.x), absf(pr.y.y))
	# after a pause, a teleport or a cut there is no real motion to show
	var cut := Engine.get_frames_drawn() - last_frame > 2 or xf.origin.distance_to(last_xf.origin) > 4.0
	var m := last_xf.basis.inverse() * xf.basis; var lp := last_proj
	last_xf = xf; last_proj = pj; last_frame = Engine.get_frames_drawn()
	if cut or amount <= 0.0: return
	var col := sb.get_color_layer(0); var vel := sb.get_velocity_layer(0)
	if not vel.is_valid(): return
	if not sb.has_texture("blur", "tmp"):
		sb.create_texture("blur", "tmp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	var tmp := sb.get_texture("blur", "tmp")
	for k in 2:
		var im := RDUniform.new(); im.binding = 2; im.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; im.add_id(tmp if k == 0 else col)
		var set_ := UniformSetCacheRD.get_cache(shader, 0, [_tex(col if k == 0 else tmp, 0), _tex(vel, 1), im])
		var pc := PackedFloat32Array([m.x.x, m.y.x, m.z.x, 0, m.x.y, m.y.y, m.z.y, 0, m.x.z, m.y.z, m.z.z, 0, pj.x, pj.y, lp.x, lp.y, size.x, size.y, amount, k]).to_byte_array()
		var cl := rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl, pipe); rd.compute_list_bind_uniform_set(cl, set_, 0)
		rd.compute_list_set_push_constant(cl, pc, pc.size())
		rd.compute_list_dispatch(cl, ceili(size.x / 8.0), ceili(size.y / 8.0), 1); rd.compute_list_end()
