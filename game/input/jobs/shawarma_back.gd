extends HandJob
## The roll of shawarma that had to make room for a whole animal: point at it with an empty hand and press. The hand goes under it, and it goes back
## on its bar, if nothing else hangs there.

const DOWN := 0.24               # seconds until the hand has it

var _w: Shawarma
var _seat: Shawarma.Seat
var _at := Vector3.ZERO
var _t := 0.0
var _went := false


func title() -> String:
	return "lift"


func lights() -> bool:
	return false


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty():
		return null
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	var s := _w.resting(hit.collider) if _w else null
	if s == null or not s.on.is_free() or not f._near(hit.position):
		return null
	_seat = s
	return s.on.wheel


## the spit's wheel may be far from the bench: only the roll has to be near
func walks() -> bool:
	return true


func begin(_on: Item, at: Vector3) -> void:
	_at = at
	_t = 0.0
	_went = false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	h.reach_to = null
	var down := smoothstep(0.0, DOWN, _t)
	h.mood = "reach"
	h.push = 0.4 * down
	if _t > DOWN + 0.05 and not _went:
		_went = true
		_w.put_back()
	var arm := f._arm(_at, h.side)
	var z := (Vector3(arm.x, 0.0, arm.z).normalized() + Vector3.UP * 0.55).normalized()
	var y := (Vector3.UP - z * z.y).normalized()
	var b := Basis(y.cross(z), y, z)
	return Transform3D(b, _at + Vector3.UP * (lerpf(0.12, 0.012, down) + 0.10 * smoothstep(DOWN, DOWN + 0.25, _t)) - b * Hand.PALM)


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.62


func busy() -> bool:
	return _t < DOWN + 0.25


func end(_moved: float, _seconds: float) -> void:
	f.hand().mood = "rest"
	f.hand().push = 0.0
