extends HandJob
## A click on the crock with the sauce gives you its ladle, and it comes up full. You never lift the whole crock by mistake: that goes only while its ladle is somewhere else.

var _l: Item
var _due := false


func title() -> String:
	return "take"


func motion() -> String:
	return "click"


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item or hit.collider.id != Pizzas.CROCK:
		return null
	var p := f.cook.kitchen.get_node_or_null("Pizzas") as Pizzas
	_l = p.in_crock() if p else null
	return _l


func spare(held: Item) -> bool:
	return not held.card.has("two")


func begin(_on: Item, _at: Vector3) -> void:
	_due = true
	_take.call_deferred(_l)


func _take(it: Variant) -> void:
	_due = false
	if is_instance_valid(it) and it.holders.is_empty() and f.hand().held == null:
		f._spot = it.global_transform * (it.card.solid[1].to as Vector3)         # by its handle, not by where you pointed
		f._start_take(it)


func work_at() -> Vector3:
	return _l.global_position if is_instance_valid(_l) else f.hand().aim.origin


func frame(_dt: float, _drag: Vector2) -> Transform3D:
	return f.hand().aim


func lost() -> bool:
	return not is_instance_valid(_l)


func busy() -> bool:
	return _due
