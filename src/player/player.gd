class_name Player
extends CharacterBody3D
## First person controller, vitals, tools, guns, building and interaction.
var world: World
var cam: Camera3D
var vm: ViewModel
var pitch := 0.0
var crouching := false
var sprinting := false
var gliding := false
var swimming := false
var torch_on := false
var head_h := 1.62
var bob := 0.0
var step_t := 0.0
var trauma := 0.0
var recoil := Vector2.ZERO
var recoil_v := Vector2.ZERO
var cool := 0.0
var reload_t := -1.0
var draw := 0.0
var aim := 0.0
var bloom := 0.0
var swing_hit := -1.0
var target := {}
var prompt := ""
var build_id := ""
var ghost: Node3D
var ghost_yaw := 0.0
var ghost_ok := false
var ghost_pos := Vector3.ZERO
var air_v := 0.0
var regen_wait := 0.0
var scan := 0.0
var slow := 0.0
var damage_by := ""
var heart := 0.0
var glider_mesh: MeshInstance3D
var torch_light: OmniLight3D
var tele_t := 0.0
var tired := false

func _ready() -> void:
	collision_layer = 2; collision_mask = 1 | 4 
	var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .34; s.height = 1.75; c.shape = s; c.position.y = .875; add_child(c)
	floor_max_angle = .92; floor_snap_length = .45
	cam = Camera3D.new(); cam.position.y = head_h; cam.near = .04; cam.cull_mask &= ~Mirror.VIEW; cam.far = 3200; add_child(cam); cam.make_current()
	vm = ViewModel.new(); vm.player = self; cam.add_child(vm)
	torch_light = OmniLight3D.new(); torch_light.light_color = Color(1, .6, .28); torch_light.omni_range = 16; torch_light.position = Vector3(.3, .1, -.5); torch_light.omni_attenuation = 1.1; torch_light.visible = false; torch_light.light_cull_mask = 0xFFFFF & ~2; cam.add_child(torch_light)
	var tl := OmniLight3D.new(); tl.light_color = Color(1, .62, .32); tl.omni_range = 2.5; tl.light_energy = .28; tl.position = Vector3(0, .25, -.1); tl.light_cull_mask = 2; torch_light.add_child(tl)
	glider_mesh = MeshInstance3D.new(); glider_mesh.mesh = ItemMesh.build("glider", Mats.m.body); glider_mesh.scale = Vector3.ONE * 3.4; glider_mesh.position = Vector3(0, 1.0, -.2); glider_mesh.visible = false; cam.add_child(glider_mesh)
	Events.inventory_changed.connect(func() -> void: vm.show_item(Game.held_id()))
	vm.show_item(Game.held_id())

func teleport(p: Vector3, yaw: float) -> void:
	global_position = p; velocity = Vector3.ZERO; rotation.y = yaw; pitch = 0; gliding = false; tele_t = .15; reset_physics_interpolation()

func shake(t: float) -> void: trauma = minf(1.0, trauma + t)

func _unhandled_input(e: InputEvent) -> void:
	if Game.ui_open or Game.hp <= 0: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = Settings.v.sens * .01 * (cam.fov / Settings.v.fov)
		rotate_y(-e.relative.x * s); pitch = clampf(pitch - e.relative.y * s * (-1.0 if Settings.v.invert else 1.0), -1.54, 1.54)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: select(posmod(Game.sel - 1, Game.HOT))
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: select(posmod(Game.sel + 1, Game.HOT))
	elif e is InputEventKey and e.pressed and not e.echo:
		var k: int = e.physical_keycode
		if k >= KEY_1 and k <= KEY_8:
			var i := k - KEY_1
			if i == Game.sel and Game.slots[i] and DB.ITEMS[Game.slots[i].id].k in ["food", "med", "canteen", "use"]: Game.use(i)
			else: select(i)

func select(i: int) -> void:
	if i == Game.sel and build_id == "": return
	build_id = ""; Game.sel = i; reload_t = -1; draw = 0
	Sfx.play("pickup", -18); Events.inventory_changed.emit()

func hurt(d: float, from: Vector3, by := "") -> void:
	if Game.hp <= 0 or Game.god: return
	Game.hp -= d; regen_wait = 8; shake(clampf(d / 45.0, .12, .6)); slow = .25; damage_by = by
	Sfx.play("hurt", -4); Events.player_hurt.emit(from)
	if Game.hp <= 0: die(by)

func die(cause: String) -> void:
	Game.hp = 0; Sfx.play("death", 0, 1, 0); Events.player_died.emit(cause)

func respawn() -> void:
	var it: Array = []
	for i in range(Game.HOT, Game.SLOTS):
		if Game.slots[i]: it.append(Game.slots[i]); Game.slots[i] = null
	var where := global_position
	if Game.under >= 0: where = Game.surface; world.leave()
	if it.size(): where.y = maxf(world.gen.height(where.x, where.z), 0); world.drop_bag(where, it)
	var p := Game.home if Game.home != Vector3.INF else world.gen.spawn
	teleport(p + Vector3(1.6, .5, 0), rotation.y)
	Game.hp = Game.max_hp() * .6; Game.food = maxf(Game.food, 45); Game.water = maxf(Game.water, 45); Game.warmth = 60
	if Game.hearth == 1: Game.hearth = 0
	for c in world.spawner.list():
		if c.global_position.distance_to(global_position) < 40 or c.tag == "king": c.queue_free()
	Events.inventory_changed.emit()

