extends HandJob
## Noodles go into a pot or a bowl, from the hand or from the sticks: they are let down as you move down, and lie down in a nest.
## A short click does all of it.

const MOUSE := 0.55

var _v: Item                     # the pot or the bowl, or null: the table
var _at := Vector3.ZERO
var _t := 0.0
var _down := 0.0                 # 0..1
var _want := 0.0
var _down_v := 0.0
var _self := false
var _over := true
var _hangs := 0.2


func title() -> String:
	return "lower"


func motion() -> String:
	return "down"


func alone(_t: float) -> Vector2:
	return Vector2(0, 0.26)


func _what(held: Item) -> NoodleBundle:
	return held.load_() if held is NoodleSticks else held as NoodleBundle


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty() or _what(held) == null:
		return null
	var it := hit.collider as Item
	var v: Item = it if it and it.is_vessel() else f.cook.kitchen.vessel_at(hit.position, held)
	_at = hit.position
	if v and v != held:
		_v = v if v.round_part() > 0.055 else null
		return _v
	_v = null
	if held is NoodleSticks and it == null and (hit.normal as Vector3).y > 0.6 and f.cook.kitchen.table_gap(Vector2(_at.x, _at.z)) <= 0.0:
		return held
	return null


func _place(down: float) -> Transform3D:
	var c := _v.global_position if _v else _at
	var rim := f.cook.kitchen.rim_of(_v) if _v else _at.y
	var held := f.hand().held
	var high := rim + lerpf(_hangs + 0.05, 0.035, down)
	if held is NoodleSticks:
		return preload("res://input/jobs/noodle_lift.gd").hold(f, Vector3(c.x, high, c.z), 0.38)
	return Transform3D(f._turned(c, false), Vector3(c.x, high, c.z))


func hover(_dt: float) -> Variant:
	if _v == null or not is_instance_valid(_v):
		return null
	_hangs = 0.17 if f.hand().held is NoodleSticks else 0.20
	return _place(0.0)


func begin(on: Item, at: Vector3) -> void:
	_v = on if on != f.hand().held else null
	_at = at
	_hangs = 0.17 if f.hand().held is NoodleSticks else 0.20
	_t = 0.0
	_down = 0.0
	_down_v = 0.0
	_want = 0.0
	_self = false
	_over = false


func work_at() -> Vector3:
	return Vector3(_v.global_position.x, f.cook.kitchen.rim_of(_v), _v.global_position.z) if is_instance_valid(_v) else _at


func near() -> float:
	return 0.70


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var held := f.hand().held
	if held == null or _over:
		return f.hand().aim
	_want = clampf(_want + drag.y * MOUSE / _hangs, 0.0, 1.0)
	if _self:
		_want = minf(_want + dt * 2.2, 1.0)
	if _t < 0.24:
		return _place(0.0)
	var e := Glide.ease_to(_down, _down_v, _want, 0.24, dt)
	_down = e.x
	_down_v = e.y
	var to := _place(_down)
	if _down > 0.93:
		_let(held)
	return to


func _let(held: Item) -> void:
	_over = true
	var b := _what(held)
	if b == null:
		return
	var n := Noodles.at(f.cook.kitchen)
	if held is NoodleBundle:                                 # the hand is empty then, and stays there for a moment
		f._bare = true
	if is_instance_valid(_v):
		n.say("into", [b.id, _v.id])
	else:
		n.say("lay", [b.id, Transform3D(Basis(), Vector3(_at.x, _at.y + 0.004, _at.z))])


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return not _over
