class_name Panels
extends Control
## Tabbed screen: pack, craft, build, map, journal. Also chests, notes, pause, death and settings.
signal quit_to_title
var world: World
var map_tex: Texture2D
var box: PanelContainer
var tabs: HBoxContainer
var content: MarginContainer
var tab := ""
var drag := -1             # slot index, chest slots are 100+
var hov := -1
var map: MapView
var shade: ColorRect
var chest := {}
var cells := {}            # slot index -> its Control

func _ready() -> void:
	theme = Ui.theme(); set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	shade = ColorRect.new(); shade.color = Color(.01, .015, .02, .62); shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT); shade.visible = false; add_child(shade)
	Events.open_panel.connect(open); Events.read_page.connect(note); Events.player_died.connect(func(c: String) -> void: get_tree().create_timer(1.6).timeout.connect(death.bind(c)))
	Events.inventory_changed.connect(func() -> void:
		if tab in ["craft", "build"] and box: refresh.call_deferred()
		elif box: _redraw())

func open(t: String) -> void:
	if t == "fade": (get_parent().get_node("Hud") as Hud).fade_dir = 1.0; return
	if t == "close" or t == tab: close(); return
	if Game.hp <= 0: return
	if not box: _frame()
	tab = t; Game.ui_open = true; shade.visible = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; Game.player.build_id = ""; refresh()

func close() -> void:
	if box: box.queue_free(); box = null; map = null
	tab = ""; drag = -1; shade.visible = false; Game.ui_open = false
	if Game.playing: get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if not Game.playing or not e.is_pressed() or e.is_echo(): return
	for a: Array in [["inventory", "pack"], ["map", "map"], ["journal", "journal"], ["build", "build"]]:
		if e.is_action(a[0]) and not tab in ["pause", "settings", "dead", "win"]:
			if Game.player.build_id != "" and a[0] == "build": Game.player.build_id = ""; return
			open(a[1]); accept_event(); return
	if e.is_action("ui_cancel"):
		if tab == "dead" or tab == "win": return
		if tab != "": close()
		elif Game.player.build_id != "": Game.player.build_id = ""
		else: pause()
		accept_event()

func _frame() -> void:
	box = PanelContainer.new(); box.set_anchors_and_offsets_preset(PRESET_CENTER); box.grow_horizontal = GROW_DIRECTION_BOTH; box.grow_vertical = GROW_DIRECTION_BOTH; add_child(box)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); box.add_child(v)
	tabs = HBoxContainer.new(); tabs.add_theme_constant_override("separation", 6); v.add_child(tabs)
	content = MarginContainer.new(); content.custom_minimum_size = Vector2(1060, 640); v.add_child(content)

func refresh() -> void:
	if not box: return
	for c in tabs.get_children(): c.queue_free()
	var sc := 0
	for c in content.get_children():
		for s in c.find_children("*", "ScrollContainer", true, false): sc = maxi(sc, (s as ScrollContainer).scroll_vertical)
		c.queue_free()
	map = null; cells = {}; hov = -1
	if tab in ["pause", "settings", "dead", "win", "note"]: return
	for t: Array in [["pack", "Pack", "inventory"], ["craft", "Craft", ""], ["build", "Build", "build"], ["map", "Map", "map"], ["journal", "Journal", "journal"]]:
		var b := Ui.button(t[1] + ("" if t[2] == "" else "  ·  " + Settings.key(t[2])), func() -> void: if tab != t[0]: open(t[0]))
		b.custom_minimum_size = Vector2(150, 42)
		if tab == t[0] or (tab == "chest" and t[0] == "pack") or (tab == "travel" and t[0] == "map"): b.add_theme_stylebox_override("normal", Ui.sb(Color(1, .62, .24, .28), 4, Ui.EMB, 9))
		tabs.add_child(b)
	match tab:
		"pack": _pack()
		"chest": chest = Game.builds[Game.tut.chest]; _pack(true)
		"craft": _craft()
		"build": _build()
		"map", "travel": _map()
		"journal": _journal()
	if sc > 0:
		await get_tree().process_frame
		for s in content.find_children("*", "ScrollContainer", true, false): (s as ScrollContainer).scroll_vertical = sc

