extends Node
## Little sounds: things sound like what they are made of. Only cuts of real CC0 recordings are in assets/sound (tools/sound/cut.py, SOURCES.md there).
## Sfx.play("chop", place)            once; takes one of chop_0, chop_1, ... and never the same twice in a row
## Sfx.hold(key, "pour", place, 0.8)  call it every frame while something goes on; it swells and fades by itself
## A missing file is simply not played.

const STUFF := ["wood", "clay", "copper", "iron", "stone", "soft", "nut", "wicker", "lid"]
const DIR := "res://assets/sound/"
const AROUND := ["fire", "wind", "stream", "village_brook"]      # what the forest does by itself: a volume of its own
const LIFT := 8.0                # the files are quieter than the game wants them at arm's length
var on := true
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _kept := {}                  # name -> its takes
var _learned := {}
var _last := {}
var _going := {}                 # key -> {p, want, now, fresh}
var _world: Node


func _ready() -> void:
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "Around")
	Settings.hear(func(_what: String) -> void:
		AudioServer.set_bus_volume_db(0, Settings.loud(Settings.now.sound))
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Around"), Settings.loud(Settings.now.forest)))
	for i in 14:
		_players.append(_player())
	_keep(DIR)                                               # all of them now, so that none makes the picture stop later
	for part in Plugs.all():
		if part.get("sounds"):
			_keep(part.sounds)


## the sounds in one more folder, later
func learn(dir: String) -> void:
	if not _learned.has(dir):
		_keep(dir)


func _keep(dir: String) -> void:
	_learned[dir] = true
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".ogg"):
			var cut := f.get_basename().rsplit("_", true, 1)
			var what := cut[0] if cut.size() == 2 and cut[1].is_valid_int() else f.get_basename()
			if not _kept.has(what):
				_kept[what] = []
			_kept[what].append(load(dir + f))


func _player() -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.unit_size = 1.6
	p.max_distance = 16.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	return p


## sounds live inside the small picture's world, where the ears are
func move_in(world: Node) -> void:
	_world = world
	for p in _players:
		if p.get_parent():
			p.get_parent().remove_child(p)
		world.add_child(p)
	_going.clear()


func play(what: String, at: Vector3, loud := 1.0, pitch := 1.0) -> void:
	if not on or _world == null or loud < 0.02:
		return
	var takes: Array = _kept.get(what, [])
	if takes.is_empty():
		return
	var n := randi() % takes.size()
	if n == _last.get(what, -1):
		n = (n + 1) % takes.size()
	_last[what] = n
	for i in _players.size():                                # one that is silent by now, before the oldest is cut short
		if not _players[(_next + i) % _players.size()].playing:
			_next = (_next + i) % _players.size()
			break
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = takes[n]
	p.position = at
	p.volume_db = linear_to_db(clampf(loud, 0.02, 1.4)) + LIFT
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()


func hit(a: String, b: String, at: Vector3, loud: float, mass: float) -> void:
	play(a, at, loud, clampf(1.18 - mass * 0.10, 0.8, 1.2))
	if b != a and b != "soft" and a != "soft":
		play(b, at, loud * 0.45)


## something that goes on: a fire, a pour, a pot on the boil
func hold(key: String, what: String, at: Vector3, loud := 1.0, reach := 1.6) -> void:
	if not on or _world == null:
		return
	var g: Dictionary = _going.get(key, {})
	if g.is_empty():
		var takes: Array = _kept.get(what, [])
		if takes.is_empty():
			return
		var s: AudioStreamOggVorbis = takes[0].duplicate()
		s.loop = true
		var p := _player()
		p.unit_size = reach
		p.max_distance = reach * 14.0
		p.stream = s
		if what in AROUND:
			p.bus = "Around"
		p.volume_db = -60.0
		_world.add_child(p)
		p.position = at
		p.play(randf() * s.get_length())
		g = {p = p, want = 0.0, now = 0.0, fresh = 0}
		_going[key] = g
	g.want = loud
	g.fresh = 3
	g.p.position = at


func _process(dt: float) -> void:
	for key: String in _going.keys():
		var g: Dictionary = _going[key]
		g.fresh -= 1
		if g.fresh < 0 or not on:
			g.want = 0.0
		g.now = lerpf(g.now, g.want, 1.0 - exp(-9.0 * dt))
		if g.now < 0.004 and g.want == 0.0:
			g.p.queue_free()
			_going.erase(key)
		else:
			g.p.volume_db = linear_to_db(maxf(g.now, 0.001)) + LIFT


func buzz(ms: int) -> void:
	if PadInput.on:
		PadInput.buzz(ms)
	elif OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, 0.35)
