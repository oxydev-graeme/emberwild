class_name WorldGen
extends RefCounted
## Builds the whole island from a seed: heights, biome weights, landmark sites and every prop.
## Pure data, no nodes, so tests can run it headless.
const N := 1024
const STEP := 2.5
const HALF := (N - 1) * STEP * .5
const CHUNK := 80.0
const CN := 32
const RADIUS := 1210.0
## prop types
enum P { OAK, BIRCH, PINE, WILLOW, PALM, DEAD, CACTUS, ROCK, BOULDER, IRON, SULPHUR, BUSH, SHROOM, STICK, STONE, FLAX, FERN, FLOWER, REED, LOGFALL }
const TREES := [P.OAK, P.BIRCH, P.PINE, P.WILLOW, P.PALM, P.DEAD]

var world_seed := 1
var h := PackedFloat32Array()
var bio := PackedByteArray()     # RGBA8 marsh frost red crown, N/2 square
var mask := PackedByteArray()    # island mask, N/2 square
var pois: Array[Dictionary] = []
var props: Array = []            # per chunk {t:PackedByteArray, p:PackedVector3Array, r:PackedFloat32Array, s:PackedFloat32Array}
var spawn := Vector3.ZERO
var anchors: Array[Vector2] = []
var n_warp := FastNoiseLite.new()
var n_hill := FastNoiseLite.new()
var n_ridge := FastNoiseLite.new()
var n_detail := FastNoiseLite.new()
var n_lake := FastNoiseLite.new()
var n_wood := FastNoiseLite.new()
var _rows: Array = []
var _brows: Array = []
var flats: Array = []

func setup(s: int) -> void:
	world_seed = s
	var k := 0
	for a: Array in [[n_warp, .0032, 3], [n_hill, .0052, 4], [n_ridge, .0042, 4], [n_detail, .03, 2], [n_lake, .0042, 2], [n_wood, .013, 2]]:
		var n: FastNoiseLite = a[0]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.seed = s * 7 + k; n.frequency = a[1]; n.fractal_octaves = a[2]
		k += 1
	n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	var r := RandomNumberGenerator.new()
	r.seed = s
	var rot := r.randf() * TAU
	anchors.clear()
	anchors.append(Vector2.ZERO)  # crown in the middle, others around it
	for i in 4:
		anchors.append(Vector2.from_angle(rot + i * TAU / 4 + r.randf_range(-.18, .18)) * 720.0)

func generate(progress := Callable()) -> void:
	_rows.resize(N); _brows.resize(N / 2)
	var g := WorkerThreadPool.add_group_task(_height_row, N, -1, true)
	while not WorkerThreadPool.is_group_task_completed(g):
		if progress.is_valid(): progress.call(.45 * WorkerThreadPool.get_group_processed_element_count(g) / N, "Raising the island")
		OS.delay_msec(12)
	WorkerThreadPool.wait_for_group_task_completion(g)
	h = PackedFloat32Array(); bio = PackedByteArray(); mask = PackedByteArray()
	for z in N: h.append_array(_rows[z])
	for z in N / 2:
		bio.append_array(_brows[z][0]); mask.append_array(_brows[z][1])
	_rows.clear(); _brows.clear()
	if progress.is_valid(): progress.call(.5, "Placing landmarks")
	_place_pois()
	props.resize(CN * CN)
	g = WorkerThreadPool.add_group_task(_chunk_props, CN * CN, -1, true)
	while not WorkerThreadPool.is_group_task_completed(g):
		if progress.is_valid(): progress.call(.55 + .35 * WorkerThreadPool.get_group_processed_element_count(g) / (CN * CN), "Growing the forests")
		OS.delay_msec(12)
	WorkerThreadPool.wait_for_group_task_completion(g)

## order: green marsh frost red crown
func weights(x: float, z: float) -> PackedFloat32Array:
	var w := PackedFloat32Array([0, 0, 0, 0, 0])
	var wx := x + n_warp.get_noise_2d(x, z) * 260.0
	var wz := z + n_warp.get_noise_2d(x + 5000, z - 3000) * 260.0
	var sum := 0.0
	for i in 5:
		var d := Vector2(wx, wz).distance_to(anchors[i])
		if i == 0: d *= 1.42
		var v := pow(1.0 / (d + 30.0), 9.0) * 1e20
		w[4 if i == 0 else i - 1] = v
		sum += v
	for i in 5: w[i] /= sum
	return w

func island(x: float, z: float) -> float:
	var d := sqrt(x * x + z * z) + n_warp.get_noise_2d(x * 1.4 + 900, z * 1.4) * 230.0
	return smoothstep(RADIUS, RADIUS - 330.0, d)

