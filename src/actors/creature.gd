class_name Creature
extends CharacterBody3D
## One script for everything that walks. Behaviour comes from DB.CREATURES[kind].ai.
var kind := "deer"
var world: World
var data: Dictionary
var rig: Rig
var hp := 1.0
var dead := false
var boss := false
var lair := false
var enraged := false
var title := ""
var tag := ""
var lead := Vector3.INF     # somewhere to wander towards
var state := "idle"
var timer := 0.0
var goal := Vector3.ZERO
var atk := -1.0             # 0..1 while striking
var struck := false
var cool := 0.0
var flash := 0.0
var side := 1.0
var stuck := 0.0
var dodge := 0.0
var brave := 0.0            # builds up while held off by fire or circling
var voice := 0.0
var wall: Dictionary = {}
var special := 6.0
var phase2 := 0
var charge := 0.0
var burn := 0.0
var think := 0.0
var sees := false

func _ready() -> void:
	data = DB.CREATURES[kind]
	boss = data.get("boss", false)
	hp = data.hp * (1.0 + (Clock.day - 1) * .012 if data.ai == "hollow" else 1.0)
	rig = Rig.make(kind); add_child(rig)
	rig.scale = Vector3.ONE * randf_range(.92, 1.1)
	collision_layer = 4; collision_mask = 1 | 2 | 4
	var s := CapsuleShape3D.new(); var sz: float = data.sz
	s.radius = clampf(.38 * sz, .2, .75); s.height = maxf(1.5 * sz if not rig.biped else 1.75 * sz, s.radius * 2.0)
	var c := CollisionShape3D.new(); c.shape = s; c.position.y = s.height * .5; add_child(c)
	floor_max_angle = 1.0; floor_snap_length = .6
	side = 1.0 if randf() < .5 else -1.0
	voice = randf_range(2, 9); timer = randf_range(0, 2)
	Events.noise.connect(_heard)

func eye() -> Vector3: return global_position + Vector3(0, rig.head_h, 0)

func _heard(pos: Vector3, radius: float) -> void:
	if dead: return
	var d := global_position.distance_to(pos)
	if d > radius: return
	if data.ai == "prey": state = "flee"; timer = randf_range(4, 7)
	elif data.ai == "hollow" and state != "hunt": lead = pos; state = "idle"; timer = 0
	elif kind == "bear" and d < 25: state = "hunt"

func hit(dmg: float, at: Vector3, from: Vector3, head := false) -> void:
	if dead: return
	hp -= dmg; flash = 1.0; rig.stagger = 1.0
	world.burst(at, Color(.5, .05, .04) if data.ai != "hollow" else Color(1, .45, .1), 10, 1.0, data.ai == "hollow")
	Sfx.at("hit%d" % (randi() % 3), at, 0)
	if data.ai == "prey": state = "flee"; timer = 8
	else:
		state = "hunt"; brave = 9
		for c in world.spawner.list():
			if c.kind == kind and c.global_position.distance_to(global_position) < 22 and data.ai == "beast": c.state = "hunt"
	if not boss and dmg > hp * .5: atk = -1; cool = maxf(cool, .35)
	Events.hit_marker.emit(hp <= 0, head)
	if hp <= 0: die(from)

func die(_from: Vector3) -> void:
	dead = true; rig.death = 1.0; collision_layer = 0; collision_mask = 1
	Game.kills += 1
	Sfx.at("hollow_die" if data.ai == "hollow" else ("roar" if kind == "bear" else "yelp"), global_position, 2, .7 if boss else 1.0)
	if data.ai == "hollow" or boss:
		var got: Array = []
		for k: String in data.drops:
			var n := randi_range(data.drops[k][0], data.drops[k][1])
			if n > 0: got.append({id = k, n = n})
		if tag.begins_with("w"):
			Game.looted[tag] = true
			Events.banner.emit("Warden slain", "Take the ember and light the beacon", "relic")
			for g: Dictionary in got: Game.give(g.id, g.n)
			got.clear()
		if tag == "king": _win()
		if got.size(): world.drop_bag.call_deferred(global_position, got)
		var tw := create_tween(); tw.tween_interval(2.0)
		tw.tween_callback(func() -> void: world.burst(global_position + Vector3(0, .5, 0), Color(1, .45, .1), 26, 1.3, true); queue_free())
	else:
		set_meta("carcass", true); collision_layer = 8
		get_tree().create_timer(150).timeout.connect(queue_free)

func _win() -> void:
	Game.hearth = 2
	for p in world.gen.pois:
		if p.kind == "hearth": world.light_beacon(p)
	for c in world.spawner.list(): c.hit(9999, c.eye(), global_position)
	Events.victory.emit()

