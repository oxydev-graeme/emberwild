extends Node
## Sound playback: pooled one-shots, looping ambience and music cross-fades.
var cache := {}
var pool3d: Array[AudioStreamPlayer3D] = []
var pool: Array[AudioStreamPlayer] = []
var loops := {}
var music: Array[AudioStreamPlayer] = []
var cur := 0
var track := ""

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in 24:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Sfx"; p.max_distance = 160.0; p.unit_size = 9.0
		add_child(p); pool3d.append(p)
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"; add_child(p); pool.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"; p.volume_db = -60.0; add_child(p); music.append(p)

func stream(n: String) -> AudioStream:
	if not cache.has(n):
		var s: AudioStream = null
		for e in [".wav", ".ogg"]:
			if ResourceLoader.exists("res://audio/" + n + e):
				s = load("res://audio/" + n + e)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		if s == null:
			push_warning("no sound " + n)
		cache[n] = s
	return cache[n]

func play(n: String, vol := 0.0, pitch := 1.0, vary := .06) -> void:
	for p in pool:
		if not p.playing:
			p.stream = stream(n); p.volume_db = vol; p.pitch_scale = pitch * randf_range(1 - vary, 1 + vary)
			p.play()
			return

func at(n: String, pos: Vector3, vol := 0.0, pitch := 1.0, vary := .08) -> void:
	for p in pool3d:
		if not p.playing:
			p.global_position = pos
			p.stream = stream(n); p.volume_db = vol; p.pitch_scale = pitch * randf_range(1 - vary, 1 + vary)
			p.play()
			return

## Looping ambience with a target level 0..1. Call every frame.
func amb(n: String, level: float, dt: float) -> void:
	if not loops.has(n):
		if level < .01: return
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"; p.stream = stream(n); p.volume_db = -60.0
		add_child(p); loops[n] = p
	var q: AudioStreamPlayer = loops[n]
	var l := move_toward(db_to_linear(q.volume_db), level, dt * .6)
	q.volume_db = linear_to_db(maxf(l, .001))
	if l < .004 and q.playing: q.stop()
	elif l >= .004 and not q.playing: q.play()

func set_music(n: String) -> void:
	if n == track: return
	track = n
	cur = 1 - cur
	if n != "":
		music[cur].stream = stream(n); music[cur].play()

func _process(dt: float) -> void:
	for i in 2:
		var tgt := 1.0 if i == cur and track != "" else 0.0
		var l := move_toward(db_to_linear(music[i].volume_db), tgt, dt * (.5 if track == "music_fight" else .28))
		music[i].volume_db = linear_to_db(maxf(l, .001))
		if l < .003 and tgt == 0.0 and music[i].playing: music[i].stop()
