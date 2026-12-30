class_name Grade
extends RefCounted
## Colour grading: builds the 3D lookup table the tone mapper reads.
const N := 20
## lift, gain, shadow tint, highlight tint, contrast, saturation
const LOOKS := [
	["Natural", 0.0, 1.0, Vector3.ZERO, Vector3.ZERO, 1.03, 1.16],
	["Ember", .004, 1.02, Vector3(-.022, .008, .03), Vector3(.045, .012, -.04), 1.06, 1.12],
	["Storybook", .025, 1.0, Vector3(.012, .0, .03), Vector3(.03, .022, -.02), .97, 1.28],
	["Bleak", .0, .98, Vector3(-.012, .004, .02), Vector3(-.012, .004, .012), 1.16, .66],
	["Old film", .04, .97, Vector3(.02, .012, -.004), Vector3(.04, .025, -.045), 1.05, .82],
]

static func names() -> Array: return LOOKS.map(func(l: Array) -> String: return l[0])

static func map(c: Vector3, s: Dictionary) -> Vector3:
	var L: Array = LOOKS[clampi(int(s.look), 0, LOOKS.size() - 1)]; var k: float = s.grade
	var w := Vector3(.299, .587, .114)
	# white balance
	c *= Vector3(1.0 + s.warmth * .16 + s.tint * .05, 1.0 - s.tint * .1, 1.0 - s.warmth * .2 + s.tint * .05)
	# look: lift, gain and split toning
	c = c * lerpf(1.0, L[2], k) + Vector3.ONE * L[1] * k * (1.0 - clampf(c.dot(w), 0, 1))
	var y := clampf(c.dot(w), 0, 1)
	c += (L[3] as Vector3) * k * (1.0 - y) * (1.0 - y) * minf(y * 8.0, 1.0) + (L[4] as Vector3) * k * y * y
	# contrast as an S curve around middle grey, then saturation
	var con: float = lerpf(1.03, L[5], k) * s.contrast; var piv := .42
	for i in 3:
		var x := clampf(c[i], 0, 1)
		c[i] = piv * pow(x / piv, con) if x < piv else 1.0 - (1.0 - piv) * pow((1.0 - x) / (1.0 - piv), con)
	y = c.dot(w)
	return (Vector3.ONE * y + (c - Vector3.ONE * y) * lerpf(1.16, L[6], k) * s.saturation).clamp(Vector3.ZERO, Vector3.ONE)

static func lut(s: Dictionary) -> ImageTexture3D:
	var sl: Array[Image] = []
	for b in N:
		var d := PackedFloat32Array(); d.resize(N * N * 4); var i := 0
		for g in N:
			for r in N:
				var c := map(Vector3(r, g, b) / (N - 1.0), s)
				d[i] = c.x; d[i + 1] = c.y; d[i + 2] = c.z; d[i + 3] = 1.0; i += 4
		var im := Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, d.to_byte_array()); im.convert(Image.FORMAT_RGBAH); sl.append(im)
	var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGBAH, N, N, N, false, sl); return t
