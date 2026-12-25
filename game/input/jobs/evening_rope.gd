extends HandJob
## A bundle that is paid: the knife goes through its rope, or an empty hand pulls the knot open.

const FIRST := 0.16
const PULL := 0.24

var _g: Gifts
var _slot := -1
var _knot := Vector3.ZERO
var _out := Vector3.FORWARD      # from the bundle towards you
var _t := 0.0
var _done := false


func title() -> String:
	return "cut"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held and held.kind != "knife" or hit.is_empty() or not f._near(hit.position):
		return false
	var e := f.cook.kitchen.get_node_or_null("Evening") as Evening
	_g = e.gifts if e else null
	var i := _g.at_hit(hit) if _g else -1
	if i < 0 or not _g.paid(i):
		return false
	_slot = i
	return true


func begin(_on: Item, at: Vector3) -> void:
	_t = 0.0
	_done = false
	_out = f.cook.head - at
	_out = Vector3(_out.x, 0, _out.z).normalized()
	_knot = at


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var k := smoothstep(0.0, 1.0, (_t - FIRST) / PULL)
	if not _done and k > 0.45:
		_done = true
		_g.cut(_slot)
	var p := _knot + _out * (0.05 + 0.20 * k) + Vector3.UP * (0.10 - 0.16 * k)
	var h := f.hand()
	if h.held:                                               # the edge down, the point ahead, drawn towards you
		var z := (_out + Vector3.UP * 0.35).normalized()
		var x := Vector3.UP.cross(z).normalized()
		return Transform3D(Basis(x, z.cross(x), z), p + _out * 0.14)
	h.mood = "press" if k < 0.1 else "rest"
	h.reach_to = null
	h.squeeze = 0.9
	var x2 := Vector3.UP.cross(_out).normalized()
	return Transform3D(Basis(x2, _out.cross(x2), _out), p)


func work_at() -> Vector3:
	return _knot


func near() -> float:
	return 0.75


func low() -> float:
	return 0.25


func busy() -> bool:
	if _t > FIRST + PULL + 0.05:
		if f.hand().held == null:
			f.hand().squeeze = 0.0
			f.hand().mood = "rest"
		return false
	return true
