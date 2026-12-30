class_name World
extends Node3D
## The island as nodes: terrain patches, streamed props, landmarks, buildings and target finding.
const P := WorldGen.P
const CH := WorldGen.CHUNK
const CN := WorldGen.CN
var gen: WorldGen
var atmos: Atmosphere
var spawner: Spawner
var lods: Array[ArrayMesh] = []
var patches: Array[MeshInstance3D] = []
var patch_lod := PackedInt32Array()
var chunk_nodes := {}       # ci -> {lod, node}
var bodies := {}            # ci -> StaticBody3D
var order: Array[Vector2i] = []
var last_cell := Vector2i(999, 999)
var todo: Array = []
var fires: Array[Dictionary] = []   # {pos, r, node}
var hits := {}
var mask_img: Image
var mask_tex: ImageTexture
var structs: Node3D
var pois_root: Node3D
var dungeon: Node3D
var tick := 0.0
var grass: Array[MultiMeshInstance3D] = []
var water: MeshInstance3D
var ice: StaticBody3D
var fx: Node3D
const SMALL := [P.BUSH, P.SHROOM, P.STICK, P.STONE, P.FLAX, P.FERN, P.FLOWER, P.REED, P.CACTUS, P.LOGFALL]
const SOLID := {P.OAK: .42, P.BIRCH: .26, P.PINE: .36, P.WILLOW: .55, P.PALM: .26, P.DEAD: .3, P.CACTUS: .38, P.ROCK: .8, P.BOULDER: 1.5, P.IRON: .95, P.SULPHUR: .95}
const PICK := {P.STICK: ["stick", 1, 2], P.STONE: ["stone", 1, 3], P.SHROOM: ["mushroom", 1, 2], P.FLAX: ["fibre", 2, 4], P.REED: ["fibre", 1, 3], P.BUSH: ["berries", 2, 4], P.CACTUS: ["cactus", 1, 2]}
const NAMES := {P.OAK: "Oak", P.BIRCH: "Birch", P.PINE: "Pine", P.WILLOW: "Willow", P.PALM: "Palm", P.DEAD: "Dead tree", P.ROCK: "Rock", P.BOULDER: "Boulder", P.IRON: "Iron deposit", P.SULPHUR: "Sulphur deposit", P.LOGFALL: "Fallen log", P.STICK: "Stick", P.STONE: "Stones", P.SHROOM: "Mushrooms", P.FLAX: "Flax", P.REED: "Reeds", P.BUSH: "Berries", P.CACTUS: "Cactus fruit"}
const WOODY := {P.OAK: [100, {log = 4, stick = 2}], P.BIRCH: [75, {log = 3, stick = 3}], P.PINE: [90, {log = 4, resin = 2}], P.WILLOW: [90, {log = 3, fibre = 4}], P.PALM: [60, {log = 2, fibre = 5}], P.DEAD: [50, {log = 2, stick = 4}], P.LOGFALL: [50, {log = 3, resin = 1}]}
const ROCKY := {P.ROCK: [70, {stone = 5}], P.BOULDER: [130, {stone = 11}], P.IRON: [110, {ore = 4, stone = 2}], P.SULPHUR: [90, {sulphur = 4, stone = 1}]}

func setup(g: WorldGen) -> void:
	gen = g
	Mats.init()
	var t := Mats.set_world(g)
	mask_img = t[0]; mask_tex = t[1]
	fx = Node3D.new(); add_child(fx)
	_terrain(); _grass()
	pois_root = Node3D.new(); add_child(pois_root)
	structs = Node3D.new(); add_child(structs)
	for p in gen.pois: add_poi(p)
	for i in Game.builds.size(): _spawn_build(Game.builds[i])
	for b in Game.bags: _spawn_bag(b)
	mask_tex.update(mask_img)
	atmos = Atmosphere.new(); atmos.world = self; add_child(atmos)
	spawner = Spawner.new(); spawner.world = self; add_child(spawner)
	for z in range(-9, 10):
		for x in range(-9, 10):
			if Vector2(x, z).length() < 9.2: order.append(Vector2i(x, z))
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())

func _patch_mesh(q: int) -> ArrayMesh:
	var v := PackedVector3Array(); var idx := PackedInt32Array(); var n := PackedVector3Array()
	var s := CH / q
	for z in range(-1, q + 2):
		for x in range(-1, q + 2):
			var sk := x < 0 or z < 0 or x > q or z > q
			v.append(Vector3(clampi(x, 0, q) * s, -5.0 if sk else 0.0, clampi(z, 0, q) * s)); n.append(Vector3.UP)
	var w := q + 3
	for z in w - 1:
		for x in w - 1:
			var i := z * w + x
			idx.append_array([i, i + 1, i + w, i + 1, i + w + 1, i + w])
	var a: Array = []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, Mats.m.terrain)
	return m

