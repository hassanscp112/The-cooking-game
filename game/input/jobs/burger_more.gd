extends HandJob
## A ball of raw meat in your hand, over the meat in the basin: press, and the hand goes in and comes out with more. Keep holding, and it goes on.

const DOWN := 0.17
const STAYS := 0.09
const UP := 0.22
const OVER := 0.115              # so high over the meat it waits

var _b: Basin
var _c := Vector2.ZERO
var _t := 0.0
var _took := false
var _over := true
var _ends := false


func _burgers() -> Burgers:
	return f.cook.kitchen.get_node_or_null("Burger") as Burgers


func title() -> String:
	return "more"


func fits(held: Item, hit: Dictionary) -> Item:
	if f.working():
		return _b
	if hit.is_empty() or not hit.collider is Basin or _burgers() == null or not _burgers().grows(held):
		return null
	var b: Basin = hit.collider
	if not b.holders.is_empty() or not b.over(hit.position):
		return null
	_b = b
	return b


func work_at() -> Vector3:
	return _b.global_position + Vector3.UP * 0.06 if is_instance_valid(_b) else f.hand().aim.origin


func near() -> float:
	return 0.42


func pace() -> float:
	return 0.05


func begin(_on: Item, at: Vector3) -> void:
	var q := _b.to_local(at)
	_c = Vector2(q.x, q.z).limit_length(0.07)
	_t = 0.0
	_took = false
	_over = false
	_ends = false


func _pose(high: float) -> Transform3D:
	var held := f.hand().held as Patty
	if held == null or not is_instance_valid(_b):
		return f.hand().aim
	var y := _b.mound.top(_c)
	var at := _b.global_transform * Vector3(_c.x, y, _c.y) + Vector3.UP * (high - held.high * 0.5)
	return Transform3D(f._turned(at, false), at)              # every ball lies in the hand in a way of its own: ask how, or the wrist turns with it


func hover(_dt: float) -> Variant:
	return _pose(OVER) if is_instance_valid(_b) and f.hand().held is Patty else null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var held := f.hand().held as Patty
	if held == null or not is_instance_valid(_b) or not _b.holders.is_empty():
		_over = true
		return f.hand().aim
	if _t > DOWN and not _took:
		_took = true
		_burgers().more(held, _b)
		Sfx.buzz(14)
	if _t > DOWN + STAYS + UP:
		if _ends or not _burgers().grows(held) or _b.mix.grams() < 1.0:
			_over = true
			return _pose(OVER)
		_t = 0.0
		_took = false
		_c = _c.rotated(1.3)
	var deep := smoothstep(0.0, DOWN, _t) * (1.0 - smoothstep(DOWN + STAYS, DOWN + STAYS + UP, _t))
	f.hand().push = deep * 0.5
	return _pose(lerpf(OVER, 0.004, deep))


func end(_m: float, _s: float) -> void:
	_ends = true
	f.hand().push = 0.0


func busy() -> bool:
	return not _over and _t < 1.0