func _physics_process(dt: float) -> void:
	if not Game.playing: return
	if tele_t > 0: tele_t -= dt; velocity = Vector3.ZERO; return
	var ctl := not Game.ui_open and Game.hp > 0
	var iv := Input.get_vector("left", "right", "forward", "back") if ctl else Vector2.ZERO
	var dir := (global_basis * Vector3(iv.x, 0, iv.y)); dir.y = 0; dir = dir.normalized() * minf(iv.length(), 1)
	crouching = ctl and Input.is_action_pressed("crouch") and not swimming
	var gy := world.gen.height(global_position.x, global_position.z) if Game.under < 0 else -400.0
	swimming = Game.under < 0 and global_position.y < -1.05 and gy < -1.0 and not world.ice.position.y > -1
	if tired and Game.stam > 25: tired = false
	sprinting = ctl and Input.is_action_pressed("sprint") and iv.y < -.1 and not crouching and aim < .3 and not tired and Game.stam > 0
	var sp := 4.5
	if sprinting: sp = 7.4
	if crouching: sp = 2.2
	if aim > .5: sp *= .55
	if swimming: sp = 2.8 if not sprinting else 4.0
	elif Game.under < 0 and global_position.y < -.35: sp *= .65
	slow = maxf(0, slow - dt); if slow > 0: sp *= .7
	if sprinting and iv != Vector2.ZERO:
		Game.stam -= dt * (9.0 if not swimming else 12.0)
		if Game.stam <= 0: tired = true
	elif aim < .9 or Game.held_id() != "bow": Game.stam = minf(Game.max_stam(), Game.stam + dt * (16.0 if iv == Vector2.ZERO else 11.0) * (.5 if Game.food < 15 or Game.water < 15 else 1.0))
	if is_on_floor():
		if air_v < -13.5 and not gliding: hurt((-air_v - 13.5) * 6.5, global_position, "the fall")
		if air_v < -5: Sfx.play("step_wood0", -6); shake(.12)
		if gliding: gliding = false; Sfx.play("craft", -10)
		air_v = 0
		var a := 11.0 if iv != Vector2.ZERO else 13.0
		velocity.x = lerpf(velocity.x, dir.x * sp, 1.0 - exp(-a * dt)); velocity.z = lerpf(velocity.z, dir.z * sp, 1.0 - exp(-a * dt))
		if ctl and Input.is_action_just_pressed("jump") and Game.stam > 6: velocity.y = 6.4; Game.stam -= 6
	elif swimming:
		velocity = velocity.lerp(dir * sp + Vector3(0, 0, 0), 1.0 - exp(-4.0 * dt)); air_v = 0; gliding = false
		var ty := -1.25 + sin(Time.get_ticks_msec() * .002) * .06
		velocity.y = clampf((ty - global_position.y) * 4.0, -3, 3)
		if ctl and Input.is_action_pressed("jump") and gy > -2.2: velocity.y = 3.5
	elif gliding:
		var f := -cam.global_basis.z; var h := Vector3(f.x, 0, f.z).normalized()
		var hs := Vector2(velocity.x, velocity.z).length()
		var tgt := clampf(11.0 + -pitch * 16.0, 7.0, 24.0); hs = move_toward(hs, tgt, dt * 5)
		var fall := -1.7 - maxf(0, -pitch) * 11.0 - maxf(0, 9.0 - hs) * .5
		velocity.x = lerpf(velocity.x, h.x * hs, dt * 2.6); velocity.z = lerpf(velocity.z, h.z * hs, dt * 2.6); velocity.y = lerpf(velocity.y, fall, dt * 3)
		air_v = maxf(velocity.y, -6)
		if ctl and Input.is_action_just_pressed("jump"): gliding = false
	else:
		velocity.y -= 17.5 * dt; air_v = velocity.y
		velocity.x = lerpf(velocity.x, dir.x * sp, dt * 2.2); velocity.z = lerpf(velocity.z, dir.z * sp, dt * 2.2)
		if ctl and Input.is_action_just_pressed("jump") and Game.count("glider") > 0 and velocity.y < 4.5:
			gliding = true; velocity += -global_basis.z * 6.0; Sfx.play("bow", -4, .6)
	move_and_slide()
	glider_mesh.visible = gliding
	if Game.under < 0 and global_position.y < gy - 3.0: teleport(Vector3(global_position.x, gy + .5, global_position.z), rotation.y)
	_steps(dt)