func _terrain() -> void:
	for q in [32, 16, 8, 4]: lods.append(_patch_mesh(q))
	patches.resize(CN * CN); patch_lod.resize(CN * CN); patch_lod.fill(-1)
	for ci in CN * CN:
		var ox := (ci % CN) * CH - CN * CH * .5; var oz := (ci / CN) * CH - CN * CH * .5
		var lo := 1e9; var hi := -1e9
		for z in range(0, 33, 2):
			for x in range(0, 33, 2):
				var y := gen.height(ox + x * 2.5, oz + z * 2.5); lo = minf(lo, y); hi = maxf(hi, y)
		if hi < -10.0: continue
		var m := MeshInstance3D.new()
		m.mesh = lods[3]; m.position = Vector3(ox, 0, oz)
		m.custom_aabb = AABB(Vector3(0, lo - 6, 0), Vector3(CH, hi - lo + 12, CH))
		add_child(m); patches[ci] = m
	var hs := HeightMapShape3D.new()
	hs.map_width = gen.N; hs.map_depth = gen.N
	var d := PackedFloat32Array(); d.resize(gen.h.size())
	for i in d.size(): d[i] = gen.h[i] / gen.STEP
	hs.map_data = d
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new()
	cs.shape = hs; cs.scale = Vector3.ONE * gen.STEP
	sb.add_child(cs); sb.collision_layer = 1; sb.set_meta("ground", true); add_child(sb)
	water = MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(9000, 9000); pm.subdivide_width = 20; pm.subdivide_depth = 20
	water.mesh = pm; water.material_override = Mats.m.water; water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; water.layers = Mirror.WATER; add_child(water)
	ice = StaticBody3D.new(); var ib := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(30, .4, 30); ib.shape = bx
	ice.add_child(ib); ice.position.y = -90; ice.collision_layer = 1; ice.set_meta("ice", true); add_child(ice)

func _grass() -> void:
	var b := MB.new(3); var r := b.rng
	for i in 7:
		var a := r.randf() * TAU; var p := Vector3(cos(a), 0, sin(a)) * r.randf_range(.03, .26); var s := Vector3(cos(a * 3), 0, sin(a * 3)) * .024
		var hh := r.randf_range(.38, .75); var ln := Vector3(cos(a), 0, sin(a)) * .16
		var q := [p - s, p + s, p + ln * .35 - s * .7 + Vector3(0, hh * .55, 0), p + ln * .35 + s * .7 + Vector3(0, hh * .55, 0), p + ln + Vector3(0, hh, 0)]
		var u := [0.0, 0.0, .55, .55, 1.0]
		for k: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
			b.v.append(q[k]); b.n.append(Vector3.UP); b.c.append(Color.WHITE); b.uv.append(Vector2(0, u[k]))
	for k: Array in [[Mats.m.grass, 110], [Mats.m.grass_far, 100]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = b.commit(k[0]); mm.instance_count = k[1] * k[1]
		var buf := PackedFloat32Array(); buf.resize(k[1] * k[1] * 12)
		for i in k[1] * k[1]: buf[i * 12] = 1; buf[i * 12 + 5] = 1; buf[i * 12 + 10] = 1
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-90, -60, -90), Vector3(180, 120, 180)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1 << 3; add_child(mi); grass.append(mi)   # the mirror camera skips grass

func apply_quality() -> void:
	var q: int = Settings.v.quality
	grass[0].visible = Game.under < 0; grass[1].visible = q > 0 and Game.under < 0

# ---- streaming ----
func _process(dt: float) -> void:
	if Game.player == null: return
	var pp := Game.player.global_position
	if Game.under >= 0: pp = Game.surface
	RenderingServer.global_shader_parameter_set("g_player", pp)
	for g in grass: g.position = Vector3(pp.x, pp.y, pp.z)
	water.position = Vector3(pp.x, 0, pp.z).snapped(Vector3(20, 1, 20))
	var frozen := Clock.freeze > .55 and gen.is_fresh(pp.x, pp.z) and gen.bw(pp.x, pp.z).b < .5
	ice.position = Vector3(pp.x, -.2 if frozen and pp.y > -.5 else -90.0, pp.z)
	stream(pp, 1)
	tick -= dt
	if tick <= 0.0:
		tick = 1.0
		_tick_builds()

func stream(pp: Vector3, budget: int) -> void:
	var cell := Vector2i(int(floorf(pp.x / (CH * .5))), int(floorf(pp.z / (CH * .5))))
	if cell != last_cell:
		last_cell = cell
		_relod(pp)
	while budget > 0 and todo.size():
		var t: Array = todo.pop_front()
		_build_chunk(t[0], t[1]); budget -= 1

func _cdist(ci: int, pp: Vector3) -> float:
	var ox := (ci % CN) * CH - CN * CH * .5; var oz := (ci / CN) * CH - CN * CH * .5
	return Vector2(maxf(maxf(ox - pp.x, pp.x - ox - CH), 0), maxf(maxf(oz - pp.z, pp.z - oz - CH), 0)).length()

