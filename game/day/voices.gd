extends Node
## Who is heard in the forest at which hour: birds from first light to dusk, a raven now and then, crickets after sunset and once or
## twice in a night an owl. All of it far away and quiet; the fire and the food are what one hears. Real recordings, see tools/sound/cut.py.

## hour: how much, straight lines in between
const BIRDS := [[4.7, 0.0], [5.7, 1.0], [8.3, 0.9], [10.5, 0.4], [16.0, 0.35], [18.0, 0.6], [19.4, 0.0]]
const CRICKETS := [[3.6, 1.0], [5.3, 0.0], [18.4, 0.0], [20.4, 1.0]]
## single ones: sound, from and to which hour, how often a minute, how loud
const CALLS := {"bird": [5.2, 19.0, 7.0, 0.85], "raven": [7.0, 18.6, 0.4, 0.6], "owl": [20.6, 4.4, 0.6, 0.5]}
const AWAY := 6.5                                            # this far from the ears: it tells where, the loudness tells how far

var _wait := {}


static func _much(line: Array, h: float) -> float:
	var a: Array = line[-1]
	var from: float = a[0] - 24.0
	for b: Array in line:
		if h < b[0]:
			return lerpf(a[1], b[1], (h - from) / (b[0] - from))
		a = b
		from = a[0]
	return lerpf(a[1], line[0][1], (h - from) / (line[0][0] + 24.0 - from))


static func birds(h: float) -> float:
	return _much(BIRDS, h)


static func crickets(h: float) -> float:
	return _much(CRICKETS, h)


static func calls(what: String, h: float) -> bool:
	var c: Array = CALLS[what]
	return h >= c[0] and h < c[1] if c[0] < c[1] else h >= c[0] or h < c[1]


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var day: Day = get_parent()
	if cam == null or day.kitchen == null or day.kitchen.cooks.is_empty():
		return
	var ears := cam.global_position
	var h := Day.hour
	if birds(h) > 0.02:
		Sfx.hold("birds", "birds", ears + Vector3(-2.0, 2.5, -1.0), birds(h) * 1.5)
	if crickets(h) > 0.02:
		Sfx.hold("crickets", "crickets", ears + Vector3(1.5, -0.8, 2.0), crickets(h))
	for what: String in CALLS:
		if not calls(what, h):
			_wait.erase(what)
			continue
		var often: float = CALLS[what][2] * (birds(h) if what == "bird" else 1.0)
		if not _wait.has(what):
			_wait[what] = randf_range(0.2, 1.2) * 30.0 / maxf(often, 0.2)
		_wait[what] -= dt
		if _wait[what] <= 0.0:
			_wait[what] = randf_range(0.35, 1.65) * 60.0 / maxf(often, 0.2)
			var side := randf() * TAU
			Sfx.play(what, ears + Vector3(cos(side), randf_range(0.2, 0.6), sin(side)).normalized() * AWAY, CALLS[what][3] * randf_range(0.45, 1.0))