func _steps(dt: float) -> void:
	var v := Vector2(velocity.x, velocity.z).length()
	if (is_on_floor() or swimming) and v > .6:
		step_t -= dt * v; bob += dt * v * 1.55
		if step_t <= 0:
			step_t = 2.1 if not sprinting else 2.7
			var p := global_position; var s := "grass"
			if Game.under >= 0: s = "stone"
			elif swimming or p.y < -.25 and world.ice.position.y < -1: s = "water"
			else:
				for i in get_slide_collision_count():
					var o := get_slide_collision(i).get_collider()
					if o and (o.has_meta("build") or o.has_meta("poi")): s = "wood" if o.has_meta("build") or world.gen.pois[o.get_meta("poi")].kind in ["cabin", "tower"] else "stone"
				if s == "grass":
					var b := world.gen.bw(p.x, p.z)
					if Clock.snow_cover > .5 or b.g > .6: s = "snow"
					elif world.gen.normal(p.x, p.z).y < .8 or b.a > .7: s = "stone"
			Sfx.play("step_%s%d" % [s, randi() % 3], -17 if crouching else (-11 if not sprinting else -7), .9 if s == "grass" and p.y < 2.4 else 1.0)
			if sprinting: Events.noise.emit(p, 14)

func _process(dt: float) -> void:
	if not Game.playing: return
	var ctl := not Game.ui_open and Game.hp > 0
	_vitals(dt)
	# camera
	var it: Dictionary = DB.ITEMS[Game.held_id()] if Game.held_id() != "" else {}
	var can_aim: bool = it.get("k", "") in ["gun", "bow", "scope"]
	var aiming: bool = ctl and can_aim and build_id == "" and Input.is_action_pressed("aim") and reload_t < 0 and not sprinting
	aim = move_toward(aim, 1.0 if aiming else 0.0, dt * (6.0 if it.get("k", "") != "scope" else 4.0))
	var fov: float = Settings.v.fov
	var z: float = 11.0 if it.get("k", "") == "scope" else it.get("zoom", 62.0)
	var tf := lerpf(fov + (7.0 if sprinting else 0.0) + (10.0 if gliding else 0.0), z, smoothstep(0, 1, aim))
	cam.fov = lerpf(cam.fov, tf, 1 - exp(-14 * dt))
	recoil_v = recoil_v.lerp(Vector2.ZERO, 1 - exp(-10 * dt)); recoil += recoil_v * dt * 10; recoil = recoil.lerp(Vector2.ZERO, 1 - exp(-7 * dt))
	trauma = maxf(0, trauma - dt * 1.6)
	var tt := Time.get_ticks_msec() * .02; var sh := trauma * trauma * .09
	head_h = lerpf(head_h, 1.0 if crouching else 1.62, 1 - exp(-11 * dt))
	cam.position = Vector3(cos(bob) * .018, head_h + absf(sin(bob)) * .035 - .02, 0) * Vector3(1 - aim, 1, 1)
	cam.rotation = Vector3(pitch + deg_to_rad(recoil.y) + sin(tt * 1.7) * sh, deg_to_rad(recoil.x) + sin(tt * 1.3) * sh, sin(tt) * sh + cos(bob) * .003 + (-velocity.dot(global_basis.x) * .012 if gliding else 0.0))
	if Game.hp <= 0: cam.position.y = lerpf(cam.position.y, .35, .8); cam.rotation.z = .5
	cool -= dt; bloom = maxf(0, bloom - dt * .09)
	scan -= dt
	if scan <= 0: scan = .07; _find()
	var want_light: bool = Game.held_id() == "torch" and not swimming
	torch_on = want_light; torch_light.visible = want_light
	if want_light:
		torch_light.light_energy = 2.4 + sin(tt * 1.1) * .2 + sin(tt * 2.7) * .15
		if Clock.running: _wear(dt * .16)
	if not ctl: _ghost(false); return
	if build_id != "": _build_mode(); return
	_ghost(false)
	if swing_hit > 0:
		swing_hit -= dt
		if swing_hit <= 0: _melee(it)
	match it.get("k", "none"):
		"gun": _gun(dt, it)
		"bow": _bow(dt, it)
		"melee": if Input.is_action_pressed("attack") and cool <= 0: _swing(it)
		"food", "med", "canteen", "use":
			if Input.is_action_just_pressed("attack") and cool <= 0: cool = .7; vm.use(); Game.use(Game.sel)
		"scope": if aim > .9: _spy()
		_: if Input.is_action_pressed("attack") and cool <= 0: _swing({dmg = 8, rate = .5, reach = 2.0})
	if Input.is_action_just_pressed("interact"): interact()
	if Input.is_action_just_pressed("alt_interact"): alt_interact()
	if Input.is_action_just_pressed("torch"):
		for i in Game.HOT:
			if Game.slots[i] and Game.slots[i].id == "torch": select(i); return
		Events.notice.emit("No torch on your hotbar", "torch")

func _wear(n: float) -> void:
	var s: Variant = Game.held()
	if s and s.has("d"):
		s.d -= n
		if s.d <= 0:
			Events.notice.emit(DB.item_name(s.id) + (" burned out" if s.id == "torch" else " broke"), s.id); Sfx.play("break", -6, 1.3); Game.slots[Game.sel] = null; Events.inventory_changed.emit()

func ray(reach: float, mask := 1 | 4 | 8, spread := 0.0) -> Dictionary:
	var o := cam.global_position; var d := -cam.global_basis.z
	if spread > 0: var a := randf() * TAU; var r := sqrt(randf()) * spread; d = (d + cam.global_basis.x * cos(a) * r + cam.global_basis.y * sin(a) * r).normalized()
	var q := PhysicsRayQueryParameters3D.create(o, o + d * reach, mask); q.exclude = [get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q); h.dir = d
	return h