# ---- pack ----
func arr(i: int) -> Array: return chest.items if i >= 100 else Game.slots
func get_s(i: int) -> Variant: return arr(i)[i % 100]
func set_s(i: int, v: Variant) -> void: arr(i)[i % 100] = v

func _grid(from: int, n: int, cols: int) -> GridContainer:
	var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6)
	for k in n:
		var i := from + k; var c := Control.new(); c.custom_minimum_size = Vector2(70, 70); g.add_child(c); cells[i] = c
		c.draw.connect(func() -> void:
			var r := Rect2(Vector2.ZERO, c.size); c.draw_style_box(Ui.sb(Color(1, 1, 1, .1 if hov == i else .045), 4, Ui.EMB if drag == i or hov == i else Ui.LINE), r); if drag != i: Hud.slot_draw(c, r, get_s(i)))
		c.mouse_entered.connect(func() -> void: hov = i; c.queue_redraw())
		c.mouse_exited.connect(func() -> void: if hov == i: hov = -1; c.queue_redraw())
		c.gui_input.connect(_slot_input.bind(i, c))
	return g

func _slot_input(e: InputEvent, i: int, c: Control) -> void:
	if not e is InputEventMouseButton: return
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if get_s(i):
				if e.shift_pressed: _quick(i); return
				drag = i; c.queue_redraw()
		elif drag >= 0:
			hov = -1   # hover events stop while a button is held, so look it up
			for k: int in cells:
				if is_instance_valid(cells[k]) and (cells[k] as Control).get_global_rect().has_point(e.global_position): hov = k
			if hov >= 0 and hov != drag: _move(drag, hov)
			elif hov < 0 and not box.get_global_rect().has_point(e.global_position): _drop(drag)
			drag = -1; Events.inventory_changed.emit(); _redraw()
	elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed and i < 100 and get_s(i): Game.use(i); _redraw()

func _redraw() -> void:
	if content:
		for g in content.find_children("*", "GridContainer", true, false):
			for c in g.get_children(): (c as CanvasItem).queue_redraw()

func _move(a: int, b: int) -> void:
	var x: Variant = get_s(a); var y: Variant = get_s(b)
	if x and y and x.id == y.id and DB.ITEMS[x.id].s > 1:
		var k := mini(x.n, DB.ITEMS[x.id].s - y.n); y.n += k; x.n -= k
		if x.n <= 0: set_s(a, null)
	else: set_s(a, y); set_s(b, x)
	Sfx.play("pickup", -14)

func _quick(i: int) -> void:
	var rng: Array
	if tab == "chest": rng = range(0, Game.SLOTS) if i >= 100 else range(100, 124)
	else: rng = range(Game.HOT, Game.SLOTS) if i < Game.HOT else range(Game.HOT)
	var x: Variant = get_s(i)
	for j: int in rng:
		var y: Variant = get_s(j)
		if x and y and y.id == x.id and y.n < DB.ITEMS[x.id].s: _move(i, j); x = get_s(i)
	for j: int in rng:
		if x and get_s(j) == null: _move(i, j); break
	Events.inventory_changed.emit(); _redraw()

func _drop(i: int) -> void:
	world.drop_bag(Game.player.global_position - Game.player.global_basis.z * 1.3, [get_s(i)]); set_s(i, null)

