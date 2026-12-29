class_name Rig
extends Node3D
## Procedurally built and animated creature bodies. Faces -Z.
var body: Node3D
var head: Node3D
var tail: Node3D
var limbs: Array = []     # [[upper, lower], ...] fl fr bl br, or armL armR legL legR
var biped := false
var phase := 0.0
var scale_f := 1.0
var hop := false
var parts: Array[MeshInstance3D] = []
var head_h := 1.0
var body_y := 0.0
var lunge := 0.0
var stagger := 0.0
var death := 0.0

func _mi(m: ArrayMesh, parent: Node3D) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; parent.add_child(i); parts.append(i)
	i.visibility_range_end = 170.0
	return i

func _piv(p: Vector3, parent: Node3D) -> Node3D:
	var x := Node3D.new(); x.position = p; parent.add_child(x); return x

static var cache := {}

static func make(kind: String) -> Rig:
	var r := Rig.new()
	match kind:
		"rabbit": r._quad({L = .32, H = .2, R = .12, neck = .1, hr = .085, snout = .07, leg = .045, col = Color(.5, .41, .31), belly = Color(.7, .64, .55), ears = .2, tail = .05}); r.hop = true
		"deer": r._quad({L = 1.25, H = 1.05, R = .27, neck = .62, hr = .13, snout = .24, leg = .06, col = Color(.52, .34, .2), belly = Color(.72, .6, .46), ears = .16, tail = .14, antlers = .55})
		"goat": r._quad({L = .95, H = .72, R = .27, neck = .36, hr = .13, snout = .19, leg = .055, col = Color(.8, .78, .72), belly = Color(.72, .69, .62), ears = .1, tail = .1, horns = .35})
		"boar": r._quad({L = 1.1, H = .62, R = .34, neck = .12, hr = .22, snout = .3, leg = .075, col = Color(.27, .2, .16), belly = Color(.22, .17, .14), ears = .12, tail = .15, tusks = .14, mane = true})
		"wolf": r._quad({L = 1.05, H = .74, R = .22, neck = .28, hr = .15, snout = .23, leg = .055, col = Color(.42, .42, .43), belly = Color(.62, .6, .57), ears = .13, tail = .5, eyes = Color(1, .75, .2), mane = true})
		"jackal": r._quad({L = .9, H = .64, R = .17, neck = .28, hr = .12, snout = .22, leg = .042, col = Color(.66, .43, .24), belly = Color(.78, .64, .46), ears = .2, tail = .42, eyes = Color(1, .8, .3)})
		"bear": r._quad({L = 1.55, H = .95, R = .48, neck = .3, hr = .27, snout = .27, leg = .15, col = Color(.25, .17, .12), belly = Color(.2, .14, .1), ears = .1, tail = .08, mane = true})
		"stalker": r._quad({L = 1.15, H = .95, R = .19, neck = .42, hr = .15, snout = .3, leg = .05, col = Color(.21, .19, .17), belly = Color(.14, .12, .11), ears = 0.0, tail = .6, eyes = Color(1, .4, .08), hollow = true, horns = .3})
		"husk": r._bip(1.0, 0)
		"brute": r._bip(1.55, 1)
		"warden": r._bip(1.8, 2)
		"king": r._bip(2.6, 3)
	for p in r.parts:
		p.set_instance_shader_parameter("flash", 0.0)
	return r