func _relod(pp: Vector3) -> void:
	var far := [420.0, 620.0, 740.0][Settings.v.quality] as float
	for ci in CN * CN:
		if patches[ci] == null: continue
		var d := _cdist(ci, pp)
		var l := 0 if d < 90 else (1 if d < 230 else (2 if d < 560 else 3))
		if l != patch_lod[ci]:
			patch_lod[ci] = l; patches[ci].mesh = lods[l]
			patches[ci].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	todo.clear()
	var c0 := Vector2i(int(floorf(pp.x / CH)) + CN / 2, int(floorf(pp.z / CH)) + CN / 2)
	var want := {}
	for o in order:
		var c: Vector2i = c0 + o
		if c.x < 0 or c.y < 0 or c.x >= CN or c.y >= CN: continue
		var ci: int = c.y * CN + c.x; var d := _cdist(ci, pp)
		if d > far or gen.props[ci].t.is_empty(): continue
		var l := 0 if d < 45.0 else 1
		want[ci] = l
		var cur: int = chunk_nodes[ci].lod if chunk_nodes.has(ci) else -1
		if cur == 0 and d < 62.0: l = 0
		if cur != l: todo.append([ci, l])
	for ci: int in chunk_nodes.keys():
		if not want.has(ci): chunk_nodes[ci].node.queue_free(); chunk_nodes.erase(ci)
	for ci: int in bodies.keys():
		if _cdist(ci, pp) > 80.0: bodies[ci].queue_free(); bodies.erase(ci)
	for o in order.slice(0, 21):
		var c: Vector2i = c0 + o
		if c.x < 0 or c.y < 0 or c.x >= CN or c.y >= CN: continue
		var ci: int = c.y * CN + c.x
		if not bodies.has(ci) and _cdist(ci, pp) < 55.0: _build_body(ci)

func is_gone(ci: int, i: int) -> bool:
	return Game.removed.has(ci) and Game.removed[ci].has(i)

func _build_chunk(ci: int, lod: int) -> void:
	if chunk_nodes.has(ci): chunk_nodes[ci].node.free()
	var node := Node3D.new(); add_child(node)
	chunk_nodes[ci] = {lod = lod, node = node}
	var pr: Dictionary = gen.props[ci]; var by := {}
	for i in pr.t.size():
		var t: int = pr.t[i]
		if lod == 1 and t in SMALL: continue
		if is_gone(ci, i) and t != P.BUSH and t != P.CACTUS: continue
		if not by.has(t): by[t] = []
		by[t].append(i)
	var near := lod == 0 or (Game.player and _cdist(ci, Game.player.global_position) < 110.0)
	for t: int in by:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_of(t, lod == 1); mm.instance_count = by[t].size()
		var buf := PackedFloat32Array(); buf.resize(by[t].size() * 12); var k := 0
		for i: int in by[t]:
			var p: Vector3 = pr.p[i]; var c := cos(pr.r[i]); var s := sin(pr.r[i]); var z: float = pr.s[i]
			buf[k] = c * z; buf[k + 1] = 0; buf[k + 2] = s * z; buf[k + 3] = p.x
			buf[k + 4] = 0; buf[k + 5] = z; buf[k + 6] = 0; buf[k + 7] = p.y
			buf[k + 8] = -s * z; buf[k + 9] = 0; buf[k + 10] = c * z; buf[k + 11] = p.z
			k += 12
		mm.buffer = buf
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; node.add_child(mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near and not t in [P.FLOWER, P.STICK, P.STONE, P.SHROOM, P.FLAX] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var mesh_cache := {}
static func mesh_of(t: int, far: bool) -> ArrayMesh:
	var k := t * 2 + int(far)
	if not mesh_cache.has(k): mesh_cache[k] = Flora.build(t, far)
	return mesh_cache[k]

static var shp := {}
func _build_body(ci: int) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.set_meta("chunk", ci)
	var pr: Dictionary = gen.props[ci]
	for i in pr.t.size():
		var t: int = pr.t[i]
		if not SOLID.has(t) or is_gone(ci, i): continue
		var sz := snappedf(pr.s[i], .25); var key := Vector2(t, sz)
		if not shp.has(key):
			if t in [P.ROCK, P.BOULDER, P.IRON, P.SULPHUR]:
				var s := SphereShape3D.new(); s.radius = SOLID[t] * sz * .9; shp[key] = s
			else:
				var c := CylinderShape3D.new(); c.radius = SOLID[t] * sz; c.height = 5.0; shp[key] = c
		var o := b.create_shape_owner(b)
		b.shape_owner_add_shape(o, shp[key])
		b.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, pr.p[i] + Vector3(0, .15 if shp[key] is SphereShape3D else 2.3, 0)))
		b.set_meta("o%d" % o, i)
	add_child(b); bodies[ci] = b

func prop_from_hit(body: Object, shape: int) -> Array:
	if not body.has_meta("chunk"): return []
	return [body.get_meta("chunk"), body.get_meta("o%d" % (body as CollisionObject3D).shape_find_owner(shape))]

