extends Node
## What one hears in the village besides its people: the brook, thin water beside the street, the bread oven, washing in the wind, ladles that knock against each other,
## the wood of the bridge. Only what is near is played. Real recordings, see sound/SOURCES.md.

const RUNS := {"brook": ["village_brook", 0.85, 1.9, 22.0], "trickle": ["village_trickle", 0.42, 1.0, 11.0], "oven": ["oven_fire", 0.55, 1.2, 13.0]}      # goes on and on: which sound, how loud, how far it carries, and from where on nobody hears it
const NOW_AND_THEN := {"washing": ["washing", 5.0, 0.34, 12.0], "ladles": ["ladles", 9.0, 0.30, 12.0], "timber": ["timber", 14.0, 0.26, 10.0]}      # single ones: which sound, every how many seconds, how loud, how near one has to be

var _wait := {}


func _ready() -> void:
	name = "Sounds"
	Sfx.learn("res://village/sound/")


## the nearest place where this is heard. Water runs along a line, so between two places of it too
static func nearest(what: String, ears: Vector3) -> Vector3:
	var best := Vector3.INF
	var all: Array = VillageLand.info().heard.get(what, [])
	var line := what == "brook"
	for i in all.size():
		var p := Vector3(all[i][0], all[i][1], all[i][2])
		if line and i:
			p = Geometry3D.get_closest_point_to_segment(ears, Vector3(all[i - 1][0], all[i - 1][1], all[i - 1][2]), p)
		if ears.distance_squared_to(p) < ears.distance_squared_to(best):
			best = p
	return best


func _process(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.x < 20.0:          # in the camp nobody hears any of it
		return
	var ears := eye.global_position
	for what: String in RUNS:
		var r: Array = RUNS[what]
		var at := nearest(what, ears)
		if ears.distance_to(at) < r[3]:
			Sfx.hold("village_" + what, r[0], at, r[1], r[2])
	for what: String in NOW_AND_THEN:
		var n: Array = NOW_AND_THEN[what]
		_wait[what] = _wait.get(what, randf() * n[1]) - dt
		if _wait[what] > 0.0:
			continue
		_wait[what] = randf_range(0.4, 1.7) * n[1]
		var at := nearest(what, ears)
		if ears.distance_to(at) < n[3]:
			Sfx.play(n[0], at, n[2] * randf_range(0.5, 1.0))