func _quad(o: Dictionary) -> void:
	var col: Color = o.col; var bel: Color = o.belly
	var L: float = o.L; var H: float = o.H; var R: float = o.R; var hol: bool = o.get("hollow", false)
	body = _piv(Vector3(0, H, 0), self); body_y = H; scale_f = H
	var b := MB.new(5)
	b.tube([Vector3(0, .02, L * .56), Vector3(0, .05, L * .45), Vector3(0, .03, L * .2), Vector3(0, -.01, -L * .12), Vector3(0, .05, -L * .38), Vector3(0, .1, -L * .54)],
		[R * .25, R * .82, R * .95, R * 1.0, R * 1.05, R * .5], 9, col, not hol, 1.18)
	b.blob(Vector3(0, -R * .35, -L * .05), Vector3(R * .8, R * .8, L * .42), bel, 8)
	if o.get("mane", false):
		b.blob(Vector3(0, R * .55, -L * .36), Vector3(R * .75, R * .75, L * .26), col.darkened(.22), 7, .2, false)
	if hol:
		for i in 7: b.box(Vector3(0, R * 1.05, L * (.45 - i * .15)), Vector3(.05, .24, .05), Color(.3, .27, .23), Vector3(.4, 0, 0), .02)
		for i in 5: b.box(Vector3((i % 2 - .5) * R * 1.75, 0, L * (.35 - i * .17)), Vector3(.03, .12, .03), MB.glow(Color(1, .35, .06), .8))
	_mi(b.commit(Mats.m.body), body)
	var nk: float = o.neck; var hr: float = o.hr; var sn: float = o.snout
	var nb := _piv(Vector3(0, R * .45, -L * .46), body)
	var up := Vector3(0, nk * .82, -nk * .62)
	var bn := MB.new(6)
	bn.tube([Vector3(0, -R * .3, R * .3), up * .5, up], [R * .8, R * .55, hr * .85], 8, col, not hol)
	_mi(bn.commit(Mats.m.body), nb)
	head = _piv(up, nb)
	head_h = H + R * .45 + up.y
	var h := MB.new(7)
	h.blob(Vector3(0, .02, -hr * .3), Vector3(hr * .92, hr, hr * 1.15), col, 8, .0, not hol)
	h.tube([Vector3(0, -hr * .15, -hr * .8), Vector3(0, -hr * .28, -hr * .8 - sn * .6), Vector3(0, -hr * .3, -hr * .8 - sn)], [hr * .7, hr * .48, hr * .34], 7, [bel, col.darkened(.3)], not hol)
	h.blob(Vector3(0, -hr * .15, -hr * .85 - sn), Vector3.ONE * hr * .2, Color(.07, .06, .06), 6)
	var ec: Color = MB.glow(o.eyes, .85) if o.has("eyes") else Color(.04, .03, .03)
	for s: float in [-1.0, 1.0]:
		h.blob(Vector3(s * hr * .72, hr * .25, -hr * .85), Vector3.ONE * hr * (.2 if hol else .15), ec, 6)
		if o.ears > 0.0:
			var ea: float = o.ears
			h.tube([Vector3(s * hr * .6, hr * .6, -hr * .05), Vector3(s * hr * .85, hr * .7 + ea * .6, .02), Vector3(s * hr * .8, hr * .7 + ea, .03)], [ea * .28, ea * .25, .003], 5, col.darkened(.15))
		if o.has("antlers"):
			var a: float = o.antlers
			h.tube([Vector3(s * hr * .4, hr * .8, 0), Vector3(s * a * .5, hr + a * .5, a * .2), Vector3(s * a * .6, hr + a, -a * .05)], [.028, .02, .005], 5, Color(.72, .62, .48))
			for t: float in [.35, .65, .9]:
				var q := Vector3(s * a * (.28 + t * .3), hr + a * t * .75, a * .15); h.tube([q, q + Vector3(s * .05, .18, -.16)], [.016, .003], 4, Color(.72, .62, .48))
		if o.has("horns"):
			var a: float = o.horns
			h.tube([Vector3(s * hr * .45, hr * .8, 0), Vector3(s * hr * .8, hr + a * .7, a * .35), Vector3(s * hr * 1.3, hr + a * .6, a * .95)], [.035, .026, .004], 6, Color(.35, .31, .27))
		if o.has("tusks"):
			h.tube([Vector3(s * hr * .4, -hr * .35, -hr * .8 - sn * .7), Vector3(s * hr * .7, -hr * .05, -hr * .9 - sn * .75), Vector3(s * hr * .6, hr * .3, -hr * .8 - sn * .7)], [.025, .02, .003], 5, Color(.9, .87, .77))
	_mi(h.commit(Mats.m.body), head)
	tail = _piv(Vector3(0, R * .4, L * .54), body)
	var tl: float = o.tail; var tb := MB.new(8)
	tb.tube([Vector3.ZERO, Vector3(0, -tl * .25, tl * .5), Vector3(0, -tl * .55, tl)], [R * .2, R * (.32 if tl > .35 and not hol else .16), .01], 6, [col, bel])
	_mi(tb.commit(Mats.m.body), tail)
	var lr: float = o.leg
	for i in 4:
		var f := i < 2; var s := -1.0 if i % 2 == 0 else 1.0
		var hp := _piv(Vector3(s * R * .62, -R * .1, -L * .36 if f else L * .36), body)
		var ul := (H - R * .1) * .5
		var u := MB.new(9 + i)
		u.tube([Vector3(0, R * .25, 0), Vector3(0, -ul * .35, .0), Vector3(0, -ul, 0)], [lr * 2.3, lr * 1.75, lr], 7, col, not hol)
		_mi(u.commit(Mats.m.body), hp)
		var kn := _piv(Vector3(0, -ul, 0), hp)
		var d := MB.new(13 + i)
		d.tube([Vector3.ZERO, Vector3(0, -ul * .85, 0), Vector3(0, -ul, -lr * .6)], [lr, lr * .7, lr * 1.0], 6, [col.darkened(.12), col.darkened(.45)], not hol)
		_mi(d.commit(Mats.m.body), kn)
		limbs.append([hp, kn])

