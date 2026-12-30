class_name Ui
extends RefCounted
## Fonts, colours and widget helpers.
const INK := Color(.93, .9, .82)
const DIM := Color(.93, .9, .82, .58)
const EMB := Color(1, .62, .24)
const BG := Color(.055, .07, .075, .93)
const LINE := Color(.93, .9, .82, .14)
static var body: Font = load("res://fonts/AlegreyaSans-Medium.ttf")
static var bold: Font = load("res://fonts/AlegreyaSans-Bold.ttf")
static var title: Font = load("res://fonts/Cinzel.ttf")
static var icons := {}

static func sb(c: Color, r := 4, border := Color.TRANSPARENT, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(r); s.set_content_margin_all(pad)
	if border.a > 0: s.border_color = border; s.set_border_width_all(1)
	return s

static var _theme: Theme
static func theme() -> Theme:
	if _theme: return _theme
	var t := Theme.new(); _theme = t; t.default_font = body; t.default_font_size = 20
	t.set_color("font_color", "Label", INK)
	for k: Array in [["normal", Color(1, 1, 1, .06)], ["hover", Color(1, .62, .24, .22)], ["pressed", Color(1, .62, .24, .4)], ["disabled", Color(1, 1, 1, .025)]]:
		t.set_stylebox(k[0], "Button", sb(k[1], 4, LINE if k[0] != "hover" else Color(1, .62, .24, .6), 9))
	t.set_stylebox("focus", "Button", sb(Color.TRANSPARENT, 4, EMB, 9))
	t.set_color("font_color", "Button", INK); t.set_color("font_hover_color", "Button", Color.WHITE); t.set_color("font_disabled_color", "Button", Color(1, 1, 1, .32)); t.set_font("font", "Button", bold)
	t.set_stylebox("panel", "PanelContainer", sb(BG, 6, LINE, 20))
	t.set_stylebox("panel", "TooltipPanel", sb(Color(.03, .04, .045, .97), 4, LINE, 10)); t.set_color("font_color", "TooltipLabel", INK); t.set_font_size("font_size", "TooltipLabel", 18)
	t.set_stylebox("slider", "HSlider", sb(Color(1, 1, 1, .14), 3, Color.TRANSPARENT, 3)); t.set_stylebox("grabber_area", "HSlider", sb(EMB, 3, Color.TRANSPARENT, 3)); t.set_stylebox("grabber_area_highlight", "HSlider", sb(EMB, 3, Color.TRANSPARENT, 3))
	t.set_stylebox("scroll", "VScrollBar", sb(Color(1, 1, 1, .04), 3, Color.TRANSPARENT, 4)); t.set_stylebox("grabber", "VScrollBar", sb(Color(1, 1, 1, .22), 3, Color.TRANSPARENT, 4)); t.set_stylebox("grabber_highlight", "VScrollBar", sb(EMB, 3, Color.TRANSPARENT, 4)); t.set_stylebox("grabber_pressed", "VScrollBar", sb(EMB, 3, Color.TRANSPARENT, 4))
	return t

static func label(text: String, size := 20, col := INK, f: Font = null) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	if f: l.add_theme_font_override("font", f)
	return l

static func button(text: String, cb: Callable, size := 20) -> Button:
	var b := Button.new(); b.text = text; b.add_theme_font_size_override("font_size", size); b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: Sfx.play("click", -8); cb.call())
	return b

static func icon(id: String) -> Texture2D: return icons.get(id)

## Renders each item to a small texture.
static func bake_icons(host: Node) -> void:
	if icons.size() or DisplayServer.get_name() == "headless": return
	var v := SubViewport.new(); v.size = Vector2i(112, 112); v.own_world_3d = true; v.transparent_bg = true; v.msaa_3d = Viewport.MSAA_4X; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; host.add_child(v)
	var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.cull_mask &= ~Mirror.VIEW; v.add_child(c); c.look_at_from_position(Vector3(1.2, 1.5, 2.2), Vector3.ZERO)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0, 0, 0, 0); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.75, .8, .9); e.ambient_light_energy = .9; c.environment = e
	var l := DirectionalLight3D.new(); l.rotation = Vector3(-.9, .5, 0); l.light_energy = 2.4; v.add_child(l)
	var m := MeshInstance3D.new(); v.add_child(m)
	for id: String in DB.ITEMS.keys() + DB.BUILDS.keys():
		m.mesh = ItemMesh.build(id, Mats.m.body) if DB.ITEMS.has(id) else StructMesh.build(id)
		m.set_instance_shader_parameter("flash", 0.0)
		var b := m.mesh.get_aabb(); var sz := b.size.length()
		m.rotation = Vector3.ZERO
		if id in ["revolver", "rifle", "shotgun", "spear", "spyglass", "arrow"]: m.rotation = Vector3(0, -1.05, .35) if id == "revolver" else Vector3(.55, -1.05, .0)
		elif id in ["hatchet", "axe", "pick", "ironpick", "torch", "bow"]: m.rotation = Vector3(0, 1.0, -.6)
		m.position = -(m.basis * b.get_center()); c.size = sz * .86
		c.far = 60; c.look_at_from_position(Vector3(.5, .6, 1.0) * (sz + 1), Vector3.ZERO)
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		if not is_instance_valid(v): return
		icons[id] = ImageTexture.create_from_image(v.get_texture().get_image())
	v.queue_free(); Events.inventory_changed.emit()
