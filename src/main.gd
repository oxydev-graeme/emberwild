extends Node3D
## Boot, title, loading and the glue between them. Also handles --shot and --test runs.
var world: World
var ui: CanvasLayer
var hud: Hud
var panels: Panels
var title: Control
var load_ui: Control
var load_bar: ProgressBar
var load_lbl: Label
var orbit := 0.0
var cam: Camera3D
var map_img: Image
var prog := 0.0
var prog_t := "Waking the island"
var auto := 0.0
var con: LineEdit
var is_loaded_save := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	ui = CanvasLayer.new(); add_child(ui); Mats.init()
	Events.victory.connect(func() -> void: get_tree().create_timer(5).timeout.connect(func() -> void: panels.win()))
	Events.new_day.connect(func(_d: int) -> void: if world: world.regrow())
	var sd := randi() % 999999
	var d := Game.load_data() if Game.has_save() and not Game.arg_tool else {}
	if Game.arg.has("seed"): sd = int(Game.arg.seed)
	if d: Game.apply_data(d); is_loaded_save = true
	else: Game.reset(sd)
	await make_world()
	if Game.arg.has("title"):
		show_title(); await get_tree().create_timer(2).timeout; await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(Game.arg.shot); get_tree().quit(); return
	if Game.arg_tool or Game.arg.has("play"):
		play()
		if Game.arg.has("shot"): _shot()
		elif Game.arg.has("test"): add_child((load("res://tests/smoke.gd") as GDScript).new())
	else: show_title()
	Ui.bake_icons(self)

func make_world() -> void:
	_loading(true)
	Game.playing = false; Clock.running = false; Game.world = null
	if world: world.queue_free(); world = null; await get_tree().process_frame
	if hud: hud.queue_free(); hud = null
	if panels: panels.queue_free(); panels = null
	var g := WorldGen.new(); g.setup(Game.world_seed)
	var th := Thread.new()
	th.start(func() -> void: g.generate(func(p: float, t: String) -> void: prog = p; prog_t = t); prog = .92; prog_t = "Drawing the map"; map_img = MapView.render(g))
	while th.is_alive(): await get_tree().process_frame
	th.wait_to_finish()
	prog = .96; prog_t = "Lighting the sky"; await get_tree().process_frame; await get_tree().process_frame
	world = World.new(); add_child(world); move_child(world, 0); world.process_mode = PROCESS_MODE_PAUSABLE; Game.world = world; Game.player = null
	world.setup(g)
	cam = Camera3D.new(); cam.far = 3200; cam.fov = 60; cam.cull_mask &= ~Mirror.VIEW; world.add_child(cam); cam.make_current()
	var s := g.spawn; orbit = 0; _orbit(0)
	world.last_cell = Vector2i(999, 999); world.stream(s, 400)
	Clock.push(); await get_tree().process_frame; await get_tree().process_frame
	_loading(false)

func _loading(on: bool) -> void:
	if load_ui: load_ui.queue_free(); load_ui = null
	if not on: return
	load_ui = ColorRect.new(); load_ui.theme = Ui.theme(); (load_ui as ColorRect).color = Color(.035, .05, .055); load_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(load_ui)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER); v.grow_horizontal = Control.GROW_DIRECTION_BOTH; v.custom_minimum_size.x = 420; load_ui.add_child(v)
	var t := Ui.label("EMBERWILD", 54, Ui.INK, Ui.title); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	load_bar = ProgressBar.new(); load_bar.max_value = 1; load_bar.show_percentage = false; load_bar.custom_minimum_size.y = 4; load_bar.add_theme_stylebox_override("background", Ui.sb(Color(1, 1, 1, .1), 2, Color.TRANSPARENT, 2)); load_bar.add_theme_stylebox_override("fill", Ui.sb(Ui.EMB, 2, Color.TRANSPARENT, 2)); v.add_child(load_bar)
	load_lbl = Ui.label("", 19, Ui.DIM); load_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(load_lbl)

func _orbit(dt: float) -> void:
	orbit += dt * .018
	var s := world.gen.spawn; var inl := -Vector2(s.x, s.z).normalized(); var c := s + Vector3(inl.x, 0, inl.y) * 120
	var a := atan2(inl.y, inl.x) + PI + sin(orbit) * .8; var p := c + Vector3(cos(a), 0, sin(a)) * 150; p.y = maxf(world.gen.height(p.x, p.z), 0) + 16
	var tg := c + Vector3(inl.x, 0, inl.y) * 120; tg.y = 24; cam.look_at_from_position(p, tg)

