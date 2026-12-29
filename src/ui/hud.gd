class_name Hud
extends Control
## Everything drawn over the world while playing.
var world: World
var notices: Array = []
var banners: Array = []
var ban_t := 0.0
var hurt_dirs: Array = []
var hitm := 0.0
var hit_head := false
var hit_kill := false
var sel_t := 0.0
var fade := 0.0
var fade_dir := 0.0
var hint := ""
var hint_t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	Events.notice.connect(func(t: String, i: String) -> void:
		for n: Array in notices:
			if n[0] == t: n[2] = 3.5; return
		notices.append([t, i, 3.5])
		if notices.size() > 6: notices.pop_front())
	Events.banner.connect(func(t: String, s: String, snd: String) -> void: banners.append([t, s, snd]))
	Events.hit_marker.connect(func(k: bool, h: bool) -> void: hitm = .25; hit_kill = k; hit_head = h; Sfx.play("click", -4, 1.5 if h else 1.0))
	Events.player_hurt.connect(func(p: Vector3) -> void: hurt_dirs.append([p, 1.2]))
	Events.inventory_changed.connect(func() -> void: sel_t = 2.2)
	Events.season_changed.connect(func(s: int) -> void: banners.append([DB.SEASONS[s], ["The island wakes up", "Long days and dry heat", "Leaves turn. Lay in food and wood", "Lakes freeze. Stay near a fire"][s], "discover"]))

func _process(dt: float) -> void:
	for n: Array in notices: n[2] -= dt
	notices = notices.filter(func(n: Array) -> bool: return n[2] > 0)
	for n: Array in hurt_dirs: n[1] -= dt
	hurt_dirs = hurt_dirs.filter(func(n: Array) -> bool: return n[1] > 0)
	hitm = maxf(0, hitm - dt); sel_t = maxf(0, sel_t - dt)
	if ban_t > 0:
		ban_t -= dt
		if ban_t <= 0: banners.pop_front()
	elif banners.size():
		ban_t = 4.2
		if banners[0][2] != "": Sfx.play(banners[0][2], -2, 1, 0)
	if fade_dir != 0: fade = clampf(fade + fade_dir * dt * 2.4, 0, 1); if fade >= 1: fade_dir = -.8
	elif fade > 0: fade = 0
	if fade <= 0 and fade_dir < 0: fade_dir = 0
	_hints(dt)
	queue_redraw()

const HINTS := [
	["move", "WASD to move, Shift to sprint, Space to jump"], ["gather", "Look at sticks, stones and flax and press E to gather"],
	["craft", "Press Tab for your pack. Craft a hatchet: 3 sticks, 3 stones, 2 fibre"], ["wood", "Fell a tree with the hatchet, then press B to build a campfire before dark"],
	["tent", "Build a tent. It is where you sleep and where you wake if you die"], ["explore", "Hollow diamonds on the compass are places nobody has mapped yet. Go and look"],
	["warden", "Five beacons are out. Each one has a Warden. Light all five"],
]
func _hints(dt: float) -> void:
	if not Settings.v.hints or not Game.playing: hint = ""; return
	hint_t += dt
	var i: int = Game.tut.get("hint", 0)
	if i >= HINTS.size(): hint = ""; return
	hint = HINTS[i][1]
	var done := false
	match HINTS[i][0]:
		"move": done = Game.player.global_position.distance_to(world.gen.spawn) > 7
		"gather": done = Game.count("stick") >= 3 and Game.count("stone") >= 3 and Game.count("fibre") >= 2 or Game.count("hatchet") > 0
		"craft": done = Game.count("hatchet") > 0
		"wood": done = Game.builds.any(func(b: Dictionary) -> bool: return b.id == "campfire")
		"tent": done = Game.home != Vector3.INF
		"explore": done = Game.found.size() >= 4
		"warden": done = hint_t > 25 or Game.lit() > 0
	if done and hint_t > 2: Game.tut.hint = i + 1; hint_t = 0

func txt(p: Vector2, s: String, size: int, c: Color, f: Font = Ui.body, al := 0, shadow := true) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x; p.x -= w * .5 if al == 1 else (w if al == 2 else 0.0)
	if shadow: draw_string_outline(f, p + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, c.a * .5))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

func diamond(p: Vector2, r: float, c: Color, fill := true) -> void:
	var a := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
	if fill: draw_colored_polygon(a.slice(0, 4), c)
	else: draw_polyline(a, c, 1.6, true)

