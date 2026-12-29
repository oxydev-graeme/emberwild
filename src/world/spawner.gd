class_name Spawner
extends Node3D
## Keeps wildlife and Hollows around the player, and runs the Hearth fight.
var world: World
var t := 3.0
var wave_t := 0.0
var wave := 0
var flame: Node3D          # the Hearth while it is being fought over
const FAUNA := [
	{rabbit = 4, deer = 5, boar = 2, wolf = 1, bear = .4}, {rabbit = 2, boar = 3, wolf = 1},
	{rabbit = 2, deer = 3, wolf = 3, bear = .8}, {jackal = 3, rabbit = 3, goat = 1}, {goat = 5, wolf = 1.4, bear = .6},
]

func list() -> Array[Creature]:
	var a: Array[Creature] = []
	for c in get_children():
		if c is Creature and not c.dead and not c.is_queued_for_deletion(): a.append(c)
	return a

func spawn(kind: String, pos: Vector3, lair := false) -> Creature:
	var c := Creature.new(); c.kind = kind; c.world = world; c.lair = lair
	add_child(c); c.global_position = pos
	return c

func _process(dt: float) -> void:
	if not Game.playing or Game.under >= 0 or Game.arg.has("empty"): return
	var pp := Game.player.global_position
	_wardens(pp)
	if Game.hearth == 1: _siege(dt, pp); return
	if is_instance_valid(flame): flame.queue_free(); flame = null
	t -= dt
	if t > 0: return
	t = 2.2
	var wild := 0; var holl := 0
	for c in list():
		if c.boss: continue
		var d := c.global_position.distance_to(pp)
		if d > 150 or (c.data.ai == "hollow" and not c.lair and not Clock.is_night() and d > 30): c.queue_free(); continue
		if c.data.ai == "hollow": holl += 1
		else: wild += 1
	var a := randf() * TAU; var d := randf_range(55, 95)
	var p := pp + Vector3(cos(a) * d, 0, sin(a) * d); p.y = world.gen.height(p.x, p.z)
	if p.y < .6: return
	var b := world.gen.biome(p.x, p.z)
	if Clock.is_night():
		var red := Clock.is_red_moon()
		var cap := mini(2 + Clock.day / 3 + Game.lit(), 9) + (5 if red else 0)
		if holl < cap and not world.in_safe(p):
			var r := randf(); var k := "husk"
			if Clock.day > 6 and r < .1 + Game.lit() * .02: k = "brute"
			elif Clock.day > 2 and r < .4: k = "stalker"
			var c := spawn(k, p + Vector3(0, .4, 0)); c.enraged = red
			if red or randf() < .5: c.lead = pp
	if wild < 9:
		var tot := 0.0; var f: Dictionary = FAUNA[b]
		for k: String in f: tot += f[k]
		var r := randf() * tot
		for k: String in f:
			r -= f[k]
			if r <= 0:
				if world.in_safe(p) and DB.CREATURES[k].ai != "prey": return
				var n := randi_range(2, 3) if k in ["wolf", "jackal", "deer"] else 1
				if k in ["wolf", "jackal"] and Clock.day < 2: n = 1
				for i in n:
					var q := p + Vector3(i * 2.5, 0, randf_range(-2, 2)); q.y = world.gen.height(q.x, q.z) + .4; spawn(k, q)
				return

func _wardens(pp: Vector3) -> void:
	for p in world.gen.pois:
		if p.kind != "beacon" or Game.beacons[p.idx] or Game.looted.has("w%d" % p.idx): continue
		var d := pp.distance_to(p.pos)
		if d < 34 and not is_instance_valid(p.get("boss")):
			var o := Vector3(sin(p.yaw), 0, cos(p.yaw)) * 7.0
			var c := spawn("warden", p.pos + o + Vector3(0, .3, 0)); c.title = DB.WARDENS[p.idx]; c.tag = "w%d" % p.idx; c.lead = p.pos; p.boss = c
			Events.banner.emit(DB.WARDENS[p.idx].get_slice(",", 0), DB.WARDENS[p.idx].get_slice(", ", 1), "boss")
		elif d > 130 and is_instance_valid(p.get("boss")): p.boss.queue_free()

func start_siege() -> void:
	Game.hearth = 1; wave = 0; wave_t = 4.0
	for p in world.gen.pois:
		if p.kind == "hearth": flame = world.make_fire(5.0, 34.0); flame.position.y = 2.8; p.node.add_child(flame)
	Clock.hour = Clock.sunset() + 1.0; Clock.weather = "clear"; Clock.weather_left = 12

func _siege(dt: float, pp: Vector3) -> void:
	var h: Dictionary
	for p in world.gen.pois:
		if p.kind == "hearth": h = p
	if pp.distance_to(h.pos) > 140.0:
		Game.hearth = 0; Events.banner.emit("The Hearth gutters out", "Return and light it again", "death")
		for c in list(): c.queue_free()
		return
	wave_t -= dt
	if wave_t > 0 and not (list().is_empty() and wave_t < 14): return
	wave += 1
	if wave <= 4:
		wave_t = 38; Events.banner.emit("Wave %d" % wave, "Hold the Hearth", "hollow_scream")
		for i in 3 + wave * 2:
			var a := randf() * TAU; var p: Vector3 = h.pos + Vector3(cos(a), 0, sin(a)) * randf_range(38, 52); p.y = world.gen.height(p.x, p.z) + .5
			var c := spawn("brute" if i == 0 and wave > 1 else ("stalker" if i % 3 == 1 else "husk"), p); c.enraged = true; c.lead = h.pos
	elif wave == 5:
		wave_t = 1e9
		var p: Vector3 = h.pos + Vector3(sin(h.yaw), 0, cos(h.yaw)) * 24.0; p.y = world.gen.height(p.x, p.z) + .5
		var c := spawn("king", p); c.enraged = true; c.title = "The Hollow King"; c.tag = "king"; c.lead = h.pos
		Events.banner.emit("The Hollow King", "He carried the flame first", "boss")
