extends HandJob
## What belongs to the spit goes back there: point at its stones, or at the stumps, and press. The long knife lies on the wall in front, the raw
## slices on their stump. With the knife in your hand any of the other things there means the same: first the knife goes back.

var _w: Shawarma
var _to := Transform3D()
var _t := 0.0
var _busy := false


func title() -> String:
	return "put"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or hit.is_empty():
		_busy = false
		return null
	if _busy:
		return held
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	if _w == null or not (_w.is_mine(held) or held is Slices) or not _w.beside(hit.collider) or _w.seat_of(hit.collider):
		return null
	var to: Variant = _w.home_of(held, hit.position)
	return held if to != null and (held is Slices or _reaches(to.origin)) else null


## from the far side of a spit an arm would go right through it: there the knife is put down where you point, like anything else
func _reaches(to: Vector3) -> bool:
	var from := f.cook.shoulder(f.hand().side)
	return f.cook.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + Vector3.UP * 0.12, 1)).is_empty()


func begin(on: Item, at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_t = 0.0
	var to: Variant = _w.home_of(on, at)
	_to = to if to != null else on.home
	if on is Slices:                                         # round as they are, they come down as you hold them
		_to.basis = f._turned(_to.origin, true)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return Transform3D(_to.basis, _to.origin + Vector3.UP * (0.004 + 0.10 * smoothstep(0.30, 0.0, _t)))


## the press may be over sooner than the hand is there
func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held
	if _t > 1.2 or it.global_position.distance_to(t.origin) < 0.015 and _t > 0.25:
		_busy = false
		_w.laid.call_deferred(it, f.hand())
	return t


func work_at() -> Vector3:
	return _to.origin + Vector3.UP * 0.1


func near() -> float:
	return 0.8
