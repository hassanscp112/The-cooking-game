extends HandJob
## A handful more on to a heap of shaved meat that lies there already: they become one.

var _to: Shavings
var _w: Shawarma
var _t := 0.0
var _busy := false


func title() -> String:
	return "put"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Shavings or hit.is_empty():
		_busy = false
		return null
	if _busy and is_instance_valid(_to):
		return held
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	if _w == null or not hit.collider is Shavings or not hit.collider.holders.is_empty() or hit.collider.grams() + held.grams() > Shavings.MOST:
		return null
	_to = hit.collider
	return held


func begin(_on: Item, _at: Vector3) -> void:
	_busy = true
	_t = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return Transform3D(_to.global_basis, _to.global_transform * Vector3(0, _to.pile.highest() + 0.015, 0))


func hover(dt: float) -> Variant:
	if not _busy or not is_instance_valid(_to):
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held as Shavings
	if _t > 1.0 or it.global_position.distance_to(t.origin) < 0.025 and _t > 0.15:
		_busy = false
		_w.join.call_deferred(it, _to)
	return t


func work_at() -> Vector3:
	return _to.global_position if is_instance_valid(_to) else f.cook.head + Vector3.DOWN


func near() -> float:
	return 0.7