func _draw() -> void:
	if not Game.playing: return
	var W := size.x; var H := size.y; var pl := Game.player; var c := Vector2(W, H) * .5
	# full screen states
	if pl.aim > .85 and Game.held_id() in ["rifle", "spyglass"]:
		var R := H * .43; var blk := Color(0, 0, 0, .97)
		draw_arc(c, R + W * .5, 0, TAU, 96, blk, W, false); draw_arc(c, R, 0, TAU, 96, Color(0, 0, 0), 5, true)
		if Game.held_id() == "rifle":
			draw_line(c - Vector2(R, 0), c + Vector2(R, 0), Color(0, 0, 0, .8), 1.5); draw_line(c - Vector2(0, R), c + Vector2(0, R), Color(0, 0, 0, .8), 1.5); draw_circle(c, 2, Color(.9, .15, .1))
	var low := clampf(1 - Game.hp / (Game.max_hp() * .35), 0, 1)
	if low > 0: _vignette(Color(.5, .02, .0, low * .5))
	if Game.warmth < 30: _vignette(Color(.7, .85, 1, (1 - Game.warmth / 30) * .4))
	for h: Array in hurt_dirs:
		var to: Vector3 = h[0] - pl.global_position; var a := atan2(to.x, to.z) - pl.rotation.y - PI; draw_arc(c, 120, -a - PI / 2 - .35, -a - PI / 2 + .35, 14, Color(.9, .12, .05, minf(1, h[1]) * .75), 9, true)
	_compass(W, pl)
	# crosshair
	if Game.hp > 0 and not Game.ui_open and pl.aim < .6:
		var it: Dictionary = DB.ITEMS[Game.held_id()] if Game.held_id() else {}
		if it.get("k", "") in ["gun", "bow"]:
			var g: float = 5 + (it.get("spread", .01) + pl.bloom + pl.velocity.length() * .0018) * 480 * (1 - pl.aim * .75) - (pl.draw * 6 if it.k == "bow" else 0.0)
			for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d * g, c + d * (g + 7), Color(1, 1, 1, .85), 1.6, true)
		else: draw_circle(c, 2, Color(1, 1, 1, .8))
	if hitm > 0:
		var k := Color(1, .3, .15) if hit_kill else (Color(1, .8, .3) if hit_head else Color.WHITE); k.a = hitm * 4
		for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: draw_line(c + d * 6, c + d * 13, k, 2, true)
	if pl.reload_t > 0: draw_arc(c, 20, -PI / 2, -PI / 2 + TAU * (1 - pl.reload_t / (DB.ITEMS[Game.held_id()].get("reload", 1.0) as float)), 32, Ui.EMB, 3, true)
	if pl.prompt != "" and not Game.ui_open: txt(c + Vector2(0, 64), pl.prompt, 22, Ui.INK, Ui.bold, 1)
	_vitals(H, pl); _hotbar(W, H); _ammo(W, H); _status(W)
	var y := H - 190
	for i in range(notices.size() - 1, -1, -1):
		var n: Array = notices[i]; var a: float = minf(1, n[2]); var ic := Ui.icon(n[1])
		if ic: draw_texture_rect(ic, Rect2(28, y - 24, 32, 32), false, Color(1, 1, 1, a))
		txt(Vector2(68 if ic else 30, y), n[0], 20, Color(Ui.INK, a), Ui.bold); y -= 32
	if ban_t > 0 and banners.size():
		var a := minf(1, minf((4.2 - ban_t) * 2, ban_t * 1.5)); var yy := H * .24
		txt(Vector2(c.x, yy), banners[0][0], 52, Color(Ui.INK, a), Ui.title, 1); draw_line(Vector2(c.x - 130 * a, yy + 18), Vector2(c.x + 130 * a, yy + 18), Color(Ui.EMB, a), 1.5); txt(Vector2(c.x, yy + 48), banners[0][1], 22, Color(Ui.INK, a * .85), Ui.body, 1)
	if hint != "" and ban_t <= 0 and not Game.ui_open:
		var w := Ui.body.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 44; draw_style_box(Ui.sb(Color(.04, .05, .055, .72), 4), Rect2(c.x - w * .5, 92, w, 38)); draw_rect(Rect2(c.x - w * .5, 92, 3, 38), Ui.EMB); txt(Vector2(c.x, 118), hint, 20, Ui.INK, Ui.body, 1, false)
	for b in world.spawner.list():
		if b.boss and b.state == "hunt":
			var w := 560.0; txt(Vector2(c.x, H - 142), b.title, 24, Ui.INK, Ui.title, 1); draw_rect(Rect2(c.x - w * .5, H - 130, w, 9), Color(0, 0, 0, .6)); draw_rect(Rect2(c.x - w * .5, H - 130, w * clampf(b.hp / b.data.hp, 0, 1), 9), Color(.86, .27, .1)); break
	if Settings.v.fps: txt(Vector2(W - 20, H - 12), "%d fps" % Engine.get_frames_per_second(), 16, Ui.DIM, Ui.body, 2)
	if fade > 0: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, fade))

