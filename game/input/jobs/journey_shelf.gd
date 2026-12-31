extends EasyJob
## The shelf that comes with the cloth roof: with it in both hands look at the cart and hold the button. You hang it up beside the board where one cuts, and
## there is room for six more crates. See journey/roof.gd

const UP := 0.60                 # seconds until it is over its place,
const DOWN := 0.92               # and down

var _j: Journey
var _s := 0.0
var _from := Transform3D()
var _put := false


func word() -> String:
	return "Hang up the shelf"


func _journey() -> Journey:
	return f.cook.kitchen.get_node("Journey") as Journey


func part() -> float:
	return float(_journey().shelved())


func laden(held: Item, hit: Dictionary) -> bool:
	return held is RoofPart and not held.hoop() and not hit.is_empty() and _journey().roof_gap(held, hit.position) == JourneyRoof.SHELF


func spot() -> Variant:
	return Vector2(JourneyRoof.RACK.x, OpenCart.PARKED.origin.z + OpenCart.HALF.y + 1.01)


func starts() -> void:
	_j = _journey()
	_s = 0.0
	_put = false


func works(dt: float) -> void:
	if _s <= 0.0:
		_from = f.hand().held.global_transform
	_s += dt
	_j.aim(JourneyRoof.SHELF, _s > UP)
	if _s >= DOWN + 0.06 and not _put:
		_put = true
		_j.put(f.hand().held.id, JourneyRoof.SHELF, 1.0)
	elif _s > DOWN + 2.0:
		_stop()


## first away from you, then up: its boards don't pass right before your eyes
func thing(_dt: float) -> Transform3D:
	if not on or _s <= 0.0:
		return f.hand().held.global_transform
	var to := JourneyRoof.place(JourneyRoof.SHELF)
	var a := smoothstep(0.08, UP, _s)
	var b := smoothstep(0.0, UP * 0.72, _s)
	var c := smoothstep(UP * 0.92, DOWN, _s)
	var o := _from.origin.lerp(to.origin, b)
	o.y = lerpf(lerpf(_from.origin.y, to.origin.y + 0.10, a), to.origin.y, c)
	o.z += 0.08 * a * (1.0 - c)
	return Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), smoothstep(0.0, UP, _s))), o)


func looks() -> Vector3:
	return JourneyRoof.place(JourneyRoof.SHELF).origin + Vector3(0, 0.10, 0.18)


func near() -> float:
	return 0.80


func pace() -> float:
	return 0.12
