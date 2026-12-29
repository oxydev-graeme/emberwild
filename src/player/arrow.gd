class_name Arrow
extends StaticBody3D
## Flies by raycast, then sticks and can be picked up again.
var vel := Vector3.ZERO
var dmg := 40.0
var stuck := false
var life := 120.0
func _ready() -> void:
	collision_layer = 0; collision_mask = 0
	var m := MeshInstance3D.new(); m.mesh = ItemMesh.build("arrow", Mats.m.body); add_child(m)
	var c := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(.3, .3, 1); c.shape = b; add_child(c)
func _physics_process(dt: float) -> void:
	life -= dt
	if life < 0: queue_free(); return
	if stuck: return
	vel.y -= 11 * dt
	var a := global_position; var b := a + vel * dt
	var q := PhysicsRayQueryParameters3D.create(a, b, 1 | 4 | 8); q.exclude = [get_rid(), Game.player.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): look_at_from_position(b, b + vel); return
	if h.collider is Creature and not h.collider.dead:
		var c: Creature = h.collider; var head: bool = c.rig.head.global_position.distance_to(h.position) < .22 + c.data.sz * .19
		c.hit(dmg * (2.2 if head else 1.0) * (1.7 if c.state != "hunt" else 1.0), h.position, a, head)
		if randf() < .5: Game.world.drop_bag.call_deferred(c.global_position, [{id = "arrow", n = 1}])
		queue_free(); return
	global_position = h.position - vel.normalized() * .25; stuck = true; collision_layer = 8; set_meta("arrow", true); Sfx.at("hit1", h.position, -6, 1.5)
