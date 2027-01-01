extends HandJob
## An empty hand at a pile of food. With a bun on top it is done: a click anywhere takes all of it. Before that you take what you point at,
## and everything that lies on it comes along. Hold a moment, and a finished one comes apart the same way. A bun with nothing in it just opens.
## From the iron all of it comes at once too: meat with its cheese on it. And cheese that has melted sticks to what it lies on.

const HOLDS := 0.40

const SOFT := 0.25

var _want: Item
var _lid := false                # a finished one
var _all: Item                   # what a click takes
var _pile: Item
var _t := 0.0
var _done := true


func title() -> String:
	return "take"


func _towers() -> Towers:
	var b := f.cook.kitchen.get_node_or_null("Burger") as Burgers
	return b.towers if b else null


func says() -> String:
	return "Burger" if _lid else ""


func meant_one() -> Item:
	return _want if is_instance_valid(_want) else null


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item or _towers() == null:
		return null
	if f.working():
		return _pile
	var it := hit.collider as Item
	var base := _towers().base_of(it)
	if base == null or base.holders or base == it:
		return null
	var layers: Array[Tower.Layer] = _towers().all[base.id].layers
	if layers.size() == 1 and base.kind == "bun_bottom":
		return null
	_lid = _towers().lid_of(base) != 0
	_want = _sticks(it, base, layers)
	if not _lid and base.inside == null and _want == it:
		return null
	_all = base if _lid or base.inside else _want
	_pile = base
	return base


## cheese that has run down over something comes along with that
func _sticks(it: Item, base: Item, layers: Array[Tower.Layer]) -> Item:
	var b := f.cook.kitchen.get_node_or_null("Burger") as Burgers
	while b.melts.has(it.id) and b.melts[it.id].much > SOFT:
		var i := layers.find_custom(func(l: Tower.Layer) -> bool: return l.id == it.id)
		if i < 0:
			break
		var j := layers[i].on[0] if layers[i].on else -1        # -1: the lowest piece
		it = f.cook.kitchen.thing(layers[j].id) if j >= 0 else base
		if it == null:
			return base
	return it


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_done = false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return f.hand().aim


func work_at() -> Vector3:
	return _pile.global_position if is_instance_valid(_pile) else f.hand().aim.origin


func near() -> float:
	return 0.6


func grabs() -> Item:
	var it := _want if _t > HOLDS else _all
	return it if is_instance_valid(it) else null
