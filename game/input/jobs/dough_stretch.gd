extends HandJob
## A sheet of dough on two fists: look away from the table, hold and go round. It whirls, flies out flat, and gets wider and thinner.
## Rolled out thin it goes further than with the pin alone, and round. One that was kneaded too little doesn't let itself be stretched far.

const LEAST := 0.055             # metres: smaller ones are lumps
const THICK := 0.022
const APART := 0.043             # each fist so far from the middle
const FAST := 11.0               # radians a second at most
const TELL := 0.12

var _d: Dough
var _side := 1.0                 # which way round
var _last := Vector2.ZERO
var _turned := 0.0
var _t := 0.0
var _tell := 0.0
var _round := 0.0
var _own := Transform3D()        # how it was held


func title() -> String:
	return "stretch"


func motion() -> String:
	return "round"


func alone(t: float) -> Vector2:
	return rounds(t, 0.35)


func fits_place(held: Item, hit: Dictionary) -> bool:
	var d := held as Dough
	if d == null or d.taken() or d.plies > 1.3 or d.tall > THICK or d.radius < LEAST or not d.bend.is_empty() or f.other().held:
		return false
	if hit and f._near(hit.position) or f._friend(FlatHands.ARM) != null:
		return false
	if f.by_finger:                                          # a finger anywhere else looks around
		var c := f.cook.camera
		return not c.is_position_behind(d.global_position) and c.unproject_position(d.global_position).distance_to(f.at) < 95.0
	return true


func begin(_nothing: Item, _at: Vector3) -> void:
	_d = f.hand().held
	_last = Vector2.ZERO
	_turned = 0.0
	_t = 0.0
	_tell = 0.0
	_round = 0.0
	_d.on_fists(APART)
	var h := f.hand()
	f.cook.kitchen.shift(h, _fist(h.side), 0.30)
	Sfx.play("flop", _d.global_position, 0.35, 1.1)


## the fist under it, in the sheet's own space: its back up, knuckles away from you
func _fist(side: float) -> Transform3D:
	var z := Vector3(side * 0.55, -0.35, 1.0).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	return Transform3D(Basis(y.cross(z), y, z), Vector3(side * APART, 0.0, 0.0) + z * 0.050 - y * 0.030)


func work_at() -> Vector3:
	return _pose().origin


func near() -> float:
	return 0.62


func _pose() -> Transform3D:
	var c := f.cook
	var b := c.facing() * Basis(Vector3.RIGHT, 0.42)
	var fast := absf(_d.whirl) / FAST if is_instance_valid(_d) else 0.0
	return Transform3D(b, c.head + c.facing() * Vector3(0.012 * sin(_round) * fast, -0.30 + 0.014 * cos(_round) * fast + 0.03 * fast, -0.52))


func frame(dt: float, drag: Vector2) -> Transform3D:
	if not is_instance_valid(_d) or f.hand().held != _d:
		return _pose()
	_t += dt
	var pace := drag.length() / maxf(dt, 0.001)
	if drag.length() > 0.0005:
		_turned = lerpf(_turned, _last.cross(drag.normalized()), 1.0 - exp(-8.0 * dt))
		if absf(_turned) > 0.02:
			_side = -signf(_turned)
		_last = drag.normalized()
	var want := _side * minf(pace * 9.0, FAST)
	if absf(want) > absf(_d.whirl) or want * _d.whirl < 0.0:
		_d.whirl = lerpf(_d.whirl, want, 1.0 - exp(-3.2 * dt))
	_round += _d.whirl * dt
	_tell += dt
	if _tell > TELL and _bakery():
		_tell = 0.0
		_bakery().tell(_d, "whirl", [snappedf(_d.whirl / 12.0, 0.01), APART])
	return _pose()


func _bakery() -> Bakery:
	return f.cook.kitchen.get_node_or_null("Bakery") as Bakery


## the other fist
func left(_dt: float) -> Variant:
	if not is_instance_valid(_d):
		return null
	var o := f.other()
	o.mood = "fist"
	o.reach_to = null
	o.push = 0.0
	return _d.global_transform * _fist(o.side)


func pace() -> float:
	return 0.20


func end(_moved: float, _seconds: float) -> void:
	if is_instance_valid(_d):
		_d.off_fists()
		if _bakery():
			_bakery().tell(_d, "whirl", [snappedf(_d.whirl / 12.0, 0.01), 0.0])
			_bakery().done(_d)
	f._on_top = true                                         # and the hand has it by its edge again
