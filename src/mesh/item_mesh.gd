class_name ItemMesh
extends RefCounted
## Held, dropped and icon meshes. Weapons point along -Z with the grip near the origin.
const W := Color(.44, .31, .2)
const S := Color(.33, .34, .36)
const ST := Color(.58, .57, .55)
static var cache := {}

static func build(id: String, mat: Material) -> ArrayMesh:
	var key := id + str(mat.get_instance_id())
	if cache.has(key): return cache[key]
	var b := MB.new(3)
	var hide := Color(.55, .38, .24)
	match id:
		"stick": b.tube([Vector3(-.4, 0, 0), Vector3(0, .04, 0), Vector3(.4, 0, 0)], [.035, .03, .016], 6, W); b.tube([Vector3(.05, .03, 0), Vector3(.2, .17, 0)], [.018, .006], 5, W)
		"stone": b.blob(Vector3.ZERO, Vector3(.3, .22, .26), ST, 7, .35, false)
		"fibre":
			for i in 9: b.tube([Vector3(-.35, (i % 3) * .05, i * .03 - .12), Vector3(0, (i % 3) * .05 + .06, i * .03 - .12), Vector3(.35, (i % 3) * .05, i * .03 - .12)], [.008, .03, .004], 4, Color(.55, .62, .3).lightened(i * .015))
			b.tube([Vector3(-.03, .06, 0), Vector3(.03, .06, 0)], [.17, .17], 9, Color(.7, .6, .38))
		"log":
			b.tube([Vector3(-.5, 0, 0), Vector3(.5, 0, 0)], [.19, .18], 9, Flora.BARK); b.tube([Vector3(-.51, 0, 0), Vector3(.51, 0, 0)], [.15, .145], 9, Color(.76, .6, .4))
		"resin": b.blob(Vector3.ZERO, Vector3(.24, .27, .22), MB.glow(Color(.85, .5, .1), .12), 9, .3)
		"hide": b.box(Vector3.ZERO, Vector3(.7, .06, .55), hide, Vector3(.1, 0, 0), .07); b.box(Vector3(0, .06, 0), Vector3(.45, .05, .4), hide.lightened(.15), Vector3.ZERO, .06)
		"bone": b.tube([Vector3(-.3, 0, 0), Vector3(.3, 0, 0)], [.05, .045], 7, Color(.88, .84, .73)); for x: float in [-.33, .33]: b.blob(Vector3(x, .05, 0), Vector3.ONE * .08, Color(.88, .84, .73), 7); b.blob(Vector3(x, -.05, 0), Vector3.ONE * .08, Color(.88, .84, .73), 7)
		"ore", "sulphur":
			var o := Color(.75, .38, .2) if id == "ore" else Color(.95, .85, .2)
			b.blob(Vector3.ZERO, Vector3(.3, .25, .27), Color(.42, .4, .39) if id == "ore" else o.darkened(.1), 7, .4, false)
			for i in 6: b.box(Vector3(cos(i * 2.4) * .22, sin(i * 1.7) * .15, sin(i * 2.4) * .2), Vector3.ONE * .13, o, Vector3(i, i * 2, 0), .02)
		"iron": b.box(Vector3.ZERO, Vector3(.65, .15, .24), Color(.6, .61, .64)); b.box(Vector3(.05, .15, 0), Vector3(.62, .14, .22), Color(.68, .69, .72), Vector3(0, .3, 0))
		"charcoal": for i in 4: b.box(Vector3(cos(i * 1.7) * .14, i * .06, sin(i * 1.7) * .12), Vector3(.24, .15, .18), Color(.13, .13, .14), Vector3(i, i, 0), .03)
		"powder": b.blob(Vector3(0, 0, 0), Vector3(.25, .27, .25), Color(.38, .31, .25), 9, .12); b.tube([Vector3(0, .22, 0), Vector3(0, .32, 0), Vector3(0, .4, 0)], [.08, .06, .13], 8, Color(.45, .37, .29))
		"parts":
			b.tube([Vector3(-.35, .05, 0), Vector3(.3, .05, 0)], [.05, .05], 8, S.lightened(.2)); b.box(Vector3(.1, -.1, .05), Vector3(.3, .12, .07), S.lightened(.1)); b.tube([Vector3(-.15, -.12, .1), Vector3(-.15, -.12, .16)], [.11, .11], 8, Color(.62, .5, .28))
		"cloth": b.box(Vector3.ZERO, Vector3(.55, .1, .42), Color(.72, .67, .57), Vector3.ZERO, .03); b.box(Vector3(0, .1, 0), Vector3(.52, .1, .4), Color(.65, .3, .24), Vector3(0, .1, 0), .03)
		"husk": for i in 3: b.box(Vector3(i * .08 - .08, i * .06, 0), Vector3(.18, .05, .6), Color(.27, .22, .17).lightened(i * .05), Vector3(.1, i * .3 - .3, 0), .03); b.box(Vector3(0, .14, 0), Vector3(.03, .06, .4), MB.glow(Color(1, .4, .08), .8), Vector3(0, .2, 0))
		"core": b.blob(Vector3.ZERO, Vector3(.24, .28, .24), MB.glow(Color(1, .42, .08), .95), 8, .35, false); for i in 5: b.tube([Vector3(cos(i * 1.25) * .1, -.32, sin(i * 1.25) * .1), Vector3(cos(i * 1.25) * .3, -.05, sin(i * 1.25) * .3), Vector3(cos(i * 1.25) * .16, .3, sin(i * 1.25) * .16)], [.05, .04, .005], 5, Color(.2, .16, .13))
		"map": b.box(Vector3.ZERO, Vector3(.62, .02, .46), Color(.83, .73, .52), Vector3(.0, 0, 0), .015); b.box(Vector3(.1, .02, .05), Vector3(.14, .01, .03), Color(.7, .12, .08), Vector3(0, .8, 0)); b.box(Vector3(.1, .02, .05), Vector3(.14, .01, .03), Color(.7, .12, .08), Vector3(0, -.8, 0)); for i in 4: b.box(Vector3(-.2 + i * .07, .02, -.12 + i * .035), Vector3(.04, .01, .015), Color(.3, .2, .12))
		"berries": for i in 9: b.blob(Vector3(cos(i * 2.4) * .06 * sqrt(i), (i % 3) * .07, sin(i * 2.4) * .06 * sqrt(i)), Vector3.ONE * .085, Color(.78, .08, .15).lightened((i % 4) * .05), 7)
		"mushroom": b.tube([Vector3(0, -.22, 0), Vector3(0, .05, 0)], [.08, .06], 8, Color(.9, .85, .74)); b.tube([Vector3(0, .0, 0), Vector3(0, .1, 0), Vector3(0, .22, 0), Vector3(0, .26, 0)], [.3, .27, .12, 0.0], 10, Color(.7, .32, .18))
		"cactus": b.blob(Vector3.ZERO, Vector3(.2, .28, .2), Color(.85, .22, .38), 9); for i in 6: b.box(Vector3(cos(i) * .06, .28, sin(i) * .06), Vector3(.03, .1, .03), Color(.4, .6, .25), Vector3(.3, i, 0))
		"meat", "steak":
			var m := Color(.78, .25, .23) if id == "meat" else Color(.45, .24, .13)
			b.blob(Vector3.ZERO, Vector3(.32, .1, .22), m, 9, .2); b.blob(Vector3(.08, .06, 0), Vector3(.14, .06, .1), m.lightened(.25), 8); b.tube([Vector3(-.25, 0, 0), Vector3(-.48, 0, .02)], [.045, .055], 7, Color(.9, .86, .76))
		"stew", "tea":
			b.tube([Vector3(0, -.15, 0), Vector3(0, .02, 0), Vector3(0, .15, 0)], [.17, .27, .3], 11, Color(.5, .35, .23)); b.tube([Vector3(0, .13, 0), Vector3(0, .155, 0)], [.26, .26], 11, Color(.55, .3, .13) if id == "stew" else Color(.6, .14, .18))
			for i in 4: b.blob(Vector3(cos(i * 1.7) * .12, .16, sin(i * 1.7) * .12), Vector3(.06, .035, .05), Color(.8, .5, .25) if id == "stew" else Color(.8, .1, .2), 6)
		"bandage": b.tube([Vector3(-.14, 0, 0), Vector3(.14, 0, 0)], [.2, .2], 12, Color(.88, .85, .78)); b.box(Vector3(0, -.19, .15), Vector3(.27, .02, .35), Color(.9, .87, .8)); b.box(Vector3(0, .2, 0), Vector3(.1, .02, .04), Color(.75, .15, .12)); b.box(Vector3(0, .2, 0), Vector3(.04, .02, .1), Color(.75, .15, .12))
		"tonic": b.tube([Vector3(0, -.25, 0), Vector3(0, .05, 0), Vector3(0, .13, 0), Vector3(0, .25, 0)], [.15, .15, .06, .06], 10, Color(.2, .5, .38)); b.tube([Vector3(0, .24, 0), Vector3(0, .32, 0)], [.05, .055], 8, Color(.65, .48, .3))
		"canteen": b.tube([Vector3(0, 0, -.08), Vector3(0, 0, .08)], [.26, .26], 14, hide); b.tube([Vector3(0, .24, 0), Vector3(0, .36, 0)], [.06, .055], 8, S); b.tube([Vector3(0, 0, .08), Vector3(0, 0, .095)], [.18, .16], 14, hide.darkened(.25))
		"hatchet", "axe":
			var im := id == "axe"
			b.tube([Vector3(0, -.12, .02), Vector3(0, .2, 0), Vector3(0, .5, -.02)], [.024, .021, .019], 7, W)
			if im: b.box(Vector3(0, .44, -.02), Vector3(.05, .1, .09), S); b.tube([Vector3(0, .44, -.05), Vector3(0, .44, -.15), Vector3(0, .45, -.23)], [.045, .07, .115], 4, Color(.62, .63, .66), false, .18)
			else: b.blob(Vector3(0, .44, -.08), Vector3(.035, .085, .15), ST, 7, .25, false)
			b.tube([Vector3(0, .385, 0), Vector3(0, .5, -.01)], [.034, .034], 7, Color(.72, .62, .4))
		"pick", "ironpick":
			var m := ST if id == "pick" else Color(.6, .61, .65)
			b.tube([Vector3(0, -.12, .02), Vector3(0, .5, -.02)], [.024, .02], 7, W); b.tube([Vector3(0, .38, -.3), Vector3(0, .46, -.14), Vector3(0, .48, 0), Vector3(0, .46, .13), Vector3(0, .39, .26)], [.004, .03, .04, .03, .005], 6, m, false); b.tube([Vector3(0, .43, 0), Vector3(0, .52, 0)], [.036, .036], 7, Color(.72, .62, .4))
		"spear": b.tube([Vector3(0, 0, .7), Vector3(0, 0, -.8)], [.02, .017], 7, W); b.tube([Vector3(0, 0, -.76), Vector3(0, 0, -.85), Vector3(0, 0, -1.1)], [.018, .04, .001], 5, Color(.88, .84, .73), false, .5); b.tube([Vector3(0, 0, -.68), Vector3(0, 0, -.8)], [.026, .026], 7, Color(.72, .62, .4))
		"torch": b.tube([Vector3(0, -.2, .02), Vector3(0, .35, 0)], [.024, .028], 7, W); b.tube([Vector3(0, .28, 0), Vector3(0, .38, 0), Vector3(0, .47, 0)], [.045, .055, .04], 8, Color(.2, .15, .11))
		"spyglass": b.tube([Vector3(0, 0, .2), Vector3(0, 0, .0)], [.035, .035], 10, Color(.66, .5, .25)); b.tube([Vector3(0, 0, .02), Vector3(0, 0, -.2)], [.045, .045], 10, Color(.36, .22, .14)); b.tube([Vector3(0, 0, -.2), Vector3(0, 0, -.25)], [.055, .058], 10, Color(.7, .54, .28))
		"glider":
			for s: float in [-1.0, 1.0]:
				b.tri(Vector3(0, 0, -.35), Vector3(s * .75, -.08, .2), Vector3(0, .05, .25), Color(.72, .3, .2), Vector3.UP); b.tri(Vector3(0, -.005, -.35), Vector3(s * .75, -.085, .2), Vector3(0, .045, .25), Color(.72, .3, .2), Vector3.DOWN)
				b.tube([Vector3(0, 0, -.36), Vector3(s * .77, -.08, .2)], [.016, .012], 5, W)
			b.tube([Vector3(0, .02, -.36), Vector3(0, .05, .27)], [.016, .016], 5, W)
		"cloak", "furs":
			var k := hide if id == "cloak" else Color(.24, .16, .11)
			b.tube([Vector3(0, .35, 0), Vector3(0, .22, 0), Vector3(0, -.1, .03), Vector3(0, -.4, .02)], [.1, .22, .28, .36], 9, k, false, .5); b.blob(Vector3(0, .28, 0), Vector3(.24, .1, .17), k.lightened(.2), 8, .4, false)
		"bow":
			b.tube([Vector3(0, -.62, .16), Vector3(0, -.42, -.0), Vector3(0, 0, -.06), Vector3(0, .42, 0), Vector3(0, .62, .16)], [.008, .018, .024, .018, .008], 7, W); b.tube([Vector3(0, -.08, -.055), Vector3(0, .08, -.055)], [.03, .03], 7, hide)
		"arrow": b.tube([Vector3(0, 0, .4), Vector3(0, 0, -.4)], [.012, .012], 5, W); b.tube([Vector3(0, 0, -.39), Vector3(0, 0, -.43), Vector3(0, 0, -.52)], [.01, .03, .001], 4, ST, false, .5); for i in 3: b.box(Vector3(cos(i * 2.09) * .03, sin(i * 2.09) * .03, .32), Vector3(.05, .006, .13), Color(.88, .86, .8), Vector3(0, 0, i * 2.09))
		"revolver":
			b.tube([Vector3(0, .045, -.05), Vector3(0, .045, -.27)], [.0145, .0135], 9, S); b.box(Vector3(0, .025, -.155), Vector3(.012, .02, .2), S.darkened(.1)); b.box(Vector3(0, .066, -.262), Vector3(.005, .013, .016), S)
			b.box(Vector3(0, .028, -.015), Vector3(.026, .075, .11), S); b.tube([Vector3(0, .035, -.045), Vector3(0, .035, .015)], [.028, .028], 9, S.lightened(.16), false); b.box(Vector3(0, .072, .036), Vector3(.012, .03, .016), S, Vector3(-.5, 0, 0))
			b.tube([Vector3(0, .01, .03), Vector3(0, -.045, .055), Vector3(0, -.105, .072)], [.019, .021, .026], 8, Color(.4, .22, .13)); b.tube([Vector3(0, -.015, -.045), Vector3(0, -.04, -.02), Vector3(0, -.02, .015)], [.004, .004, .004], 5, S)
		"shotgun", "rifle":
			var ri := id == "rifle"; var wd := Color(.4, .24, .14)
			if ri:
				b.tube([Vector3(0, .04, -.05), Vector3(0, .04, -.78)], [.016, .012], 9, S); b.tube([Vector3(0, .015, -.02), Vector3(0, .015, -.5)], [.026, .019], 8, wd); b.box(Vector3(0, .035, .02), Vector3(.03, .045, .2), S); b.tube([Vector3(.015, .045, .06), Vector3(.05, .04, .07), Vector3(.062, .015, .075)], [.007, .007, .012], 6, S.lightened(.2))
				b.tube([Vector3(0, .095, .1), Vector3(0, .095, .06), Vector3(0, .095, -.12), Vector3(0, .095, -.17)], [.021, .015, .015, .024], 10, Color(.2, .2, .21)); for z: float in [.04, -.09]: b.box(Vector3(0, .07, z), Vector3(.012, .03, .02), S)
			else:
				for x: float in [-.015, .015]: b.tube([Vector3(x, .04, .0), Vector3(x, .04, -.58)], [.016, .015], 9, S)
				b.box(Vector3(0, .055, -.29), Vector3(.008, .008, .56), S.darkened(.2)); b.box(Vector3(0, .02, .04), Vector3(.045, .055, .11), S.lightened(.12)); b.tube([Vector3(0, .015, -.06), Vector3(0, .012, -.3)], [.025, .019], 8, wd)
			b.tube([Vector3(0, .02, .08), Vector3(0, -.015, .17), Vector3(0, -.035, .28), Vector3(0, -.045, .44)], [.024, .021, .034, .048], 8, wd, true, 1.2); b.box(Vector3(0, -.045, .447), Vector3(.05, .11, .012), S.darkened(.4)); b.tube([Vector3(0, -.01, .0), Vector3(0, -.035, .04), Vector3(0, -.01, .08)], [.004, .004, .004], 5, S)
		"rounds", "shells":
			var br := Color(.82, .62, .28)
			for i in 5:
				var p := Vector3((i - 2) * .13, 0, (i % 2) * .08)
				if id == "rounds": b.tube([p - Vector3(0, .2, 0), p + Vector3(0, .1, 0)], [.05, .05], 9, br); b.tube([p + Vector3(0, .1, 0), p + Vector3(0, .17, 0), p + Vector3(0, .24, 0)], [.045, .035, .002], 9, Color(.55, .42, .35))
				else: b.tube([p - Vector3(0, .2, 0), p - Vector3(0, .1, 0)], [.062, .06], 9, br); b.tube([p - Vector3(0, .1, 0), p + Vector3(0, .22, 0)], [.056, .056], 9, Color(.68, .13, .1))
		_: b.box(Vector3.ZERO, Vector3.ONE * .3, Color(.7, .3, .7))
	cache[key] = b.commit(mat)
	return cache[key]