func _height_row(zi: int) -> void:
	var row := PackedFloat32Array(); row.resize(N)
	var even := zi % 2 == 0
	var b := PackedByteArray(); var m := PackedByteArray()
	var z := zi * STEP - HALF
	for xi in N:
		var x := xi * STEP - HALF
		var im := island(x, z)
		var w: PackedFloat32Array
		if im <= 0.0:
			var isl := n_lake.get_noise_2d(x * 1.6 + 7000, z * 1.6)
			row[xi] = -14.0 + maxf(0.0, isl - .42) * 70.0   # a few skerries out at sea
			w = PackedFloat32Array([1, 0, 0, 0, 0])
		else:
			w = weights(x, z)
			var hill := n_hill.get_noise_2d(x, z)
			var ridge := n_ridge.get_noise_2d(x, z) * .5 + .5
			var det := n_detail.get_noise_2d(x, z)
			var y := 0.0
			y += w[0] * (11.0 + hill * 15.0 + det * 1.3)
			y += w[1] * (1.5 + hill * 3.4 + det * 1.7)
			y += w[2] * (20.0 + hill * 20.0 + ridge * 16.0 + det)
			if w[3] > .01:
				var t := (hill * .5 + .5) * 6.0
				var f := floorf(t); var fr := t - f
				var mesa := (f + smoothstep(.72, 1.0, fr)) / 6.0
				y += w[3] * (5.0 + mesa * 62.0 + det * 1.2)
			if w[4] > .01:
				y += w[4] * (34.0 + ridge * ridge * 130.0 * smoothstep(.2, 1.0, w[4]) + hill * 14.0 + det * 2.0)
			var lk := smoothstep(.34, .62, n_lake.get_noise_2d(x, z)) * (w[0] + w[2]) * smoothstep(.75, 1.0, im)
			y = lerpf(y, -5.0, lk)
			row[xi] = lerpf(-14.0, y, smoothstep(0.0, 1.0, im)) if im < 1.0 else y
			if im < .75 and row[xi] > 0.0 and row[xi] < 7.0:   # widen beaches
				row[xi] = lerpf(row[xi] * .4, row[xi], row[xi] / 7.0)
		if even and xi % 2 == 0:
			for i in 4: b.append(int(w[i + 1] * 255.0))
			m.append(int(im * 255.0))
	_rows[zi] = row
	if even: _brows[zi / 2] = [b, m]

func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / STEP, 0.0, N - 1.001)
	var fz := clampf((z + HALF) / STEP, 0.0, N - 1.001)
	var xi := int(fx); var zi := int(fz)
	var tx := fx - xi; var tz := fz - zi
	var i := zi * N + xi
	return lerpf(lerpf(h[i], h[i + 1], tx), lerpf(h[i + N], h[i + N + 1], tx), tz)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 2, z) - height(x + 2, z), 4.0, height(x, z - 2) - height(x, z + 2)).normalized()

func bw(x: float, z: float) -> Color:
	var n := N / 2
	var xi := clampi(int((x + HALF) / STEP * .5), 0, n - 1)
	var zi := clampi(int((z + HALF) / STEP * .5), 0, n - 1)
	var i := (zi * n + xi) * 4
	return Color(bio[i] / 255.0, bio[i + 1] / 255.0, bio[i + 2] / 255.0, bio[i + 3] / 255.0)

func imask(x: float, z: float) -> float:
	var n := N / 2
	return mask[clampi(int((z + HALF) / STEP * .5), 0, n - 1) * n + clampi(int((x + HALF) / STEP * .5), 0, n - 1)] / 255.0

func biome(x: float, z: float) -> int:
	var c := bw(x, z)
	var g := 1.0 - c.r - c.g - c.b - c.a
	var a := [g, c.r, c.g, c.b, c.a]
	var best := 0
	for i in 5:
		if a[i] > a[best]: best = i
	return best

func is_fresh(x: float, z: float) -> bool:
	return imask(x, z) > .8

func flatten(c: Vector2, r: float, y: float, blend := 14.0) -> void:
	var R := r + blend
	for zi in range(maxi(0, int((c.y - R + HALF) / STEP)), mini(N - 1, int((c.y + R + HALF) / STEP) + 1) + 1):
		for xi in range(maxi(0, int((c.x - R + HALF) / STEP)), mini(N - 1, int((c.x + R + HALF) / STEP) + 1) + 1):
			var d := Vector2(xi * STEP - HALF, zi * STEP - HALF).distance_to(c)
			if d < R:
				var i := zi * N + xi
				h[i] = lerpf(y, h[i], smoothstep(r, R, d))