## Nearest thing worth touching along a ray. Props use maths rather than physics.
func find_prop(o: Vector3, d: Vector3, reach: float, hand := true) -> Dictionary:
	if Game.under >= 0: return {}
	var best := {}; var bs := 1e9; var seen := {}
	for c: Vector2 in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
		var ci := WorldGen.chunk_of(o.x + c.x, o.z + c.y)
		if seen.has(ci): continue
		seen[ci] = true
		var pr: Dictionary = gen.props[ci]; var ps: PackedVector3Array = pr.p
		for i in ps.size():
			var p := ps[i]
			var dx := p.x - o.x; var dz := p.z - o.z
			if dx * dx + dz * dz > 25.0: continue
			var t: int = pr.t[i]
			if hand and not PICK.has(t): continue
			if not hand and not (WOODY.has(t) or ROCKY.has(t)): continue
			if is_gone(ci, i): continue
			var rad := .5; var top := .25
			if t in [P.BUSH, P.FLAX, P.REED]: rad = .7; top = .9
			elif t == P.CACTUS: rad = .9; top = 2.8
			elif SOLID.has(t): rad = SOLID[t] * pr.s[i] + .25; top = 4.0 if WOODY.has(t) else 1.2
			elif t == P.LOGFALL: rad = 1.5; top = .5
			# closest approach of the ray to the vertical segment
			var near := 1e9; var at := 0.0
			for k in 6:
				var q := p + Vector3(0, top * k / 5.0, 0); var s := clampf((q - o).dot(d), 0, reach); var e := (o + d * s).distance_to(q)
				if e < near: near = e; at = s
			if near < rad and near + at * .3 < bs:
				bs = near + at * .3; best = {type = "prop", ci = ci, i = i, t = t, pos = p, d = at}
	return best

func refresh(ci: int) -> void:
	if chunk_nodes.has(ci): _build_chunk(ci, chunk_nodes[ci].lod)
	if bodies.has(ci): bodies[ci].queue_free(); bodies.erase(ci); _build_body(ci)

func remove_prop(ci: int, i: int, days: int) -> void:
	if not Game.removed.has(ci): Game.removed[ci] = {}
	Game.removed[ci][i] = Clock.day + days
	refresh(ci)

func regrow() -> void:
	for ci: int in Game.removed.keys():
		var ch := false
		for i: int in Game.removed[ci].keys():
			if Game.removed[ci][i] <= Clock.day: Game.removed[ci].erase(i); ch = true
		if Game.removed[ci].is_empty(): Game.removed.erase(ci)
		if ch: refresh(ci)

func pick_prop(t: Dictionary) -> void:
	if t.t == P.BUSH and Clock.season() == 3:
		Events.notice.emit("Nothing grows in winter", "berries"); return
	var y: Array = PICK[t.t]
	Game.give(y[0], randi_range(y[1], y[2]))
	Sfx.play("pickup", -8)
	remove_prop(t.ci, t.i, 2 if t.t in [P.BUSH, P.CACTUS] else 4)

## Tool or weapon hits a prop. Returns true if it landed on something.
func hit_prop(ci: int, i: int, at: Vector3, item: Dictionary) -> void:
	var t: int = gen.props[ci].t[i]; var wood := WOODY.has(t)
	if not wood and not ROCKY.has(t):
		Sfx.at("hit0", at, -10); return
	var pw: float = item.get("wood" if wood else "rock", 0.0)
	burst(at, Color(.6, .45, .3) if wood else Color(.6, .6, .58), 9)
	Sfx.at(("chop%d" if wood else "mine%d") % (randi() % 3), at, -3)
	if pw <= 0.0:
		if not Game.tut.has("tool%d" % int(wood)):
			Game.tut["tool%d" % int(wood)] = true
			Events.notice.emit("You need a hatchet for that" if wood else "You need a pick for that", "hatchet" if wood else "pick")
		return
	var data: Array = WOODY[t] if wood else ROCKY[t]
	var k := Vector2i(ci, i); hits[k] = hits.get(k, 0.0) + 22.0 * pw
	if hits[k] >= data[0] * sqrt(gen.props[ci].s[i]):
		hits.erase(k)
		var pr: Dictionary = gen.props[ci]
		if wood and t != P.LOGFALL: _fall(t, pr.p[i], pr.r[i], pr.s[i])
		else: Sfx.at("break", at)
		for id: String in data[1]: Game.give(id, data[1][id])
		if not wood and randf() < .3 and t != P.SULPHUR and t != P.IRON: Game.give("ore", 1)
		remove_prop(ci, i, 12 if wood else 8)

func _fall(t: int, p: Vector3, rot: float, s: float) -> void:
	var piv := Node3D.new(); piv.position = p; fx.add_child(piv)
	var m := MeshInstance3D.new(); m.mesh = mesh_of(t, false); m.rotation.y = rot; m.scale = Vector3.ONE * s; piv.add_child(m)
	var d := (p - Game.player.global_position); d.y = 0; d = d.normalized()
	Sfx.at("treefall", p, 2)
	Events.noise.emit(p, 45.0)
	var ax := Vector3.UP.cross(d).normalized()
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: piv.basis = Basis(ax, a), 0.0, 1.5, 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void: burst(p + d * 5, Color(.5, .5, .4), 24, 3.0))
	tw.tween_interval(1.2)
	tw.tween_property(piv, "position:y", p.y - 2.5, 1.2)
	tw.tween_callback(piv.queue_free)