func dmg_mul() -> float: return 1.25 if Game.beacons[4] else 1.0

func _swing(it: Dictionary) -> void:
	if Game.stam < 4: return
	cool = it.rate; swing_hit = it.rate * .38; Game.stam -= 5; vm.swing(it.rate); Sfx.play("swing", -8)

func _melee(it: Dictionary) -> void:
	if it.is_empty(): it = {dmg = 8, rate = .5, reach = 2.0}
	var reach: float = it.get("reach", 2.0)
	var h := ray(reach)
	var c: Creature = null
	if h.has("collider") and h.collider is Creature: c = h.collider
	else:   # forgiving cone
		for q in world.spawner.list():
			var to: Vector3 = q.global_position + Vector3(0, q.rig.head_h * .6, 0) - cam.global_position
			if to.length() < reach + q.data.sz * .5 and to.normalized().dot(-cam.global_basis.z) > .8: c = q; break
	if c and not c.dead:
		var at: Vector3 = h.position if h.has("position") else c.eye()
		c.hit(it.dmg * dmg_mul() * (1.6 if not c.sees and c.state != "hunt" else 1.0), at, global_position)
		if it.get("light", false): c.burn = 2.5
		c.velocity += -global_basis.z * 3.5 / maxf(c.data.sz, .6); shake(.1); _wear(1); return
	var p := world.find_prop(cam.global_position, -cam.global_basis.z, reach, false)
	if not p.is_empty(): world.hit_prop(p.ci, p.i, cam.global_position - cam.global_basis.z * clampf(p.d - .3, .5, reach), it); shake(.08); _wear(1); return
	if h.has("collider"):
		var o: Object = h.collider
		if o.has_meta("ore"):
			var pw: float = it.get("rock", 0.0); Sfx.at("mine%d" % (randi() % 3), h.position); world.burst(h.position, Color(.6, .6, .58))
			if pw <= 0: Events.notice.emit("You need a pick for that", "pick"); return
			o.set_meta("hp", o.get_meta("hp") - 22 * pw); _wear(1)
			if o.get_meta("hp") <= 0:
				for id: String in World.ROCKY[o.get_meta("ore")][1]: Game.give(id, World.ROCKY[o.get_meta("ore")][1][id])
				Sfx.at("break", h.position); o.queue_free()
		else: Sfx.at("hit0", h.position, -8); world.burst(h.position, Color(.5, .45, .38), 5)

func _gun(dt: float, it: Dictionary) -> void:
	var s: Variant = Game.held()
	if reload_t > 0:
		reload_t -= dt
		if reload_t <= 0:
			var n: int = mini(it.cap - s.a, Game.count(it.ammo)); Game.take(it.ammo, n); s.a += n; Events.inventory_changed.emit()
		return
	if Input.is_action_just_pressed("reload") and s.a < it.cap: _reload(it)
	if Input.is_action_just_pressed("attack") and cool <= 0 and not sprinting:
		if s.a <= 0:
			Sfx.play("dry"); cool = .25
			if Game.count(it.ammo) > 0: _reload(it)
			return
		s.a -= 1; cool = it.rate; vm.fire(it); Sfx.play(it.snd, -2)
		if Game.held_id() == "rifle": get_tree().create_timer(.35).timeout.connect(func() -> void: Sfx.play("bolt", -8))
		Events.noise.emit(global_position, 85); Events.inventory_changed.emit()
		var moving := velocity.length() * .0018
		for i in it.get("pellets", 1):
			var h := ray(320, 1 | 4 | 8, (it.spread + bloom + moving) * (1 - aim * .75) if not it.has("pellets") else it.spread * (1 - aim * .25))
			var to: Vector3 = h.position if h.has("position") else cam.global_position + h.dir * 120
			if i % 3 == 0: _tracer(to)
			if h.has("collider"): _bullet(h, it)
		bloom = minf(.05, bloom + it.spread * 1.4)
		recoil_v += Vector2(randf_range(-.4, .4), 1) * it.kick * (1 - aim * .35); shake(it.kick * .035)

func _reload(it: Dictionary) -> void:
	if Game.count(it.ammo) <= 0: Events.notice.emit("Out of " + DB.item_name(it.ammo).to_lower(), it.ammo); return
	reload_t = it.reload; vm.reload(it.reload); Sfx.play("reload", -4)
	get_tree().create_timer(it.reload * .7).timeout.connect(func() -> void: if reload_t > 0: Sfx.play("bolt", -6))

func _bullet(h: Dictionary, it: Dictionary) -> void:
	var o: Object = h.collider; var d := cam.global_position.distance_to(h.position)
	if o is Creature:
		var c: Creature = o
		if c.dead: return
		var head: bool = c.rig.head.global_position.distance_to(h.position) < .2 + c.data.sz * .19
		var fall := clampf(1.0 - (d - 14.0) / 34.0, .25, 1) if it.has("pellets") else clampf(1.0 - (d - 60.0) / 240.0, .5, 1)
		c.hit(it.dmg * dmg_mul() * fall * (2.1 if head else 1.0), h.position, global_position, head)
	else:
		world.burst(h.position + h.normal * .03, Color(.55, .5, .42), 7, .9); Sfx.at("mine0" if randf() < .3 else "hit0", h.position, -8, 1.3)

