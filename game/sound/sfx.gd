extends Node
## Little sounds: things sound like what they are made of. Only cuts of real CC0 recordings may go into assets/sound.
## There are none yet, so the game is silent; a missing file is simply not played.

const STUFF := ["wood", "clay", "copper", "iron", "stone", "soft", "nut"]
var on := true
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0
var _kept := {}


func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 2.2
		p.max_distance = 14.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_players.append(p)


## sounds live inside the small picture's world, where the ears are
func move_in(world: Node) -> void:
	for p in _players:
		if p.get_parent():
			p.get_parent().remove_child(p)
		world.add_child(p)


func play(what: String, at: Vector3, loud := 1.0, pitch := 1.0) -> void:
	if not on or _players[0].get_parent() == null:
		return
	if not _kept.has(what):
		var path := "res://assets/sound/%s.wav" % what
		_kept[what] = load(path) if ResourceLoader.exists(path) else null
	if _kept[what] == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _kept[what]
	p.position = at
	p.volume_db = linear_to_db(clampf(loud, 0.02, 1.4))
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.play()


func hit(a: String, b: String, at: Vector3, loud: float, mass: float) -> void:
	play(a + "_" + str(randi() % 3), at, loud, clampf(1.18 - mass * 0.10, 0.8, 1.2))
	if b != a and b != "soft" and a != "soft":
		play(b + "_" + str(randi() % 3), at, loud * 0.45)


func buzz(ms: int) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, 0.35)