func show_title() -> void:
	Sfx.set_music("music_title"); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; get_tree().paused = false
	if title: title.queue_free()
	title = Control.new(); title.theme = Ui.theme(); title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); ui.add_child(title)
	var g := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(.02, .03, .04, .88)); gr.set_color(1, Color(.02, .03, .04, 0)); gt.gradient = gr; g.texture = gt; g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); g.anchor_right = .62; g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; title.add_child(g)
	var v := VBoxContainer.new(); v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT); v.grow_vertical = Control.GROW_DIRECTION_BOTH; v.position.x = 110; v.offset_left = 110; v.custom_minimum_size.x = 330; v.add_theme_constant_override("separation", 12); title.add_child(v)
	v.add_child(Ui.label("Emberwild", 86, Ui.INK, Ui.title)); v.add_child(Ui.label("Five dead beacons. One unmapped island.", 24, Ui.DIM)); var sp := Control.new(); sp.custom_minimum_size.y = 26; v.add_child(sp)
	if is_loaded_save: v.add_child(_tb("Continue   day %d" % Clock.day, play))
	v.add_child(_tb("New island", new_game if not is_loaded_save else confirm_new)); v.add_child(_tb("Settings", func() -> void: _title_settings())); v.add_child(_tb("Quit", func() -> void: get_tree().quit()))
	var vl := Ui.label("v" + str(ProjectSettings.get_setting("application/config/version")), 16, Ui.DIM); vl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20); title.add_child(vl)

func _tb(t: String, cb: Callable) -> Button:
	var b := Ui.button(t, cb, 25); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(330, 54); return b

func _title_settings() -> void:
	title.visible = false; _ensure_ui(); panels.settings(func() -> void: panels.close(); title.visible = true)

func confirm_new() -> void:
	_ensure_ui(); title.visible = false
	var v := panels.modal("settings", 480); v.add_child(Ui.label("Start again?", 30, Ui.INK, Ui.title)); var l := Ui.label("Your current island will be overwritten the next time the game saves.", 20, Ui.DIM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	v.add_child(Ui.button("New island", func() -> void: panels.close(); new_game())); v.add_child(Ui.button("Keep this one", func() -> void: panels.close(); title.visible = true))

func new_game() -> void:
	if is_loaded_save or Clock.day > 1 or Game.found.size():
		title.queue_free(); title = null; is_loaded_save = false; Game.reset(randi() % 999999); await make_world()
	play()

func _ensure_ui() -> void:
	if hud: return
	hud = Hud.new(); hud.name = "Hud"; hud.world = world; ui.add_child(hud)
	panels = Panels.new(); panels.world = world; panels.map_tex = ImageTexture.create_from_image(map_img); ui.add_child(panels); panels.quit_to_title.connect(leave)

func play() -> void:
	if title: title.queue_free(); title = null
	_ensure_ui()
	var p := Player.new(); p.world = world; world.add_child(p); Game.player = p; p.add_to_group("player")
	var pos := world.gen.spawn + Vector3(0, .4, 0); var yaw := atan2(pos.x, pos.z)
	if is_loaded_save:
		var d := Game.load_data(); pos = d.pos + Vector3(0, .2, 0); yaw = d.yaw
	p.teleport(pos, yaw); cam.queue_free(); p.cam.make_current()
	Game.ui_open = false; Game.playing = true; Clock.running = true; world.apply_quality()
	if not Game.arg_tool: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not is_loaded_save and not Game.arg_tool: Events.banner.emit("Emberwild", "You wash ashore beside what is left of the boat", "discover")

func leave() -> void:
	is_loaded_save = Game.has_save(); get_tree().paused = false; Game.ui_open = false
	var d := Game.load_data()
	if d: Game.apply_data(d)
	await make_world(); show_title()

func _process(dt: float) -> void:
	if load_ui: load_bar.value = prog; load_lbl.text = prog_t
	if world and not Game.playing and is_instance_valid(cam) and not load_ui: _orbit(dt); world.stream(world.gen.spawn, 2)
	if Game.playing and not get_tree().paused:
		auto += dt
		if auto > 150 and Game.under < 0 and Game.hearth != 1 and Game.hp > 0: auto = 0; Game.save_game()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST and Game.playing: Game.save_game()
	elif w == NOTIFICATION_APPLICATION_FOCUS_OUT and Game.playing and panels and panels.tab == "" and not Game.arg_tool and Game.hp > 0: panels.pause()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and Game.playing:
		if e.physical_keycode == KEY_QUOTELEFT: _console(); get_viewport().set_input_as_handled()
		elif e.physical_keycode == KEY_F11: Settings.set_v("fullscreen", not Settings.v.fullscreen)

func _console() -> void:
	if con: con.queue_free(); con = null; panels.close(); return
	con = LineEdit.new(); con.placeholder_text = "help"; con.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); ui.add_child(con); con.grab_focus(); Game.ui_open = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	con.text_submitted.connect(func(t: String) -> void: cmd(t); con.queue_free(); con = null; panels.close())

