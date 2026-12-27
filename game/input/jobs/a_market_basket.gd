extends HandJob
## In a shop with the basket at your side: press on the tray, and the whole basket stands on it. What is in it is weighed as it is.

var _g: Gather
var _s: Stall
var _on: Trug
var _to := Transform3D()
var _t := 0.0
var _done := false


func title() -> String:
	return "put"


func glass() -> String:
	return "look"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or hit.collider is Item:
		return null
	var k := f.cook.kitchen
	var m := k.get_node_or_null("Market") as Market
	_g = k.get_node_or_null("Gather")
	_on = _g.trug_of(k.me()) if _g and m else null
	if _on == null or _on.things.is_empty():
		return null
	_s = m.stall_of(hit)
	return _on if _s and not _s.to_pay(hit) and _s.empty_tray() else null


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_done = false
	_to = Transform3D(Basis(Vector3.UP, f.cook.yaw + 0.35), _s.table.spot_on())


func work_at() -> Vector3:
	return _to.origin + Vector3.UP * 0.12


func near() -> float:
	return 0.70


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	f.hand().mood = "fist"
	if not _done:
		_done = true
		_g.act("lay", [_on.id, _to, false])
	return _on.global_transform * _on.easy_grip(1.0, Vector3(0, Trug.HANDLE, 0), _on.global_basis.inverse() * f._arm(_on.global_position, 1.0))


func busy() -> bool:
	return _t < 0.36