func _pack(ch := false) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 34); content.add_child(h)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); h.add_child(v)
	if ch: v.add_child(Ui.label("Chest", 24, Ui.INK, Ui.title)); v.add_child(_grid(100, 24, 8))
	else: v.add_child(Ui.label("Pack", 24, Ui.INK, Ui.title))
	v.add_child(_grid(Game.HOT, Game.SLOTS - Game.HOT, 8)); v.add_child(Ui.label("Hotbar", 16, Ui.DIM)); v.add_child(_grid(0, Game.HOT, 8))
	v.add_child(Ui.label("Drag to move. Right click to use. Shift click to send across. Drag outside to drop.", 16, Ui.DIM))
	var d := VBoxContainer.new(); d.custom_minimum_size.x = 390; d.add_theme_constant_override("separation", 8); h.add_child(d)
	var ic := TextureRect.new(); ic.custom_minimum_size = Vector2(150, 150); ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; d.add_child(ic)
	var nm := Ui.label("", 26, Ui.INK, Ui.title); d.add_child(nm); var ds := Ui.label("", 19, Ui.DIM); ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; ds.custom_minimum_size.y = 150; d.add_child(ds)
	var st := Ui.label("", 18, Ui.DIM); st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; d.add_child(st)
	var up := func() -> void:
		var s: Variant = get_s(hov) if hov >= 0 and (hov < 100 or ch) else null; ic.texture = Ui.icon(s.id) if s else null; nm.text = DB.item_name(s.id) if s else ""
		var t := ""
		if s:
			var it: Dictionary = DB.ITEMS[s.id]; t = it.d
			for k: Array in [["dmg", "Damage"], ["food", "Food"], ["water", "Water"], ["hp", "Health"], ["warm", "Warmth"], ["warmth", "Insulation"]]:
				if it.has(k[0]): t += "\n%s %s%d" % [k[1], "+" if k[0] != "dmg" and it[k[0]] > 0 else "", it[k[0]]]
			if s.has("d"): t += "\nCondition %d%%" % int(100.0 * s.d / it.dur)
		ds.text = t
		st.text = "%s  ·  %d of %d landmarks\nWeapon damage +%d%%   Insulation %d" % [DB.RANKS[Game.rank()], Game.found.size(), world.gen.pois.size(), 25 if Game.beacons[4] else 0, int(Game.wear_warmth())]
	var tm := Timer.new(); tm.wait_time = .05; tm.autostart = true; tm.timeout.connect(up); d.add_child(tm); up.call()

func _draw() -> void:
	if drag >= 0 and get_s(drag): var ic := Ui.icon(get_s(drag).id); if ic: draw_texture_rect(ic, Rect2(get_local_mouse_position() - Vector2(32, 32), Vector2(64, 64)), false)
func _process(_dt: float) -> void:
	queue_redraw()

# ---- craft and build ----
func _list() -> VBoxContainer:
	var s := ScrollContainer.new(); s.size_flags_horizontal = SIZE_EXPAND_FILL; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; content.add_child(s)
	var v := VBoxContainer.new(); v.size_flags_horizontal = SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 5); s.add_child(v); return v

func _row(id: String, name_: String, desc: String, cost: Dictionary, act: String, ok: bool, cb: Callable) -> Control:
	var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", Ui.sb(Color(1, 1, 1, .035), 4, Color.TRANSPARENT, 8)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); p.add_child(h)
	var ic := TextureRect.new(); ic.texture = Ui.icon(id); ic.custom_minimum_size = Vector2(56, 56); ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; h.add_child(ic)
	var v := VBoxContainer.new(); v.size_flags_horizontal = SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 0); h.add_child(v); v.add_child(Ui.label(name_, 21, Ui.INK if ok else Ui.DIM, Ui.bold)); v.add_child(Ui.label(desc, 17, Ui.DIM))
	var c := HBoxContainer.new(); c.add_theme_constant_override("separation", 14); h.add_child(c)
	for k: String in cost:
		var q := VBoxContainer.new(); q.add_theme_constant_override("separation", -2); q.custom_minimum_size.x = 62; var have := Game.count(k); var a := Ui.label("%d / %d" % [have, cost[k]], 18, Ui.INK if have >= cost[k] else Color(1, .45, .35), Ui.bold); var b := Ui.label(DB.item_name(k), 14, Ui.DIM)
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; q.add_child(a); q.add_child(b); c.add_child(q)
	var b := Ui.button(act, cb); b.disabled = not ok; b.custom_minimum_size = Vector2(110, 46); b.size_flags_vertical = SIZE_SHRINK_CENTER; h.add_child(b); return p

func _craft() -> void:
	var v := _list(); var st := world.stations(Game.player.global_position)
	for s: String in ["fire", "bench", "furnace", ""] if st.size() > 1 else ["", "fire", "bench", "furnace"]:
		var on := st.has(s); v.add_child(Ui.label(DB.STATIONS[s] + ("" if on else "   (stand next to one)"), 22, Ui.EMB if on else Ui.DIM, Ui.title))
		for r: Dictionary in DB.RECIPES:
			if r.at != s: continue
			var q: int = r.get("q", 1); v.add_child(_row(r.o, DB.item_name(r.o) + (" x%d" % q if q > 1 else ""), DB.ITEMS[r.o].d, r.c, "Craft", on and Game.can(r.c), func() -> void: Game.craft(r)))

