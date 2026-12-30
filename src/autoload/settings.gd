extends Node
## Options and input map. Saved to user://settings.cfg.
const PATH := "user://settings.cfg"
const KEYS := {
	"forward": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT,
	"crouch": KEY_CTRL, "interact": KEY_E, "alt_interact": KEY_F, "reload": KEY_R, "inventory": KEY_TAB,
	"build": KEY_B, "map": KEY_M, "journal": KEY_J, "rotate": KEY_Q, "torch": KEY_T, "console": KEY_QUOTELEFT,
}
var v := {
	"sens": 0.25, "fov": 80.0, "master": 0.8, "music": 0.5, "sfx": 0.9, "scale": 0.9, "quality": 1,
	"fullscreen": true, "invert": false, "vsync": true, "fps": false, "hints": true,
}
## Graphics sliders: key, name, min, max, step, [low, medium, high], what it does. Zero turns the effect off and costs nothing.
const GFX := {
	"Surfaces": [
		["detail", "Procedural noise", 0.0, 2.0, .05, [.6, 1.0, 1.0], "Stains, moss and ground variation that never repeat"],
		["normal", "Normal maps", 0.0, 2.0, .05, [0.0, 1.0, 1.0], "Relief on bark, rock, soil, sand and leaves"],
		["rough", "Roughness maps", 0.0, 2.0, .05, [0.0, 1.0, 1.0], "Uneven shine, and puddles in the rain"],
		["ao", "Ambient occlusion", 0.0, 2.0, .05, [0.0, 1.0, 1.0], "Soft shade in cracks, corners and under things"],
		["ao_radius", "Occlusion reach", .2, 3.0, .1, [1.0, 1.0, 1.2], "How far that shade spreads, in metres"],
		["sss", "Subsurface scattering", 0.0, 2.0, .05, [1.0, 1.0, 1.0], "Light through leaves, grass, skin and snow"],
	],
	"Light": [
		["hdri", "HDRI sky", 0.0, 2.0, .05, [1.0, 1.0, 1.0], "Baked HDR clouds, and how strongly the sky lights the island"],
		["mirror", "Water reflections", 0.0, 1.0, .05, [0.0, .9, 1.0], "The island mirrored in lakes and sea"],
		["mirror_res", "Reflection detail", .2, 1.0, .05, [.25, .4, .6], "Sharper reflections cost frame rate"],
		["vol", "Volumetric light", 0.0, 2.0, .05, [0.0, 1.0, 1.0], "Sunbeams and lit mist"],
	],
	"Camera": [
		["blur", "Motion blur", 0.0, 1.0, .05, [0.0, .35, .35], "Smears fast turns and fast creatures"],
	],
	"Colour grading": [
		["look", "Look", 0, 4, 1, [], ""],
		["grade", "Look strength", 0.0, 1.0, .05, [], ""],
		["exposure", "Exposure", .5, 2.0, .05, [], ""],
		["contrast", "Contrast", .7, 1.4, .01, [], ""],
		["saturation", "Saturation", 0.0, 1.6, .02, [], ""],
		["warmth", "Warmth", -1.0, 1.0, .05, [], ""],
		["tint", "Tint", -1.0, 1.0, .05, [], ""],
	],
}
const GRADE := {"look": 1.0, "grade": 1.0, "exposure": 1.0, "contrast": 1.0, "saturation": 1.0, "warmth": 0.0, "tint": 0.0}
signal changed
var tool := false        # scripts neither read nor write the player's options

func _ready() -> void:
	v.merge(GRADE); preset(v.quality, false)
	for a: String in KEYS:
		InputMap.add_action(a)
		var e := InputEventKey.new()
		e.physical_keycode = KEYS[a]
		InputMap.action_add_event(a, e)
	for m: Array in [["attack", MOUSE_BUTTON_LEFT], ["aim", MOUSE_BUTTON_RIGHT]]:
		InputMap.add_action(m[0])
		var e := InputEventMouseButton.new()
		e.button_index = m[1]
		InputMap.action_add_event(m[0], e)
	for b in ["Music", "Sfx"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shot") or a.begins_with("--test"): tool = true
	var c := ConfigFile.new()
	if not tool and c.load(PATH) == OK:
		preset(c.get_value("s", "quality", v.quality), false)   # an older file has no graphics keys
		for k: String in v:
			v[k] = c.get_value("s", k, v[k])
	# scripts can try any option: --set=quality:2,vol:0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			for p in a.substr(6).split(","):
				var kv := p.split(":")
				if kv[0] == "quality": preset(int(kv[1]), false)
				elif v.has(kv[0]): v[kv[0]] = float(kv[1]) if v[kv[0]] is float else type_convert(kv[1], typeof(v[kv[0]]))
	apply()

func set_v(k: String, val: Variant) -> void:
	v[k] = val
	if _is_gfx(k): changed.emit()
	else: apply()
	save()

## Low, medium or high. Colour grading is taste, not speed, so it is left alone.
func preset(q: int, write := true) -> void:
	v.quality = q
	for s: String in GFX:
		for g: Array in GFX[s]:
			if g[5]: v[g[0]] = g[5][q]
	if write: apply(); save()

func _is_gfx(k: String) -> bool:
	for s: String in GFX:
		for g: Array in GFX[s]: if g[0] == k: return true
	return false

func save() -> void:
	if tool: return
	var c := ConfigFile.new()
	for q: String in v:
		c.set_value("s", q, v[q])
	c.save(PATH)

func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(v.master))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(v.music))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(v.sfx))
	if not Game.arg_tool and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if v.scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = v.scale
	changed.emit()

func key(a: String) -> String:
	return OS.get_keycode_string(KEYS[a]) if a in KEYS else {"attack": "LMB", "aim": "RMB"}[a]
