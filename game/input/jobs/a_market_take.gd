extends HandJob
## In a shop with the basket at your side: press on something on the shelf, and it hops in there. Without a basket the hand simply takes it.

var _g: Gather
var _on: Item
var _t := 0.0
var _over := false


func title() -> String:
	return "take"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item:
		return null
	var k := f.cook.kitchen
	var m := k.get_node_or_null("Market") as Market
	if m == null or m.shelf_of(hit.collider) == null:
		return null
	_g = k.get_node_or_null("Gather")
	var t := _g.trug_of(k.me()) if _g else null
	return hit.collider if t and Trug.likes(hit.collider, k) and t.room(hit.collider.kind) else null


func begin(on: Item, _at: Vector3) -> void:
	_on = on
	_t = 0.0
	_over = false


func work_at() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else f.cook.head + f.cook.gaze() * Vector3.FORWARD


func near() -> float:
	return 0.75


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if _over or not is_instance_valid(_on):
		_over = true
		h.mood = "rest"
		return f.cook.global_frame() * f._r.x
	var at := _on.global_position + Vector3.UP * 0.02
	var there := Transform3D(f.cook.facing() * Basis(Vector3.RIGHT, -0.7), at) * Transform3D(Basis(), Vector3(0, 0.035, 0.06))
	h.mood = "steady"
	if h.aim.origin.distance_to(there.origin) < 0.06 or _t > 0.4:
		h.mood = "fist"
		var t := _g.trug_of(f.cook.kitchen.me())
		if t and _on.shelved:
			_g.act("put_in", [t.id, _on.id])
			Sfx.buzz(12)
		_over = true
	return there


func busy() -> bool:
	return not _over and _t < 0.8
