class_name Floater
extends Node3D
## Something that floats: it rides on the waves, leans with them, is a little late because it weighs something, and drifts to and fro with the water as real things do.
##   var b := Floater.new(sea, 6.4, 1.9); b.still = Vector2(4, -8); b.yaw = 1.0        its own nodes look along +x
##   b.going = 2.5                metres a second ahead; b.turning = 0.2
## Everything about it stands in the sea's own places; it must be a child of the same node as the sea.

const TRAIL := 14
var sea: OpenSea
var long := 6.0
var wide := 2.0
var still := Vector2.ZERO                                    # where it would lie in still water
var yaw := 0.0
var going := 0.0
var turning := 0.0
var sinks := 0.0                                             # how deep it lies
var hull := Transform3D.IDENTITY                             # from a hull's -1..1, 0..1, -1..1 to its own metres (sheet.gdshaderinc, dry)
var trail: Array[Vector4] = []                               # x, z, when, how fast
var stiff := 3.2                                             # how fast it answers to the water, 1 / s. A log 5, a big ship 0.8
var _y := 0.0
var _level := 0.0
var _vy := 0.0
var _lean := Vector2.ZERO                                    # nose up, right side down (radians)
var _vl := Vector2.ZERO
var _set := false


func _init(on: OpenSea, l: float, w: float) -> void:
	sea = on
	long = l
	wide = w


func _process(dt: float) -> void:
	yaw += turning * dt
	var ahead := Vector2(cos(yaw), -sin(yaw))
	still += ahead * going * dt
	still += sea.waves.wind_to() * sea.waves.now.wind * 0.012 * dt       # everything drifts a little before the wind
	ride(dt)
	var now := sea.waves.clock
	var stern := still - ahead * long * 0.42
	if absf(going) > 0.3 and (trail.is_empty() or now - trail[-1].z > 0.9 or trail.size() < 2):
		trail.append(Vector4(stern.x, stern.y, now, absf(going)))
	elif trail and absf(going) > 0.3:
		trail[-1] = Vector4(stern.x, stern.y, now if trail.size() < 2 else trail[-1].z, absf(going))
	while trail.size() > TRAIL or trail and now - trail[0].z > 16.0:
		trail.pop_front()


func ride(dt: float) -> void:
	var w := sea.waves
	var a := Vector2(cos(yaw), -sin(yaw))
	var r := Vector2(sin(yaw), cos(yaw))
	var least := long * 0.7                                  # shorter waves only slap against it
	var bow := w.carried(still + a * long * 0.36, 0.0, least)
	var back := w.carried(still - a * long * 0.36, 0.0, least)
	var left := w.carried(still - r * wide * 0.7, 0.0, least)
	var right := w.carried(still + r * wide * 0.7, 0.0, least)
	var mid := (bow + back + left + right) * 0.25
	_level = mid.y
	var lean := Vector2(atan2(bow.y - back.y, long * 0.72), atan2(right.y - left.y, wide * 1.4))
	if not _set or dt <= 0.0:
		_set = true
		_y = mid.y
		_lean = lean
	else:
		dt = minf(dt, 0.05)
		_vy += ((mid.y - _y) * stiff * stiff * 4.0 - _vy * stiff * 2.6) * dt
		_y += _vy * dt
		_vl += ((lean - _lean) * stiff * stiff * 2.4 - _vl * stiff * 1.7) * dt
		_lean += _vl * dt
		_y = clampf(_y, mid.y - 0.22, mid.y + 0.9)             # it may be thrown up a little, but it is not washed over
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _lean.x) * Basis(Vector3.RIGHT, -_lean.y)
	transform = Transform3D(b, Vector3(still.x + mid.x, _y - sinks, still.y + mid.z))


## how deep it lies in the water just now: more when it has fallen into it
func wet() -> float:
	return clampf(wide * 0.17 + (_level - _y) * 0.8, 0.0, wide * 0.4)
