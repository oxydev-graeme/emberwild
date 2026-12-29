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
signal changed

func _ready() -> void:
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
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in v:
			v[k] = c.get_value("s", k, v[k])
	apply()

func set_v(k: String, val: Variant) -> void:
	v[k] = val
	apply()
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