## Debug commands: tp kind [n] | give id [n] | hour h | day d | weather w | god | spawn kind | light | reveal | kill
func cmd(t: String) -> void:
	var a := t.strip_edges().split(" ", false); var P := Game.player
	if a.is_empty(): return
	match a[0]:
		"tp":
			var k := int(a[2]) if a.size() > 2 else 0
			for p in world.gen.pois:
				if p.kind == a[1]:
					if k == 0:
						var o: Vector3 = Vector3(sin(p.yaw), 0, cos(p.yaw)) * (float(a[3]) if a.size() > 3 else p.clear + 3.0); var q: Vector3 = p.pos + o; q.y = world.gen.height(q.x, q.z) + .3; P.teleport(q, p.yaw); break
					k -= 1
		"biome": var q := world.gen.anchors[0 if a[1] == "4" else int(a[1]) + 1]; P.teleport(Vector3(q.x, maxf(world.gen.height(q.x, q.y), 0) + .4, q.y), P.rotation.y)
		"at": P.teleport(Vector3(float(a[1]), world.gen.height(float(a[1]), float(a[2])) + .4, float(a[2])), P.rotation.y)
		"shore":   # a lake shore facing the water, or the sea with "shore sea"
			var sea := a.size() > 1; var left := int(a[-1]) if a[-1].is_valid_int() else 0
			for i in 60000:
				var r := sqrt(i) * 5.0; var q := Vector2(cos(i * 2.39996), sin(i * 2.39996)) * r; var hh := world.gen.height(q.x, q.y)
				if hh < .5 or hh > 1.4: continue
				for k in 8:
					var d := Vector2.from_angle(k * TAU / 8); var ok := true
					for m in range(14, 50, 6): ok = ok and world.gen.height(q.x + d.x * m, q.y + d.y * m) < -.4
					if ok and world.gen.is_fresh(q.x + d.x * 20, q.y + d.y * 20) != sea:
						left -= 1
						if left < 0: P.teleport(Vector3(q.x, hh + .3, q.y), atan2(-d.x, -d.y)); print("SHOT at %.1f %.1f;look %.1f" % [q.x, q.y, rad_to_deg(atan2(-d.x, -d.y))]); return
						break
		"look": P.rotation.y = deg_to_rad(float(a[1])); P.pitch = deg_to_rad(float(a[2]) if a.size() > 2 else 0.0)
		"spin": create_tween().tween_property(P, "rotation:y", P.rotation.y + deg_to_rad(float(a[1])) * 30.0, 30.0)   # degrees a second
		"up": P.global_position.y += float(a[1])
		"give": Game.give(a[1], int(a[2]) if a.size() > 2 else 1)
		"hold": for i in Game.SLOTS: if Game.slots[i] and Game.slots[i].id == a[1]: var x: Variant = Game.slots[i]; Game.slots[i] = Game.slots[0]; Game.slots[0] = x; Game.sel = 0; Events.inventory_changed.emit(); break
		"hour": Clock.hour = float(a[1])
		"day": Clock.day = int(a[1]); Clock.snap_smooth()
		"weather": Clock.weather = a[1]; Clock.weather_left = 12; Clock.snap_smooth()
		"god": Game.god = not Game.god
		"spawn": var q := P.global_position - P.global_basis.z * (float(a[2]) if a.size() > 2 else 7.0); q.y = (world.gen.height(q.x, q.z) if Game.under < 0 else q.y) + .4; world.spawner.spawn(a[1], q)
		"reveal": Game.reveal(Vector3.ZERO, 2000); for p in world.gen.pois: Game.found[p.id] = true
		"light": for p in world.gen.pois: if p.kind == "beacon": Game.beacons[p.idx] = true; world.light_beacon(p)
		"siege": world.spawner.start_siege()
		"kill": for c in world.spawner.list(): c.hit(99999, c.eye(), P.global_position)
		"enter": for p in world.gen.pois: if p.kind == a[1]: world.enter(p); break
		"build": var q := P.global_position - P.global_basis.z * float(a[2]) + P.global_basis.x * (float(a[3]) if a.size() > 3 else 0.0); q.y = world.gen.height(q.x, q.z) + (.3 if a[1] == "floor" else 0.0) + (float(a[4]) if a.size() > 4 else 0.0); world.place(a[1], q, P.rotation.y)
		"open": Events.open_panel.emit(a[1])
		"gfx": Settings.set_v(a[1], float(a[2]))
		"graphics": panels.graphics(panels.pause, int(a[1]) if a.size() > 1 else 0)
		"aim": Input.action_press("aim")
		"glide": P.gliding = true; P.velocity = -P.global_basis.z * 14
		"clean": Game.tut.hint = 99
		_: Events.notice.emit("tp give hour day weather god spawn light reveal siege kill", "")

