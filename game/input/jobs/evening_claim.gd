extends HandJob
## Who cooks what: a click at a slip that still waits, and your own sign is on it, so that two friends don't cook the same meal. Once more, and it
## is off again. With a tool in the hand too; food in the hand goes to whoever wrote the slip, as ever.

const THERE := 0.13              # seconds until the finger is at the paper
const LONG := 0.30
const ARM := 0.62

var _e: Evening
var _n := -1
var _at := Vector3.ZERO
var _far := 1.0
var _t := 0.0
var _said := false


func title() -> String:
	return "claim"


func lights() -> bool:
	return false


func fits_place(held: Item, hit: Dictionary) -> bool:
	_e = f.cook.kitchen.get_node_or_null("Evening") as Evening
	if _e == null or not _e.on or held and (held.card.has("two") or held.card.has("left")):
		return false
	_n = _e.papers.pointed()
	if _n < 0 or not _e.waits(_n) or hit and hit.collider is Item and f._near(hit.position):      # a bowl stands before it: that one is meant
		return false
	if hit and held == null and _e.purse.near(hit.position) >= 0 and _e.purse.by(hit.position):      # or the coins at its foot
		return false
	var g := _e.guests()
	return held == null or not held is Food and (g == null or not g._good(held))


func says() -> String:
	var who := _e.cook_of(_n) if _e else 0
	return "Cook this" if who == 0 else "Give it back" if who == f.cook.kitchen.me() else "Cook it instead"


func motion() -> String:
	return "click"


func begin(_on: Item, _place: Vector3) -> void:
	_t = 0.0
	_said = false
	_at = _e.papers.at(_n) + Vector3.UP * 0.05
	_far = f.cook.head.distance_to(_at)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _t >= THERE and not _said:
		_said = true
		_e.claim(_n)
	var h := f.hand()
	var way := _at - f.cook.head
	if h.held:                                               # it nods towards it
		var has := f._in_hand(dt, h)
		has.origin += way.normalized() * 0.07
		return has
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	var z := -way.normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), f.cook.head + way.limit_length(ARM) + z * 0.06)


func pace() -> float:
	return 0.14


func in_passing() -> bool:
	return true


func work_at() -> Vector3:
	return _at


## the head stays where it is
func near() -> float:
	return _far


func busy() -> bool:
	if _t < LONG:
		return true
	if f.hand().held == null:
		f.hand().mood = "rest"
	return false