func _tracer(to: Vector3) -> void:
	var a := vm.muzzle(); var L := a.distance_to(to)
	if L < 3: return
	var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.014, .014, minf(L, 14)); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = Color(1, .85, .5, .7); s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; b.material = s; m.mesh = b
	world.fx.add_child(m); m.look_at_from_position(a.lerp(to, minf(.5, 7 / L)), to, Vector3.UP if absf((to - a).normalized().y) < .98 else Vector3.RIGHT)
	var tw := create_tween(); tw.tween_property(m, "global_position", to, clampf(L / 420.0, .02, .3)); tw.tween_callback(m.queue_free)

func _bow(dt: float, it: Dictionary) -> void:
	if Game.count("arrow") <= 0:
		if Input.is_action_just_pressed("attack"): Events.notice.emit("No arrows", "arrow")
		draw = 0; return
	if Input.is_action_pressed("attack") and cool <= 0:
		if draw == 0: Sfx.play("bow_draw", -6)
		draw = minf(1, draw + dt * 1.35); Game.stam = maxf(0, Game.stam - dt * 5)
	elif draw > 0:
		if draw > .3:
			Game.take("arrow", 1); Sfx.play("bow", -2); cool = .4
			var a := Arrow.new(); a.vel = -cam.global_basis.z * lerpf(18, 62, draw) + velocity * .5; a.dmg = it.dmg * draw * dmg_mul(); world.fx.add_child(a); a.global_position = cam.global_position - cam.global_basis.z * .5 + cam.global_basis.x * .06
			a.look_at(a.global_position + a.vel); Events.noise.emit(global_position, 8)
		draw = 0

func _spy() -> void:
	var f := -cam.global_basis.z
	for p in world.gen.pois:
		if Game.found.has(p.id) or p.kind in ["camp", "cache"] or Game.tut.has("s%d" % p.id): continue
		var to: Vector3 = p.pos + Vector3(0, 4, 0) - cam.global_position
		if to.length() < 1100 and to.normalized().dot(f) > .996:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p.pos + Vector3(0, 7, 0), 1); var h := get_world_3d().direct_space_state.intersect_ray(q)
			if h.is_empty() or h.position.distance_to(p.pos) < 16:
				Game.tut["s%d" % p.id] = true; Sfx.play("discover", -8, 1.3); Events.notice.emit("Spotted: " + p.name, "spyglass"); return

# ---- interaction ----
func _find() -> void:
	target = {}; prompt = ""
	if Game.ui_open or Game.hp <= 0 or build_id != "": return
	var E := "[E] "
	var h := ray(3.4)
	if h.has("collider") and h.position.distance_to(cam.global_position) < 3.4:
		var o: Object = h.collider
		if o.has_meta("carcass"): target = {type = "carcass", o = o}; prompt = E + "Skin " + (o.data.n as String).to_lower(); return
		if o.has_meta("loot"):
			target = {type = "loot", o = o}; prompt = E + "Open" if not Game.looted.has(o.get_meta("loot")) else "Empty"; return
		if o.has_meta("bag"): target = {type = "bag", o = o}; prompt = E + "Take everything"; return
		if o.has_meta("page"): target = {type = "page", o = o}; prompt = E + "Read"; return
		if o.has_meta("exit"): target = {type = "exit"}; prompt = E + "Return to the surface"; return
		if o.has_meta("arrow"): target = {type = "arrow", o = o}; prompt = E + "Take arrow"; return
		if o.has_meta("build"):
			var d: Dictionary = o.get_meta("build"); target = {type = "build", d = d}
			match d.id:
				"campfire": prompt = E + ("Cook" if d.fuel > 0 else "Light") + "   [F] Add fuel (%dh)" % int(ceilf(d.fuel))
				"bench", "furnace": prompt = E + "Craft"
				"chest": prompt = E + "Open chest"
				"tent": prompt = E + "Sleep"
				"doorway": prompt = E + ("Close" if d.get("open", false) else "Open")
				"barrel": prompt = E + "Drink (%d)" % int(d.water) + ("   [F] Fill canteen" if Game.count("canteen") else "")
				"garden": prompt = E + "Pick berries" if _ripe(d) else ("Dormant until spring" if Clock.season() == 3 else "Growing")
				_: prompt = ""
			if Game.held_id() in ["hatchet", "axe"] or prompt == "": prompt += ("   " if prompt else "") + "[X] Dismantle"
			return
		if o.has_meta("poi"):
			var p: Dictionary = world.gen.pois[o.get_meta("poi")]; var t := ""
			match p.kind:
				"beacon": t = ("Travel" if Game.beacons[p.idx] else ("Light the beacon" if Game.count("core") else "Cold. It needs a Warden's ember"))
				"hearth": t = "The Hearth burns" if Game.hearth == 2 else ("" if Game.hearth == 1 else ("Light the Hearth" if Game.lit() == 5 else "Sealed. %d of 5 beacons lit" % Game.lit()))
				"tower": t = "Climb" if global_position.y < p.pos.y + 6 else "Climb down"
				"barrow", "mine": t = "Go in"
				"circle": t = "Touch the stone" if Clock.is_night() or Game.tut.get("bless%d" % p.id, -9) >= Clock.day else "The stones are silent until dark"
				"spring": t = "Drink"
				"cache": t = "Dig" if not Game.looted.has("p%d_0" % p.id) else ""
			if t != "": target = {type = "poi", p = p}; prompt = E + t; return
	var p := world.find_prop(cam.global_position, -cam.global_basis.z, 3.0)
	if not p.is_empty(): target = p; prompt = E + World.NAMES[p.t]; return
	if Game.under < 0 and pitch < -.25:
		var o := cam.global_position; var d := -cam.global_basis.z; var k := -o.y / d.y if d.y < 0 else 99.0
		if o.y > 0 and k < 3.6:
			var w := o + d * k
			if world.gen.height(w.x, w.z) < -.05:
				if not world.gen.is_fresh(w.x, w.z): prompt = "Salt water"
				elif world.ice.position.y > -1: prompt = "Frozen. Use a barrel or canteen"
				else: target = {type = "water"}; prompt = E + "Drink" + ("   [F] Fill canteen" if Game.count("canteen") else "")

