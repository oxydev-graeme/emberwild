class_name Orb
extends Node3D
## Slow glowing projectile thrown by Wardens.
var vel: Vector3
var dmg := 10.0
var life := 5.0
static func shoot(w: World, p: Vector3, dir: Vector3, spd: float, damage: float) -> void:
	var o := Orb.new(); o.vel = dir * spd; o.dmg = damage
	var f := w.make_fire(.7, 7.0); o.add_child(f); w.fx.add_child(o); o.global_position = p
func _physics_process(dt: float) -> void:
	life -= dt
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + vel * dt, 1)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	global_position += vel * dt; vel.y -= 1.5 * dt
	var c := Game.player.global_position + Vector3(0, 1, 0)
	if global_position.distance_to(c) < 1.1: Game.player.hurt(dmg, global_position, "Warden's fire"); life = 0
	if life <= 0 or not h.is_empty():
		Game.world.burst(global_position, Color(1, .5, .15), 20, 1.6, true); Sfx.at("ignite", global_position, -2, 1.4); queue_free()
