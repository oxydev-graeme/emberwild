extends Node
## Time of day, seasons and weather. Everything visual reads its smoothed values.
const DAY_SECONDS := 1080.0
const SEASON_DAYS := 5
var hour := 7.5
var day := 1
var running := false
var speed := 1.0
var weather := "clear"
var weather_left := 4.0      # game hours
# smoothed
var cloud := 0.2
var rain := 0.0
var fog := 0.0
var wind := 0.3
var storm := 0.0
var snow_cover := 0.0
var wet := 0.0
var freeze := 0.0
var rng := RandomNumberGenerator.new()
const W := {
	"clear": [.15, 0.0, 0.0, .3, 0.0], "cloudy": [.7, 0.0, .1, .45, 0.0], "rain": [.95, .7, .25, .6, 0.0],
	"storm": [1.0, 1.0, .35, 1.0, 1.0], "fog": [.6, 0.0, 1.0, .1, 0.0],
}

func season() -> int:
	return ((day - 1) / SEASON_DAYS) % 4
func year() -> int:
	return (day - 1) / (SEASON_DAYS * 4) + 1
func season_day() -> int:
	return (day - 1) % SEASON_DAYS + 1
## Continuous year position 0..4 where 0.5 is mid spring.
func year_pos() -> float:
	return fposmod((day - 1 + hour / 24.0) / SEASON_DAYS, 4.0)
func peak(centre: float, width: float) -> float:
	var d := absf(year_pos() - centre)
	d = minf(d, 4.0 - d)
	return clampf(1.0 - (d - width * .5) / .35, 0.0, 1.0)
func daylen() -> float:
	return 13.0 + 3.0 * cos((year_pos() - 1.5) * PI / 2.0)
func sunrise() -> float:
	return 12.5 - daylen() * .5
func sunset() -> float:
	return 12.5 + daylen() * .5
## -1..1, above 0 means the sun is up.
func sun_height() -> float:
	var L := daylen()
	var h := hour - sunrise()
	if h >= 0.0 and h <= L:
		return sin(PI * h / L)
	var nh := fposmod(hour - sunset(), 24.0)
	return -sin(PI * nh / (24.0 - L))
func night() -> float:
	return smoothstep(.08, -.12, sun_height())
func is_night() -> bool:
	return sun_height() < -.05
func is_red_moon() -> bool:
	var d := day if hour > 12.0 else day - 1
	return d % 8 == 0 and d > 0 and is_night()
func season_temp() -> float:
	var k := [10.0, 14.0, 19.0, 24.0, 20.0, 13.0, 4.0, -3.0, 10.0]
	var y := year_pos() * 2.0
	return lerpf(k[int(y)], k[int(y) + 1], fmod(y, 1.0))
func hours_text() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60) / 10 * 10]

func reset() -> void:
	hour = 7.5; day = 1; weather = "clear"; weather_left = 10.0
	snow_cover = 0.0; wet = 0.0; freeze = 0.0
	snap_smooth()

func snap_smooth() -> void:
	var t: Array = W[weather]
	cloud = t[0]; rain = t[1]; fog = t[2]; wind = t[3]; storm = t[4]
	snow_cover = peak(3.45, .5); freeze = snow_cover
	push()

func advance(hours: float) -> void:
	var s := season()
	hour += hours
	weather_left -= hours
	while hour >= 24.0:
		hour -= 24.0
		day += 1
		Events.new_day.emit(day)
	if season() != s:
		Events.season_changed.emit(season())
	if weather_left <= 0.0:
		_next_weather()
	var k := clampf(hours * 1.6, 0.0, 1.0)
	var t: Array = W[weather]
	cloud = lerpf(cloud, t[0], k); rain = lerpf(rain, t[1], k); fog = lerpf(fog, t[2], k)
	wind = lerpf(wind, t[3], k); storm = lerpf(storm, t[4], k)
	snow_cover = move_toward(snow_cover, peak(3.45, .5), hours * .12)
	freeze = move_toward(freeze, peak(3.45, .45), hours * .1)
	wet = move_toward(wet, 1.0 if rain > .3 else 0.0, hours * (.8 if rain > .3 else .3))

func _next_weather() -> void:
	var bag: Array = [
		["clear", "clear", "cloudy", "rain", "rain", "fog"], ["clear", "clear", "clear", "clear", "cloudy", "storm"],
		["clear", "cloudy", "cloudy", "rain", "fog", "storm"], ["clear", "cloudy", "rain", "rain", "storm", "fog"],
	][season()]
	weather = bag[rng.randi() % bag.size()]
	weather_left = rng.randf_range(4.0, 11.0)

func _process(dt: float) -> void:
	if running:
		advance(dt * 24.0 / DAY_SECONDS * speed)
		push()

func push() -> void:
	var rs := RenderingServer
	rs.global_shader_parameter_set("g_snow", snow_cover)
	rs.global_shader_parameter_set("g_autumn", peak(2.6, .75))
	rs.global_shader_parameter_set("g_spring", peak(.5, .8))
	rs.global_shader_parameter_set("g_leaf", 1.0 - peak(3.4, .6) * .93)
	rs.global_shader_parameter_set("g_wet", wet)
	rs.global_shader_parameter_set("g_freeze", freeze)
	rs.global_shader_parameter_set("g_wind", wind)

func to_save() -> Dictionary:
	return {hour = hour, day = day, weather = weather, left = weather_left, snow = snow_cover, wet = wet, freeze = freeze}
func from_save(d: Dictionary) -> void:
	hour = d.hour; day = d.day; weather = d.weather; weather_left = d.left
	snap_smooth()
	snow_cover = d.snow; wet = d.wet; freeze = d.freeze
	push()
