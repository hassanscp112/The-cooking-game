extends HandJob
## An empty hand at a pile of food. With a bun on top it is done: a click anywhere takes all of it. Before that you take what you point at,
## and everything that lies on it comes along. Hold a moment, and a finished one comes apart the same way. A bun with nothing in it just opens.

const HOLDS := 0.40
const LIDS := ["bun_top", "loaf_1", "loaf_2", "loaf"]

var _want: Item
var _all: Item
var _t := 0.0
var _done := true


func title() -> String:
	return "take"


func _towers() -> Towers:
	var b := f.cook.kitchen.get_node_or_null("Burger") as Burgers
	return b.towers if b else null


func fits(held: Item, hit: Dictionary) -> Item:
	if held or hit.is_empty() or not hit.collider is Item or _towers() == null:
		return null
	if f.working():
		return _all
	var it := hit.collider as Item
	var base := _towers().base_of(it)
	if base == null or base.holders or base == it:
		return null
	var layers: Array[Tower.Layer] = _towers().all[base.id].layers
	if layers.size() == 1 and base.kind == "bun_bottom":
		return null
	var last := layers[-1]
	var top := f.cook.kitchen.thing(last.id)
	if top == null or not top.kind in LIDS:
		return null
	_want = it
	_all = base
	return base


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_done = false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return f.hand().aim


func work_at() -> Vector3:
	return _all.global_position if is_instance_valid(_all) else f.hand().aim.origin


func near() -> float:
	return 0.6


func grabs() -> Item:
	var it := _want if _t > HOLDS else _all
	return it if is_instance_valid(it) else null