func _ripe(d: Dictionary) -> bool: return Clock.day >= d.ripe and Clock.season() != 3

func interact() -> void:
	if target.is_empty(): return
	var t := target
	match t.type:
		"prop": if not world.is_gone(t.ci, t.i): world.pick_prop(t); vm.use()
		"carcass": if is_instance_valid(t.o): t.o.skin(); vm.use()
		"loot": world.open_loot(t.o)
		"bag":
			if is_instance_valid(t.o):
				var b: Dictionary = t.o.get_meta("bag"); Game.bags.erase(b); t.o.queue_free()
				for i: Dictionary in b.items:
					var ex := i.duplicate(); ex.erase("id"); ex.erase("n"); var left := Game.add(i.id, i.n, ex)
					if left: world.drop_bag(global_position, [{id = i.id, n = left}])
				Sfx.play("pickup")
		"page":
			var k: int = t.o.get_meta("page"); Game.pages[k] = true; t.o.queue_free(); Sfx.play("pickup", -4); Events.read_page.emit(DB.PAGES[k][0], DB.PAGES[k][1])
		"exit": world.leave()
		"arrow": if is_instance_valid(t.o): Game.give("arrow", 1); t.o.queue_free()
		"water": Game.water = minf(100, Game.water + 22); Sfx.play("drink", -4)
		"build": _use_build(t.d)
		"poi": _use_poi(t.p)
	scan = 0

func _use_build(d: Dictionary) -> void:
	match d.id:
		"campfire":
			if d.fuel <= 0: world.add_fuel(d)
			else: Events.open_panel.emit("craft")
		"bench", "furnace": Events.open_panel.emit("craft")
		"chest": Game.tut.chest = Game.builds.find(d); Events.open_panel.emit("chest")
		"doorway": world.toggle_door(d)
		"barrel":
			if d.water >= 1: d.water -= 1; Game.water = minf(100, Game.water + 25); Sfx.play("drink", -4)
			else: Events.notice.emit("Dry. It fills when it rains", "canteen")
		"garden": if _ripe(d): d.ripe = Clock.day + 2; Game.give("berries", randi_range(7, 11)); Sfx.play("pickup")
		"tent": sleep(d)

func sleep(d: Dictionary) -> void:
	Game.home = d.pos
	for c in world.spawner.list():
		if c.state == "hunt" and c.global_position.distance_to(global_position) < 50: Events.notice.emit("Not while something is hunting you", ""); return
	if not (Clock.hour > 18.5 or Clock.hour < 5.5): Game.save_game(); Events.notice.emit("Respawn point set. You can sleep after 18:30", ""); return
	var h := fposmod(Clock.sunrise() + .6 - Clock.hour, 24)
	Events.open_panel.emit("fade")
	await get_tree().create_timer(.9).timeout
	Clock.advance(h)
	for b in Game.builds:
		if b.id == "campfire": b.fuel = maxf(0, b.fuel - h)
	Game.food = maxf(5, Game.food - h * 1.6); Game.water = maxf(5, Game.water - h * 2.2); Game.hp = minf(Game.max_hp(), Game.hp + h * 7); Game.stam = Game.max_stam()
	Game.save_game(); Events.banner.emit("Day %d" % Clock.day, DB.SEASONS[Clock.season()] + "  ·  game saved", "discover")

