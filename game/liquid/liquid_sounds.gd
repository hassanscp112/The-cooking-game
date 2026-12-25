class_name LiquidSounds
extends Node3D
## Boiling, pouring, stirring and drops. All of it cut from CC0 recordings, see sound/SOURCES.md.
## A loop is kept going by asking for it every frame; when nobody asks any more it dies away.

const DIR := "res://liquid/sound/"
const SHOTS := {drip = 5, plop = 3, spill = 1, dip = 2}
const ELSEWHERE := {fry = "res://pan/sound/fry.ogg"}
var _loops := {}                 # "pour 6" -> [player, loudness wanted, seconds since it was asked for]
var _shots: Array[AudioStreamPlayer3D] = []
var _next := 0
var _kept := {}
var _last := {}


func _ready() -> void:
	for i in 6:
		_shots.append(_player())


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 1.6
	p.max_distance = 12.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(p)
	return p


func _sound(what: String, again: bool) -> AudioStream:
	if not _kept.has(what):
		var s: AudioStreamOggVorbis = load(ELSEWHERE.get(what, DIR + what + ".ogg"))
		s.loop = again
		_kept[what] = s
	return _kept[what]


func keep(what: String, id: int, at: Vector3, loud: float, pitch: float) -> void:
	var k := "%s %d" % [what, id]
	if not _loops.has(k):
		if not Sfx.on or loud < 0.03:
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
		l[3] = lerpf(l[3], want, 1.0 - exp(-dt * (9.0 if want > l[3] else 6.0)))
		l[0].volume_db = linear_to_db(maxf(l[3], 0.0008))
		if l[2] > 0.12 and l[3] < 0.004:
			l[0].queue_free()
			_loops.erase(k)


func shot(what: String, at: Vector3, loud: float, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec()
	if not Sfx.on or loud < 0.03 or now - int(_last.get(what, -999)) < 45:
		return
	_last[what] = now
	var p := _shots[_next]
	_next = (_next + 1) % _shots.size()
	p.stream = _sound("%s_%d" % [what, randi() % int(SHOTS[what])], false)
	p.position = at
	p.volume_db = linear_to_db(clampf(loud, 0.0, 1.2))
	p.pitch_scale = pitch * randf_range(0.92, 1.08)
	p.play()
