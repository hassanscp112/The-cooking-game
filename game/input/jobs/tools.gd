extends HandJob
## One click changes the tool: aim at another one with a tool in your hand, and yours goes back to its place while you take that one.
## A click on the rest puts it back. With an empty hand a click anywhere on the rest takes the tool that lies nearest.
## Aim at a food that yours is wrong for, a sheep's leg with the kitchen knife: the right one lights up, and a click changes them. So a
## wrong tool never does harm, and nobody has to know beforehand which one is for what.
## Never while something is being cut, and never with food on the blade.

var _to: Item                    # the one to take next, or null
var _on := false
var _soon := false
var _far := false


func title() -> String:
	return "take"


func _rest() -> ToolRest:
	return f.cook.kitchen.get_node_or_null("Tools") as ToolRest


func fits(held: Item, hit: Dictionary) -> Item:
	var rest := _rest()
	if rest == null or hit.is_empty() or held and (not ToolRest.belongs(held) or held.cargo):
		return null
	var it := hit.collider as Item
	_far = false
	if held == null:
		if hit.collider != rest.body or rest.edge(hit.position):
			return null
		var near: Item = null
		for o in f.cook.kitchen.items:
			if ToolRest.belongs(o) and o.shelved and (near == null or absf(o.global_position.x - hit.position.x) < absf(near.global_position.x - hit.position.x)):
				near = o
		return near
	if ToolRest.belongs(it) and it != held and it.holders.is_empty() and it.inside == null and (it.kind != held.kind or it.shelved):
		return it
	if hit.collider == rest.body:
		return held
	var food := it as Food
	if food and food.holders.is_empty() and food.inside == null and (held.kind != "knife" or ToolRest.right_for(food) != "knife"):
		var right := rest.tool_of(ToolRest.right_for(food), hit.position)
		if right and right != held and right.holders.is_empty() and right.inside == null:
			_far = not f._near(right.global_position)
			return held if _far else right                       # out of reach: at least the click does nothing silly
	return null


func begin(on: Item, _at: Vector3) -> void:
	var held := f.hand().held
	_to = null if held and held.kind == on.kind else on        # the rest itself, or another one of the same: yours just goes back
	_on = not _far


func frame(_dt: float, _drag: Vector2) -> Transform3D:
	var held := f.hand().held
	var now := held.global_transform if held else f.hand().aim
	if _on:
		_on = false
		_soon = true
		_swap.call_deferred()                                     # after this frame: the hand is on no other way then and starts softly
	return now


func _swap() -> void:
	_soon = false
	if f.hand().held:
		_rest().put_back(f, _to)
	elif is_instance_valid(_to):
		f._start_take(_to)


func work_at() -> Vector3:
	return ToolRest.stand.origin + Vector3.UP * 0.05


func near() -> float:
	return 0.95


## the hands have taken over: they put it down and take the other one by themselves
func busy() -> bool:
	return _soon or f.state != f.WORK
