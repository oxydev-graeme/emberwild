class_name Mirror
extends SubViewport
## Planar reflection: draws the island again from below the water line. Only runs while open water is on screen.
## Shaders know this view by layer 19, where they flatten everything under the water.
const VIEW := 1 << 18      # only the mirror camera sees this layer
const MAIN := 1 << 19      # only ordinary cameras see this layer
const WATER := 1 << 2
var world: World
var cam: Camera3D
var env := Environment.new()
var src: Environment
var detail := 0.0
var wait := 0.0
var seen := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; process_priority = 100
	use_hdr_2d = true; positional_shadow_atlas_size = 0; mesh_lod_threshold = 4.0; render_target_update_mode = UPDATE_DISABLED; size = Vector2i(64, 64)
	screen_space_aa = SCREEN_SPACE_AA_DISABLED; msaa_3d = MSAA_DISABLED
	cam = Camera3D.new(); cam.cull_mask = 1 | VIEW; cam.environment = env; cam.compositor = Compositor.new(); add_child(cam); cam.current = true
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR

func _process(dt: float) -> void:
	var c := get_parent().get_viewport().get_camera_3d()
	if detail <= 0.0 or Game.under >= 0 or c == null or c.global_position.y < .05:
		render_target_update_mode = UPDATE_DISABLED; seen = false; return
	wait -= dt
	if wait <= 0.0: wait = .15; seen = _water_in_view(c)
	render_target_update_mode = UPDATE_ALWAYS if seen else UPDATE_DISABLED
	if not seen: return
	var vs := Vector2(get_parent().get_viewport().get_visible_rect().size); var win := Vector2(get_window().size); var s := Vector2i((win if win.x > 64 else vs) * detail).max(Vector2i(64, 64))
	if s != size: size = s
	var b := c.global_basis; var f := Vector3(1, -1, 1); var o := c.global_position
	cam.global_transform = Transform3D(Basis(b.x * f, -(b.y * f), b.z * f), o * f)
	cam.fov = c.fov; cam.near = maxf(c.near, .1); cam.far = 1400
	for k: String in ["background_mode", "sky", "sky_rotation", "background_energy_multiplier", "ambient_light_source", "ambient_light_color", "ambient_light_energy", "ambient_light_sky_contribution", "reflected_light_source", "fog_enabled", "fog_mode", "fog_light_color", "fog_light_energy", "fog_density", "fog_sun_scatter", "fog_sky_affect"]: env.set(k, src.get(k))

## Casts a few view rays at the water plane and asks the height map if water is there.
func _water_in_view(c: Camera3D) -> bool:
	var r := get_parent().get_viewport().get_visible_rect().size; var o := c.global_position
	for y in 9:
		for x in 7:
			var d := c.project_ray_normal(Vector2(r.x * x / 6.0, r.y * y / 8.0))
			if d.y > -.004: continue
			var p := o - d * (o.y / d.y)
			if world.gen.height(p.x, p.z) < 0.0: return true
	return false
