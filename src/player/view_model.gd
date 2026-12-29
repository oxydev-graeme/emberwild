class_name ViewModel
extends Node3D
## Arms and held item, animated in code.
var player: Player
var id := "?"
var item: MeshInstance3D
var arm_r: MeshInstance3D
var arm_l: MeshInstance3D
var nock: MeshInstance3D
var flame: Node3D
var flash: OmniLight3D
var flash_m: MeshInstance3D
var raise := 0.0
var sw := -1.0
var sw_len := .6
var kick := 0.0
var rel := -1.0
var rel_len := 1.0
var used := -1.0
var sway := Vector2.ZERO
var last := Vector2.ZERO
## hip position, rotation, aim position, scale, left hand offset (INF = none), right hand offset
const POSE := {
	"revolver": [Vector3(.17, -.17, -.42), Vector3(0, .02, 0), Vector3(0, -.081, -.36), 1.0, Vector3.INF, Vector3(0, -.055, .062)],
	"shotgun": [Vector3(.17, -.17, -.36), Vector3(0, .03, 0), Vector3(0, -.08, -.26), 1.0, Vector3(0, .0, -.22), Vector3(0, -.03, .16)],
	"rifle": [Vector3(.17, -.18, -.36), Vector3(0, .03, 0), Vector3(0, -.097, -.2), 1.0, Vector3(0, .0, -.27), Vector3(0, -.035, .16)],
	"bow": [Vector3(.16, -.16, -.62), Vector3(0, 0, -.35), Vector3(.05, -.06, -.58), .9, Vector3.INF, Vector3(0, 0, -.03)],
	"spear": [Vector3(.27, -.2, -.35), Vector3(.05, .05, 0), Vector3.ZERO, 1.0, Vector3.INF, Vector3.ZERO],
	"spyglass": [Vector3(.2, -.2, -.45), Vector3(.2, .3, 0), Vector3(0, -.02, -.25), 1.0, Vector3.INF, Vector3(0, -.03, .05)],
}
const TOOLS := ["hatchet", "axe", "pick", "ironpick", "torch"]

func _ready() -> void:
	var m: Material = Mats.m.view
	item = MeshInstance3D.new(); add_child(item)
	arm_r = MeshInstance3D.new(); arm_r.mesh = ItemMesh.arm(m); add_child(arm_r)
	arm_l = MeshInstance3D.new(); arm_l.mesh = ItemMesh.arm(m, true); add_child(arm_l)
	nock = MeshInstance3D.new(); nock.mesh = ItemMesh.build("arrow", m); item.add_child(nock)
	flash = OmniLight3D.new(); flash.light_color = Color(1, .75, .4); flash.omni_range = 14; flash.light_energy = 0; add_child(flash)
	flash_m = MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.32, .32); var s := Mats.particle("soft", Color(1, .75, .35), true); s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; q.material = s; flash_m.mesh = q; flash_m.visible = false; item.add_child(flash_m)
	for x: MeshInstance3D in [item, arm_r, arm_l, nock, flash_m]: x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; x.set_instance_shader_parameter("flash", 0.0); x.layers = 2

func show_item(i: String) -> void:
	if i == id: return
	id = i; raise = 0; sw = -1; rel = -1
	item.mesh = ItemMesh.build(i, Mats.m.view) if i != "" else null
	nock.visible = i == "bow"
	if flame: flame.queue_free(); flame = null
	if i == "torch":
		flame = Node3D.new(); item.add_child(flame); flame.position = Vector3(0, .46, 0)
		var p := CPUParticles3D.new(); p.amount = 14; p.lifetime = .45; p.direction = Vector3.UP; p.spread = 10; p.gravity = Vector3(0, 1.2, 0); p.initial_velocity_max = .5; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = .025; p.local_coords = true
		var g := Gradient.new(); g.set_color(0, Color(1, .9, .6)); g.set_color(1, Color(1, .15, .02, 0)); p.color_ramp = g
		var q := QuadMesh.new(); q.size = Vector2(.15, .15); q.material = Mats.particle("soft", Color(1, .55, .15, .8), true); p.mesh = q; p.scale_amount_min = .6; flame.add_child(p)

func swing(l: float) -> void: sw = 0; sw_len = l
func use() -> void: used = 0
func reload(l: float) -> void: rel = 0; rel_len = l
func fire(it: Dictionary) -> void:
	kick = 1.0 if it.kick < 4 else 1.7; flash.light_energy = 6; flash_m.visible = true; flash_m.position = _tip(); flash_m.rotation.z = randf() * 6; flash.position = item.position + Vector3(0, 0, -.8)
func _tip() -> Vector3: return {"revolver": Vector3(0, .045, -.33), "shotgun": Vector3(0, .04, -.66), "rifle": Vector3(0, .04, -.86)}.get(id, Vector3(0, 0, -.5))
func muzzle() -> Vector3: return item.global_transform * _tip()