func _build() -> void:
	var v := _list(); v.add_child(Ui.label("Floors first. Walls, doors and roofs snap to them. Press X on anything you built to dismantle it.", 18, Ui.DIM))
	for id: String in DB.BUILDS:
		var b: Dictionary = DB.BUILDS[id]; v.add_child(_row(id, b.n, b.d, b.c, "Place", Game.can(b.c) and Game.under < 0, func() -> void: close(); Game.player.build_id = id; Game.player.ghost_yaw = PI))

func _map() -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 24); content.add_child(h)
	map = MapView.new(); map.world = world; map.base = map_tex; map.travel = tab == "travel"; Game.explored_dirty = true; map.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(map)
	var v := VBoxContainer.new(); v.custom_minimum_size.x = 310; v.add_theme_constant_override("separation", 8); h.add_child(v)
	v.add_child(Ui.label("Travel" if tab == "travel" else "The island", 26, Ui.INK, Ui.title))
	if tab == "travel": var t := Ui.label("Choose a burning beacon. The walk takes an hour.", 19, Ui.EMB); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(t)
	v.add_child(Ui.label("%d%% explored" % Game.explored_pct(), 20)); v.add_child(Ui.label("%d of %d landmarks" % [Game.found.size(), world.gen.pois.size()], 20)); v.add_child(Ui.label("%d of 5 beacons lit" % Game.lit(), 20))
	var by := {}
	for p in world.gen.pois:
		if p.kind == "cache": continue
		if not by.has(p.biome): by[p.biome] = [0, 0]
		by[p.biome][1] += 1
		if Game.found.has(p.id): by[p.biome][0] += 1
	v.add_child(HSeparator.new())
	for b: int in 5:
		if by.has(b): var l := Ui.label("%s   %d / %d" % [DB.BIOMES[b], by[b][0], by[b][1]], 18, Ui.INK if by[b][0] == by[b][1] else Ui.DIM); v.add_child(l)
	v.add_child(HSeparator.new()); var k := Ui.label("Scroll to zoom, drag to pan. Right click drops or removes a marker, which also shows on your compass.", 17, Ui.DIM); k.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(k)

func _journal() -> void:
	var v := _list(); v.add_theme_constant_override("separation", 10)
	var nx := -1
	for i in Game.RANK_AT.size():
		if Game.finds() < Game.RANK_AT[i]: nx = Game.RANK_AT[i] - Game.finds(); break
	v.add_child(Ui.label(DB.RANKS[Game.rank()], 30, Ui.EMB, Ui.title)); v.add_child(Ui.label("%d discoveries to the next rank. Every rank raises health and stamina." % nx if nx > 0 else "You know this island better than anyone alive.", 18, Ui.DIM))
	v.add_child(Ui.label("Beacons", 24, Ui.INK, Ui.title))
	for i in 5: v.add_child(Ui.label(("%s burns.  %s: %s" % [DB.BIOMES[i], DB.PERKS[i][0], DB.PERKS[i][1].to_lower()]) if Game.beacons[i] else DB.BIOMES[i] + " is dark", 19, Ui.INK if Game.beacons[i] else Ui.DIM))
	v.add_child(Ui.label("Relics  %d / %d" % [Game.relics.size(), DB.RELICS.size()], 24, Ui.INK, Ui.title))
	for i in DB.RELICS.size():
		var ok := Game.relics.has(i); var l := Ui.label(DB.RELICS[i][0] + ".  " + DB.RELICS[i][1] if ok else clue(i), 19, Ui.INK if ok else Color(1, 1, 1, .25)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	v.add_child(Ui.label("Pages  %d / %d" % [Game.pages.size(), DB.PAGES.size()], 24, Ui.INK, Ui.title))
	for i in DB.PAGES.size():
		if Game.pages.has(i): v.add_child(Ui.label(DB.PAGES[i][0], 20, Ui.EMB, Ui.bold)); var l := Ui.label(DB.PAGES[i][1], 19); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)

func clue(i: int) -> String:
	for p in world.gen.pois:
		if p.get("relic", -1) == i:
			if Game.found.has(p.id): return "You have been to its resting place, %s, and missed it" % p.name
			return {"barrow": "Buried with the old kings, somewhere in %s", "mine": "Carried down a mine in %s and never brought up", "ancient": "Left at the foot of the oldest tree in %s", "idol": "An offering, laid before a stone face in %s", "bones": "Caught between the ribs of something huge in %s", "ruin": "On an altar with no roof, in %s"}[p.kind] % (DB.BIOMES[p.biome] as String).replace("The ", "the ")
	return "Lost to the sea"

