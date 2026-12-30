extends Node
## Plays through every system headless. Parts run side by side: tools/test.sh
var fails := 0
var n := 0
func ok(c: bool, what: String) -> void:
	n += 1
	if not c: fails += 1; print("FAIL ", what)
func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	Engine.time_scale = 4.0
	get_tree().create_timer(280).timeout.connect(func() -> void: print("FAIL timed out in ", Game.arg.test); get_tree().quit(1))
	var w := Game.world; var p := Game.player; var g := w.gen
	Game.arg.empty = "1"
	await wait(1)
	# world
	var kinds := {}
	for q in g.pois: kinds[q.kind] = kinds.get(q.kind, 0) + 1
	print("landmarks ", kinds)
	var bc := g.pois.filter(func(q: Dictionary) -> bool: return q.kind == "beacon")
	ok(bc.size() == 5, "five beacons"); ok(kinds.get("hearth", 0) == 1, "one hearth"); ok(g.pois.size() > 75, "enough landmarks")
	for q: Dictionary in bc: ok(q.biome == q.idx, "beacon in its biome %d" % q.idx)
	var miss := 0; var tot := 0; var worst := 0.0; var line := ""
	for gz in range(-1200, 1201, 80):
		for gx in range(-1200, 1201, 80):
			var hh := g.height(gx + .7, gz + .4); var r := PhysicsRayQueryParameters3D.create(Vector3(gx + .7, 400, gz + .4), Vector3(gx + .7, -40, gz + .4), 1); var hit := p.get_world_3d().direct_space_state.intersect_ray(r); tot += 1
			var bad: bool = hit.is_empty() or hit.position.y < hh - 1.5; line += "X" if bad else "."
			if bad: miss += 1
			else: worst = maxf(worst, hh - hit.position.y)
		line += "\n"
	if miss: print(line)
	ok(miss == 0, "ground collision everywhere, %d of %d missing" % [miss, tot])
	ok(g.spawn.y > .5, "spawn on land"); ok(p.is_on_floor(), "player stands")
	ok(absf(p.global_position.y - g.height(p.global_position.x, p.global_position.z)) < .6, "collision matches height map")
	var types := {}
	for c: Dictionary in g.props: for t in c.t: types[t] = types.get(t, 0) + 1
	print("props ", types)
	for t in 20: ok(types.get(t, 0) > 20, "prop type %d exists" % t)
	await call("part_" + str(Game.arg.test), w, p, g, bc)
	await wait(1)
	print("RESULT %s: %d checks, %d failed" % [Game.arg.test, n, fails]); get_tree().quit(1 if fails else 0)

func part_build(w: World, p: Player, g: WorldGen, bc: Array) -> void:
	prints("part", "build", bc.size())
	# gather, craft, chop
	for t: int in World.PICK:
		var found := false
		for ci in g.props.size():
			var i: int = g.props[ci].t.find(t)
			if i >= 0: w.pick_prop({ci = ci, i = i, t = t}); found = true; ok(w.is_gone(ci, i), "picked prop is gone"); break
		ok(found and Game.count(World.PICK[t][0]) > 0, "picked " + str(World.PICK[t][0]))
	Game.give("stick", 20); Game.give("stone", 20); Game.give("fibre", 20)
	ok(Game.craft(DB.RECIPES[0]) and Game.count("hatchet") == 1, "craft hatchet")
	for ci in g.props.size():
		var i: int = g.props[ci].t.find(WorldGen.P.OAK)
		if i >= 0:
			for k in 12: if not w.is_gone(ci, i): w.hit_prop(ci, i, g.props[ci].p[i], DB.ITEMS.hatchet)
			ok(w.is_gone(ci, i) and Game.count("log") > 0, "fell a tree"); break
	for r: Dictionary in DB.RECIPES:
		for k: String in r.c: ok(DB.ITEMS.has(k), "ingredient " + k)
		ok(DB.ITEMS.has(r.o), "output " + str(r.o))
	# pack bounds
	Game.reset(g.world_seed); var left := Game.add("log", 5000); ok(left > 0 and Game.count("log") + left == 5000, "pack overflow keeps count"); ok(Game.take("log", 31) and Game.count("log") + left == 4969, "take across stacks")
	Game.reset(g.world_seed)
	# every item in hand, used
	for id: String in DB.ITEMS:
		Game.slots[0] = null; Game.add(id, 1); Game.slots[0] = {id = id, n = 1, a = 2, w = 2}; Game.sel = 0; Events.inventory_changed.emit(); await get_tree().process_frame; await get_tree().process_frame
		ok(p.vm.id == id, "hold " + id)
	Game.reset(g.world_seed); p.vm.show_item("revolver")
	# buildings
	var x := 0
	for id: String in DB.BUILDS: x += 1; w.place(id, p.global_position + Vector3(x * 3.5, 0, 4), 0)
	ok(Game.builds.size() == DB.BUILDS.size(), "all buildings placed"); await wait(.3)
	var fire: Dictionary = Game.builds[0]; ok(fire.id == "campfire" and w.near_fire(fire.pos) > .9, "fire is warm"); ok(w.stations(fire.pos).has("fire"), "campfire station")
	Game.give("stick", 1); w.add_fuel(fire); ok(fire.fuel > 6, "fuel")
	w.damage_build(Game.builds[8], 9999); ok(Game.builds.size() == DB.BUILDS.size() - 1, "building destroyed")
	# screens
	for t in ["pack", "craft", "build", "map", "journal", "travel"]: Events.open_panel.emit(t); await get_tree().process_frame; await get_tree().process_frame
	for i in Game.builds.size(): if Game.builds[i].id == "chest": Game.tut.chest = i
	Events.open_panel.emit("chest"); await get_tree().process_frame; Events.open_panel.emit("close")
	Events.read_page.emit("a", "b"); await get_tree().process_frame; Events.open_panel.emit("close"); ok(not Game.ui_open, "panels close")

