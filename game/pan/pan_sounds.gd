class_name PanSounds
extends Node3D
## Frying, spitting and scraping. All of it cut from CC0 recordings, see sound/SOURCES.md.
## A loop goes on as long as somebody asks for it every frame, and dies away when nobody does.

const DIR := "res://pan/sound/"
const SHOTS := {spit = 3, set = 1, crack = 3, plop = 2, squish = 3, press = 2, whoosh = 1}
var _loops := {}                 # "fry 21" -> [player, loudness wanted, seconds since somebody asked, loudness now]
var _shots: Array[AudioStreamPlayer3D] = []
var _next := 0
var _kept := {}
var _last := {}


func _ready() -> void:
	for i in 4:
		_shots.append(_player())


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 1.6
	p.max_distance = 14.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	return p


func _sound(what: String, again: bool) -> AudioStream:
	if not _kept.has(what):
		var path := DIR + what + ".ogg"
		var s: AudioStreamOggVorbis = load(path) if ResourceLoader.exists(path) else null
		if s:
			s.loop = again
		_kept[what] = s
	return _kept[what]


func keep(what: String, id: int, at: Vector3, loud: float, pitch := 1.0) -> void:
	var k := "%s %d" % [what, id]
	if not _loops.has(k):
		if not Sfx.on or loud < 0.02 or _sound(what, true) == null:
			return
		var p := _player()
		p.stream = _sound(what, true)
		p.volume_db = -60.0
		p.play(randf() * p.stream.get_length())
		_loops[k] = [p, 0.0, 0.0, 0.0]
	var l: Array = _loops[k]
	l[0].position = at
	l[0].pitch_scale = lerpf(l[0].pitch_scale, pitch, 0.2)
	l[1] = loud
	l[2] = 0.0


func frame(dt: float) -> void:
	for k: String in _loops.keys():
		var l: Array = _loops[k]
		l[2] += dt
		var want: float = l[1] if l[2] < 0.12 and Sfx.on else 0.0
		l[3] = lerpf(l[3], want, 1.0 - exp(-dt * (16.0 if want > l[3] else 9.0)))
		l[0].volume_db = linear_to_db(maxf(l[3], 0.0008))
		if l[2] > 0.12 and l[3] < 0.004:
			l[0].queue_free()
			_loops.erase(k)


func shot(what: String, at: Vector3, loud: float, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if not Sfx.on or loud < 0.03 or now - int(_last.get(what, -999)) < 160:
		return
	var s := _sound("%s_%d" % [what, randi() % int(SHOTS[what])], false)
	if s == null:
		return
	_last[what] = now
	var p := _shots[_next]
	_next = (_next + 1) % _shots.size()
	p.stream = s
	p.position = at
	p.volume_db = linear_to_db(clampf(loud, 0.0, 1.2))
	p.pitch_scale = pitch
	p.play()
