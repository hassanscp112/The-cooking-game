extends "res://input/jobs/sprinkle.gd"
## Shaking flour over the table, where dough is to be rolled out. Over a dough or anything else it is the usual strewing.


func title() -> String:
	return "dust"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.card.get("dry", "") is not String or held.card.get("dry", "") != "flour" or hit.is_empty() or hit.collider is Item:
		return null
	var bakery := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	return held if bakery and bakery.on_board(hit.position) else null


func begin(_on_what: Item, at: Vector3) -> void:
	_t = 0.0
	_tip = Vector2.ZERO
	_off = Vector2.ZERO
	_off_now = Vector2.ZERO
	_off_v = Vector2.ZERO
	_row = null
	_done = false
	_start = at
	_place = at
	_room = 0.45