func _bip(s: float, tier: int) -> void:
	biped = true; scale_f = s
	var wood: Color = [Color(.27, .22, .17), Color(.22, .2, .16), Color(.2, .17, .15), Color(.13, .11, .12)][tier]
	var em := MB.glow(Color(1, .38, .07), .9)
	var hipy := .92 * s; body_y = hipy
	body = _piv(Vector3(0, hipy, 0), self)
	var w := [1.0, 1.5, 1.35, 1.3][tier] as float
	var b := MB.new(20 + tier); var r := b.rng
	b.tube([Vector3(0, -.08, 0) * s, Vector3(0, .12, .02) * s, Vector3(0, .38, -.03) * s, Vector3(0, .58, -.05) * s, Vector3(0, .7, -.06) * s], [.13 * s, .12 * s * w, .19 * s * w, .2 * s * w, .07 * s], 8, wood, false, .75)
	for i in 14 + tier * 6:
		var a := r.randf() * TAU; var y := r.randf_range(.0, .62) * s
		var rad := (.13 + .08 * y / s) * s * w
		b.box(Vector3(cos(a) * rad, y, sin(a) * rad * .8 - .03), Vector3(.05, r.randf_range(.16, .34), .035) * s, wood.lightened(r.randf() * .16), Vector3(r.randf_range(-.25, .25), -a, r.randf_range(-.2, .2)), .012 * s)
	b.box(Vector3(0, .42, -.175) * Vector3(s, s, s * w * .92), Vector3(.05, .22, .05) * s, em); b.box(Vector3(.05, .34, -.17) * Vector3(s, s, s * w * .92), Vector3(.03, .13, .05) * s, em, Vector3(0, 0, .5))
	if tier > 0:
		for i in 6 + tier * 3:
			var a := r.randf_range(.1, PI - .1); var p := Vector3(cos(a) * .2 * w, .6, sin(a) * .12) * s
			b.tube([p, p + Vector3(cos(a) * .14, .2, .06) * s, p + Vector3(cos(a) * .2, .42, .02) * s], [.035 * s, .022 * s, .002], 4, wood.lightened(.1))
	if tier == 1:
		b.blob(Vector3(0, .55, .1) * s, Vector3(.3, .22, .2) * s, Color(.2, .29, .11), 8, .4, false)
	_mi(b.commit(Mats.m.body), body)
	head = _piv(Vector3(0, .72, -.09) * s, body); head_h = hipy + .86 * s
	var h := MB.new(30 + tier)
	h.blob(Vector3(0, .13, -.02) * s, Vector3(.105, .155, .12) * s, wood.lightened(.08), 7, .3, false)
	h.box(Vector3(0, .02, -.1) * s, Vector3(.12, .06, .06) * s, wood.darkened(.35), Vector3(.2, 0, 0), .015 * s)
	for q: float in [-1.0, 1.0]:
		h.box(Vector3(q * .046, .15, -.122) * s, Vector3(.036, .028, .03) * s, em, Vector3(0, 0, q * .35))
		var n := 1 + tier
		for i in n:
			var A := (.22 + .1 * tier) * s
			var p := Vector3(q * .07 * s, .24 * s, i * .04 * s)
			var e := p + Vector3(q * (.5 + i * .3), 1.0 - i * .2, .25 * i) * A
			h.tube([p, p.lerp(e, .5) + Vector3(q * .06, 0, .05) * s, e], [.028 * s, .018 * s, .002], 5, wood.lightened(.16))
			if tier > 1: h.tube([p.lerp(e, .55), p.lerp(e, .55) + Vector3(q * .13, .16, -.08) * s], [.014 * s, .002], 4, wood.lightened(.16))
	if tier == 3:
		for i in 7: h.box(Vector3(cos(i * PI / 6) * .12, .28, -sin(i * PI / 6) * .1) * s, Vector3(.025, .13, .025) * s, MB.glow(Color(1, .5, .1), .9), Vector3(.3, 0, 0))
	_mi(h.commit(Mats.m.body), head)
	for i in 4:
		var arm := i < 2; var q := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(q * (.23 * w), .58, -.03) * s if arm else Vector3(q * .11 * w, -.03, 0) * s
		var hp := _piv(p, body)
		var ul := (.4 if arm else .45) * s; var tk := (.055 if arm else .075) * s * (1.0 + (w - 1.0) * .8)
		var u := MB.new(40 + i)
		u.tube([Vector3(0, .05 * s, 0), Vector3(q * .02, -ul * .5, .01), Vector3(0, -ul, 0)], [tk, tk * .8, tk * .72], 6, wood, false)
		_mi(u.commit(Mats.m.body), hp)
		var kn := _piv(Vector3(0, -ul, 0), hp)
		var d := MB.new(50 + i); var ll := (.44 if arm else .47) * s
		d.tube([Vector3.ZERO, Vector3(0, -ll * .5, 0), Vector3(0, -ll, 0)], [tk * .8, tk * (1.0 if arm else .75), tk * .6], 6, wood.darkened(.1), false)
		if arm:
			for f in 4: d.tube([Vector3((f - 1.5) * .03 * s, -ll, 0), Vector3((f - 1.5) * .05 * s, -ll - .12 * s, -.03 * s), Vector3((f - 1.5) * .05 * s, -ll - .2 * s, .02 * s)], [.018 * s, .014 * s, .001], 4, wood.lightened(.12))
		else: d.box(Vector3(0, -ll, -.05 * s), Vector3(.12, .07, .24) * s, wood.darkened(.2), Vector3.ZERO, .02 * s)
		_mi(d.commit(Mats.m.body), kn)
		limbs.append([hp, kn])