func _use_poi(p: Dictionary) -> void:
	match p.kind:
		"beacon":
			if Game.beacons[p.idx]: Events.open_panel.emit("travel")
			elif Game.take("core", 1):
				Game.beacons[p.idx] = true; world.light_beacon(p); Game.discover(p); Game.reveal(p.pos, 520); Game.hp = Game.max_hp(); Sfx.play("beacon", 2, 1, 0); shake(.4)
				Events.banner.emit(p.name + " burns", DB.PERKS[p.idx][0] + "  ·  " + DB.PERKS[p.idx][1], ""); Events.beacon_lit.emit(p.idx); Game.save_game()
				if Game.lit() == 5: get_tree().create_timer(6).timeout.connect(func() -> void: Events.banner.emit("The Hearth is open", "All five beacons burn. Go to the Crown", "relic"))
		"hearth":
			if Game.lit() == 5 and Game.hearth == 0: Game.save_game(); Sfx.play("beacon", 3, .8, 0); world.spawner.start_siege(); Events.banner.emit("The Long Night", "Keep the flame until he comes", "")
		"tower":
			var up: bool = global_position.y < p.pos.y + 6
			Events.open_panel.emit("fade"); await get_tree().create_timer(.5).timeout
			teleport(p.pos + Vector3(0, 9.2, 0) if up else p.pos + Vector3(sin(p.yaw), 0, cos(p.yaw)) * 4.2 + Vector3(0, .4, 0), rotation.y)
			if up:
				Game.discover(p)
				if not Game.tut.has("t%d" % p.id): Game.tut["t%d" % p.id] = true; Game.reveal(p.pos, 430); Events.notice.emit("The land around the tower is on your map", "map")
		"barrow", "mine": Events.open_panel.emit("fade"); await get_tree().create_timer(.5).timeout; Game.discover(p); world.enter(p)
		"circle":
			if Clock.is_night() and Game.tut.get("bless%d" % p.id, -9) < Clock.day:
				Game.tut["bless%d" % p.id] = Clock.day; Game.hp = Game.max_hp(); Game.warmth = 100; Game.stam = Game.max_stam(); Sfx.play("relic", 0, .8)
				var best := {}; var bd := 1e9
				for q in world.gen.pois:
					if not Game.found.has(q.id) and not Game.tut.has("s%d" % q.id) and not q.kind in ["cache", "camp"] and q.pos.distance_to(p.pos) < bd: bd = q.pos.distance_to(p.pos); best = q
				if best: Game.tut["s%d" % best.id] = true; Events.notice.emit("The stones show you " + best.name, "map")
		"spring": Game.water = minf(100, Game.water + 30); Sfx.play("drink", -4)
		"cache":
			if Game.looted.has("p%d_0" % p.id): return
			Events.open_panel.emit("fade"); Sfx.play("mine0", 0, .7); await get_tree().create_timer(.6).timeout; Sfx.play("mine1", 0, .7)
			var o: Node = p.node; o.set_meta("loot", "p%d_0" % p.id); o.set_meta("poi_id", p.id); world.open_loot(o); Game.discover(p); o.remove_meta("loot")

func alt_interact() -> void:
	if target.is_empty(): return
	if target.type == "build" and target.d.id == "campfire": world.add_fuel(target.d)
	elif target.type == "water" or (target.type == "build" and target.d.id == "barrel"):
		for s: Variant in Game.slots:
			if s and s.id == "canteen" and s.w < 4:
				if target.type == "build":
					var n := mini(4 - s.w, int(target.d.water)); target.d.water -= n; s.w += n
				else: s.w = 4
				Sfx.play("step_water0"); Events.inventory_changed.emit(); Events.notice.emit("Canteen %d of 4" % s.w, "canteen"); return

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_X and not Game.ui_open and target.get("type", "") == "build":
		var d: Dictionary = target.d; var c: Dictionary = DB.BUILDS[d.id].c
		for k: String in c: Game.give(k, int(c[k] / 2.0))
		world.remove_build(d); Sfx.play("break", -4); target = {}

# ---- building ----
func _ghost(on: bool) -> void:
	if ghost and (not on or ghost.get_meta("id") != build_id): ghost.queue_free(); ghost = null
	if on and not ghost:
		var m := MeshInstance3D.new(); m.mesh = StructMesh.build(build_id); m.material_override = Mats.m.ghost; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ghost = m; ghost.set_meta("id", build_id); world.add_child(ghost)