func part_fight(w: World, p: Player, g: WorldGen, bc: Array) -> void:
	prints("part", "fight", bc.size())
	# creatures: each one spawns, moves, takes a hit and dies
	Game.god = true
	for k: String in DB.CREATURES:
		var o := p.global_position + Vector3(6, 0, 0); o.y = g.height(o.x, o.z) + .6
		var c := w.spawner.spawn(k, o); await wait(1.2); ok(is_instance_valid(c) and c.global_position.y > -3, k + " stands")
		if not is_instance_valid(c): continue
		if DB.CREATURES[k].ai != "prey": ok(c.state == "hunt", k + " notices the player")
		if k == "king": Game.hearth = 1; c.tag = "king"
		c.hit(5, c.eye(), p.global_position); ok(c.hp < c.data.hp * 1.05, k + " hurt"); c.hit(99999, c.eye(), p.global_position); ok(c.dead, k + " dies")
		if c.data.ai != "hollow": c.skin()
	ok(Game.hearth == 2, "king's death wins the game"); await wait(6); Events.open_panel.emit("close"); get_node("/root/Main").panels.close()
	Game.hearth = 0; Game.god = false
	# a real bite
	var hp0 := Game.hp; var wo := w.spawner.spawn("husk", p.global_position + Vector3(2, .5, 0)); wo.enraged = true
	for i in 12: if Game.hp >= hp0: await wait(1)
	ok(Game.hp < hp0, "husk can hurt the player"); wo.queue_free()

func part_quest(w: World, p: Player, g: WorldGen, bc: Array) -> void:
	prints("part", "quest", bc.size())
	# underground
	for kind in ["barrow", "mine"]:
		for q in g.pois:
			if q.kind == kind:
				w.enter(q); await wait(.6); ok(p.global_position.y < -390 and p.is_on_floor(), "stand in " + str(q.name))
				for c in w.dungeon.get_children(): if c.has_meta("loot"): w.open_loot(c)
				w.leave(); await wait(.4); ok(p.global_position.y > -5, "back from " + str(q.name))
	ok(Game.relics.size() >= 5, "relics underground"); ok(Game.count("rifle") == 1, "rifle guaranteed"); ok(Game.count("glider") == 1, "glider guaranteed")
	# beacons
	Game.reset(g.world_seed)
	for q: Dictionary in bc: Game.give("core", 1); p._use_poi(q)
	ok(Game.lit() == 5 and Game.count("core") == 0, "five lit"); ok(Game.max_hp() >= 130, "perk")
	for q in g.pois:
		if q.kind in ["spring", "circle"]: Clock.hour = 23; p._use_poi(q)
	Game.give("map", 1); ok(Game.use(range(Game.SLOTS).filter(func(i: int) -> bool: return Game.slots[i] != null and Game.slots[i].id == "map")[0]), "read treasure map")
	# siege
	for q in g.pois:
		if q.kind == "hearth": p.teleport(q.pos + Vector3(8, .5, 0), 0); Game.arg.erase("empty"); Game.god = true; p._use_poi(q)
	await wait(6); ok(w.spawner.wave == 1 and w.spawner.list().size() > 3, "siege wave")
	for i in 5: for c in w.spawner.list(): if c.kind != "king": c.hit(99999, c.eye(), Vector3.ZERO); 
	w.spawner.wave = 4; w.spawner.wave_t = 0; await wait(1); ok(w.spawner.list().any(func(c: Creature) -> bool: return c.kind == "king"), "king arrives")
	for c in w.spawner.list(): c.hit(999999, c.eye(), Vector3.ZERO)
	ok(Game.hearth == 2, "victory"); await wait(6); get_node("/root/Main").panels.close(); Game.arg.empty = "1"; Game.god = false