## [kind, how many, biome (-1 any), flat radius, clear radius, spacing]
const SITES := [
	["beacon", 1, 0, 11.0, 17.0], ["beacon", 1, 1, 11.0, 17.0], ["beacon", 1, 2, 11.0, 17.0], ["beacon", 1, 3, 11.0, 17.0], ["beacon", 1, 4, 11.0, 17.0],
	["hearth", 1, 4, 17.0, 24.0], ["wreck", 5, -2, 0.0, 9.0],
	["ancient", 2, 0, 5.0, 20.0], ["spring", 1, 2, 7.0, 11.0], ["spring", 1, 4, 7.0, 11.0], ["bones", 2, 3, 6.0, 13.0],
	["idol", 2, 1, 6.0, 10.0], ["arch", 2, 3, 5.0, 12.0], ["arch", 1, 4, 5.0, 12.0],
	["tower", 2, 0, 5.0, 9.0], ["tower", 1, 1, 5.0, 9.0], ["tower", 2, 2, 5.0, 9.0], ["tower", 2, 3, 5.0, 9.0], ["tower", 1, 4, 5.0, 9.0],
	["barrow", 2, 0, 9.0, 13.0], ["barrow", 1, 1, 9.0, 13.0], ["barrow", 1, 2, 9.0, 13.0],
	["mine", 1, 2, 8.0, 12.0], ["mine", 2, 3, 8.0, 12.0], ["mine", 1, 4, 8.0, 12.0],
	["circle", 2, 0, 10.0, 14.0], ["circle", 1, 1, 10.0, 14.0], ["circle", 1, 2, 10.0, 14.0], ["circle", 1, 4, 10.0, 14.0],
	["cabin", 5, 0, 6.0, 10.0], ["cabin", 2, 1, 6.0, 10.0], ["cabin", 3, 2, 6.0, 10.0], ["cabin", 1, 3, 6.0, 10.0],
	["ruin", 2, 0, 9.0, 13.0], ["ruin", 2, 1, 9.0, 13.0], ["ruin", 1, 2, 9.0, 13.0], ["ruin", 2, 3, 9.0, 13.0], ["ruin", 1, 4, 9.0, 13.0],
	["camp", 4, 0, 5.0, 8.0], ["camp", 2, 1, 5.0, 8.0], ["camp", 3, 2, 5.0, 8.0], ["camp", 4, 3, 5.0, 8.0], ["camp", 2, 4, 5.0, 8.0],
	["cache", 10, -1, 0.0, 2.0],
]
const FIRST := {
	"tower": ["Crow's", "Lantern", "Hollin", "Saltview", "Farsight", "Widow's", "Kestrel", "Greywatch", "Thorn"],
	"barrow": ["Nine Kings", "Sleeper's", "Cold Hand", "Rootbound", "Whisper"],
	"mine": ["Deepcut", "Sallow", "Redvein", "Lastlight", "Copperjaw"],
	"cabin": ["Marta's", "Trapper's", "Hobb's", "Old Fen", "Birchend", "The Tanner's", "Quill's", "Lowmarsh", "Elk Run", "Pedlar's", "Far", "Whitlock's"],
	"ruin": ["Eastmere", "Vael", "Saint Orrin's", "Harrowgate", "Low Chapel", "Tamsin's", "Drowned", "Ashfold", "Ninestone"],
	"circle": ["Maiden", "Singing", "Hunched", "Winter", "Patient", "Tall"],
	"arch": ["Giant's", "Needle", "Broken", "Sunset"], "spring": ["Steaming", "Kettle", "Quiet"],
	"wreck": ["The Marigold", "The Patience", "The Grey Gull", "The Second Son", "The Adder"],
	"ancient": ["Grandfather Oak", "The Listening Tree"], "bones": ["The Long Skeleton", "Leviathan's Rest"], "idol": ["The Sunken Face", "The Reed Idol"],
	"camp": [], "cache": [], "beacon": [], "hearth": [],
}
const SUFFIX := {"tower": " Tower", "barrow": " Barrow", "mine": " Mine", "cabin": " Cabin", "ruin": " Ruins", "circle": " Stones", "arch": " Arch", "spring": " Spring"}

