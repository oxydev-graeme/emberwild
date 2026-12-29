class_name MB
extends RefCounted
## Tiny mesh builder: boxes, tubes, blobs and cards with vertex colours.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var xf := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()

func _init(s := 1) -> void:
	rng.seed = s

static func glow(col: Color, amt := 1.0) -> Color:
	return Color(col.r, col.g, col.b, 1.0 - amt)

func at(p: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MB:
	xf = Transform3D(Basis.from_euler(rot).scaled_local(sc), p)
	return self

## Adds a triangle facing `out`.
func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, out: Vector3, na := Vector3.ZERO, nb := Vector3.ZERO, nd := Vector3.ZERO) -> void:
	var g := (b - a).cross(d - a)
	if g.length_squared() < 1e-12: return
	g = g.normalized()
	if g.dot(out) > 0.0:
		var t := b; b = d; d = t
		t = nb; nb = nd; nd = t
	else: g = -g
	if na == Vector3.ZERO: na = g; nb = g; nd = g
	var bs := xf.basis.inverse().transposed()
	for e: Array in [[a, na], [b, nb], [d, nd]]:
		v.append(xf * (e[0] as Vector3)); n.append((bs * (e[1] as Vector3)).normalized()); c.append(col); uv.append(Vector2.ZERO)

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, out: Vector3) -> void:
	tri(a, b, d, col, out); tri(a, d, e, col, out)

func box(p: Vector3, s: Vector3, col: Color, rot := Vector3.ZERO, jitter := 0.0) -> MB:
	var b := Basis.from_euler(rot); var k: Array[Vector3] = []
	for i in 8:
		var q := Vector3((i & 1) - .5, ((i >> 1) & 1) - .5, ((i >> 2) & 1) - .5) * s
		if jitter > 0.0: q += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter
		k.append(p + b * q)
	var sh := col
	if jitter > 0.0 or s.length() > .5:
		var f := rng.randf_range(.88, 1.1)
		sh = Color(col.r * f, col.g * f, col.b * f, col.a)
	for f: Array in [[0, 2, 6, 4, Vector3.LEFT], [1, 3, 7, 5, Vector3.RIGHT], [0, 1, 5, 4, Vector3.DOWN], [2, 3, 7, 6, Vector3.UP], [0, 1, 3, 2, Vector3.FORWARD], [4, 5, 7, 6, Vector3.BACK]]:
		quad(k[f[0]], k[f[1]], k[f[2]], k[f[3]], sh, b * (f[4] as Vector3))
	return self

func tube(pts: Array, rad: Array, sides: int, col: Variant, smooth := true, sq := 1.0) -> MB:
	var rings: Array = []
	var up := Vector3.UP
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if absf(t.dot(up)) > .95: up = Vector3.RIGHT if absf(t.x) < .9 else Vector3.BACK
		var x := up.cross(t).normalized(); var y := t.cross(x)
		up = y
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * s / sides
			ring.append((x * cos(a) + y * sin(a) * sq) * (rad[i] as float))
		rings.append(ring)
	for i in pts.size() - 1:
		var cc: Color = col[mini(i, col.size() - 1)] if col is Array else col
		for s in sides:
			var q := (s + 1) % sides
			var a0: Vector3 = rings[i][s]; var a1: Vector3 = rings[i][q]; var b0: Vector3 = rings[i + 1][s]; var b1: Vector3 = rings[i + 1][q]
			var o := a0 + a1 + b0 + b1
			var P: Vector3 = pts[i]; var Q: Vector3 = pts[i + 1]
			if smooth:
				var z := Vector3(0, 0, 0)
				var A := a0.normalized() if a0 != z else o.normalized(); var A1 := a1.normalized() if a1 != z else o.normalized()
				var B := b0.normalized() if b0 != z else o.normalized(); var B1 := b1.normalized() if b1 != z else o.normalized()
				tri(P + a0, P + a1, Q + b1, cc, o, A, A1, B1); tri(P + a0, Q + b1, Q + b0, cc, o, A, B1, B)
			else:
				tri(P + a0, P + a1, Q + b1, cc, o); tri(P + a0, Q + b1, Q + b0, cc, o)
	for e: int in [0, pts.size() - 1]:
		var out: Vector3 = (pts[0] - pts[1]) if e == 0 else (pts[e] - pts[e - 1])
		if (rad[e] as float) > .001:
			var cc: Color = (col[0] if e == 0 else col[-1]) if col is Array else col
			for s in sides: tri(pts[e], pts[e] + rings[e][s], pts[e] + rings[e][(s + 1) % sides], cc, out)
	return self

func blob(p: Vector3, r: Vector3, col: Color, seg := 8, rough := 0.0, smooth := true) -> MB:
	var g: Array = []
	var rings := maxi(3, seg / 2 + 1)
	var fn := FastNoiseLite.new(); fn.seed = rng.randi(); fn.frequency = .9
	for i in rings + 1:
		var row: Array[Vector3] = []
		var th := PI * i / rings
		for s in seg:
			var d := Vector3(sin(th) * cos(TAU * s / seg), cos(th), sin(th) * sin(TAU * s / seg))
			row.append(d * r * (1.0 + rough * fn.get_noise_3dv(d) * 1.6))
		g.append(row)
	for i in rings:
		for s in seg:
			var a: Vector3 = g[i][s]; var b: Vector3 = g[i][(s + 1) % seg]; var d: Vector3 = g[i + 1][(s + 1) % seg]; var e: Vector3 = g[i + 1][s]
			var o := a + b + d + e
			if smooth:
				tri(p + a, p + b, p + d, col, o, (a / r / r).normalized(), (b / r / r).normalized(), (d / r / r).normalized())
				tri(p + a, p + d, p + e, col, o, (a / r / r).normalized(), (d / r / r).normalized(), (e / r / r).normalized())
			else:
				tri(p + a, p + b, p + d, col, o); tri(p + a, p + d, p + e, col, o)
	return self

## Textured card. Origin edge at p, runs along `down` for len, `side` is half width vector. nrm overrides the normal per corner if centre given.
func card(p: Vector3, side: Vector3, down: Vector3, key: Color, centre := Vector3.INF, bend := Vector3.ZERO, flat_n := Vector3.UP) -> MB:
	var segs := 1 if bend == Vector3.ZERO else 3
	for i in segs:
		var t0 := float(i) / segs; var t1 := float(i + 1) / segs
		var a := p + down * t0 + bend * t0 * t0; var b := p + down * t1 + bend * t1 * t1
		var q := [a - side, a + side, b + side, b - side]
		var u := [Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), Vector2(0, t1)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			v.append(xf * (q[k] as Vector3))
			n.append((xf.basis * ((q[k] - centre).normalized() if centre != Vector3.INF else flat_n)).normalized())
			c.append(key); uv.append(u[k])
	return self

func commit(mat: Material, into: ArrayMesh = null) -> ArrayMesh:
	var m := into if into else ArrayMesh.new()
	if v.is_empty(): return m
	var a: Array = []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(m.get_surface_count() - 1, mat)
	return m