static func arm(mat: Material, left := false) -> ArrayMesh:
	var k := "arm%s" % left + str(mat.get_instance_id())
	if cache.has(k): return cache[k]
	var b := MB.new(2); var skin := Color(.72, .52, .4); var slv := Color(.28, .33, .27)
	b.tube([Vector3(0, -.03, .06), Vector3(0, -.05, .12), Vector3(0, -.16, .42), Vector3(0, -.24, .62)], [.029, .034, .05, .06], 9, [skin, slv, slv, slv])
	b.tube([Vector3(0, -.047, .115), Vector3(0, -.06, .15)], [.042, .044], 9, slv.darkened(.25))
	b.blob(Vector3(0, -.012, .022), Vector3(.036, .038, .05), skin, 9)
	var s := -1.0 if left else 1.0
	for i in 4:
		var y := .024 - i * .019
		b.tube([Vector3(s * .03, y, .005), Vector3(s * .034, y, -.032), Vector3(-s * .004, y, -.046), Vector3(-s * .03, y, -.03)], [.0115, .0115, .0105, .009], 6, skin.darkened(.03 * i))
	b.tube([Vector3(-s * .025, .01, .02), Vector3(-s * .034, .026, -.008), Vector3(-s * .018, .032, -.035)], [.014, .012, .009], 6, skin)
	cache[k] = b.commit(mat)
	return cache[k]