func _vignette(c: Color) -> void:
	var W := size.x; var H := size.y; var z := Color(c, 0); var d := H * .3
	for q: Array in [[Vector2(0, 0), Vector2(W, 0), Vector2(W, d), Vector2(0, d)], [Vector2(0, H), Vector2(W, H), Vector2(W, H - d), Vector2(0, H - d)], [Vector2(0, 0), Vector2(0, H), Vector2(d, H), Vector2(d, 0)], [Vector2(W, 0), Vector2(W, H), Vector2(W - d, H), Vector2(W - d, 0)]]:
		draw_polygon(PackedVector2Array(q), PackedColorArray([c, c, z, z]))

static func poi_color(k: String) -> Color: return {"beacon": Color(1, .55, .2), "hearth": Color(1, .4, .2), "tower": Color(.65, .85, 1), "barrow": Color(.75, .6, .95), "mine": Color(.75, .6, .95), "circle": Color(.45, .8, 1), "spring": Color(.4, .9, .85), "cache": Color(1, .3, .25)}.get(k, Color(.95, .88, .7))

func _compass(W: float, pl: Player) -> void:
	if Game.under >= 0: txt(Vector2(W * .5, 44), "Underground", 20, Ui.DIM, Ui.title, 1); return
	var hw := 300.0; var cx := W * .5; var head := -pl.rotation.y; var px := hw / deg_to_rad(75)
	draw_line(Vector2(cx - hw, 50), Vector2(cx + hw, 50), Color(1, 1, 1, .22), 1); draw_line(Vector2(cx, 44), Vector2(cx, 56), Ui.EMB, 2)
	for i in 24:
		var d := wrapf(i * TAU / 24 - head, -PI, PI) * px
		if absf(d) > hw: continue
		var a := 1 - pow(absf(d) / hw, 3)
		if i % 6 == 0: txt(Vector2(cx + d, 38), ["N", "E", "S", "W"][i / 6], 22, Color(Ui.INK, a), Ui.bold, 1)
		elif i % 3 == 0: txt(Vector2(cx + d, 37), ["NE", "SE", "SW", "NW"][i / 6], 15, Color(Ui.DIM, a * .6), Ui.body, 1)
		else: draw_line(Vector2(cx + d, 46), Vector2(cx + d, 50), Color(1, 1, 1, .3 * a), 1)
	var marks: Array = []
	for p in world.gen.pois:
		var known := Game.found.has(p.id) or Game.tut.has("s%d" % p.id); var dist: float = p.pos.distance_to(pl.global_position)
		if p.kind == "cache":
			if Game.tut.has("map%d" % p.id) and not Game.looted.has("p%d_0" % p.id) and dist < 500: marks.append([p.pos, poi_color("cache"), true, dist])
		elif known and (p.kind in ["beacon", "hearth"] or not Game.found.has(p.id) or dist < 130): marks.append([p.pos, poi_color(p.kind), Game.found.has(p.id), dist])
		elif not known and dist < 270: marks.append([p.pos, Color(1, 1, 1, .9), false, dist])
	if Game.home != Vector3.INF: marks.append([Game.home, Color(.5, .95, .5), true, Game.home.distance_to(pl.global_position)])
	for m in Game.marks: marks.append([m.pos, Color(.95, .9, .3), true, Vector2(m.pos.x, m.pos.z).distance_to(Vector2(pl.global_position.x, pl.global_position.z))])
	for m in Game.bags: marks.append([m.pos, Color(.9, .5, .9), true, m.pos.distance_to(pl.global_position)])
	for m: Array in marks:
		var to: Vector3 = m[0] - pl.global_position; var d := wrapf(atan2(to.x, -to.z) - head, -PI, PI) * px
		if absf(d) > hw: continue
		diamond(Vector2(cx + d, 62), 6, m[1], m[2])
		if absf(d) < 24: txt(Vector2(cx + d, 86), "%dm" % int(m[3]), 14, m[1], Ui.body, 1)

