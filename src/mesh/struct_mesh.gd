class_name StructMesh
extends RefCounted
## Player buildings, landmarks and underground rooms.
const T := Color(.5, .36, .23)
const T2 := Color(.38, .27, .18)
const SG := Color(.5, .49, .47)
static var cache := {}

static func build(id: String) -> ArrayMesh:
	if cache.has(id): return cache[id]
	var b := MB.new(hash(id) % 1000)
	match id:
		"campfire":
			for i in 9: b.blob(Vector3(cos(i * .7) * .55, .07, sin(i * .7) * .55), Vector3(.17, .14, .15), SG, 6, .3, false)
			for i in 5: var a := i * TAU / 5; b.tube([Vector3(cos(a) * .42, .05, sin(a) * .42), Vector3(-cos(a) * .05, .42, -sin(a) * .05)], [.06, .045], 6, T2.darkened(.25))
			b.blob(Vector3(0, .05, 0), Vector3(.35, .07, .35), Color(.12, .11, .1), 8, .3, false)
		"tent":
			for z: float in [-1.15, 1.15]:
				for s: float in [-1.0, 1.0]: b.tube([Vector3(s * 1.1, 0, z), Vector3(-s * .1, 1.75, z)], [.04, .035], 6, T)
			b.tube([Vector3(0, 1.6, -1.3), Vector3(0, 1.6, 1.3)], [.035, .035], 6, T)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(s * .5, .82, 0), Vector3(.04, 1.88, 2.3), Color(.52, .45, .33), Vector3(0, 0, s * .56), .02)
			b.box(Vector3(0, .06, 0), Vector3(1.1, .1, 1.9), Color(.55, .25, .2), Vector3.ZERO, .02); b.box(Vector3(0, .15, .75), Vector3(.7, .14, .35), Color(.75, .7, .6), Vector3.ZERO, .03)
		"bench":
			for i in 3: b.box(Vector3(0, .88, (i - 1) * .27), Vector3(1.9, .09, .25), T)
			for x: float in [-.8, .8]:
				for z: float in [-.3, .3]: b.box(Vector3(x, .43, z), Vector3(.13, .86, .13), T2)
			b.box(Vector3(0, .3, 0), Vector3(1.6, .06, .6), T2); b.box(Vector3(-.5, .97, .1), Vector3(.12, .1, .4), Color(.45, .45, .48), Vector3(0, .5, 0)); b.box(Vector3(.4, .95, -.1), Vector3(.5, .03, .03), Color(.5, .5, .53), Vector3(0, .3, 0)); b.box(Vector3(.7, 1.0, .15), Vector3(.2, .15, .2), Color(.6, .45, .3))
		"furnace":
			b.tube([Vector3(0, 0, 0), Vector3(0, .9, 0), Vector3(0, 1.4, 0), Vector3(0, 2.1, 0)], [.8, .72, .4, .28], 9, SG, false)
			b.box(Vector3(0, .45, .66), Vector3(.55, .5, .3), Color(.1, .09, .09)); b.box(Vector3(0, .36, .72), Vector3(.42, .24, .24), MB.glow(Color(1, .4, .08), .8), Vector3.ZERO, .03); b.box(Vector3(0, .78, .74), Vector3(.8, .16, .25), SG.darkened(.2), Vector3.ZERO, .03)
		"chest", "crate":
			b.box(Vector3(0, .3, 0), Vector3(1.0, .6, .62), T); b.box(Vector3(0, .66, 0), Vector3(1.05, .16, .67), T2)
			for x: float in [-.36, .36]: b.box(Vector3(x, .37, 0), Vector3(.08, .76, .7), Color(.3, .3, .32))
			b.box(Vector3(0, .54, .34), Vector3(.14, .17, .05), Color(.72, .56, .28))
		"lamp": b.box(Vector3(0, 1.0, 0), Vector3(.15, 2.4, .15), T2); b.box(Vector3(0, 2.1, 0), Vector3(.5, .07, .07), T); b.tube([Vector3(0, 2.15, 0), Vector3(0, 2.4, 0)], [.1, .16], 8, Color(.25, .24, .25), false); b.blob(Vector3(0, 2.42, 0), Vector3(.12, .08, .12), MB.glow(Color(1, .5, .1), .9), 7)
		"barrel": b.tube([Vector3(0, 0, 0), Vector3(0, .5, 0), Vector3(0, 1.0, 0)], [.4, .48, .42], 12, T); for y: float in [.2, .78]: b.tube([Vector3(0, y, 0), Vector3(0, y + .07, 0)], [.475, .475], 12, Color(.3, .3, .32)); b.tube([Vector3(0, .97, 0), Vector3(0, 1.01, 0)], [.36, .36], 12, Color(.12, .25, .3))
		"garden":
			b.box(Vector3(0, .08, 0), Vector3(2.0, .2, 1.4), Color(.2, .13, .08), Vector3.ZERO, .03)
			for z: float in [-.74, .74]: b.box(Vector3(0, .13, z), Vector3(2.2, .26, .1), T)
			for x: float in [-1.05, 1.05]: b.box(Vector3(x, .13, 0), Vector3(.1, .26, 1.5), T)
			for i in 6: b.blob(Vector3(-.66 + (i % 3) * .66, .4, -.33 + (i / 3) * .66), Vector3(.27, .26, .27), Color(.2, .36, .13), 7, .4, false)
		"spikes":
			b.tube([Vector3(-1.2, .3, 0), Vector3(1.2, .3, 0)], [.09, .09], 7, T2)
			for i in 9: var x := -1.1 + i * .275; b.tube([Vector3(x, 0, .35), Vector3(x, 1.0, -.6 + (i % 2) * .15)], [.06, .004], 5, T, false)
		"floor":
			for i in 6: b.box(Vector3(-1.25 + i * .5, 0, 0), Vector3(.48, .14, 3.0), T)
			for x: float in [-1.35, 1.35]:
				for z: float in [-1.35, 1.35]: b.box(Vector3(x, -1.1, z), Vector3(.22, 2.1, .22), T2)
		"wall": _wall(b, "")
		"window": _wall(b, "win")
		"doorway": _wall(b, "door")
		"doorleaf": for i in 4: b.box(Vector3(.15 + i * .3, 1.1, 0), Vector3(.29, 2.18, .08), T.darkened(.12)); for y: float in [.4, 1.8]: b.box(Vector3(.6, y, .05), Vector3(1.1, .12, .05), T2); b.blob(Vector3(1.08, 1.05, .09), Vector3.ONE * .05, Color(.6, .5, .3), 6)
		"roof":
			for i in 7: b.box(Vector3(0, .12, -1.35 + i * .45), Vector3(3.2, .1, .47), Color(.42, .33, .2), Vector3(-.1, 0, 0))
			for x: float in [-1.2, 0, 1.2]: b.box(Vector3(x, .02, 0), Vector3(.13, .12, 3.0), T2)
		"stairs":
			for i in 10: b.box(Vector3(0, .15 + i * .3, 1.35 - i * .3), Vector3(1.5, .1, .36), T)
			for x: float in [-.75, .75]: b.box(Vector3(x, 1.5, 0), Vector3(.12, .24, 4.2), T2, Vector3(.785, 0, 0))
		_: _poi(b, id)
	cache[id] = b.commit(Mats.m.prop)
	return cache[id]