# ---- effects ----
func burst(at: Vector3, col: Color, n := 10, spread := 1.0, glow := false) -> void:
	var p := CPUParticles3D.new()
	p.amount = n; p.one_shot = true; p.explosiveness = 1.0; p.lifetime = .6
	p.direction = Vector3.UP; p.spread = 80; p.initial_velocity_min = 1.2 * spread; p.initial_velocity_max = 3.8 * spread
	p.gravity = Vector3(0, -9, 0); p.scale_amount_min = .5; p.scale_amount_max = 1.5
	var q := QuadMesh.new(); q.size = Vector2.ONE * (.07 if not glow else .1); q.material = Mats.particle("soft", col, glow); p.mesh = q
	fx.add_child(p); p.global_position = at; p.emitting = true
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)

func make_fire(size := 1.0, light_r := 11.0, shadows := false) -> Node3D:
	var n := Node3D.new()
	for k: Array in [["soft", Color(1, .5, .12, .75), true, 18, .8, .42, 1.5], ["smoke", Color(.25, .24, .24, .22), false, 9, 2.6, .7, 1.1]]:
		var p := CPUParticles3D.new(); p.amount = k[3]; p.lifetime = k[4]; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = .2 * size
		p.direction = Vector3.UP; p.spread = 9; p.gravity = Vector3(0, k[6], 0); p.initial_velocity_min = .4 * size; p.initial_velocity_max = 1.1 * size
		p.scale_amount_min = .7 * size; p.scale_amount_max = 1.25 * size
		var cu := Curve.new(); cu.add_point(Vector2(0, .5)); cu.add_point(Vector2(.25, 1)); cu.add_point(Vector2(1, .05 if k[2] else 1.0)); p.scale_amount_curve = cu
		var g := Gradient.new(); g.set_color(0, Color(1, .95, .7, 1) if k[2] else Color(1, 1, 1, 0)); g.set_color(1, Color(1, .15, .02, 0) if k[2] else Color(1, 1, 1, 0)); g.add_point(.35, Color(1, .8, .6, 1)); p.color_ramp = g
		var q := QuadMesh.new(); q.size = Vector2.ONE * k[5]; q.material = Mats.particle(k[0], k[1], k[2]); p.mesh = q
		p.position.y = .15 * size if k[2] else .8 * size; n.add_child(p)
		p.visibility_range_end = 150.0
	var l := OmniLight3D.new(); l.light_color = Color(1, .58, .24); l.light_energy = 3.2; l.omni_range = light_r; l.position.y = .8 * size; l.omni_attenuation = 1.3; l.shadow_enabled = shadows
	l.distance_fade_enabled = true; l.distance_fade_begin = 90; l.distance_fade_length = 30
	n.add_child(l); n.set_meta("light", l)
	return n