func _build_mode() -> void:
	_ghost(true)
	var def: Dictionary = DB.BUILDS[build_id]
	if Input.is_action_just_pressed("rotate"): ghost_yaw += PI / 4 if def.snap == "free" else PI / 2
	var h := ray(6.5, 1); var yaw := rotation.y + ghost_yaw; var p: Vector3 = h.position if h.has("position") else cam.global_position - cam.global_basis.z * 4.0
	ghost_ok = h.has("position") and h.normal.y > .55 and p.y > -.3
	if def.snap != "free":
		var base := {}; var bd := 7.5
		for b in Game.builds:
			if b.id == "floor" and b.pos.distance_to(p) < bd: bd = b.pos.distance_to(p); base = b
		if base.is_empty():
			if def.snap == "floor" and h.has("position"): p.y += .32
			else: ghost_ok = false
		else:
			yaw = base.yaw; var bt := Transform3D(Basis(Vector3.UP, yaw), base.pos)
			var probe := p if h.has("position") else cam.global_position - cam.global_basis.z * 3.6
			var l := bt.affine_inverse() * probe
			var look := bt.basis.inverse() * -cam.global_basis.z
			var lv := clampi(int(roundf((l.y + look.y * .8) / 3.0)), 0, 3)
			var lim := 3.4 if def.snap == "floor" else 1.45   # walls and roofs belong to the floor you are aiming at
			l.x = clampf(l.x, -lim, lim); l.z = clampf(l.z, -lim, lim)
			match def.snap:
				"floor":
					l = Vector3(roundf(l.x / 3.0) * 3, 0, roundf(l.z / 3.0) * 3); l.y = (lv * 3.0 if build_id == "floor" else floorf(maxf(0, probe.y - base.pos.y + .5) / 3.0) * 3.0); yaw += roundf(ghost_yaw / (PI / 2)) * PI / 2
				"roof": l = Vector3(roundf(l.x / 3) * 3, maxf(1, lv) * 3.0 if lv > 0 else 3.0, roundf(l.z / 3) * 3); yaw += roundf(ghost_yaw / (PI / 2)) * PI / 2
				"wall":
					var cx := roundf(l.x / 3) * 3; var cz := roundf(l.z / 3) * 3; var ox := l.x - cx; var oz := l.z - cz
					if absf(ox) < .4 and absf(oz) < .4: ox += look.x; oz += look.z   # aiming at the middle: use the far edge
					l.y = floorf(maxf(0, l.y + .6) / 3.0) * 3.0
					if absf(ox) > absf(oz): l.x = cx + signf(ox) * 1.5; l.z = cz; yaw += PI / 2
					else: l.z = cz + signf(oz) * 1.5; l.x = cx
			p = bt * l; ghost_ok = true
			for b in Game.builds:
				if b.pos.distance_to(p) < .4 and (def.snap == DB.BUILDS[b.id].snap): ghost_ok = false
	if p.distance_to(global_position) < .7 and def.snap == "free": ghost_ok = false
	var afford := Game.can(def.c)
	ghost.global_position = p; ghost.rotation.y = yaw; ghost_pos = p
	(Mats.m.ghost as StandardMaterial3D).albedo_color = Color(.3, 1, .5, .4) if ghost_ok and afford else Color(1, .25, .2, .4)
	prompt = "[LMB] Place %s   [Q] Rotate   [RMB] Cancel" % def.n if afford else "Needs " + DB.cost_text(def.c)
	if Input.is_action_just_pressed("aim"): build_id = ""; prompt = ""; return
	if Input.is_action_just_pressed("attack") and cool <= 0:
		cool = .25
		if not ghost_ok or not Game.pay(def.c): Sfx.play("dry", -6); return
		world.place(build_id, p, yaw)
		if def.snap == "free": build_id = ""; prompt = ""

# ---- vitals ----
func _vitals(dt: float) -> void:
	if Game.hp <= 0 or not Clock.running: return
	var k := 1.0 if not Game.beacons[1] else .67
	var hot := maxf(0, world.atmos.temp - 27) * .05
	Game.food = maxf(0, Game.food - dt * .055 * k * (1.5 if sprinting else 1.0)); Game.water = maxf(0, Game.water - dt * .08 * k * (1.0 + hot + (.5 if sprinting else 0.0)))
	var p := global_position
	if Engine.get_process_frames() % 20 == 0:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.8, 0), p + Vector3(0, 9, 0), 1); q.exclude = [get_rid()]
		var h := get_world_3d().direct_space_state.intersect_ray(q); Game.sheltered = Game.under >= 0 or (h.has("collider") and (h.collider.has_meta("build") or h.collider.has_meta("poi")))
		if Game.under < 0:
			Game.reveal(p, 105.0 + clampf(p.y - 20, 0, 90))
			for o in world.gen.pois:
				if not Game.found.has(o.id) and o.kind != "cache" and p.distance_to(o.pos) < o.clear + 15: Game.discover(o)
	var f := world.near_fire(p); var spring := false
	if Game.under < 0:
		for o in world.gen.pois:
			if o.kind == "spring" and p.distance_to(o.pos) < 5: spring = true
	var feels := world.atmos.temp + Game.wear_warmth() + (14.0 if Game.beacons[2] else 0.0) + smoothstep(0, .5, f) * 28 + (4.0 if torch_on else 0.0)
	if Game.under >= 0: feels = 12 + Game.wear_warmth()
	elif not Game.sheltered: feels -= Clock.wind * 4 + Clock.rain * 4
	else: feels += 4
	if swimming: feels -= 12
	if spring: feels = 38; Game.hp = minf(Game.max_hp(), Game.hp + dt * 3)
	Game.feels = lerpf(Game.feels, feels, dt)
	var w0 := Game.warmth
	Game.warmth = clampf(Game.warmth + dt * (1.6 if feels > 16 else (.5 if feels > 6 else (feels - 6) * .05)), 0, 100)
	if w0 >= 30 and Game.warmth < 30: Events.notice.emit("You are getting dangerously cold. Find a fire", "log")
	regen_wait -= dt
	var bad := 0.0; var why := ""
	if Game.food <= 0: bad += .7; why = "hunger"
	if Game.water <= 0: bad += 1.0; why = "thirst"
	if Game.warmth <= 0: bad += 1.3; why = "the cold"
	if bad > 0 and not Game.god:
		Game.hp -= bad * dt
		if Game.hp <= 0: die(why)
	elif regen_wait < 0 and Game.food > 25 and Game.water > 25: Game.hp = minf(Game.max_hp(), Game.hp + dt * .9)
	if Game.hp < Game.max_hp() * .28:
		heart -= dt
		if heart < 0: heart = 1.0; Sfx.play("heart", -4)