func set_flash(f: float) -> void:
	for p in parts: p.set_instance_shader_parameter("flash", f)

## speed in m/s. attack 0..1 wind up and strike.
func animate(dt: float, speed: float, attack := 0.0, alert := false) -> void:
	if death > 0.0:
		death = minf(death + dt * 1.8, 2.0)
		var k := minf(death - 1.0 if death > 1.0 else 0.0, 1.0); k = 1.0 - pow(1.0 - k, 2.0)
		if biped: rotation.x = -k * 1.5; position.y = k * .1 * scale_f
		else: rotation.z = k * 1.5; position.y = k * .12 * scale_f
		for l: Array in limbs: l[1].rotation.x = lerpf(l[1].rotation.x, .7, dt * 4)
		return
	var stride := maxf(scale_f, .3)
	phase = fmod(phase + dt * (speed / stride * 2.4 + .0), TAU)
	var run := clampf(speed / (stride * 6.0), 0.0, 1.0); var amp := clampf(speed / (stride * 1.6), 0.0, 1.0)
	var t := Time.get_ticks_msec() * .001
	stagger = move_toward(stagger, 0.0, dt * 3.0)
	if biped:
		body.position.y = body_y - .05 * scale_f + absf(sin(phase)) * .05 * scale_f * amp
		body.rotation.x = -(.16 + run * .3) + attack * -.35 + stagger * .5
		body.rotation.z = sin(phase) * .07 * amp + sin(t * 1.3) * .02
		body.rotation.y = sin(phase) * .14 * amp
		head.rotation = Vector3(.2 + run * .22, sin(t * .8) * .2 * (1.0 - amp), sin(t * 2.3) * .06)
		for i in 2:
			var q := -1.0 if i == 0 else 1.0
			var sw := sin(phase + (0.0 if i == 0 else PI)) * .55 * amp
			var reach := .75 if alert else .1
			limbs[i][0].rotation = Vector3(lerpf(sw + reach + .1, 2.7 - 2.2 * smoothstep(.5, .8, attack), smoothstep(0.0, .4, attack)), 0, q * (.16 + .1 * sin(t * 1.1 + i)))
			limbs[i][1].rotation.x = .35 + reach * .5
			var ls := sin(phase + (PI if i == 0 else 0.0))
			limbs[2 + i][0].rotation.x = ls * .6 * amp + .14 + run * .3
			limbs[2 + i][1].rotation.x = -maxf(0.0, cos(phase + (PI if i == 0 else 0.0))) * .9 * amp - .12
		return
	var off := [0.0, PI, PI, 0.0] if run < .75 else [0.0, .5, PI, PI + .5]
	if hop: off = [0.0, 0.0, PI * .8, PI * .8]
	for i in 4:
		var s := sin(phase + off[i])
		limbs[i][0].rotation.x = s * (.45 + run * .3) * amp
		limbs[i][1].rotation.x = -maxf(0.0, cos(phase + off[i])) * (.9 if i < 2 else 1.0) * amp * (1.0 if i < 2 else -.7) - (0.0 if i < 2 else 0.0)
	body.position.y = body_y + absf(sin(phase if not hop else phase * .5)) * (.05 + run * .08 + (.35 if hop else 0.0)) * scale_f * amp
	body.rotation.x = sin(phase) * .07 * run + stagger * .25 - attack * .12
	body.position.z = -sin(attack * PI) * .45 * scale_f
	head.rotation.x = (-.1 if alert else -.55 * maxf(0.0, sin(t * .4 + scale_f * 9.0)) * (1.0 - amp)) - .1 * run + attack * .3
	head.rotation.y = sin(t * .7 + scale_f) * .35 * (1.0 - amp) * (0.0 if alert else 1.0)
	tail.rotation = Vector3(run * .7, sin(t * 3.0) * .25, 0)