# ---- landmarks ----
func body_with(mesh: ArrayMesh, layer: int, meta := {}, vis := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = layer
	var m := MeshInstance3D.new(); m.mesh = mesh; b.add_child(m)
	if vis > 0.0: m.visibility_range_end = vis
	if not shp.has(mesh): shp[mesh] = mesh.create_trimesh_shape()
	var c := CollisionShape3D.new(); c.shape = shp[mesh]; b.add_child(c)
	for k: String in meta: b.set_meta(k, meta[k])
	return b

const CRATES := {"cabin": [Vector3(-2.6, .22, 1.6), Vector3(2.7, .22, 1.9)], "camp": [Vector3(1.9, 0, -.6)], "wreck": [Vector3(2.4, 0, -2.6), Vector3(-2.8, 0, 2.0)], "ruin": [Vector3(0, .35, -4.0)], "tower": [Vector3(1.2, 9.06, -1.2)], "ancient": [Vector3(0, .1, 3.6)], "bones": [Vector3(0, 0, -5.5)], "idol": [Vector3(0, 0, 3.2)], "circle": [], "cache": []}
func add_poi(p: Dictionary) -> void:
	var n := body_with(StructMesh.build(p.kind), 1, {poi = p.id})
	n.position = p.pos; n.rotation.y = p.yaw; pois_root.add_child(n)
	p.node = n
	if p.kind == "ancient":
		var l := MeshInstance3D.new(); l.mesh = StructMesh.leaves_for_ancient(); n.add_child(l)
	if p.kind == "spring":
		var s := CPUParticles3D.new(); s.amount = 14; s.lifetime = 5; s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; s.emission_box_extents = Vector3(2.4, .1, 2.4); s.gravity = Vector3(0, .15, 0); s.direction = Vector3.UP; s.initial_velocity_max = .4
		var q := QuadMesh.new(); q.size = Vector2(2, 2); q.material = Mats.particle("smoke", Color(.9, .95, 1, .2)); s.mesh = q; n.add_child(s)
	if p.kind == "cabin":
		var l := OmniLight3D.new(); l.light_color = Color(1, .7, .4); l.light_energy = .5; l.omni_range = 6; l.position = Vector3(0, 2.3, 0); l.distance_fade_enabled = true; l.distance_fade_begin = 40; n.add_child(l)
	var i := 0
	for c: Vector3 in CRATES.get(p.kind, []):
		var b := body_with(StructMesh.build("crate"), 1, {loot = "p%d_%d" % [p.id, i], poi_id = p.id}, 120.0)
		b.position = c; b.rotation.y = i * 1.3 + p.yaw * 3; n.add_child(b); i += 1
	if p.has("page") and not Game.pages.has(p.page):
		var pg := body_with(ItemMesh.build("map", Mats.m.body), 1, {page = p.page}, 60.0)
		pg.position = {"cabin": Vector3(-1.4, 1.06, -1.6), "camp": Vector3(2.4, .63, -1.9), "wreck": Vector3(2.4, .77, -2.6)}[p.kind]; n.add_child(pg)
	if p.clear > 8.0 and p.kind in ["cabin", "beacon", "hearth", "spring"]: clear_grass(p.pos, 4.5 if p.kind == "cabin" else p.clear * .5)
	if p.kind == "beacon" and Game.beacons[p.idx]: light_beacon(p)
	if p.kind == "hearth" and Game.hearth == 2: light_beacon(p)

func light_beacon(p: Dictionary) -> void:
	if p.has("fire"): return
	var big: bool = p.kind == "hearth"
	var f := make_fire(3.4 if not big else 5.5, 34.0); f.position.y = 2.8; p.node.add_child(f); p.fire = f
	fires.append({pos = p.pos, r = 30.0, node = f})
	var b := MeshInstance3D.new(); var c := CylinderMesh.new(); c.top_radius = 1.5; c.bottom_radius = .7; c.height = 420; c.radial_segments = 10; c.cap_top = false; c.cap_bottom = false
	b.mesh = c; b.position.y = 212; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; m.albedo_color = Color(1, .55, .2, .16); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true
	b.material_override = m; p.node.add_child(b)

func clear_grass(p: Vector3, r: float) -> void:
	var c := (Vector2(p.x, p.z) + Vector2.ONE * gen.HALF) / gen.STEP; var k := r / gen.STEP
	for y in range(int(c.y - k), int(c.y + k) + 2):
		for x in range(int(c.x - k), int(c.x + k) + 2):
			if x < 0 or y < 0 or x >= gen.N or y >= gen.N: continue
			var v := smoothstep(k + .7, k - .3, Vector2(x, y).distance_to(c))
			var q := mask_img.get_pixel(x, y); mask_img.set_pixel(x, y, Color(q.r, maxf(q.g, v), 0))

func near_fire(p: Vector3) -> float:
	var best := 0.0
	for f in fires: best = maxf(best, 1.0 - p.distance_to(f.pos) / f.r)
	return best
func in_safe(p: Vector3) -> bool:
	for q in gen.pois:
		if q.has("fire") and p.distance_to(q.pos) < 65.0 and Game.hearth != 1: return true
	return false

# ---- buildings ----
func place(id: String, pos: Vector3, yaw: float) -> void:
	var d := {id = id, pos = pos, yaw = yaw, hp = DB.BUILDS[id].hp}
	match id:
		"campfire": d.fuel = 6.0
		"chest": d.items = []; d.items.resize(24)
		"barrel": d.water = 0.0
		"garden": d.ripe = Clock.day + 2
	Game.builds.append(d); _spawn_build(d)
	if id in ["floor", "garden", "tent", "campfire"]: clear_grass(pos, 1.7 if id == "floor" else 1.0); mask_tex.update(mask_img)
	Sfx.at("build", pos, 0); burst(pos + Vector3(0, .3, 0), Color(.6, .5, .4), 12)
	if id == "tent": Game.home = pos
	Events.structure_changed.emit()

func _spawn_build(d: Dictionary) -> void:
	var b := body_with(StructMesh.build(d.id), 4 | 1, {build = d})
	b.position = d.pos; b.rotation.y = d.yaw; structs.add_child(b); d.node = b
	if d.id == "doorway":
		var l := body_with(StructMesh.build("doorleaf"), 4 | 1, {build = d, door = true}); l.position = Vector3(-.6, 0, 0); b.add_child(l); d.leaf = l
	if d.id == "campfire" and d.fuel > 0: _set_fire(d, true)
	if d.id == "lamp":
		var f := make_fire(.55, 10.0); f.position.y = 2.42; b.add_child(f); d.fire = f; fires.append({pos = d.pos, r = 8.5, node = f})
	if d.id == "furnace":
		var l := OmniLight3D.new(); l.light_color = Color(1, .5, .2); l.omni_range = 5; l.position = Vector3(0, .5, 1.1); b.add_child(l)

func _set_fire(d: Dictionary, on: bool) -> void:
	if on and not d.has("fire"):
		var f := make_fire(1.0, 13.0, true); d.node.add_child(f); d.fire = f; fires.append({pos = d.pos, r = 11.0, node = f})
	elif not on and d.has("fire"):
		var f: Node3D = d.fire; fires = fires.filter(func(x: Dictionary) -> bool: return x.node != f); f.queue_free(); d.erase("fire")

func toggle_door(d: Dictionary) -> void:
	d.open = not d.get("open", false)
	create_tween().tween_property(d.leaf, "rotation:y", 1.7 if d.open else 0.0, .3)
	Sfx.at("step_wood0", d.pos, 0, .7)

func add_fuel(d: Dictionary) -> void:
	for f: Array in [["log", 5.0], ["resin", 3.0], ["stick", 1.0]]:
		if Game.take(f[0], 1):
			d.fuel = minf(d.fuel + f[1], 24.0); _set_fire(d, true); Sfx.at("ignite", d.pos, -6)
			Events.notice.emit("Fire will burn for %d hours" % int(d.fuel), "log"); return
	Events.notice.emit("You need sticks, logs or resin", "log")

func _tick_builds() -> void:
	var hrs := 24.0 / Clock.DAY_SECONDS * Clock.speed
	for d in Game.builds:
		match d.id:
			"campfire":
				if d.fuel > 0.0:
					d.fuel -= hrs * (1.0 + Clock.rain * .8)
					if d.fuel <= 0.0: _set_fire(d, false)
			"barrel": d.water = minf(12.0, d.water + hrs * Clock.rain * 3.0)

func damage_build(d: Dictionary, dmg: float) -> void:
	d.hp -= dmg
	Sfx.at("chop%d" % (randi() % 3), d.pos, 2, .7); burst(d.pos + Vector3(0, 1, 0), Color(.55, .42, .3), 8)
	if d.hp <= 0.0: remove_build(d); Sfx.at("break", d.pos, 3)

func remove_build(d: Dictionary) -> void:
	if d.has("fire"): _set_fire(d, false)
	if d.id == "chest":
		var it: Array = d.items.filter(func(x: Variant) -> bool: return x != null)
		if it.size(): drop_bag(d.pos, it)
	if d.id == "tent" and Game.home.distance_to(d.pos) < 1.0: Game.home = Vector3.INF
	Game.builds.erase(d); d.node.queue_free(); Events.structure_changed.emit()

func stations(p: Vector3) -> Dictionary:
	var s := {"": true}
	for d in Game.builds:
		if d.pos.distance_to(p) < 4.5:
			if d.id == "campfire" and d.fuel > 0: s.fire = true
			elif d.id in ["bench", "furnace"]: s[d.id] = true
	return s

func drop_bag(p: Vector3, items: Array) -> void:
	for b in Game.bags:
		if b.pos.distance_to(p) < 2.5: b.items.append_array(items); return
	var d := {pos = p, items = items}; Game.bags.append(d); _spawn_bag(d)
func _spawn_bag(d: Dictionary) -> void:
	var b := body_with(ItemMesh.build("powder", Mats.m.body), 1, {bag = d}, 150.0); b.position = d.pos + Vector3(0, .4, 0); b.scale = Vector3.ONE * 1.5; structs.add_child(b); d.node = b

# ---- loot ----
func open_loot(b: Node) -> void:
	var key: String = b.get_meta("loot")
	if Game.looted.has(key):
		Events.notice.emit("Empty", ""); return
	Game.looted[key] = true
	Sfx.play("build", -8, 1.4)
	var p := gen.pois[b.get_meta("poi_id")]
	var r := RandomNumberGenerator.new(); r.seed = hash([gen.world_seed, key])
	var kind: String = p.kind
	var rich := kind in ["barrow", "mine", "cache", "ancient", "bones", "idol", "ruin"]
	var got := {}
	var add := func(id: String, a: int, c: int, ch: float) -> void:
		if r.randf() < ch: got[id] = got.get(id, 0) + r.randi_range(a, c)
	add.call("rounds", 5, 10, .75); add.call("shells", 4, 8, .4); add.call("cloth", 1, 3, .65); add.call("bandage", 1, 2, .45)
	add.call("parts", 1, 2, .8 if rich else .35); add.call("map", 1, 1, .5 if kind in ["cabin", "wreck", "tower", "camp"] else .2); add.call("resin", 2, 4, .3); add.call("powder", 3, 8, .3)
	if rich: add.call("tonic", 1, 2, .6); add.call("iron", 2, 5, .8); add.call("rounds", 6, 14, .8)
	else: add.call("berries", 3, 6, .35); add.call("arrow", 5, 10, .25); add.call("steak", 1, 2, .3)
	# guaranteed milestones so nobody is unlucky for long
	if kind == "cabin" and not Game.tut.has("sg"): Game.tut.sg = true; got.shotgun = 1; got.shells = got.get("shells", 0) + 8
	elif kind == "tower" and not Game.tut.has("sp"): Game.tut.sp = true; got.spyglass = 1
	elif rich and kind != "cache" and not Game.tut.has("gl"): Game.tut.gl = true; got.glider = 1
	elif kind in ["barrow", "mine"] and not Game.tut.has("rf"): Game.tut.rf = true; got.rifle = 1; got.rounds = got.get("rounds", 0) + 10
	if got.is_empty(): got.cloth = 2
	for id: String in got: Game.give(id, got[id])
	if p.has("relic") and not Game.relics.has(p.relic) and (not b.has_meta("minor")):
		var r0 := Game.rank(); Game.relics[p.relic] = true
		Events.banner.emit(DB.RELICS[p.relic][0], "Relic found  ·  see your journal", "relic")
		Game.check_rank(r0)

# ---- underground ----
func enter(p: Dictionary) -> void:
	Game.surface = Game.player.global_position
	var mine: bool = p.kind == "mine"
	var r := RandomNumberGenerator.new(); r.seed = p.seed
	var cells := {Vector2i.ZERO: true}; var at := Vector2i.ZERO; var far := Vector2i.ZERO; var dir := Vector2i(0, -1)
	while cells.size() < (17 if mine else 15):
		if r.randf() < .45: dir = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][r.randi() % 4]
		if r.randf() < .1: at = cells.keys()[r.randi() % cells.size()]
		var q := at + dir
		if q.y > 0 or (q.y == 0 and q.x != 0): dir = Vector2i.UP; continue
		at = q; cells[at] = true
	# distance from the door
	var dist := {Vector2i.ZERO: 0}; var queue: Array[Vector2i] = [Vector2i.ZERO]
	while queue.size():
		var c: Vector2i = queue.pop_front()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cells.has(c + d) and not dist.has(c + d):
				dist[c + d] = dist[c] + 1; queue.append(c + d)
				if dist[c + d] > dist[far]: far = c + d
	dungeon = Node3D.new(); dungeon.position = Vector3(0, -400, 0); add_child(dungeon)
	dungeon.add_child(body_with(StructMesh.dungeon(cells, mine, p.seed % 9999), 1))
	var door := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(1.9, 2.9, .3); var gm := StandardMaterial3D.new(); gm.emission_enabled = true; gm.albedo_color = Color(.6, .75, .9); gm.emission = Color(.55, .72, .95); gm.emission_energy_multiplier = 1.6; bm.material = gm; door.mesh = bm
	var db := StaticBody3D.new(); db.set_meta("exit", true); db.position = Vector3(0, 1.45, 2.85); db.add_child(door); var dc := CollisionShape3D.new(); var ds := BoxShape3D.new(); ds.size = bm.size; dc.shape = ds; db.add_child(dc); dungeon.add_child(db)
	var dl := OmniLight3D.new(); dl.light_color = Color(.6, .78, 1); dl.omni_range = 8; dl.light_energy = 1.6; dl.position = Vector3(0, 2, 1.8); dungeon.add_child(dl)
	var cleared: bool = Game.looted.get("clr%d" % p.id, -9) > Clock.day - 4
	var n := 0; var k := 0
	for c: Vector2i in cells:
		var o := Vector3(c.x * 6.0, 0, c.y * 6.0)
		if c == far:
			var b := body_with(StructMesh.build("chest"), 1, {loot = "p%d_0" % p.id, poi_id = p.id}); b.position = o; dungeon.add_child(b)
			var f := make_fire(.5, 9.0); f.position = o + Vector3(1.8, .1, 1.8); dungeon.add_child(f)
		elif dist[c] > 1:
			if r.randf() < .35:
				var f := make_fire(.4, 8.0); f.position = o + Vector3(-2.3, .1, 2.2); dungeon.add_child(f)
			if r.randf() < .2:
				k += 1; var b := body_with(StructMesh.build("crate"), 1, {loot = "p%d_%d" % [p.id, k], poi_id = p.id, minor = true}); b.position = o + Vector3(2.0, 0, -1.9); b.rotation.y = r.randf(); dungeon.add_child(b)
			if mine and r.randf() < .6:
				var t := P.IRON if r.randf() < .65 else P.SULPHUR
				var b := body_with(mesh_of(t, false), 1, {ore = t, hp = 90.0}); b.position = o + Vector3(r.randf_range(-1.8, 1.8), 0, -2.2); dungeon.add_child(b)
			if not cleared and r.randf() < .62:
				var kind := "brute" if dist[c] >= dist[far] - 1 and n > 1 and r.randf() < .5 else ("stalker" if r.randf() < .35 else "husk")
				spawner.spawn(kind, dungeon.position + o + Vector3(0, .3, 0), true); n += 1
	Game.looted["clr%d" % p.id] = Clock.day
	Game.under = p.id
	Game.player.teleport(dungeon.position + Vector3(0, .2, 0), 0.0)
	atmos.set_under(true); apply_quality(); water.visible = false
	Events.banner.emit(p.name, "Underground", "boss" if not cleared else "discover")

func leave() -> void:
	Game.under = -1
	Game.player.teleport(Game.surface, Game.player.rotation.y + PI)
	for c in spawner.get_children():
		if c is Creature and c.global_position.y < -200: c.queue_free()
	if dungeon: dungeon.queue_free(); dungeon = null
	atmos.set_under(false); apply_quality(); water.visible = true
