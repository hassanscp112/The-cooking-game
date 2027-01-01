extends HandJob
## An empty hand on the coins: one swipe, and they are in the jar, with all others that lay on the way.

const FIRST := 0.13              # seconds until the hand is down
const FAR := 1.90                # they lie at the foot of the slips, a bit farther away than the bowls
const ROOM := 0.18               # so far the hand stays away from the slips, or it would go through them
const PUSH := 0.30               # and so long it pushes

var _e: Evening
var _id := -1
var _from := Vector3.ZERO        # beyond the heap, seen from the jar
var _to := Vector3.ZERO
var _way := 0.0
var _t := 0.0
var _gone := -1.0                # when it began to push
var _let := false


func title() -> String:
	return "coins"


func fits_place(held: Item, hit: Dictionary) -> bool:
	if held or hit.is_empty() or hit.collider is Item:
		return false
	_e = f.cook.kitchen.get_node_or_null("Evening") as Evening
	if _e == null or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > FAR:
		return false
	_id = _e.purse.near(hit.position)
	return _id >= 0 and _e.purse.by(hit.position)


func begin(_on: Item, at: Vector3) -> void:
	_e = f.cook.kitchen.get_node_or_null("Evening") as Evening
	_id = _e.purse.near(at)
	var p: Vector3 = _e.purse.heaps[_id][0] if _id >= 0 else at
	var d := _e.purse.at - p
	d.y = 0.0
	var far := d.length()
	d = d.normalized()
	_from = p - d * 0.075
	_to = p + d * minf(0.30, maxf(0.05, far - 0.17))
	if absf(p.z - Evening.SLIP_Z) < 0.3 and f.cook.place.y < p.z:
		_from.z = minf(_from.z, Evening.SLIP_Z - ROOM)
	_way = 0.0
	_t = 0.0
	_gone = -1.0
	_let = false


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_way += drag.length()
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.0
	h.push = 0.4
	if _gone < 0.0 and _t > FIRST and (_way > 0.03 or _let or _t > 0.30):
		_gone = _t
		_e.sweep(_id)
	var k := smoothstep(0.0, 1.0, (_t - _gone) / PUSH) if _gone >= 0.0 else 0.0
	var p := _from.lerp(_to, k)
	var z := f.cook.facing().z
	z = Vector3(z.x, 0, z.z).normalized()
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), p + Vector3.UP * (0.034 + 0.05 * (1.0 - smoothstep(0.0, FIRST, _t)) + 0.04 * k * k))


func work_at() -> Vector3:
	return _from.lerp(_to, 0.5)


func near() -> float:
	return 0.75


func end(_moved: float, _seconds: float) -> void:
	_let = true
	f.hand().push = 0.0


func busy() -> bool:
	if _gone >= 0.0 and _t > _gone + PUSH or _t > 0.9:
		f.hand().push = 0.0
		f.hand().mood = "rest"
		return false
	return true