static func _wall(b: MB, k: String) -> void:
	for i in 10:
		var x := -1.35 + i * .3
		if k == "door" and absf(x) < .65: b.box(Vector3(x, 2.62, 0), Vector3(.29, .76, .15), T)
		elif k == "win" and absf(x) < .7: b.box(Vector3(x, .55, 0), Vector3(.29, 1.1, .15), T); b.box(Vector3(x, 2.55, 0), Vector3(.29, .9, .15), T)
		else: b.box(Vector3(x, 1.5, 0), Vector3(.29, 3.0, .15), T)
	for y: float in ([.3, 2.75] if k != "door" else [2.75]): b.box(Vector3(0, y, 0), Vector3(3.0, .16, .24), T2)
	for x: float in [-1.45, 1.45]: b.box(Vector3(x, 1.5, 0), Vector3(.16, 3.0, .24), T2)

static func _stone(b: MB, p: Vector3, s: Vector3, rot := Vector3.ZERO, col := SG) -> void:
	b.box(p, s, col, rot, minf(s.x, minf(s.y, s.z)) * .07)

static func _poi(b: MB, id: String) -> void:
	var r := b.rng
	match id:
		"beacon", "hearth":
			var big := id == "hearth"; var R := 5.5 if big else 3.6
			for s in 3:
				var rr := R - s * .8
				b.tube([Vector3(0, -1.5 if s == 0 else s * .45, 0), Vector3(0, .45 + s * .45, 0)], [rr, rr - .08], 12, SG.darkened(.05 * s), false)
			b.tube([Vector3(0, 1.3, 0), Vector3(0, 2.0, 0), Vector3(0, 2.7, 0)], [.8, .55, 1.25] if not big else [1.4, 1.0, 2.0], 10, SG.darkened(.15), false)
			b.tube([Vector3(0, 2.6, 0), Vector3(0, 2.75, 0)], [1.0, 1.0] if not big else [1.7, 1.7], 10, Color(.1, .09, .09), false)
			var n := 6 if not big else 10
			for i in n:
				var a := i * TAU / n; var d := Vector3(cos(a), 0, sin(a)) * (R + 3.2); var hh := (4.6 if i % 2 == 0 else 3.2) * (1.4 if big else 1.0)
				_stone(b, d + Vector3(0, hh * .5 - .5, 0), Vector3(.95, hh + 1.0, .7), Vector3(r.randf_range(-.06, .06), -a, r.randf_range(-.08, .08)))
				b.box(d * .955 + Vector3(0, hh * .55, 0), Vector3(.08, .7, .2), MB.glow(Color(1, .45, .1), .55), Vector3(0, -a, 0))
		"tower":
			for x: float in [-1.6, 1.6]:
				for z: float in [-1.6, 1.6]: b.tube([Vector3(x * 1.35, -1, z * 1.35), Vector3(x, 9.0, z)], [.2, .15], 7, T2)
			for y: float in [2.2, 4.6, 7.0]:
				var k := lerpf(1.33, 1.0, y / 9.0) * 1.6
				for s: float in [-1.0, 1.0]: b.box(Vector3(0, y, s * k), Vector3(k * 2, .12, .12), T2); b.box(Vector3(s * k, y, 0), Vector3(.12, .12, k * 2), T2); b.box(Vector3(s * k, y + 1.1, 0), Vector3(.09, .09, k * 2.7), T2, Vector3(.7 * s, 0, 0))
			for i in 9: b.box(Vector3(-1.8 + i * .45, 9.0, 0), Vector3(.43, .12, 4.0), T)
			for s: float in [-1.0, 1.0]:
				b.box(Vector3(0, 10.0, s * 1.95), Vector3(4, .1, .1), T); b.box(Vector3(s * 1.95, 10.0, 0), Vector3(.1, .1, 4), T)
				for q: float in [-1.0, 1.0]: b.box(Vector3(s * 1.95, 10.4, q * 1.95), Vector3(.14, 2.8, .14), T2)
			for s: float in [-1.0, 1.0]: b.box(Vector3(0, 12.35, s * 1.15), Vector3(4.6, .1, 2.6), Color(.42, .3, .2), Vector3(s * .42, 0, 0))
			for i in 19: b.box(Vector3(0, .4 + i * .46, 2.45 - i * .028), Vector3(.7, .06, .07), T)
			for x: float in [-.38, .38]: b.box(Vector3(x, 4.5, 2.2), Vector3(.08, 9.3, .08), T2, Vector3(-.06, 0, 0))
		"cabin":
			_stone(b, Vector3(0, -.35, 0), Vector3(7.2, 1.0, 5.8), Vector3.ZERO, SG)
			for i in 12: b.box(Vector3(-3.2 + i * .58, .18, 0), Vector3(.56, .08, 5.3), T)
			for y in 7:
				var yy := .4 + y * .36; var bark := Flora.BARK.lightened(.06 * (y % 2))
				b.tube([Vector3(-3.6, yy, -2.6), Vector3(3.6, yy, -2.6)], [.19, .19], 7, bark)
				for s: float in [-1.0, 1.0]:
					if s > 0 and y in [2, 3, 4]:
						b.tube([Vector3(3.3, yy, -2.9), Vector3(3.3, yy, -.6)], [.19, .19], 7, bark); b.tube([Vector3(3.3, yy, .6), Vector3(3.3, yy, 2.9)], [.19, .19], 7, bark)
					else: b.tube([Vector3(s * 3.3, yy, -2.9), Vector3(s * 3.3, yy, 2.9)], [.19, .19], 7, bark)
				if y > 5: b.tube([Vector3(-3.6, yy, 2.6), Vector3(3.6, yy, 2.6)], [.19, .19], 7, bark)
				else: b.tube([Vector3(-3.6, yy, 2.6), Vector3(-.75, yy, 2.6)], [.19, .19], 7, bark); b.tube([Vector3(.75, yy, 2.6), Vector3(3.6, yy, 2.6)], [.19, .19], 7, bark)
			for s: float in [-1.0, 1.0]:
				for i in 13:
					if s > 0 and i in [3, 4]: continue
					b.box(Vector3(-3.7 + i * .62, 3.75, s * 1.65), Vector3(.6, .1, 3.9), Color(.36, .28, .2), Vector3(s * .6, 0, r.randf_range(-.02, .02)))
				for k in 4: b.box(Vector3(s * 3.3, 3.0 + k * .4, 0), Vector3(.16, .4, 4.6 - k * 1.25), T2)
			_stone(b, Vector3(-3.9, 2.4, -.6), Vector3(1.0, 5.2, 1.2)); b.box(Vector3(-3.2, .7, -.6), Vector3(.5, .9, .9), Color(.12, .11, .1))
			b.box(Vector3(1.8, .55, -1.7), Vector3(2.2, .35, 1.2), T2); b.box(Vector3(1.8, .78, -1.7), Vector3(2.1, .14, 1.1), Color(.45, .25, .22), Vector3.ZERO, .03)
			b.box(Vector3(-1.4, 1.0, -1.6), Vector3(1.4, .08, .8), T); for x: float in [-2.0, -.8]: b.box(Vector3(x, .6, -1.6), Vector3(.1, .8, .6), T2)
		"camp":
			b.at(Vector3(-2.4, 0, -1.2), Vector3(0, .7, 0)); 
			for s: float in [-1.0, 1.0]: b.box(Vector3(s * .62, .85, 0), Vector3(.05, 2.0, 2.6), Color(.45, .47, .36), Vector3(0, 0, s * .65), .03)
			b.box(Vector3(0, .05, 0), Vector3(1.5, .08, 2.2), Color(.4, .33, .25), Vector3.ZERO, .02); b.at(Vector3.ZERO)
			for i in 8: b.blob(Vector3(cos(i * .785) * .6, .06, sin(i * .785) * .6), Vector3(.18, .13, .16), SG, 6, .3, false)
			for i in 4: b.tube([Vector3(cos(i * 1.6) * .4, .06, sin(i * 1.6) * .4), Vector3(-cos(i * 1.6) * .3, .12, -sin(i * 1.6) * .3)], [.06, .05], 6, Color(.14, .13, .12))
			b.tube([Vector3(1.0, .22, 1.6), Vector3(2.9, .22, 1.0)], [.23, .21], 8, Flora.BARK); b.box(Vector3(2.4, .3, -1.9), Vector3(.7, .6, .7), T, Vector3(0, .4, 0)); b.box(Vector3(2.9, .2, -1.2), Vector3(.45, .4, .45), T2, Vector3(0, 1.1, .1))
		"wreck":
			for i in 9:
				var z := -4.5 + i * 1.1; var w := 2.1 * sin(PI * (i + 1.2) / 11.0) + .4
				for s: float in [-1.0, 1.0]:
					if (i + int(s)) % 5 == 0: continue
					b.tube([Vector3(0, -.5, z), Vector3(s * w * .8, .1, z), Vector3(s * w * 1.15, 1.6 + (i % 3) * .5, z)], [.15, .13, .08], 6, T2.darkened(.15))
			b.tube([Vector3(0, -.4, -5.6), Vector3(0, -.45, 0), Vector3(0, -.3, 5), Vector3(0, 1.6, 6.3)], [.2, .24, .24, .14], 7, T2.darkened(.2))
			for i in 9: b.box(Vector3((1.0 if i % 2 else -1.0) * (1.6 + r.randf() * .5), .4 + (i % 3) * .45, -3.0 + i * .8), Vector3(.09, .36, 2.4), T.darkened(.25), Vector3(0, r.randf_range(-.1, .1), (.5 if i % 2 else -.5)))
			b.tube([Vector3(.3, 0, -1), Vector3(3.2, 1.2, 1.5), Vector3(6.0, 2.1, 4)], [.22, .18, .1], 7, T); b.box(Vector3(3.8, .7, 2.6), Vector3(2.4, 1.6, .05), Color(.7, .66, .57), Vector3(.3, .7, .3), .12)
		"ruin":
			for i in 13:
				var a := i * TAU / 13 + .1; if i in [0, 5]: continue
				var hh := r.randf_range(.8, 3.8); var d := Vector3(cos(a) * 6.8, 0, sin(a) * 6.0)
				for k in int(hh / .8) + 1: _stone(b, d + Vector3(r.randf_range(-.05, .05), k * .8 + .1, 0), Vector3(2.5, .8, .8), Vector3(0, -a + PI / 2, 0), SG.darkened(r.randf() * .16))
			for x: float in [-2.4, 2.4]:
				for z in 3:
					var hh: float = [4.2, 1.6, 3.4][z] if x < 0 else [2.2, 4.2, .9][z]
					b.tube([Vector3(x, -.4, -3 + z * 3.0), Vector3(x, .2, -3 + z * 3.0), Vector3(x, .25, -3 + z * 3.0), Vector3(x, hh, -3 + z * 3.0)], [.62, .62, .42, .38], 9, SG.lightened(.08), false)
			for i in 8: _stone(b, Vector3(r.randf_range(-5, 5), .15, r.randf_range(-4.5, 4.5)), Vector3(.8, .5, .6), Vector3(r.randf(), r.randf() * 3, 0))
			_stone(b, Vector3(0, .0, -4.0), Vector3(2.4, .7, 1.4)); 
		"circle":
			for i in 9:
				var a := i * TAU / 9; var hh := r.randf_range(2.6, 4.0)
				_stone(b, Vector3(cos(a) * 6.5, hh * .5 - .6, sin(a) * 6.5), Vector3(1.3, hh + 1.2, .75), Vector3(r.randf_range(-.08, .08), -a + PI / 2, r.randf_range(-.1, .1)))
			b.tube([Vector3(0, -.5, 0), Vector3(0, .75, 0), Vector3(0, .9, 0)], [1.0, .75, .85], 9, SG.darkened(.1), false); b.tube([Vector3(0, .88, 0), Vector3(0, .92, 0)], [.5, .5], 9, MB.glow(Color(.35, .75, 1.0), .5), false)
		"barrow":
			b.blob(Vector3(0, -.6, -3.4), Vector3(6.6, 4.4, 6.2), Color(.26, .33, .14), 14, .08)
			for s: float in [-1.0, 1.0]: _stone(b, Vector3(s * 1.35, 1.2, 2.4), Vector3(.9, 3.6, 1.6)); _stone(b, Vector3(s * 2.6, .8, 2.6), Vector3(1.5, 2.4, .9), Vector3(0, s * -.35, 0))
			_stone(b, Vector3(0, 3.15, 2.35), Vector3(4.0, .85, 1.7)); b.box(Vector3(0, 1.35, 1.95), Vector3(1.9, 2.8, .1), Color(.015, .015, .02))
		"mine":
			for i in 9: b.blob(Vector3(cos(i * .5 - .4) * 4.4, 1.2 + (i % 3) * .5, -3.4 - sin(i * .4) * 2.0), Vector3(2.8, 3.1, 2.4), Color(.45, .43, .41), 7, .4, false)
			b.blob(Vector3(0, 3.7, -3.2), Vector3(4.0, 2.4, 2.8), Color(.42, .4, .38), 8, .4, false)
			b.box(Vector3(0, 1.4, -.75), Vector3(2.7, 3.0, .1), Color(.015, .015, .02))
			for s: float in [-1.0, 1.0]: b.box(Vector3(s * 1.45, 1.4, -.4), Vector3(.35, 3.2, .4), T); b.box(Vector3(s * .5, .06, 1.5), Vector3(.08, .08, 5.0), Color(.35, .3, .28))
			b.box(Vector3(0, 3.0, -.4), Vector3(3.6, .38, .5), T); for i in 6: b.box(Vector3(0, .02, -.4 + i * .8), Vector3(1.5, .07, .2), T2)
			b.box(Vector3(2.6, .55, 2.0), Vector3(1.1, .8, 1.6), Color(.32, .31, .32), Vector3(0, .5, .12))
		"spring":
			for i in 15: var a := i * TAU / 15; b.blob(Vector3(cos(a) * 3.4, .05, sin(a) * 3.4), Vector3(.8, .5, .65), SG.lightened(.05), 7, .4, false)
			b.tube([Vector3(0, -.2, 0), Vector3(0, .16, 0)], [3.2, 3.2], 16, MB.glow(Color(.25, .68, .7), .06), false)
		"ancient":
			var k := Color(.33, .26, .19)
			b.tube([Vector3(0, -1, 0), Vector3(0, .8, 0), Vector3(.4, 5, .2), Vector3(-.3, 11, 0), Vector3(.2, 17, .3)], [4.0, 2.5, 1.8, 1.5, .7], 12, k)
			for i in 9: var a := i * .7; b.tube([Vector3(cos(a) * 1.4, 2.0, sin(a) * 1.4), Vector3(cos(a) * 3.2, .5, sin(a) * 3.2), Vector3(cos(a + .2) * 5.6, -.4, sin(a + .2) * 5.6)], [.8, .5, .1], 7, k)
			for i in 11:
				var a := i * 2.4; var y := 8.0 + i * .8; var d := Vector3(cos(a), .25, sin(a))
				b.tube([Vector3(0, y, 0), Vector3(0, y + .6, 0) + d * 4.0, Vector3(0, y + 1.8, 0) + d * 7.5], [.6, .35, .08], 7, k)
			b.box(Vector3(0, 1.2, 2.35), Vector3(1.1, 2.0, .7), Color(.03, .025, .02), Vector3.ZERO, .15)
		"bones":
			var k := Color(.85, .8, .68)
			b.tube([Vector3(0, .3, -7), Vector3(0, .6, -3), Vector3(0, .5, 2), Vector3(0, .1, 8), Vector3(.8, -.3, 12)], [.35, .42, .4, .25, .08], 8, k)
			for i in 9:
				var z := -4.5 + i * 1.15; var s := sin(PI * (i + 2) / 12.0)
				for q: float in [-1.0, 1.0]:
					if (i * 3 + int(q)) % 7 == 0: continue
					b.tube([Vector3(0, .6, z), Vector3(q * 2.2 * s, 2.3 * s, z + .1), Vector3(q * 2.7 * s, 4.0 * s, z + .3), Vector3(q * 1.3 * s, 5.4 * s, z + .5)], [.24, .2, .16, .04], 7, k)
			b.blob(Vector3(0, .9, -9), Vector3(1.3, 1.2, 1.9), k, 9, .15, false); b.tube([Vector3(0, .6, -10.2), Vector3(0, .4, -12.6)], [.9, .35], 8, k, false)
			for q: float in [-1.0, 1.0]: b.blob(Vector3(q * .75, 1.4, -9.9), Vector3(.38, .36, .4), Color(.08, .06, .05), 7); b.tube([Vector3(q * .7, 1.8, -8.6), Vector3(q * 1.8, 2.9, -7.6), Vector3(q * 2.2, 3.9, -8.4)], [.3, .2, .02], 7, k)
		"idol":
			_stone(b, Vector3(0, 1.8, 0), Vector3(3.2, 5.0, 2.8), Vector3(.12, 0, .1), Color(.4, .43, .37)); _stone(b, Vector3(0, 3.35, 1.4), Vector3(2.7, .55, .7), Vector3(.12, 0, .1), Color(.36, .39, .33)); _stone(b, Vector3(0, 2.3, 1.55), Vector3(.6, 1.7, .7), Vector3(.12, 0, .1), Color(.42, .45, .38))
			for q: float in [-1.0, 1.0]: b.box(Vector3(q * .8, 2.8, 1.45), Vector3(.62, .32, .2), MB.glow(Color(.4, 1, .55), .6), Vector3(.12, 0, .1))
			b.box(Vector3(0, 1.1, 1.5), Vector3(1.3, .24, .2), Color(.08, .09, .07), Vector3(.12, 0, .1)); for i in 9: b.box(Vector3(r.randf_range(-1.6, 1.6), 4.3, r.randf_range(-1.2, 1.2)), Vector3(.8, .2, .8), Color(.24, .34, .13), Vector3(0, i, .1), .1)
		"arch":
			var k := Color(.52, .4, .33)
			b.tube([Vector3(-7.5, -2, 0), Vector3(-6.4, 4, .5), Vector3(-3.4, 8.6, .3), Vector3(1.0, 9.8, 0), Vector3(5.0, 7.4, -.4), Vector3(6.8, 3, 0), Vector3(7.4, -2, 0)], [2.7, 2.0, 1.6, 1.35, 1.5, 1.9, 2.6], 8, k, false)
			for i in 5: b.blob(Vector3(-7 + i * 3.4, .2, 1.8 + (i % 2)), Vector3(1.1, .8, .9), k, 7, .4, false)
		"cache": b.box(Vector3(0, .03, 0), Vector3(1.5, .07, .26), Color(.55, .13, .1), Vector3(0, .785, 0)); b.box(Vector3(0, .035, 0), Vector3(1.5, .07, .26), Color(.55, .13, .1), Vector3(0, -.785, 0)); for i in 5: b.blob(Vector3(cos(i * 1.26) * 1.1, .1, sin(i * 1.26) * 1.1), Vector3(.2, .17, .18), SG, 6, .3, false)