func _vitals(H: float, pl: Player) -> void:
	var x := 28.0; var y := H - 118
	var rows := [["Health", Game.hp / Game.max_hp(), Color(.82, .25, .17)], ["Stamina", Game.stam / Game.max_stam(), Color(.85, .77, .4)], ["Food", Game.food / 100, Color(.78, .5, .24)], ["Water", Game.water / 100, Color(.3, .62, .82)], ["Warmth", Game.warmth / 100, Color(.95, .55, .3) if Game.warmth > 30 else Color(.6, .85, 1)]]
	for r: Array in rows:
		var big: bool = r[0] in ["Health", "Stamina"]; var h := 9.0 if big else 6.0; var w := 230.0
		var warn: bool = r[1] < .25 and fmod(Time.get_ticks_msec() * .001, .8) < .4
		txt(Vector2(x, y + h), r[0], 15, Color(Ui.INK, .75) if not warn else Color(1, .4, .3)); draw_rect(Rect2(x + 64, y, w, h), Color(0, 0, 0, .5)); draw_rect(Rect2(x + 64, y, w * clampf(r[1], 0, 1), h), r[2]); y += 20
	if pl.crouching: txt(Vector2(x, H - 124), "Crouched", 15, Ui.DIM)

func _hotbar(W: float, H: float) -> void:
	var s := 58.0; var x := W * .5 - (s + 6) * 4
	for i in Game.HOT:
		var r := Rect2(x + i * (s + 6), H - 80, s, s); var on := i == Game.sel
		draw_style_box(Ui.sb(Color(.04, .05, .055, .74 if on else .5), 5, Ui.EMB if on else Ui.LINE), r); slot_draw(self, r, Game.slots[i])
		txt(r.position + Vector2(5, 15), str(i + 1), 13, Ui.DIM)
	if sel_t > 0 and Game.held(): txt(Vector2(W * .5, H - 92), DB.item_name(Game.held_id()), 20, Color(Ui.INK, minf(1, sel_t)), Ui.bold, 1)

static func slot_draw(c: Control, r: Rect2, s: Variant) -> void:
	if not s: return
	var ic := Ui.icon(s.id)
	if ic: c.draw_texture_rect(ic, r.grow(-4), false)
	else: c.draw_string(Ui.body, r.position + Vector2(5, 34), DB.item_name(s.id).left(7), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Ui.INK)
	var t := ""
	if s.n > 1: t = str(s.n)
	elif s.has("a"): t = str(s.a)
	elif s.has("w"): t = "%d/4" % s.w
	if t: var w := Ui.bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x; c.draw_string_outline(Ui.bold, r.end - Vector2(w + 5, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, .8)); c.draw_string(Ui.bold, r.end - Vector2(w + 5, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Ui.INK)
	if s.has("d"):
		var f: float = s.d / DB.ITEMS[s.id].dur; c.draw_rect(Rect2(r.position + Vector2(5, r.size.y - 5), Vector2((r.size.x - 10) * f, 3)), Color(.4, .85, .4).lerp(Color(.9, .25, .15), 1 - f))

func _ammo(W: float, H: float) -> void:
	var s: Variant = Game.held()
	if not s or not DB.ITEMS[s.id].has("ammo"): return
	var it: Dictionary = DB.ITEMS[s.id]; var n := Game.count(it.ammo)
	if it.k == "gun": txt(Vector2(W - 90, H - 36), str(s.a), 46, Ui.INK if s.a > 0 else Color(1, .4, .3), Ui.bold, 2); txt(Vector2(W - 82, H - 36), "/ %d" % n, 22, Ui.DIM)
	else: txt(Vector2(W - 40, H - 36), str(n), 40, Ui.INK, Ui.bold, 2)

func _status(W: float) -> void:
	var red := Clock.is_red_moon(); txt(Vector2(W - 28, 42), "%s, day %d" % [DB.SEASONS[Clock.season()], Clock.season_day()], 22, Ui.INK, Ui.title, 2)
	txt(Vector2(W - 28, 68), "%s   %s" % [Clock.hours_text(), "Red moon" if red else (Clock.weather.capitalize() if world.atmos.cold_here < .6 or Clock.weather not in ["rain", "storm"] else ("Snow" if Clock.weather == "rain" else "Blizzard"))], 18, Ui.DIM if not red else Color(1, .35, .25), Ui.body, 2)
	txt(Vector2(W - 28, 92), "Feels %d°C" % int(Game.feels), 18, Ui.DIM if Game.feels > 6 else Color(.6, .85, 1), Ui.body, 2)
