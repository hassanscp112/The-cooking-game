extends "res://input/jobs/sprinkle.gd"
## The same strewing, but over the open bread in your other hand: pickles, onion, salt. See shawarma/topping.gd


func fits(_held: Item, _hit: Dictionary) -> Item:
	return null


func into(held: Item, v: Item, _ever: bool) -> bool:
	if not v is Flatbread or held == null:
		return false
	var k := f.cook.kitchen
	var w := k.get_node_or_null("Shawarma") as Shawarma
	return w != null and w.topping.bread_of(v) != null and not Strew.of(k, held).is_empty()


func begin(on: Item, _at: Vector3) -> void:
	super(on, Topping.before_you(f))
	_room = 0.045


func above() -> float:
	return 0.060


func work_at() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else super()


func near() -> float:
	return 0.36


func help() -> Item:
	return null