# ---- modal screens ----
func modal(t: String, w := 480.0) -> VBoxContainer:
	if box: box.queue_free(); box = null
	tab = t; Game.ui_open = true; shade.visible = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	box = PanelContainer.new(); box.set_anchors_and_offsets_preset(PRESET_CENTER); box.grow_horizontal = GROW_DIRECTION_BOTH; box.grow_vertical = GROW_DIRECTION_BOTH; add_child(box)
	var v := VBoxContainer.new(); v.custom_minimum_size.x = w; v.add_theme_constant_override("separation", 12); box.add_child(v); return v

func note(t: String, b: String) -> void:
	var v := modal("note", 560); v.add_child(Ui.label(t, 26, Ui.EMB, Ui.title)); var l := Ui.label(b, 23); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l); v.add_child(Ui.button("Keep the page", close))

func pause() -> void:
	get_tree().paused = true
	var v := modal("pause", 360); v.add_child(Ui.label("Paused", 34, Ui.INK, Ui.title))
	v.add_child(Ui.button("Resume", close, 22))
	v.add_child(Ui.button("Save", func() -> void: Game.save_game(); close(); Events.notice.emit("Game saved", ""), 22))
	v.add_child(Ui.button("Controls", controls, 22))
	v.add_child(Ui.button("Settings", func() -> void: settings(pause), 22))
	v.add_child(Ui.button("Save and leave", func() -> void: Game.save_game(); quit_to_title.emit(), 22))

func controls() -> void:
	var v := modal("settings", 520); v.add_child(Ui.label("Controls", 30, Ui.INK, Ui.title)); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 40); v.add_child(g)
	for r: Array in [["Move", "W A S D"], ["Sprint", "Shift"], ["Crouch", "Ctrl"], ["Jump, glider in the air", "Space"], ["Attack or use", "Left mouse"], ["Aim", "Right mouse"], ["Reload", "R"], ["Interact", "E"], ["Add fuel, fill canteen", "F"], ["Dismantle", "X"], ["Rotate a building", "Q"], ["Torch", "T"], ["Hotbar", "1 to 8 or wheel"], ["Pack and crafting", "Tab"], ["Build", "B"], ["Map", "M"], ["Journal", "J"]]:
		g.add_child(Ui.label(r[0], 19, Ui.DIM)); g.add_child(Ui.label(r[1], 19, Ui.INK, Ui.bold))
	v.add_child(Ui.button("Back", pause))

func _slider(v: Container, s: Array, w := 210.0) -> void:
	var h := HBoxContainer.new(); var l := Ui.label(s[0], 19); l.custom_minimum_size.x = w; h.add_child(l); var sl := HSlider.new(); sl.min_value = s[2]; sl.max_value = s[3]; sl.step = s[4]; sl.value = Settings.v[s[1]]; sl.size_flags_horizontal = SIZE_EXPAND_FILL; sl.size_flags_vertical = SIZE_SHRINK_CENTER; sl.focus_mode = FOCUS_NONE; h.add_child(sl)
	var gfx := s.size() > 5; var say := func(x: float) -> String: return "off" if gfx and s[5] and x <= 0.0 else str(snappedf(x, .01))
	var n := Ui.label(say.call(sl.value), 19, Ui.DIM); n.custom_minimum_size.x = 56; n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; h.add_child(n)
	if gfx and s[6] != "": h.tooltip_text = s[6]; l.mouse_filter = MOUSE_FILTER_PASS; sl.tooltip_text = s[6]
	sl.scrollable = not gfx   # the wheel scrolls the list instead
	sl.value_changed.connect(func(x: float) -> void: n.text = say.call(x); Settings.set_v(s[1], x)); v.add_child(h)

func _choice(v: Container, title: String, names: Array, now: int, cb: Callable, w := 210.0) -> void:
	var q := HBoxContainer.new(); var ql := Ui.label(title, 19); ql.custom_minimum_size.x = w; q.add_child(ql)
	for i in names.size():
		var b := Ui.button(names[i], cb.bind(i), 20 if names.size() < 4 else 17); b.size_flags_horizontal = SIZE_EXPAND_FILL; q.add_child(b)
		if now == i: b.add_theme_stylebox_override("normal", Ui.sb(Color(1, .62, .24, .3), 4, Ui.EMB, 9))
	v.add_child(q)

