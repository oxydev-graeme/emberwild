extends Node
## Everything that survives a save: player stats, pack, discoveries, buildings, world changes.
const SAVE := "user://emberwild.sav"
const VERSION := 1
const SLOTS := 32
const HOT := 8
var arg := {}
var arg_tool := false        # running from a script: do not touch window or saves
var world: World
var player: Player
var playing := false
var ui_open := false
var world_seed := 0
# vitals
var hp := 100.0; var stam := 100.0; var food := 80.0; var water := 80.0; var warmth := 80.0
var feels := 15.0            # felt temperature, display only
var sheltered := false
var slots: Array = []
var sel := 0
var found := {}              # poi id -> true
var looted := {}
var relics := {}
var pages := {}
var beacons := [false, false, false, false, false]
var hearth := 0              # 0 dark, 1 burning (fight on), 2 won
var removed := {}            # chunk -> {idx: day due back}
var builds: Array[Dictionary] = []
var bags: Array[Dictionary] = []
var marks: Array[Dictionary] = []
var explored := PackedByteArray()
var explored_dirty := true
var home := Vector3.INF
var under := -1              # poi id while underground
var surface := Vector3.ZERO
var tut := {}
var kills := 0
var god := false
const EX := 128

func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		arg[kv[0]] = kv[1] if kv.size() > 1 else "1"
	arg_tool = arg.has("shot") or arg.has("test")

func reset(s: int) -> void:
	world_seed = s
	hp = 100; stam = 100; food = 80; water = 75; warmth = 80
	slots.clear(); slots.resize(SLOTS)
	sel = 0
	found = {}; looted = {}; relics = {}; pages = {}; beacons = [false, false, false, false, false]; hearth = 0
	removed = {}; builds = []; bags = []; marks = []; home = Vector3.INF; under = -1; tut = {}; kills = 0
	explored = PackedByteArray(); explored.resize(EX * EX); explored_dirty = true
	Clock.reset()
	add("revolver", 1); slots[0].a = 6
	add("rounds", 12); add("bandage", 2); add("berries", 5)
	var t: Variant = slots[3]; slots[3] = slots[1]; slots[1] = t   # ammo out of the way

func max_hp() -> float: return 100.0 + (30.0 if beacons[0] else 0.0) + rank() * 3.0
func max_stam() -> float: return 100.0 + (40.0 if beacons[3] else 0.0) + rank() * 4.0
func lit() -> int: return beacons.count(true)
const RANK_AT := [0, 4, 10, 18, 28, 40, 54, 70]
func finds() -> int: return found.size() + relics.size()
func rank() -> int:
	var r := 0
	for i in RANK_AT.size():
		if finds() >= RANK_AT[i]: r = i
	return r

# ---- pack ----
func count(id: String) -> int:
	var n := 0
	for s: Variant in slots:
		if s and s.id == id: n += s.n
	return n

func add(id: String, n: int, extra := {}) -> int:
	var st: int = DB.ITEMS[id].s
	if st > 1:
		for s: Variant in slots:
			if n > 0 and s and s.id == id and s.n < st:
				var k := mini(n, st - s.n); s.n += k; n -= k
	var order := range(SLOTS)
	if DB.ITEMS[id].k in ["mat", "ammo"]: order = range(HOT, SLOTS) + range(HOT)
	for i: int in order:
		if n <= 0: break
		if slots[i] == null:
			var k := mini(n, st); n -= k
			slots[i] = {id = id, n = k}
			slots[i].merge(extra)
			if DB.ITEMS[id].has("dur") and not extra.has("d"): slots[i].d = DB.ITEMS[id].dur
			if DB.ITEMS[id].k == "gun" and not extra.has("a"): slots[i].a = 0
			if id == "canteen" and not extra.has("w"): slots[i].w = 0
	Events.inventory_changed.emit()
	return n

func give(id: String, n: int, quiet := false) -> void:
	if n <= 0: return
	var left := add(id, n)
	if left < n and not quiet: Events.notice.emit("+%d %s" % [n - left, DB.item_name(id)], id)
	if left > 0:
		Events.notice.emit("Pack full", "")
		if world and player: world.drop_bag(player.global_position, [{id = id, n = left}])

func take(id: String, n: int) -> bool:
	if count(id) < n: return false
	for i in range(SLOTS - 1, -1, -1):
		var s: Variant = slots[i]
		if n > 0 and s and s.id == id:
			var k := mini(n, s.n); s.n -= k; n -= k
			if s.n <= 0: slots[i] = null
	Events.inventory_changed.emit()
	return true

func can(c: Dictionary) -> bool:
	for k: String in c:
		if count(k) < c[k]: return false
	return true

func pay(c: Dictionary) -> bool:
	if not can(c): return false
	for k: String in c: take(k, c[k])
	return true