func _place_pois() -> void:
	pois.clear(); flats.clear()
	var r := RandomNumberGenerator.new(); r.seed = world_seed + 99
	var used := {}
	var names := {}
	for k: String in FIRST:
		var a: Array = FIRST[k].duplicate()
		for i in range(a.size() - 1, 0, -1):
			var j := r.randi() % (i + 1); var t: Variant = a[i]; a[i] = a[j]; a[j] = t
		names[k] = a
	for s: Array in SITES:
		for c in s[1]:
			var kind: String = s[0]
			var best := Vector2.ZERO; var bs := -1e9
			for tries in 260:
				var p := Vector2(r.randf_range(-1, 1), r.randf_range(-1, 1)) * RADIUS
				if s[2] >= 0:
					p = anchors[0 if s[2] == 4 else s[2] + 1] + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * (330.0 if s[2] == 4 else 470.0)
				var y := height(p.x, p.y)
				var im := imask(p.x, p.y)
				var sc := r.randf() * .5
				if s[2] == -2:   # shoreline
					if y < .2 or y > 1.6 or im > .72: continue
				else:
					if y < 1.6 or im < .5: continue
					if s[2] >= 0 and biome(p.x, p.y) != s[2]: continue
				var near := 1e9
				for q in pois: near = minf(near, p.distance_to(q.p2))
				if near < (s[4] + 26.0): continue
				sc += minf(near, 260.0) / 110.0
				var rad: float = maxf(s[3], 4.0)
				var slope := 0.0
				for a in 6:
					var o := Vector2.from_angle(a * TAU / 6) * (rad + 5.0)
					var hh := height(p.x + o.x, p.y + o.y)
					slope = maxf(slope, absf(hh - y))
					if hh < .8 and s[2] != -2: slope += 6.0
				sc -= slope / rad * 3.2
				if kind == "tower" or kind == "beacon": sc += y / 45.0
				if kind == "ancient": sc -= absf(n_wood.get_noise_2d(p.x, p.y)) * .5
				if sc > bs: bs = sc; best = p
			if bs < -1e8: continue
			var y2 := maxf(height(best.x, best.y), 1.7 if s[2] != -2 else .3)
			if s[3] > 0.0: flatten(best, s[3], y2, 38.0 if s[2] in [3, 4] else 24.0)
			used[kind] = used.get(kind, 0) + 1
			var nm := ""
			match kind:
				"beacon": nm = DB.BIOMES[s[2]].trim_prefix("The ") + " Beacon"
				"hearth": nm = "The Hearth"
				"camp": nm = "Abandoned Camp"
				"cache": nm = "Buried Cache"
				_:
					var a: Array = names[kind]
					nm = (a.pop_back() if a.size() else "Forgotten") + SUFFIX.get(kind, "")
			pois.append({id = pois.size(), kind = kind, name = nm, p2 = best, pos = Vector3(best.x, y2, best.y), yaw = r.randf() * TAU, biome = biome(best.x, best.y), clear = s[4], idx = s[2], seed = r.randi()})
	# start on a beach by a wreck, on the greenwood side
	var bw_ := 1e9
	for q in pois:
		if q.kind == "wreck":
			var d: float = q.p2.distance_to(anchors[1])
			if d < bw_: bw_ = d; spawn = q.pos
	var inl := -Vector2(spawn.x, spawn.z).normalized()
	for i in range(4, 40):
		var p := Vector2(spawn.x, spawn.z) + inl * i * 2.0
		if height(p.x, p.y) > .7 and i > 5:
			spawn = Vector3(p.x, height(p.x, p.y), p.y); break
	for i in 12:   # relics go to the places worth the walk
		pass
	var spots: Array[Dictionary] = []
	for k: String in ["barrow", "mine", "ancient", "idol", "bones", "ruin"]:
		for q in pois:
			if q.kind == k: spots.append(q)
	for i in mini(12, spots.size()): spots[i].relic = i
	var pg := 0
	for k: String in ["cabin", "wreck", "camp"]:
		for q in pois:
			if q.kind == k and pg < DB.PAGES.size(): q.page = pg; pg += 1