func settings(back: Callable) -> void:
	var v := modal("settings", 560); v.add_child(Ui.label("Settings", 30, Ui.INK, Ui.title))
	for s: Array in [["Mouse sensitivity", "sens", .05, .8, .01], ["Field of view", "fov", 60, 105, 1], ["Master volume", "master", 0, 1, .05], ["Music", "music", 0, 1, .05], ["Effects", "sfx", 0, 1, .05]]: _slider(v, s)
	v.add_child(Ui.button("Graphics", func() -> void: graphics(back)))
	for s: Array in [["Full screen", "fullscreen"], ["Vertical sync", "vsync"], ["Invert look", "invert"], ["Show tips", "hints"], ["Show frame rate", "fps"]]:
		v.add_child(Ui.button("%s:  %s" % [s[0], "on" if Settings.v[s[1]] else "off"], func() -> void: Settings.set_v(s[1], not Settings.v[s[1]]); settings(back)))
	v.add_child(Ui.button("Back", back))

## Sits to the right with the island undimmed, so each slider shows its effect at once.
func graphics(back: Callable, scroll := 0) -> void:
	var m := modal("settings", 580); shade.visible = false
	box.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT); box.grow_horizontal = GROW_DIRECTION_BEGIN; box.offset_right = -36; box.offset_left = -36
	m.add_child(Ui.label("Graphics", 30, Ui.INK, Ui.title))
	var sc := ScrollContainer.new(); sc.custom_minimum_size.y = 640; sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; m.add_child(sc)
	var pad := MarginContainer.new(); pad.size_flags_horizontal = SIZE_EXPAND_FILL; pad.add_theme_constant_override("margin_right", 16); sc.add_child(pad)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); pad.add_child(v)
	var again := func() -> void: graphics(back, sc.scroll_vertical)
	_choice(v, "Quality", ["Low", "Medium", "High"], Settings.v.quality, func(i: int) -> void: Settings.preset(i); again.call())
	_slider(v, ["Render scale", "scale", .5, 1, .05])
	for sec: String in Settings.GFX:
		var hd := Ui.label(sec, 21, Ui.EMB, Ui.title); v.add_child(hd)
		for s: Array in Settings.GFX[sec]:
			if s[0] == "look": _choice(v, "Look", Grade.names(), int(Settings.v.look), func(i: int) -> void: Settings.set_v("look", float(i)); again.call(), 70)
			else: _slider(v, [s[1], s[0], s[2], s[3], s[4], s[5], s[6]])
	v.add_child(Ui.button("Reset colour grading", func() -> void: Settings.v.merge(Settings.GRADE, true); Settings.set_v("look", Settings.GRADE.look); again.call()))
	m.add_child(Ui.button("Back", func() -> void: settings(back)))
	sc.set_deferred("scroll_vertical", scroll)

func death(cause: String) -> void:
	if not Game.playing: return
	var v := modal("dead", 460); v.add_child(Ui.label("You died", 40, Color(.95, .4, .3), Ui.title)); v.add_child(Ui.label("Killed by " + cause.to_lower() if cause != "" else "", 21, Ui.DIM))
	var l := Ui.label("Your hotbar stays with you. The rest of your pack is where you fell, marked on your compass.", 19, Ui.DIM); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l)
	v.add_child(Ui.button("Wake at your tent" if Game.home != Vector3.INF else "Wake on the beach", func() -> void: Game.player.respawn(); close(), 22))

func win() -> void:
	var v := modal("win", 640); v.add_child(Ui.label("The Hearth burns", 42, Ui.EMB, Ui.title)); var l := Ui.label("The Hollow King falls, and what is left of him is only wood. Across the island the trees stop listening. Somewhere below, a harbour bell rings that nobody is there to ring.\n\nDay %d. %d%% of the island explored, %d landmarks and %d relics found." % [Clock.day, Game.explored_pct(), Game.found.size(), Game.relics.size()], 22); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l); v.add_child(Ui.button("Keep exploring", func() -> void: close(); Game.save_game(), 22))
