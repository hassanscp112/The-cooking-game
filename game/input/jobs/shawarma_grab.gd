extends HandJob
## A handful of shaved meat out of the pan: point at it with an empty hand and press. The hand goes in, closes and comes out with it.

const IN := 0.20                 # seconds down
const SHUT := 0.13               # and until it has closed

var _w: Shawarma
var _seat: Shawarma.Seat
var _at := Vector3.ZERO
var _t := 0.0
var _got: Item


func title() -> String:
	return "take"


## with a plate in the other hand it goes straight onto that
func spare(held: Item) -> bool:
	return Plates.is_one(held)


## its pan is no thing of its own: the word under the dot would be the wheel's
func says() -> String:
	return "Put shawarma on the plate" if f.cook.hands.any(func(h: Hand) -> bool: return h.held != null and Plates.is_one(h.held)) else "Shawarma"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty():
		return null
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	var s := _w.pan_of(hit.collider) if _w else null
	if s == null or s.pile.grams < 12.0:
		return null
	_seat = s
	return s.on.wheel


func begin(_on: Item, at: Vector3) -> void:
	_at = _w.best_in(_seat, at)
	_t = 0.0
	_got = null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.reach_to = null
	var down := smoothstep(0.0, IN, _t)
	h.mood = "squeeze" if _t > IN * 0.6 else "reach"
	h.push = smoothstep(IN, IN + SHUT, _t)
	if _t > IN + SHUT and _got == null:
		_got = _w.scoop_up(_seat, _at)
		h.push = 1.0
	var arm := f._arm(_at, h.side)
	var z := Vector3(arm.x, 0.0, arm.z).normalized()
	z = (z + Vector3.UP * 0.55).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, _at + Vector3.UP * lerpf(0.13, 0.030, down) - b * Hand.PALM)


func work_at() -> Vector3:
	return _at + Vector3.UP * 0.05


func near() -> float:
	return 0.62


func low() -> float:
	return 0.42


func busy() -> bool:
	return _got == null and _t < 1.0


func end(_moved: float, _seconds: float) -> void:
	pass


func grabs() -> Item:
	f.hand().mood = "rest"
	f.hand().push = 0.0
	return _got