func part_time(w: World, p: Player, g: WorldGen, bc: Array) -> void:
	prints("part", "time", bc.size())
	# time and weather
	for d in 21: Clock.advance(24)
	ok(Clock.day >= 22 and Clock.year() == 2, "a year passes"); 
	for s: String in Clock.W: Clock.weather = s; Clock.weather_left = 5; Clock.snap_smooth(); await wait(.3)
	Clock.day = 18; Clock.snap_smooth(); ok(Clock.freeze > .8 and Clock.snow_cover > .8, "winter freezes"); Clock.day = 8; ok(Clock.snow_cover > 0, "x"); Clock.snap_smooth(); ok(Clock.snow_cover < .05, "summer is clear")
	# save and load
	Game.beacons[2] = true; w.place("chest", p.global_position + Vector3(2, 0, 0), 0); Game.builds[-1].items[3] = {id = "iron", n = 7}; Game.save_game("user://test.sav")
	var d := Game.load_data("user://test.sav"); ok(d.size() > 10, "save readable"); var b0 := Game.builds.size(); var f0 := Game.found.size(); Game.apply_data(d)
	ok(Game.builds.size() == b0 and Game.found.size() == f0 and Game.beacons[2] and Game.builds[-1].items[3].n == 7, "save round trip"); DirAccess.remove_absolute("user://test.sav")
	# death
	Game.give("log", 5); Game.hp = 10; p.hurt(50, Vector3.ZERO, "test"); ok(Game.hp == 0, "dies"); p.respawn(); ok(Game.hp > 0 and Game.bags.size() > 0 and Game.count("log") == 0, "respawn leaves a bag")