func _process(dt: float) -> void:
	raise = minf(1, raise + dt * 4.0); kick = lerpf(kick, 0, 1 - exp(-11 * dt)); flash.light_energy = maxf(0, flash.light_energy - dt * 70); if flash.light_energy < 2.5: flash_m.visible = false
	var look := Vector2(player.rotation.y, player.pitch); var dl := Vector2(wrapf(look.x - last.x, -PI, PI), look.y - last.y); last = look
	sway = sway.lerp((dl / maxf(dt, .001) * .012).clamp(Vector2(-.06, -.06), Vector2(.06, .06)), 1 - exp(-9 * dt))
	var a := smoothstep(0.0, 1.0, player.aim)
	var scoped := a > .85 and id in ["rifle", "spyglass"]
	visible = not scoped and Game.hp > 0 and not player.swimming and not player.gliding and player.build_id == ""
	if not visible: return
	var t := Time.get_ticks_msec() * .001
	var b := player.bob; var mv := clampf(Vector2(player.velocity.x, player.velocity.z).length() / 6.0, 0, 1.2) * (1 - a * .85) * float(player.is_on_floor())
	var off := Vector3(cos(b) * .014, -absf(sin(b)) * .016, 0) * mv + Vector3(sway.x * .5, -sway.y * .5, 0) * (1 - a * .7) + Vector3(0, sin(t * 1.4) * .003, 0)
	var rot := Vector3(-sway.y * .8, sway.x * .9, sway.x * .5 + cos(b) * .02 * mv)
	off.y -= (1 - smoothstep(0, 1, raise)) * .35
	if player.sprinting: off += Vector3(-.03, -.05, .04); rot += Vector3(-.28, .35, .1)
	var lh := Vector3.INF; var rh := Vector3.ZERO; var tool := id in TOOLS
	var pos: Vector3; var r0 := Vector3.ZERO; var sc := 1.0
	if POSE.has(id):
		var P: Array = POSE[id]; pos = (P[0] as Vector3).lerp(P[2], a) if id != "spear" else P[0]; r0 = (P[1] as Vector3) * (1 - a); sc = P[3]; lh = P[4]; rh = P[5]
	elif tool: sc = .86; pos = Vector3(.29, -.29, -.56); r0 = Vector3(-.28, .22, -.12)
	elif id == "": pos = Vector3(.26, -.26, -.42)
	else: pos = Vector3(.24, -.2, -.5); r0 = Vector3(.35, .6, 0); sc = .3; rh = Vector3(0, -.03, .02)
	if sw >= 0:
		sw += dt / sw_len; var s := clampf(sw, 0, 1)
		if id == "spear": var th := sin(smoothstep(0, .55, s) * PI) if s < .55 else 0.0; off.z -= .5 * th; off.x -= .1 * th
		else:
			var up := smoothstep(0, .22, s) * (1 - smoothstep(.22, .42, s)); var dn := smoothstep(.22, .42, s) * (1 - smoothstep(.55, 1, s))
			rot.x += up * .75 - dn * 1.25; rot.z += dn * .5; off += Vector3(-.16 * dn, .1 * up - .05 * dn, .06 * up - .2 * dn)
		if sw >= 1: sw = -1
	if used >= 0:
		used += dt * 2.6; var s := sin(clampf(used, 0, 1) * PI); off += Vector3(-.1, .07, -.06) * s; rot.x += s * .5; if used >= 1: used = -1
	if rel >= 0:
		rel += dt / rel_len; var s := smoothstep(0, .15, rel) * (1 - smoothstep(.85, 1, rel)); off += Vector3(-.03, -.09, .05) * s; rot += Vector3(-.5, .25, .45) * s; rot.x += sin(rel * 22) * .05 * s; if rel >= 1: rel = -1
	if id in ["revolver", "rifle", "shotgun"]: off += Vector3(0, .012, .055) * kick; rot.x += kick * (.22 if id == "revolver" else .11) * (1 - a * .6)
	item.position = pos + off; item.rotation = r0 + rot; item.scale = Vector3.ONE * sc
	if id == "bow":
		nock.visible = Game.count("arrow") > 0; nock.position = Vector3(.02, 0, .05 + player.draw * .38 - .3); nock.scale = Vector3.ONE * .95
		if player.draw > 0: item.position += Vector3(sin(t * 31) * .0015, 0, 0) * player.draw
		lh = Vector3(.02, -.01, .16 + player.draw * .38)
	var it := item.transform
	arm_r.position = it * (rh / sc); arm_r.rotation = Vector3(.12, .16, 0) + rot * .7
	if tool or id == "spear": arm_r.basis = Basis.from_euler(Vector3(.1, .1, 0) + rot * .55)
	arm_l.visible = lh != Vector3.INF or id == ""
	if id == "": arm_l.position = Vector3(-.26, -.27, -.4) + off * Vector3(-1, 1, .3); arm_l.rotation = Vector3(.12, -.16, 0)
	elif arm_l.visible:
		arm_l.position = it * lh + Vector3(-.0, -.015, 0); arm_l.rotation = Vector3(.25, -.55, 0) + rot * .5
		if rel >= 0: arm_l.position += Vector3(.02, -.1, .1) * absf(sin(rel * 9))
