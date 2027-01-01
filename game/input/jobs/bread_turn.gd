extends HandJob
## Turning a bread over on hot iron, with an empty hand: take it by the edge, bring that over to where you move, and it falls on to its
## other side. Let go too early and it falls back. A click takes the bread off.

const LONG := 3.0                # a movement as high as the picture is so many times all the way
const GOES := 0.30               # let go beyond this and it goes on by itself
const TELL := 0.08

var _b: Flatbread
var _way := Vector2.ZERO         # which way it goes over, in the bread's own space
var _pull := Vector2.ZERO
var _want := 0.0
var _p := 0.0
var _v := 0.0
var _t := 0.0
var _tell := 0.0
var _take := false
var _over := false


func title() -> String:
	return "turn over"


func motion() -> String:
	return "up"


func alone(_t: float) -> Vector2:
	return Vector2(0, -0.22)


func _breads() -> Breads:
	return f.cook.kitchen.get_node_or_null("Bakery/Breads")


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Flatbread or _breads() == null:
		return null
	var b: Flatbread = hit.collider
	if not _breads().on_fire(b) or not b.filling.is_empty() or not f.cook.kitchen.riders(b).is_empty() or b.turning > 0.0 and b != _b:
		return null
	return b


func begin(on: Item, _at: Vector3) -> void:
	_b = on
	_way = Vector2.ZERO
	_pull = Vector2.ZERO
	_want = 0.0
	_p = 0.0
	_v = 0.0
	_t = 0.0
	_tell = 0.0
	_take = false
	_over = false
	f.cook.kitchen.claim(_b)


func near() -> float:
	return 0.46


func work_at() -> Vector3:
	return _b.global_position if is_instance_valid(_b) else f._spot


func frame(dt: float, drag: Vector2) -> Transform3D:
	var h := f.hand()
	h.push = 0.0
	h.reach_to = null
	if not is_instance_valid(_b) or _b.holders or _b.how != "flat":
		h.mood = "rest"
		_over = true
		return h.aim
	_t += dt
	_pull += drag
	if _way == Vector2.ZERO and _pull.length() > 0.012:
		var to := _b.global_basis.inverse() * (f.cook.facing() * Vector3(_pull.x, 0, _pull.y))
		_way = Vector2(to.x, to.z).normalized()
		drag = _pull
		Sfx.play("dough_pull", _b.global_position, 0.25, 1.3)
	h.mood = "steady"
	if _way == Vector2.ZERO:
		return _pose(_b.global_transform * Vector3(0, 0.03, 0) + f.cook.facing().z * _b.reach(_near()) * 0.9)
	if _over:                                                # the hand goes along until it is over
		_p = _b.turning
	else:
		var there := f.cook.facing().inverse() * (_b.global_basis * Vector3(_way.x, 0, _way.y))
		_want = clampf(_want + drag.dot(Vector2(there.x, there.z).normalized()) * LONG, 0.0, 0.78)
		var e := Glide.ease_to(_p, _v, _want, 0.08, dt)
		_p = e.x
		_v = e.y
		_b.blows = 0.0
		_b.turn_by(_way, _p)
		_tell += dt
		if _tell > TELL:
			_tell = 0.0
			_breads().tell_turn(_b, _way, _p, 0)
	return _pose(_b.global_transform * _b.over_it(Vector3(-_way.x, 0, -_way.y) * _b.reach(-_way) * 0.94).origin)


func _near() -> Vector2:
	var to := _b.global_basis.inverse() * f.cook.facing().z
	return Vector2(to.x, to.z).normalized()


## two fingers at its edge, the back of the hand up and towards you
func _pose(p: Vector3) -> Transform3D:
	var arm := f._arm(p, 1.0)
	var z := (Vector3(arm.x, 0, arm.z).normalized() + f.cook.facing().x * 0.2).normalized()
	var y := (Vector3.UP + z * 0.55).normalized()
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), p + z * 0.056 + y * 0.022)


func end(moved: float, seconds: float) -> void:
	_over = true
	if not is_instance_valid(_b) or _b.holders:
		return
	if _way == Vector2.ZERO or seconds < 0.22 and moved < 0.03:
		_take = seconds < 0.5
		if _b.turning > 0.0:
			_breads().tell_turn(_b, _way, 0.0, -1)
		return
	var goes := _want > GOES or _want > 0.12 and _v > 0.9
	_breads().tell_turn(_b, _way, _p, 1 if goes else -1)
	if goes:
		Sfx.play("whoosh", _b.global_position, 0.25, 0.9)
		Sfx.buzz(10)


func busy() -> bool:
	return not _take and is_instance_valid(_b) and _b.turning > 0.45


func grabs() -> Item:
	return _b if _take and is_instance_valid(_b) else null