func skin() -> void:
	for k: String in data.drops: Game.give(k, randi_range(data.drops[k][0], data.drops[k][1]))
	Sfx.play("craft", -6); world.burst(global_position + Vector3(0, .4, 0), Color(.5, .05, .04), 14); queue_free()

func _physics_process(dt: float) -> void:
	if flash > 0: flash = maxf(0, flash - dt * 6); rig.set_flash(flash)
	if dead:
		rig.animate(dt, 0)
		if not is_on_floor(): velocity.y -= 20 * dt; velocity.x = 0; velocity.z = 0; move_and_slide()
		return
	var pl := Game.player; var pp := pl.global_position; var to := pp - global_position; var d := Vector2(to.x, to.z).length()
	if d > 110 and not boss: rig.animate(dt, 0); return
	cool -= dt; timer -= dt; dodge -= dt; voice -= dt; think -= dt
	if think <= 0:
		think = .25; _sense(d, to)
	var want := Vector3.ZERO; var sp: float = data.spd
	match data.ai:
		"prey":
			if state == "flee":
				want = -Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, sin(Time.get_ticks_msec() * .0007 + side) * .7)
				if timer < 0 and d > 30: state = "idle"
			else: want = _wander(); sp *= .16
		_:
			if state == "hunt": want = _hunt(d, to, dt)
			else: want = _wander(); sp *= .2 if data.ai == "beast" else .45
	if atk >= 0: want = _strike(dt, d, to, want)
	if charge > 0:
		charge -= dt; sp *= 2.3
	if burn > 0: burn -= dt; hp -= dt * 9; if hp <= 0: die(pp); return
	# do not walk into deep water
	if want != Vector3.ZERO and Game.under < 0:
		var q := global_position + want * 2.5
		if world.gen.height(q.x, q.z) < -.7 and Clock.freeze < .55: want = want.rotated(Vector3.UP, side * 1.9)
		if dodge > 0: want = want.rotated(Vector3.UP, side * 1.3)
	var acc := 9.0 if atk < 0 else 14.0
	velocity.x = move_toward(velocity.x, want.x * sp, acc * sp * .5 * dt); velocity.z = move_toward(velocity.z, want.z * sp, acc * sp * .5 * dt)
	velocity.y = -1.0 if is_on_floor() else velocity.y - 22 * dt
	move_and_slide()
	if global_position.y < -30 and Game.under < 0: queue_free(); return
	var hv := Vector2(velocity.x, velocity.z)
	wall = {}
	if want != Vector3.ZERO and hv.length() < sp * .3:
		stuck += dt
		for i in get_slide_collision_count():
			var o := get_slide_collision(i).get_collider()
			if o and o.has_meta("build"): wall = o.get_meta("build")
		if stuck > .5:
			stuck = 0
			if wall and data.ai == "hollow" and atk < 0: atk = 0; struck = false
			else: dodge = randf_range(.5, 1.1); side = -side if randf() < .4 else side; if is_on_floor() and randf() < .5: velocity.y = 6
	else: stuck = maxf(0, stuck - dt)
	var face := Vector3(velocity.x, 0, velocity.z)
	if state == "hunt" and (d < 9 or atk >= 0) and wall.is_empty(): face = Vector3(to.x, 0, to.z)
	if face.length() > .25: rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), dt * (7 if not boss else 4))
	if not rig.biped and is_on_floor():
		var n := get_floor_normal() * global_basis; rig.rotation.x = lerpf(rig.rotation.x, clampf(-n.z, -.6, .6), dt * 6)
	rig.animate(dt, hv.length(), maxf(atk, 0), state == "hunt")
	if voice < 0: _speak(d)

func _sense(d: float, to: Vector3) -> void:
	var s: float = data.sight * (.5 if Game.player.crouching else 1.0) * (1.25 if Game.player.torch_on and data.ai == "hollow" else 1.0) * (1.4 if enraged else 1.0)
	if not to.normalized().dot(-global_basis.z) > -.2: s *= .6
	sees = d < s and Game.hp > 0
	if sees and d > 5:
		var q := PhysicsRayQueryParameters3D.create(eye(), Game.player.global_position + Vector3(0, 1.4, 0), 1)
		q.exclude = [get_rid()]
		sees = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if data.ai == "prey":
		if sees and state != "flee": state = "flee"; timer = randf_range(4, 7)
	elif sees:
		if state != "hunt": _alert()
		state = "hunt"; timer = 7
	elif state == "hunt" and (timer < 0 and d > 8 or Game.hp <= 0): state = "idle"

func _alert() -> void:
	brave = 0
	match kind:
		"wolf": Sfx.at("howl" if randf() < .4 else "growl", global_position, 3)
		"jackal": Sfx.at("growl", global_position, 0, 1.5)
		"bear": Sfx.at("roar", global_position, 5)
		"boar": Sfx.at("snort", global_position, 2)
		_: Sfx.at("hollow_scream", global_position, 2 if not boss else 6, 1.0 if not boss else .6)

