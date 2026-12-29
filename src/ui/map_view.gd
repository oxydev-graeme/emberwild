class_name MapView
extends Control
## The island map, uncovered as you walk. Right click to drop a marker.
var world: World
var base: Texture2D
var fog_img: Image
var fog_tex: ImageTexture
var rect: ColorRect
var tex: TextureRect
var travel := false
var zoom := 1.0
var pan := Vector2.ZERO
var hover := {}
var over: Control

static func render(g: WorldGen) -> Image:
	var n := 512; var rows: Array = []; rows.resize(n)
	var job := func(z: int) -> void:
		var b := PackedByteArray(); b.resize(n * 3); var wz := (z + .5) * 5.0 - 1280
		for x in n:
			var wx := (x + .5) * 5.0 - 1280; var y := g.height(wx, wz); var c: Color
			if y < 0: c = Color(.2, .36, .42).lerp(Color(.11, .2, .27), clampf(-y / 9, 0, 1))
			else:
				var w := g.bw(wx, wz); var gr := 1 - w.r - w.g - w.b - w.a
				c = Color(.42, .5, .28) * gr + Color(.35, .37, .27) * w.r + Color(.68, .74, .74) * w.g + Color(.72, .47, .31) * w.b + Color(.55, .54, .49) * w.a
				if y < 2.2: c = c.lerp(Color(.78, .69, .5), .6)
				if w.a > .4 and y > 85: c = Color(.9, .92, .94)
				var s := (g.height(wx - 5, wz - 5) - g.height(wx + 5, wz + 5)) * .06
				c = c * clampf(1.0 - s, .55, 1.4)
				if fmod(y, 12.0) < .9: c = c.darkened(.16)
				if gr > .5 and g.n_wood.get_noise_2d(wx, wz) > .1 or w.g > .5 and g.n_wood.get_noise_2d(wx, wz) > .05: c = c.darkened(.13)
			b[x * 3] = int(clampf(c.r, 0, 1) * 255); b[x * 3 + 1] = int(clampf(c.g, 0, 1) * 255); b[x * 3 + 2] = int(clampf(c.b, 0, 1) * 255)
		rows[z] = b
	var t := WorkerThreadPool.add_group_task(job, n, -1, true); WorkerThreadPool.wait_for_group_task_completion(t)
	var all := PackedByteArray()
	for r: PackedByteArray in rows: all.append_array(r)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGB8, all)

func _ready() -> void:
	clip_contents = true; custom_minimum_size = Vector2(700, 640)
	tex = TextureRect.new(); tex.texture = base; tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex.mouse_filter = MOUSE_FILTER_IGNORE; add_child(tex)
	fog_img = Image.create_from_data(Game.EX, Game.EX, false, Image.FORMAT_R8, Game.explored); fog_tex = ImageTexture.create_from_image(fog_img)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/map.gdshader"); m.set_shader_parameter("fog_tex", fog_tex); m.set_shader_parameter("noise_tex", Mats.tex("noise")); tex.material = m
	over = Control.new(); over.set_anchors_and_offsets_preset(PRESET_FULL_RECT); over.mouse_filter = MOUSE_FILTER_IGNORE; add_child(over); over.draw.connect(_over)

func side() -> float: return minf(size.x, size.y) * zoom
func origin() -> Vector2: return size * .5 - Vector2.ONE * side() * .5 + pan
func to_map(p: Vector3) -> Vector2: return origin() + (Vector2(p.x, p.z) + Vector2.ONE * 1280) / 2560.0 * side()