static func leaves_for_ancient() -> ArrayMesh:
	if cache.has("aleaf"): return cache["aleaf"]
	var l := MB.new(4); var r := l.rng
	for i in 130:
		var a := i * 2.4; var y := 9.0 + i * .085; var rad := 8.0 * sin(PI * clampf((y - 6.0) / 17.0, 0, 1)) * r.randf_range(.5, 1.0)
		Flora._puff(l, Vector3(cos(a) * rad, y + r.randf_range(-1, 1), sin(a) * rad), 4.2, Vector3(0, 11, 0), Flora.key(r, (i * 7) % 130, 130), r, 2)
	cache["aleaf"] = l.commit(Mats.m.oak)
	return cache["aleaf"]

## Underground: cells is a Dictionary of Vector2i -> true. Cell size 6, height 4.2.
static func dungeon(cells: Dictionary, mine: bool, s: int) -> ArrayMesh:
	var b := MB.new(s); var C := 6.0; var H := 4.2; var r := b.rng
	var k := Color(.36, .34, .33) if not mine else Color(.4, .33, .28)
	for c: Vector2i in cells:
		var o := Vector3(c.x * C, 0, c.y * C)
		for x in 3:
			for z in 3:
				var f := k.darkened(r.randf() * .2); var q := o + Vector3((x - 1) * 2.0, 0, (z - 1) * 2.0)
				b.box(q + Vector3(0, -.25, 0), Vector3(2.0, .5, 2.0), f); b.box(q + Vector3(0, H + .25 + r.randf() * .15, 0), Vector3(2.02, .5, 2.02), f.darkened(.3))
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var D := Vector3(d.x, 0, d.y); var S := Vector3(-d.y, 0, d.x)
			if not cells.has(c + d):
				for i in 3:
					for y in 3:
						b.box(o + D * (3.2 + r.randf() * .12) + S * (i - 1) * 2.0 + Vector3(0, .7 + y * 1.4, 0), Vector3(absf(S.x) * 2.02 + absf(D.x) * .6, 1.42, absf(S.z) * 2.02 + absf(D.z) * .6), k.darkened(r.randf() * .25))
			elif d.x > 0 or d.y > 0:
				if mine:
					for q: float in [-1.0, 1.0]: b.box(o + D * 3.0 + S * q * 2.6 + Vector3(0, 2, 0), Vector3(.35, 4.0, .35), T2)
					b.box(o + D * 3.0 + Vector3(0, 3.85, 0), Vector3(absf(S.x) * 6 + .35, .4, absf(S.z) * 6 + .35), T2)
				else:
					for q: float in [-1.0, 1.0]: b.box(o + D * 3.0 + S * q * 2.35 + Vector3(0, H * .5, 0), Vector3(absf(S.x) * 1.4 + .7, H, absf(S.z) * 1.4 + .7), k.lightened(.06))
					b.box(o + D * 3.0 + Vector3(0, H - .4, 0), Vector3(absf(S.x) * 6 + .8, .8, absf(S.z) * 6 + .8), k.lightened(.06))
		if r.randf() < .6:
			for i in 4: b.blob(o + Vector3(r.randf_range(-2.4, 2.4), .05, r.randf_range(-2.4, 2.4)), Vector3.ONE * r.randf_range(.12, .34), k, 6, .4, false)
	return b.commit(Mats.m.body)
