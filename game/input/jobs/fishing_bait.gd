extends HandJob
## Food over the bait bowl by the jetty: hold it there, let go, and it is bait. Of dough the bowl only takes a pinch.

var _bowl: BaitBowl
var _t := 0.0


func title() -> String:
	return "bait"


func fits(held: Item, hit: Dictionary) -> Item:
	var part := f.cook.kitchen.get_node_or_null("Fishing") as Fishing
	if held == null or hit.is_empty() or part == null or part.bowl == null or held is Catch or not Fishing.is_food(held) or not held.cargo.is_empty():
		return null
	_bowl = part.bowl
	return _bowl if _bowl.holders.is_empty() and hit.position.distance_to(_bowl.global_position) < 0.34 else null


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held
	var p := _bowl.global_position + Vector3.UP * (0.13 + it.wide() * 0.5)
	return Transform3D(f._turned(p, true), p)


func work_at() -> Vector3:
	return _bowl.global_position + Vector3.UP * 0.05 if is_instance_valid(_bowl) else f._spot


func near() -> float:
	return 0.75


func end(_moved: float, _seconds: float) -> void:
	pass


## the hand gets there first, also after a very short click
func busy() -> bool:
	var h := f.hand()
	if h.held == null or not is_instance_valid(_bowl):
		return false
	if _t < 0.35:
		return true
	var part := f.cook.kitchen.get_node("Fishing") as Fishing
	if h.held is Dough or h.held.card.has("two"):
		part.tell("bait", [_bowl.id, Fishing.sort_of(f.cook.kitchen, h.held), BaitBowl.MOST, part.colour_of(h.held)])
	else:
		f.cook.kitchen.release(h)
	return false