func _speak(d: float) -> void:
	voice = randf_range(6, 15)
	if d > 60: return
	if data.ai == "hollow": Sfx.at("hollow_idle", global_position, 0, .6 if boss or kind == "brute" else 1.0)
	elif kind == "wolf" and Clock.is_night() and randf() < .3: Sfx.at("howl", global_position, 4)
	elif kind in ["bear", "boar"]: Sfx.at("snort", global_position, -4, .7 if kind == "bear" else 1.0)

func _wander() -> Vector3:
	if timer < 0:
		timer = randf_range(3, 8)
		if lead != Vector3.INF and global_position.distance_to(lead) > 8: goal = lead + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
		else: goal = global_position + Vector3(randf_range(-12, 12), 0, randf_range(-12, 12)) if randf() < .6 else global_position
	var g := goal - global_position; g.y = 0
	return g.normalized() if g.length() > 1.5 else Vector3.ZERO

func _hunt(d: float, to: Vector3, dt: float) -> Vector3:
	var dir := Vector3(to.x, 0, to.z).normalized(); var reach: float = 1.5 + data.sz * .9
	world.atmos.danger = maxf(world.atmos.danger, 1.0 if boss else .75)
	# firelight holds most things back for a while
	if not enraged and not boss and Game.under < 0 and kind != "bear":
		var f := world.near_fire(global_position + dir * 1.5)
		if f > .05: return (-dir if world.near_fire(global_position) > .15 else dir.rotated(Vector3.UP, PI / 2 * side)) * .6
		if Game.player.torch_on and d < 6 and brave < 5:
			brave += dt; return (-dir if d < 4.2 else dir.rotated(Vector3.UP, PI / 2 * side)) * .6
	if kind in ["wolf", "jackal", "stalker"] and brave < 2.2 and d < 9 and d > 2.5:   # circle before committing
		brave += dt; return (dir.rotated(Vector3.UP, 1.35 * side) + dir * .1).normalized() * .75
	if boss: _boss(d, dir, dt)
	if d < reach and absf(to.y) < 2.5 + data.sz and cool < 0 and atk < 0: atk = 0; struck = false
	return dir if d > reach * .75 else Vector3.ZERO

func _boss(d: float, dir: Vector3, dt: float) -> void:
	special -= dt
	var frac: float = hp / data.hp
	if (frac < .62 and phase2 == 0) or (frac < .3 and phase2 == 1):
		phase2 += 1; Sfx.at("boss", global_position, 6)
		for i in (2 if kind == "warden" else 4):
			var a := randf() * TAU; var p := global_position + Vector3(cos(a), 0, sin(a)) * 9; p.y = world.gen.height(p.x, p.z) + .4
			var c := world.spawner.spawn("husk" if i % 2 == 0 else "stalker", p); c.enraged = true; c.state = "hunt"
	if special < 0:
		special = randf_range(4, 7) * (.7 if kind == "king" else 1.0)
		if d > 9 and randf() < .55 or kind == "king" and randf() < .5:
			for i in (3 if kind == "warden" else 7):
				Orb.shoot(world, eye() + Vector3(0, .3, 0), (Game.player.global_position + Vector3(0, 1, 0) - eye()).normalized().rotated(Vector3.UP, (i - (1 if kind == "warden" else 3)) * .16), 15.0, data.dmg * .55)
			Sfx.at("ignite", global_position, 4)
		elif d > 5: charge = 1.1; Sfx.at("roar", global_position, 5, .7)

func _strike(dt: float, d: float, to: Vector3, want: Vector3) -> Vector3:
	atk += dt / (.75 if data.sz < 1.3 else 1.15)
	if atk > .6 and not struck:
		struck = true
		if not wall.is_empty() and Game.builds.has(wall): world.damage_build(wall, data.dmg * 1.6)
		else:
			var f := Vector3(to.x, 0, to.z).normalized().dot(-global_basis.z)
			if d < 1.9 + data.sz * 1.15 and f > .3 and absf(to.y) < 3 + data.sz: Game.player.hurt(data.dmg * (1.0 + Clock.day * .008), global_position, data.n)
			if data.sz > 1.6:
				world.burst(global_position - global_basis.z * 2, Color(.6, .5, .4), 26, 2.4); Sfx.at("break", global_position, 3, .7); Game.player.shake(.5 if d < 12 else .15)
		Sfx.at("swing", global_position, 0, .8)
	if atk >= 1: atk = -1; cool = randf_range(.5, 1.1) if not enraged else .4; brave = 9 if randf() < .6 else 0.0
	return want * (.7 if atk < .55 and atk >= 0 else .15)
