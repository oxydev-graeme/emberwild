class_name Flora
extends RefCounted
## Meshes for every natural prop, near and far versions.
const BARK := Color(.36, .27, .2)
const STONE := Color(.52, .51, .5)

static func key(r: RandomNumberGenerator, i: int, tot: int) -> Color:
	return Color(float(i) / tot, r.randf(), 1.0, 1.0)

static func build(t: int, far := false) -> ArrayMesh:
	var P := WorldGen.P
	var b := MB.new(t + 11); var l := MB.new(t + 77); var r := l.rng
	var mat: Material = null
	match t:
		P.OAK, P.BIRCH:
			var oak: bool = t == P.OAK
			var H := 5.6 if oak else 6.4
			var bc := BARK if oak else Color(.83, .81, .76)
			var top := Vector3(.35, H, .2)
			b.tube([Vector3(0, -.4, 0), Vector3(0, .5, 0), Vector3(.18, H * .5, -.1), top, top + Vector3(-.2, 1.6, .1)], [.62, .36, .27, .17, .04] if oak else [.3, .2, .16, .11, .03], 5 if far else 8, bc)
			if not oak and not far:
				for i in 9: b.box(Vector3(.05 + rng_s(r) * .14, .8 + i * .58, rng_s(r) * .15), Vector3(.2, .06, .2), Color(.16, .15, .14))
			var cc := Vector3(.1, H + 1.1 if oak else H + .3, 0)
			var cr := Vector3(3.1, 2.3, 3.1) if oak else Vector3(1.8, 2.8, 1.8)
			if not far:
				for i in 6:
					var a := i * TAU / 6 + r.randf(); var st := Vector3(.15, H * r.randf_range(.5, .9), 0)
					var e := cc + Vector3(cos(a) * cr.x * .7, r.randf_range(-.5, .4) * cr.y, sin(a) * cr.z * .7)
					b.tube([st, st.lerp(e, .5) + Vector3(0, .25, 0), e], [.13 if oak else .07, .07 if oak else .04, .015], 5, bc)
			var N := (9 if far else 30) if oak else (8 if far else 24)
			for i in N:
				var y := 1.0 - 2.0 * (i + .5) / N; var a := i * 2.39996
				var d := Vector3(cos(a) * sqrt(1 - y * y), y * .85 + .1, sin(a) * sqrt(1 - y * y))
				var p := cc + d * cr * (.52 if far else r.randf_range(.5, .85))
				var sz := (2.5 if far else 1.45) * (1.0 if oak else .78) * r.randf_range(.9, 1.15)
				_puff(l, p, sz, cc - Vector3(0, .8, 0), key(r, (i * 7) % N, N), r, 1 if far else 2)
			mat = Mats.m.oak if oak else Mats.m.birch
		P.PINE:
			var H := 13.0
			b.tube([Vector3(0, -.5, 0), Vector3(0, .5, 0), Vector3(0, H * .5, 0), Vector3(0, H, 0)], [.45, .27, .17, .02], 5 if far else 7, Color(.3, .21, .16))
			var W := 7 if far else 13
			for w in W:
				var t0 := float(w) / (W - 1); var y := lerpf(2.1, H - .5, pow(t0, .92)); var L := lerpf(3.3, .75, pow(t0, .85))
				var k := 4 if far else (6 if t0 < .7 else 4)
				for i in k:
					var a := i * TAU / k + w * 1.7 + r.randf() * .5
					var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x)
					var ll := L * r.randf_range(.85, 1.12)
					l.card(Vector3(0, y, 0) + d * .04, s * ll * (.62 if far else .46), d * ll + Vector3(0, .1 + .25 * t0, 0), key(r, i, k), Vector3(0, y - 2.0, 0), Vector3(0, -ll * .42, 0) if not far else Vector3.ZERO)
			l.card(Vector3(-.0, H + .5, 0), Vector3(.35, 0, 0), Vector3(0, -1.6, 0), key(r, 0, 2), Vector3(0, H - 3, 0))
			mat = Mats.m.pine
		P.WILLOW:
			var H := 4.6
			b.tube([Vector3(0, -.4, 0), Vector3(.1, .6, 0), Vector3(-.3, 2.6, .2), Vector3(.2, H, 0)], [.8, .46, .36, .2], 5 if far else 8, Color(.28, .25, .19))
			var N := 8 if far else 12
			if not far:
				for i in 7:
					var a := i * TAU / 7
					b.tube([Vector3(0, H * .75, 0), Vector3(cos(a) * 1.3, H + .9, sin(a) * 1.3), Vector3(cos(a) * 2.5, H + .5, sin(a) * 2.5)], [.16, .09, .02], 5, Color(.28, .25, .19))
			for ring in (1 if far else 3):
				for i in N:
					var a := (i + ring * .5) * TAU / N + r.randf() * .2; var rad: float = [2.7, 1.8, .9][ring]
					var d := Vector3(cos(a), 0, sin(a)); var p := d * rad + Vector3(0, H + [.8, 1.25, 1.5][ring], 0)
					l.card(p, Vector3(-d.z, 0, d.x) * (1.25 if far else .85), Vector3(0, -r.randf_range(3.0, 4.4), 0) + d * .5, key(r, i, N), Vector3(0, H - 1.5, 0), d * .3 if not far else Vector3.ZERO)
			for i in 4: _puff(l, Vector3(rng_s(r), H + 1.0, rng_s(r)), 2.0, Vector3(0, H - 2, 0), key(r, i, 4), r, 1)
			mat = Mats.m.willow
		P.PALM:
			var top := Vector3(1.3, 6.6, 0)
			b.tube([Vector3(0, -.4, 0), Vector3(.25, 2, 0), Vector3(.75, 4.4, 0), top], [.3, .2, .17, .14], 5 if far else 8, Color(.48, .39, .28))
			for i in (6 if far else 11):
				var a := i * TAU / (6 if far else 11); var d := Vector3(cos(a), 0, sin(a))
				l.card(top, Vector3(-d.z, 0, d.x) * .62, d * 3.0 + Vector3(0, 1.1, 0), key(r, i, 11), top - Vector3(0, 3, 0), Vector3(0, -2.6, 0))
			if not far:
				for i in 3: b.blob(top + Vector3(cos(i * 2.1) * .25, -.2, sin(i * 2.1) * .25), Vector3.ONE * .16, Color(.35, .25, .14), 6)
			mat = Mats.m.palm
		P.DEAD:
			b.tube([Vector3(0, -.4, 0), Vector3(.1, 1, 0), Vector3(-.2, 3.2, .2), Vector3(.3, 5.6, 0)], [.4, .25, .17, .03], 5 if far else 7, Color(.4, .36, .32))
			for i in (3 if far else 7):
				var a := i * 2.4; var y := 1.8 + i * .5; var d := Vector3(cos(a), .7, sin(a))
				b.tube([Vector3(0, y, .1), Vector3(0, y, 0) + d * .9, Vector3(0, y + .3, 0) + d * 1.7 + Vector3(.2, 0, -.2)], [.09, .05, .01], 4, Color(.4, .36, .32))
		P.CACTUS:
			var g := Color(.27, .4, .2)
			b.tube([Vector3(0, -.3, 0), Vector3(0, 1.5, 0), Vector3(0, 2.9, 0), Vector3(0, 3.15, 0)], [.3, .33, .27, .06], 8, g)
			b.tube([Vector3(.2, 1.1, 0), Vector3(.75, 1.15, 0), Vector3(.85, 1.6, 0), Vector3(.85, 2.35, 0)], [.17, .19, .19, .05], 7, g)
			b.tube([Vector3(-.2, 1.5, 0), Vector3(-.65, 1.55, 0), Vector3(-.75, 1.9, 0), Vector3(-.75, 2.6, 0)], [.15, .17, .17, .05], 7, g)
			for p: Vector3 in [Vector3(0, 3.2, 0), Vector3(.85, 2.4, 0), Vector3(-.75, 2.65, 0), Vector3(.12, 3.12, .12)]: b.blob(p, Vector3.ONE * .1, Color(.85, .2, .35), 6)
		P.ROCK: b.blob(Vector3(0, .25, 0), Vector3(.95, .65, .8), STONE, 7, .42, false)
		P.BOULDER:
			b.blob(Vector3(0, .8, 0), Vector3(1.7, 1.5, 1.45), STONE, 9, .4, false)
			b.blob(Vector3(1.3, .2, .7), Vector3(.7, .6, .7), STONE.darkened(.1), 6, .4, false)
		P.IRON, P.SULPHUR:
			b.blob(Vector3(0, .4, 0), Vector3(1.0, .85, .95), Color(.4, .38, .37), 8, .4, false)
			var oc := Color(.72, .36, .18) if t == P.IRON else Color(.93, .83, .22)
			for i in 9:
				var a := i * 2.4; var y := .2 + .1 * i
				var rr := .95 * sqrt(maxf(0.05, 1.0 - pow((y - .4) / .9, 2)))
				b.box(Vector3(cos(a) * rr, y, sin(a) * rr * .95), Vector3.ONE * (.26 if t == P.IRON else .22), oc, Vector3(a, i, a * .5), .04)
		P.BUSH:
			for i in 8:
				var a := i * TAU / 8; _puff(l, Vector3(cos(a) * .42, .5 + (i % 3) * .14, sin(a) * .42), .75, Vector3(0, -.2, 0), key(r, 0, 9), r, 1)
			for i in 13:
				var a := i * 2.4; b.blob(Vector3(cos(a) * .62, .4 + (i % 5) * .13, sin(a) * .62), Vector3.ONE * .05, Color(.78, .08, .14), 5)
			mat = Mats.m.bush
		P.SHROOM:
			for p: Array in [[0, 0, 1.0], [.2, .1, .7], [-.12, .18, .55]]:
				var s: float = p[2]; var q := Vector3(p[0], 0, p[1])
				b.tube([q, q + Vector3(0, .17, 0) * s], [.035 * s, .03 * s], 6, Color(.88, .83, .72))
				b.tube([q + Vector3(0, .14, 0) * s, q + Vector3(0, .19, 0) * s, q + Vector3(0, .25, 0) * s], [.13 * s, .1 * s, .0], 8, Color(.66, .3, .18))
		P.STICK:
			b.tube([Vector3(-.45, .04, 0), Vector3(0, .07, .05), Vector3(.45, .04, -.03)], [.035, .03, .015], 5, Color(.43, .31, .21))
			b.tube([Vector3(.05, .06, .04), Vector3(.25, .11, .22)], [.02, .008], 4, Color(.43, .31, .21))
		P.STONE:
			b.blob(Vector3(0, .05, 0), Vector3(.15, .1, .12), Color(.62, .61, .59), 6, .3, false)
			b.blob(Vector3(.2, .03, .1), Vector3(.09, .06, .08), Color(.55, .54, .53), 6, .3, false)
		P.FLAX:
			for i in 14:
				var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)); var hh := r.randf_range(.5, .85)
				b.tube([d * .05, d * .1 + Vector3(0, hh * .6, 0), d * .28 + Vector3(0, hh, 0)], [.014, .011, .002], 3, Color(.5, .58, .27))
				if i % 2 == 0: b.blob(d * .28 + Vector3(0, hh, 0), Vector3.ONE * .045, Color(.45, .52, .9), 5)
		P.FERN:
			for i in 3:
				var a := i * TAU / 6; var s := Vector3(cos(a), 0, sin(a)) * .62
				l.card(Vector3(0, .85, 0), s, Vector3(0, -.95, 0), Color(0, r.randf(), .6, 1), Vector3(0, -.8, 0))
			mat = Mats.m.fern
		P.FLOWER:
			for i in 2:
				var a := i * TAU / 4 + .3; var s := Vector3(cos(a), 0, sin(a)) * .3
				l.card(Vector3(0, .58, 0), s, Vector3(0, -.62, 0), Color(.0, r.randf(), .6, 1), Vector3(0, -.8, 0))
			mat = Mats.m.flower
		P.REED:
			for i in 11:
				var a := i * 2.4; var d := Vector3(cos(a), 0, sin(a)) * (.1 + .04 * i); var hh := r.randf_range(1.3, 2.3)
				b.tube([d - Vector3(0, .8, 0), d * 1.15 + Vector3(0, hh * .6, 0), d * 1.4 + Vector3(0, hh, 0)], [.02, .016, .004], 3, Color(.45, .5, .25))
				if i % 3 == 0: b.tube([d * 1.38 + Vector3(0, hh - .22, 0), d * 1.4 + Vector3(0, hh + .1, 0)], [.045, .04], 6, Color(.35, .2, .11))
		P.LOGFALL:
			b.tube([Vector3(-2.2, .28, 0), Vector3(0, .3, .1), Vector3(2.1, .26, 0)], [.34, .32, .25], 8, BARK.darkened(.1))
			b.tube([Vector3(.6, .4, 0), Vector3(.9, 1.1, .3)], [.1, .03], 5, BARK)
			for i in 5: b.box(Vector3(-1.6 + i * .7, .58, .02), Vector3(.5, .07, .3), Color(.25, .37, .13), Vector3(0, i, 0), .05)
	var m := b.commit(Mats.m.prop)
	if l.v.size(): l.commit(mat, m)
	return m

static func rng_s(r: RandomNumberGenerator) -> float:
	return r.randf_range(-1, 1)

static func _puff(l: MB, p: Vector3, s: float, centre: Vector3, k: Color, r: RandomNumberGenerator, planes: int) -> void:
	for i in planes:
		var b := Basis.from_euler(Vector3(r.randf_range(-.7, .7), r.randf() * TAU, r.randf_range(-.5, .5)))
		l.card(p + b.y * s * .5, b.x * s * .5, -b.y * s, k, centre)