## --shot=path --cmd="a;b;c" [--wait=s]
func _shot() -> void:
	for c: String in str(Game.arg.get("cmd", "clean")).split(";"): cmd(c)
	Game.tut.hint = 99
	if not Game.arg.has("banner"): hud.banners.clear()
	world.last_cell = Vector2i(999, 999); world.stream(Game.player.global_position, 400)
	await get_tree().create_timer(float(Game.arg.get("wait", "1.5"))).timeout
	if Game.arg.has("then"): for c: String in str(Game.arg.then).split(";"): cmd(c); await get_tree().create_timer(.4).timeout
	if Game.arg.has("nohud"): hud.visible = false
	if Game.arg.has("fly"):   # frame pacing while crossing the island at glider speed
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var fr: Array[float] = []; var P := Game.player; Game.god = true
		for i in 900:
			var a := Time.get_ticks_usec(); await get_tree().process_frame; fr.append((Time.get_ticks_usec() - a) / 1000.0)
			var q := P.global_position + Vector3(-signf(world.gen.spawn.x), 0, -signf(world.gen.spawn.z)).normalized() * 20.0 * fr[-1] / 1000.0; q.y = maxf(world.gen.height(q.x, q.z), 0) + 12; P.global_position = q; P.velocity = Vector3.ZERO
		fr = fr.slice(60); fr.sort(); print("SHOT FLY median %.1f  p99 %.1f  max %.1f ms" % [fr[fr.size() / 2], fr[int(fr.size() * .99)], fr[-1]])
	if Game.arg.has("bench"):   # frame time with each graphics slider turned off in turn
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Game.god = true
		var runs := [["all on", ""]]
		for sec: String in Settings.GFX: for g: Array in Settings.GFX[sec]: if g[5] and g[2] == 0.0 and Settings.v[g[0]] > 0: runs.append(["no " + g[1], g[0]])
		runs.append(["all on again", ""]); runs.append(["all off", "*"])
		for r: Array in runs:
			var was: Dictionary = Settings.v.duplicate()
			for x: Array in runs: if x[1] in Settings.v and (r[1] == "*" or r[1] == x[1]): Settings.v[x[1]] = 0.0
			Settings.changed.emit(); await get_tree().create_timer(.5).timeout
			var ms: Array[float] = []
			for i in 140: var t0 := Time.get_ticks_usec(); await get_tree().process_frame; ms.append((Time.get_ticks_usec() - t0) / 1000.0)
			ms.sort(); print("SHOT BENCH %-26s %.1f ms" % [r[0], ms[70]]); Settings.v = was
		Settings.changed.emit()
	if Game.arg.has("perf"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); await get_tree().create_timer(.5).timeout
		var t0 := Time.get_ticks_usec(); for i in 150: await get_tree().process_frame
		print("SHOT PERF %.1f fps, script %.1f ms, physics %.1f ms" % [150e6 / (Time.get_ticks_usec() - t0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000])
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); im.save_png(Game.arg.shot)
	print("SHOT fps=%d draws=%d prims=%d gpu=%.1fms" % [Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	get_tree().quit()