func _process(_dt: float) -> void:
	if not is_visible_in_tree(): return
	if Game.explored_dirty: Game.explored_dirty = false; fog_img.set_data(Game.EX, Game.EX, false, Image.FORMAT_R8, Game.explored); fog_tex.update(fog_img)
	tex.position = origin(); tex.size = Vector2.ONE * side(); over.queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var z0 := zoom; zoom = clampf(zoom * (1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1 / 1.2), 1, 5); var m: Vector2 = e.position - size * .5; pan = m - (m - pan) * (zoom / z0); if zoom <= 1.01: pan = Vector2.ZERO
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			var w: Vector2 = (e.position - origin()) / side() * 2560 - Vector2.ONE * 1280
			for k in Game.marks:
				if to_map(k.pos).distance_to(e.position) < 14: Game.marks.erase(k); return
			if Game.marks.size() < 12: Game.marks.append({pos = Vector3(w.x, 0, w.y)}); Sfx.play("click")
		elif e.button_index == MOUSE_BUTTON_LEFT and travel and hover.get("kind", "") == "beacon" and Game.beacons[hover.idx]:
			var p := hover; travel = false; Events.open_panel.emit("close"); Events.open_panel.emit("fade"); await get_tree().create_timer(.5).timeout
			Game.player.teleport(p.pos + Vector3(sin(p.yaw), .3, cos(p.yaw)) * Vector3(5.5, 1, 5.5) + Vector3(0, .6, 0), p.yaw); Clock.advance(1.0)
	elif e is InputEventMouseMotion:
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT: pan += e.relative
		hover = {}
		for p in world.gen.pois:
			if shown(p) and to_map(p.pos).distance_to(e.position) < 13: hover = p

func shown(p: Dictionary) -> bool: return Game.poi_known(p) or Game.tut.has("s%d" % p.id)

func _over() -> void:
	var f := Ui.bold
	for p in world.gen.pois:
		if not shown(p): continue
		var q := to_map(p.pos); var c := Hud.poi_color(p.kind); var ok := Game.found.has(p.id)
		if p.kind == "cache":
			if Game.looted.has("p%d_0" % p.id): continue
			over.draw_line(q - Vector2(7, 7), q + Vector2(7, 7), c, 3, true); over.draw_line(q - Vector2(7, -7), q + Vector2(7, -7), c, 3, true); continue
		var r := 8.0 if p.kind in ["beacon", "hearth"] else 5.0; var pts := PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0)])
		over.draw_circle(q, r + 3, Color(0, 0, 0, .5))
		if ok: over.draw_colored_polygon(pts, c)
		else: pts.append(pts[0]); over.draw_polyline(pts, c, 1.6, true)
		if p.kind == "beacon" and Game.beacons[p.idx]: over.draw_arc(q, r + 5 + sin(Time.get_ticks_msec() * .004) * 2, 0, TAU, 24, Ui.EMB, 2, true)
	for m in Game.marks: var q := to_map(m.pos); over.draw_line(q, q - Vector2(0, 16), Color(.95, .9, .3), 2); over.draw_circle(q - Vector2(0, 16), 5, Color(.95, .9, .3))
	for m in Game.bags: over.draw_circle(to_map(m.pos), 5, Color(.9, .5, .9))
	if Game.home != Vector3.INF: var q := to_map(Game.home); over.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(8, 6), q + Vector2(-8, 6)]), Color(.5, .95, .5))
	var pp := to_map(Game.surface if Game.under >= 0 else Game.player.global_position); var fw := Vector2(0, -1).rotated(-Game.player.rotation.y); var sd := fw.orthogonal()
	over.draw_circle(pp, 9, Color(0, 0, 0, .55)); over.draw_colored_polygon(PackedVector2Array([pp + fw * 11, pp - fw * 7 + sd * 7, pp - fw * 3, pp - fw * 7 - sd * 7]), Color.WHITE)
	if hover: var q := to_map(hover.pos) + Vector2(14, -10); var s: String = hover.name + ("" if Game.found.has(hover.id) else "  (not visited)"); var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x; over.draw_rect(Rect2(q - Vector2(6, 19), Vector2(w + 12, 27)), Color(0, 0, 0, .8)); over.draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Ui.INK)