func _chunk_props(ci: int) -> void:
	var cx := ci % CN; var cz := ci / CN
	var ox := cx * CHUNK - CN * CHUNK * .5; var oz := cz * CHUNK - CN * CHUNK * .5
	var t := PackedByteArray(); var ps := PackedVector3Array(); var rs := PackedFloat32Array(); var ss := PackedFloat32Array()
	var r := RandomNumberGenerator.new(); r.seed = hash(Vector3i(world_seed, cx, cz))
	var near: Array = []
	var mid := Vector2(ox + CHUNK * .5, oz + CHUNK * .5)
	for q in pois:
		if q.p2.distance_to(mid) < 60.0 + q.clear: near.append(q)
	const CELLS := 20
	var cs := CHUNK / CELLS
	for gz in CELLS:
		for gx in CELLS:
			var x := ox + (gx + r.randf()) * cs; var z := oz + (gz + r.randf()) * cs
			var y := height(x, z)
			var rot := r.randf() * TAU; var sc := r.randf_range(.75, 1.3); var roll := r.randf(); var roll2 := r.randf()
			if y < -1.2: continue
			var blocked := false
			for q in near:
				if q.p2.distance_to(Vector2(x, z)) < q.clear: blocked = true; break
			if blocked: continue
			var ny := normal(x, z).y
			var im := imask(x, z)
			var type := -1
			if y < .25:
				if im > .7 and roll < .3: type = P.REED
			elif y < 2.6 and im < .8:   # beach
				if roll < .035: type = P.PALM
				elif roll < .06: type = P.STICK
				elif roll < .09: type = P.STONE
				elif roll < .1: type = P.ROCK
				elif roll < .108: type = P.LOGFALL
			else:
				var w := bw(x, z)
				var b := 0
				var acc := 1.0 - w.r - w.g - w.b - w.a
				while roll2 > acc and b < 4:
					acc += [w.r, w.g, w.b, w.a][b]; b += 1
				var wood := n_wood.get_noise_2d(x, z) * .5 + .5
				var steep := ny < .78
				match b:
					0:
						var d := smoothstep(.32, .62, wood) * .3
						if steep: type = P.ROCK if roll < .12 else -1
						elif roll < d: type = P.OAK if r.randf() < .72 else P.BIRCH
						else: type = pick(roll, d, [[P.FERN, .13], [P.BUSH, .02], [P.STICK, .035], [P.STONE, .02], [P.FLAX, .035], [P.FLOWER, .1], [P.SHROOM, .015], [P.ROCK, .008], [P.LOGFALL, .004], [P.BOULDER, .003]])
					1:
						var d := smoothstep(.35, .7, wood) * .15
						if roll < d: type = P.WILLOW if r.randf() < .6 else P.DEAD
						else: type = pick(roll, d, [[P.REED, .2], [P.FERN, .1], [P.SHROOM, .035], [P.STICK, .03], [P.FLAX, .06], [P.LOGFALL, .008], [P.ROCK, .008], [P.STONE, .012]])
					2:
						var d := smoothstep(.28, .6, wood) * .3
						if steep: type = P.ROCK if roll < .14 else (P.IRON if roll < .15 else -1)
						elif roll < d: type = P.PINE if r.randf() < .93 else P.DEAD
						else: type = pick(roll, d, [[P.ROCK, .025], [P.STICK, .035], [P.STONE, .025], [P.BUSH, .012], [P.FERN, .03], [P.IRON, .005], [P.BOULDER, .006], [P.SHROOM, .01], [P.LOGFALL, .004]])
					3:
						if steep: type = P.ROCK if roll < .05 else (P.SULPHUR if roll < .062 else (P.IRON if roll < .072 else -1))
						else: type = pick(roll, 0.0, [[P.CACTUS, .035], [P.ROCK, .035], [P.BOULDER, .012], [P.DEAD, .012], [P.SULPHUR, .009], [P.IRON, .005], [P.STICK, .015], [P.STONE, .03], [P.FLAX, .01]])
					4:
						if y > 92.0 or steep: type = P.ROCK if roll < .1 else (P.IRON if roll < .113 else -1)
						elif roll < .07 * smoothstep(.4, .6, wood) * smoothstep(80.0, 50.0, y): type = P.PINE
						else: type = pick(roll, .07, [[P.ROCK, .05], [P.BOULDER, .014], [P.IRON, .014], [P.STONE, .035], [P.STICK, .012], [P.FLAX, .015], [P.BUSH, .008]])
			if type < 0: continue
			if type == P.BOULDER: sc *= 1.5
			if type in [P.OAK, P.PINE, P.BIRCH, P.WILLOW]: sc *= 1.1
			t.append(type); ps.append(Vector3(x, y - (.12 if type in TREES else 0.0), z)); rs.append(rot); ss.append(sc)
	props[ci] = {t = t, p = ps, r = rs, s = ss}

static func pick(roll: float, base: float, table: Array) -> int:
	var a := base
	for e: Array in table:
		a += e[1]
		if roll < a: return e[0]
	return -1

static func chunk_of(x: float, z: float) -> int:
	return clampi(int(floorf(z / CHUNK)) + CN / 2, 0, CN - 1) * CN + clampi(int(floorf(x / CHUNK)) + CN / 2, 0, CN - 1)
