extends HandJob
## Laying the cloth over a dough, or over the trough. It opens out as it sinks. One click is enough.

const DOWN := 0.42               # seconds until it is let go of

var _on: Item
var _t := 0.0
var _laid := false


func title() -> String:
	return "lay over"      # not "cover": that one is a lid on its pot, see FlatHands._hold_out


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Cloth or hit.is_empty() or not hit.collider is Item:
		return null
	var it: Item = hit.collider
	var bakery := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	if bakery == null or it.holders:
		return null
	if it is Dough and it.lies() and not it.taken():
		return bakery.trough_under(it) if bakery.trough_under(it) else it
	if it is ShapedDough and it.lies():
		return it
	return it if bakery.takes(it) and it.is_vessel() else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_laid = false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if not is_instance_valid(_on):
		return h.aim
	var top := (f.cook.kitchen.rim_of(_on) if _on.is_vessel() else _on.global_position.y + ((_on as Dough).tall if _on is Dough else (_on as ShapedDough).tall()))
	if _t > DOWN and not _laid:
		_laid = true
		var bakery := f.cook.kitchen.get_node("Bakery") as Bakery
		var cloth := h.held as Cloth
		if cloth:
			f.cook.kitchen.release(h)
			bakery.cover(cloth, _on)
	var high := lerpf(0.16, 0.03, smoothstep(0.05, DOWN, _t)) if not _laid else 0.03 + 0.10 * smoothstep(DOWN, DOWN + 0.3, _t)
	var at := Vector3(_on.global_position.x, top + high, _on.global_position.z)
	if _laid:
		return Transform3D(h.aim.basis, Vector3(at.x, at.y + 0.05, at.z))
	return Transform3D(f._turned(at, true), at)


func work_at() -> Vector3:
	return _on.global_position + Vector3.UP * 0.05 if is_instance_valid(_on) else f._spot


func near() -> float:
	return 0.55


func busy() -> bool:
	return _t < DOWN + 0.25