func key(a: String, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = Settings.KEYS.get(a, KEY_ESCAPE); e.keycode = e.physical_keycode; e.pressed = down; Input.parse_input_event(e)
func click(pos: Vector2, down := true, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = pos; e.global_position = pos; get_viewport().push_input(e, true)
func mouse(down := true) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; Input.parse_input_event(e)
## Real key and mouse events, as a person would send them.
func part_input(w: World, p: Player, g: WorldGen, _bc: Array) -> void:
	Engine.time_scale = 1.0
	var a := p.global_position; key("forward"); await wait(1.2); key("forward", false); ok(p.global_position.distance_to(a) > 3, "walk")
	key("jump"); await wait(.15); key("jump", false); ok(p.global_position.y > g.height(p.global_position.x, p.global_position.z) + .4, "jump"); await wait(1)
	var y := p.rotation.y; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	mouse(); await wait(.2); mouse(false); ok(Game.slots[0].a == 5, "shoot"); await wait(.4)
	key("reload"); await wait(2.2); key("reload", false); ok(Game.slots[0].a == 6 and Game.count("rounds") == 11, "reload")
	# stand over a stick and pick it up by looking at it
	for ci in g.props.size():
		var i := -1
		for k in g.props[ci].t.size():
			var f: Vector3 = g.props[ci].p[k]
			if g.props[ci].t[k] == WorldGen.P.STICK and g.normal(f.x, f.z).y > .985 and g.imask(f.x, f.z) > .95: i = k; break
		if i >= 0:
			var q: Vector3 = g.props[ci].p[i]; p.teleport(q + Vector3(0, .3, 1.3), 0); p.pitch = -.85; await wait(.6); ok(p.target.get("type", "") == "prop", "looks at a stick: " + p.prompt)
			key("interact"); await wait(.15); key("interact", false); ok(Game.count("stick") > 0, "pick up"); break
	# move an item by dragging
	key("inventory"); await wait(.1); key("inventory", false); await wait(.3)
	var ui: Panels = get_node("/root/Main").panels; ok(ui.tab == "pack", "pack opens")
	var from := (ui.cells[0] as Control).get_global_rect().get_center(); var to := (ui.cells[20] as Control).get_global_rect().get_center()
	click(from); await wait(.1); click(to, false); await wait(.1); ok(Game.slots[20] != null and Game.slots[20].id == "revolver" and Game.slots[0] == null, "drag to slot 20")
	key("inventory"); await wait(.1); key("inventory", false); await wait(.1); ok(not Game.ui_open, "pack closes")
	# graphics options
	ui.graphics(ui.pause); await wait(.1); var rows := ui.box.find_children("*", "HSlider", true, false); ok(rows.size() == 18, "graphics sliders, %d" % rows.size())
	for r: HSlider in rows: r.value = r.min_value
	await wait(.2); ok(Settings.v.mirror == 0.0 and not w.atmos.env.volumetric_fog_enabled and not w.atmos.env.ssao_enabled and not w.atmos.blur.enabled and Mats.m.water.shader == Mats.m.water.get_meta("base"), "every effect turns off")
	for r: HSlider in rows: r.value = r.max_value
	await wait(.2); ok(w.atmos.env.volumetric_fog_enabled and Mats.m.water.shader != Mats.m.water.get_meta("base"), "and on again")
	Settings.v.merge(Settings.GRADE, true); Settings.preset(1); ui.close(); await wait(.1); ok(not get_tree().paused and not Game.ui_open, "graphics panel closes")
	# build
	Game.give("stick", 9); Game.give("stone", 9); key("build"); await wait(.1); key("build", false); await wait(.2); ok(ui.tab == "build", "build menu"); ui.close(); p.build_id = "campfire"; p.pitch = -.5; await wait(.4)
	ok(p.ghost != null and p.ghost_ok, "ghost is placeable"); mouse(); await wait(.1); mouse(false); ok(Game.builds.size() == 1, "campfire placed")
	# snapping
	Game.give("log", 30); Game.give("log", 30); Game.give("fibre", 20)
	p.build_id = "floor"; await wait(.3); mouse(); await wait(.1); mouse(false); await wait(.3); ok(Game.builds.size() == 2, "floor placed")
	p.build_id = "wall"; await wait(.4); mouse(); await wait(.1); mouse(false); await wait(.3)
	ok(Game.builds.size() == 3 and absf(Game.builds[2].pos.distance_to(Game.builds[1].pos) - 1.5) < .05, "wall snaps to the floor edge, offset %s" % [Game.builds[2].pos - Game.builds[1].pos])
	p.build_id = "roof"; await wait(.4); mouse(); await wait(.1); mouse(false); await wait(.2); ok(Game.builds.size() == 4 and absf(Game.builds[3].pos.y - Game.builds[1].pos.y - 3) < .05, "roof snaps above")
	p.build_id = ""
	key("esc"); await wait(.1); key("esc", false); await get_tree().process_frame; ok(get_tree().paused and ui.tab == "pause", "escape pauses"); ui.close(); ok(not get_tree().paused, "resume")
	# glide off a tower
	for q in g.pois:
		if q.kind == "tower":
			p.teleport(q.pos + Vector3(4, .5, 0), 0); await wait(.3); p._use_poi(q); await wait(1.4); ok(p.global_position.y > q.pos.y + 8 and p.is_on_floor(), "top of the tower"); Game.give("glider", 1); p.pitch = 0
			p.teleport(q.pos + Vector3(0, 22, 0), 0); await wait(.5); key("jump"); await wait(.1); key("jump", false); await wait(.5); ok(p.gliding, "glider opens"); var b := p.global_position; await wait(1.5); ok(Vector2(p.global_position.x - b.x, p.global_position.z - b.z).length() > 9, "glides forward"); break
	# swim, then stand on winter ice
	for x in range(-900, 900, 20):
		for z in range(-900, 900, 20):
			if g.height(x, z) < -4 and g.imask(x, z) > .95:
				p.teleport(Vector3(x, .5, z), 0); await wait(2.5); ok(p.swimming and p.global_position.y > -2, "swims in a lake"); Clock.day = 18; Clock.snap_smooth(); p.teleport(Vector3(x, .5, z), 0); await wait(1); ok(p.is_on_floor() and p.global_position.y > -.2, "walks on ice"); return
