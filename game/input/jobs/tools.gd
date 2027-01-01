extends HandJob
## One click changes the tool: aim at another one with a tool in your hand, and yours goes back to its place while you take that one.
## A click on the rest puts it back. With an empty hand a click anywhere on the rest takes the tool that lies nearest.
## At the empty place of one that is missing, it takes none: there the word under the dot says where that is, see ease/missing.gd.
## Nobody has to aim at the rest to get rid of a knife: a click on a bare table, on the ground or on nothing at all sends it home too, if
## the rest is in reach. And a click on a pot or anything else that needs both hands puts the knife away first and then takes that.
## Aim at a food that yours is wrong for, a sheep's leg with the kitchen knife: the right one lights up, and a click changes them. So a
## wrong tool never does harm, and nobody has to know beforehand which one is for what.
## Never while something is being cut, and never with food on the blade.

var _to: Item                    # the one to take next, or null
var _on := false
var _soon := false
var _far := false
var seeks: Item                  # the one whose empty place this is
var _to_take := true             # there is something to take, not only something to put away


func title() -> String:
	return "" if seeks else "take" if _to_take else "put"


func _rest() -> ToolRest:
	return f.cook.kitchen.get_node_or_null("Tools") as ToolRest


## how far this tool lies from there, across its rest
func _off(o: Item, hit: Dictionary) -> float:
	var q: Vector3 = hit.collider.global_transform.affine_inverse() * o.global_position
	return absf(q.x - (hit.collider.global_transform.affine_inverse() * (hit.position as Vector3)).x) + (0.0 if absf(q.x) < ToolRest.WIDE and absf(q.z) < 0.4 else 100.0)


func fits(held: Item, hit: Dictionary) -> Item:
	var rest := _rest()
	if rest == null or hit.is_empty() or held and (not ToolRest.belongs(held) or held.cargo):
		return null
	var it := hit.collider as Item
	_far = false
	_to_take = true
	seeks = null
	if held == null:
		if not rest.is_wood(hit.collider) or rest.edge(hit.position) or not f.by_finger and Missing.in_rest(rest, hit):      # an empty place: see fits_place
			return null
		var near: Item = null
		for o in f.cook.kitchen.items:
			if ToolRest.belongs(o) and o.shelved and (near == null or _off(o, hit) < _off(near, hit)):
				near = o
		return near
	if ToolRest.belongs(it) and it != held and it.holders.is_empty() and it.inside == null and (it.kind != held.kind or it.shelved):
		return it
	if rest.is_wood(hit.collider):
		_to_take = false
		return held
	if _goes_home(held):
		var other := it is Food and ToolRest.right_for(it) != held.kind      # that one needs another tool, not your hands
		if it and not other and it.card.has("two") and not it.card.has("hangs") and not it.card.has("fixed") and it.kind != "board" and f.second() == null \
				and it.holders.is_empty() and it.inside == null and f._near(it.global_position):
			_far = Time.get_ticks_msec() - ToolRest.gave < 1500      # you have only just put your slices in there: one click too many
			return held if _far else it
		if it and it.kind == "board" and f._near(hit.position) or it == null and _bare(held, hit):
			_to_take = false
			return held
	var food := it as Food
	if food and food.holders.is_empty() and food.inside == null and (held.kind != "knife" or ToolRest.right_for(food) != "knife"):
		var right := rest.tool_of(ToolRest.right_for(food), hit.position)
		if right and right != held and right.holders.is_empty() and right.inside == null:
			_far = not f._near(right.global_position)
			return held if _far else right                       # out of reach: at least the click does nothing silly
	return null


## the one you hold and mean, and its place is in reach
func _goes_home(held: Item) -> bool:
	return held != null and ToolRest.belongs(held) and held.cargo.is_empty() and held == f.hand().held and f._near(ToolRest.home_of(held).origin)


## a piece of table or ground with nothing on it, and nothing your other hand could do there
func _bare(held: Item, hit: Dictionary) -> bool:
	if not f._near(hit.position) or (hit.normal as Vector3).y < 0.5 or hit.collider.has_method("gives") or f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) > 0.0:
		return false
	if f.one_free():
		var small := f._find_small()
		if small and f._could_take(small):
			return false
	return not f.one_free() or not f.jobs.any(func(j: HandJob) -> bool: return j != self and j.spare(held) and (j.fits(null, hit) != null or j.fits_place(null, hit)))


## on nothing, on the ground or beyond reach: it goes home, it never flies
func fits_place(held: Item, hit: Dictionary) -> bool:
	seeks = null
	if held == null and hit and _rest() and _rest().is_wood(hit.collider) and not _rest().edge(hit.position) and not f.by_finger:
		seeks = Missing.in_rest(_rest(), hit)                # you look for the one that belongs there: a click takes no other, and doesn't lift the whole rest
		return seeks != null
	if _rest() == null or not _goes_home(held) or f._friend(FlatHands.ARM):
		return false
	if hit and (hit.collider.has_method("gives") or hit.collider.has_method("pressed")):
		return false
	if hit and f._near(hit.position) and (hit.collider is Item or f.cook.kitchen.table_gap(Vector2(hit.position.x, hit.position.z)) <= 0.0):
		return false
	_far = false
	_to_take = false
	return true


func begin(on: Item, _at: Vector3) -> void:
	var held := f.hand().held
	_to = null if held and (on == null or held.kind == on.kind) else on        # the rest itself, or another one of the same: yours just goes back
	_on = not _far and seeks == null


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
	if is_instance_valid(seeks):
		return ToolRest.home_of(seeks).origin
	var held := f.hand().held
	return (ToolRest.home_of(held).origin if held and ToolRest.belongs(held) else ToolRest.home_of(_to).origin if is_instance_valid(_to) and ToolRest.belongs(_to) else ToolRest.stand.origin) + Vector3.UP * 0.05


func near() -> float:
	return f.cook.head.distance_to(work_at()) if seeks else 0.95      # nobody bends down to an empty place


## the hands have taken over: they put it down and take the other one by themselves
func busy() -> bool:
	return _soon                                              # only then: with a knife in the hand that could go home from here one may still throw it, or change hands