func held() -> Variant: return slots[sel]
func held_id() -> String: return slots[sel].id if slots[sel] else ""
func wear_warmth() -> float:
	var b := 0.0
	for s: Variant in slots:
		if s and DB.ITEMS[s.id].has("warmth"): b = maxf(b, DB.ITEMS[s.id].warmth)
	return b

func craft(r: Dictionary) -> bool:
	if not pay(r.c): return false
	give(r.o, r.get("q", 1))
	Sfx.play("craft" if r.at != "fire" else "ignite", -6)
	return true

## Using an item from the pack or hotbar.
func use(i: int) -> bool:
	var s: Variant = slots[i]
	if not s: return false
	var it: Dictionary = DB.ITEMS[s.id]
	match it.k:
		"food", "med":
			food = clampf(food + it.get("food", 0), 0, 100); water = clampf(water + it.get("water", 0), 0, 100)
			hp = clampf(hp + it.get("hp", 0), 1, max_hp()); warmth = clampf(warmth + it.get("warm", 0), 0, 100)
			Sfx.play("drink" if s.id in ["tea", "tonic"] else ("craft" if it.k == "med" else "eat"), -5)
		"canteen":
			if s.w <= 0:
				Events.notice.emit("The canteen is empty", "canteen"); return false
			s.w -= 1; water = minf(100, water + 30); Sfx.play("drink", -4)
			Events.inventory_changed.emit(); return true
		"use":
			return read_map(i)
		_: return false
	s.n -= 1
	if s.n <= 0: slots[i] = null
	Events.inventory_changed.emit()
	return true

func read_map(i: int) -> bool:
	for p in world.gen.pois:
		if p.kind == "cache" and not looted.has("p%d_0" % p.id) and not tut.has("map%d" % p.id):
			tut["map%d" % p.id] = true
			slots[i].n -= 1
			if slots[i].n <= 0: slots[i] = null
			Events.inventory_changed.emit()
			Events.banner.emit("Cache marked", "Look for the red cross in " + DB.BIOMES[p.biome], "discover")
			return true
	Events.notice.emit("You have found every cache on this island", "map")
	return false

func poi_known(p: Dictionary) -> bool:
	return found.has(p.id) or (p.kind == "cache" and tut.has("map%d" % p.id))

func discover(p: Dictionary) -> void:
	if found.has(p.id): return
	var r0 := rank()
	found[p.id] = true
	if p.kind != "cache":
		Events.banner.emit(p.name, "Landmark discovered  ·  " + DB.BIOMES[p.biome], "discover")
	Events.poi_found.emit(p)
	check_rank(r0)

func check_rank(r0: int) -> void:
	if rank() > r0:
		hp = max_hp()
		Events.banner.emit(DB.RANKS[rank()], "Explorer rank up. Health and stamina increased", "relic")
	Events.stats_changed.emit()

func reveal(pos: Vector3, radius: float) -> void:
	var c := (Vector2(pos.x, pos.z) + Vector2.ONE * 1280.0) / 20.0; var r := radius / 20.0
	for y in range(maxi(0, int(c.y - r)), mini(EX, int(c.y + r) + 2)):
		for x in range(maxi(0, int(c.x - r)), mini(EX, int(c.x + r) + 2)):
			var v := int(255.0 * smoothstep(r, r * .75, Vector2(x + .5, y + .5).distance_to(c)))
			if v > explored[y * EX + x]: explored[y * EX + x] = v; explored_dirty = true
func explored_pct() -> int:
	var a := 0; var t := 0
	for y in EX:
		for x in EX:
			if Vector2(x - 63.5, y - 63.5).length() < 56.0:
				t += 1
				if explored[y * EX + x] > 100: a += 1
	return a * 100 / t

# ---- save ----
const KEEP := ["world_seed", "hp", "stam", "food", "water", "warmth", "slots", "sel", "found", "looted", "relics", "pages", "beacons", "hearth", "removed", "builds", "bags", "marks", "explored", "home", "tut", "kills"]
func has_save() -> bool: return FileAccess.file_exists(SAVE)
func save_game(path := SAVE) -> void:
	if not playing or hp <= 0 or (arg_tool and path == SAVE): return
	var d := {version = VERSION, clock = Clock.to_save()}
	for k: String in KEEP: d[k] = get(k)
	d.pos = surface if under >= 0 else player.global_position
	d.yaw = player.rotation.y
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		Events.notice.emit("Could not save the game", ""); return
	f.store_var(d); f.close()
	DirAccess.rename_absolute(path + ".tmp", path)
func load_data(path := SAVE) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return {}
	var d: Variant = f.get_var()
	return d if d is Dictionary and d.get("version", 0) == VERSION else {}
func apply_data(d: Dictionary) -> void:
	reset(d.world_seed)
	for k: String in KEEP:
		if get(k) is Array and (get(k) as Array).is_typed(): (get(k) as Array).assign(d[k])
		else: set(k, d[k])
	explored_dirty = true
	Clock.from_save(d.clock)
