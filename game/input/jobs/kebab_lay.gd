extends HandJob
## A skewer in your hand over the manqal: press, and it drops into the notch you point at. Hold and move to choose another one.

const MOUSE := 0.9               # metres for a movement as wide as the picture is high
const FINGER := 0.76             # under a finger the hand keeps up with it
const TURNS := 0.32              # seconds

var _m: Manqal
var _x := 0.0
var _from := 0.0
var _slot := -1
var _down := false
var _t := 0.0
var _at := Vector3.ZERO


func title() -> String:
	return "lay"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Skewer:
		return null
	_m = f.cook.kitchen.get_node_or_null("Manqal")            # a cart that only has soup so far has none
	if _m == null:
		return null
	var p := _m.spot(hit)
	_at = p
	return held if p != Vector3.INF and _m.free_slot(p.x) >= 0 else null


## between the others, but right at the grip of one your other hand takes that one
func before(it: Item) -> bool:
	return _m != null and _m.slot_of(it.id) >= 0 and _at.z > Manqal.GRIP + 0.06


func begin(_on: Item, at: Vector3) -> void:
	_x = _m.to_local(at).x
	_from = _x
	_slot = _m.free_slot(_x)
	_down = false
	_t = 0.0
	if _slot >= 0:
		f._turns_in_hand(f.hand(), _hold(f.hand(), _m.place_of(_slot, _roll(f.hand().held))), TURNS)


## How the hand has the iron when it lies like this: it turns in the fist right away, and not over the fire. From behind, its handle comes to the far side
## and its blade towards you: then the thumb is at the handle's end, or the wrist would be bent double
func _hold(h: Hand, t: Transform3D) -> Transform3D:
	var arm := f._arm(t.origin, h.side)
	var inv := t.basis.inverse()
	if t.basis.z.dot(Vector3(arm.x, 0, arm.z).normalized()) > -0.5:
		return h.held.easy_grip(h.side, h.use.origin, inv * arm, t)
	return Grips.thumbed(h.held.card, h.use, h.side, inv * arm, inv * Vector3.UP, -1.0)[0]


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if not _down:
		var right := f.cook.camera.global_basis.x.dot(_m.global_basis.x)
		_x = clampf(_x + drag.x * right * (FINGER if f.by_finger else MOUSE), -Manqal.HALF.x, Manqal.HALF.x)
		var s := _m.free_slot(_x)
		if s >= 0 and s != _slot:
			_slot = s
			Sfx.buzz(8)
	var h := f.hand().held
	if h == null or _slot < 0:
		return Transform3D(Basis(), f.cook.head)
	var t := _m.place_of(_slot, _roll(h))
	if not _down:
		t.origin.y += 0.07
	return t


## the side that is up stays up
func _roll(it: Item) -> float:
	return 0.0 if it.global_basis.y.y >= 0.0 else PI


func work_at() -> Vector3:
	return _m.to_global(Vector3(lerpf(_from, Manqal.slot_x(_slot), 0.6), 0.14, -0.05))


func near() -> float:
	return 0.66


func end(_moved: float, _seconds: float) -> void:
	_down = true
	_t = 0.0


func busy() -> bool:
	var it := f.hand().held
	if it == null or _slot < 0:
		return false
	if _t < 0.6 and it.global_position.distance_to(_m.place_of(_slot).origin) > 0.012:
		return true
	_m.lay(it, _slot, _roll(it))
	f.cook.kitchen.release(f.hand())
	Sfx.play("iron", it.global_position, 0.30, 1.25)
	return false

