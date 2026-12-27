extends HandJob
## An empty hand on the manqal: hold and swipe along the grips, and every skewer the hand passes turns over. Hold still, and only this
## one does. A click takes it.

const RESTS := 0.75              # seconds until the same one turns again, so there and back is one turn
const WAITS := 0.42
const MOUSE := 1.15              # metres for a movement as wide as the picture is high
const FINGER := 0.72             # under a finger the hand keeps up with it

var _m: Manqal
var _x := 0.0
var _from := 0.0
var _v := 0.0
var _want := 0.0
var _slot := -1
var _t := 0.0
var _went := 0.0
var _take: Item


func title() -> String:
	return "turn"


func fits(held: Item, hit: Dictionary) -> Item:
	if held:
		return null
	_m = f.cook.kitchen.get_node_or_null("Manqal")
	if _m == null:                                           # an empty cart has none yet
		return null
	var p := _m.spot(hit)
	if p == Vector3.INF or _m.side(hit) or hit.collider is Item and not hit.collider is Skewer:
		return null
	var best := -1
	for i in Manqal.PLACES:
		if _m.slots[i].id >= 0 and absf(Manqal.slot_x(i) - p.x) < (0.075 if best < 0 else absf(Manqal.slot_x(best) - p.x)):
			best = i
	return f.cook.kitchen.thing(_m.slots[best].id) if best >= 0 else null


func begin(on: Item, _at: Vector3) -> void:
	_slot = _m.slot_of(on.id)
	_x = Manqal.slot_x(_slot)
	_from = _x
	_want = _x
	_v = 0.0
	_t = 0.0
	_went = 0.0
	_take = null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var right := f.cook.camera.global_basis.x.dot(_m.global_basis.x)
	_want = clampf(_want + drag.x * right * (FINGER if f.by_finger else MOUSE), -Manqal.HALF.x, Manqal.HALF.x)
	var was := _x
	var e := Glide.ease_to(_x, _v, _want, 0.14, dt)
	_x = e.x
	_v = e.y
	_went += absf(_x - was)
	var which := 0
	if _went > 0.022:
		for i in Manqal.PLACES:
			var at := Manqal.slot_x(i)
			if (at - was) * (at - _x) <= 0.0 or absf(at - _x) < 0.012 or i == _slot:
				which |= _over(i)
		_slot = -1
	elif _t > WAITS and _slot >= 0:
		which = _over(_slot)
		_slot = -1
	if which:
		_m.turn(which, -signf(_v) if absf(_v) > 0.02 else 1.0)
		Sfx.buzz(16)
	# the hand lies on the grips, a little askew, and rolls with them
	var b := f.cook.facing() * Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -0.18) * Basis(Vector3.BACK, clampf(_v * 0.45, -0.5, 0.5))
	return Transform3D(b, _m.to_global(Vector3(_x, Manqal.RIM + 0.031, Manqal.GRIP - 0.052)))


func _over(i: int) -> int:
	if _m.slots[i].id < 0 or _m.slots[i].again > 0.0:
		return 0
	_m.slots[i].again = RESTS
	return 1 << i


func work_at() -> Vector3:
	return _m.to_global(Vector3(lerpf(_from, _x, 0.45), 0.16, -0.08))


func near() -> float:
	return 0.62


func end(moved: float, seconds: float) -> void:
	_take = f.cook.kitchen.thing(_m.slots[_slot].id) if _slot >= 0 and moved < 0.03 and seconds < 0.30 and _m.slots[_slot].id >= 0 else null


func grabs() -> Item:
	return _take
