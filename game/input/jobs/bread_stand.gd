extends HandJob
## Dough on a stick needs no hand all the time: press beside the camp fire, and its thick end goes into the ground there, its tip leaning over the heat.

const HIGH := 0.10

var _at := Transform3D()
var _busy := false
var _t := 0.0


func _sticks() -> Sticks:
	var b := f.cook.kitchen.get_node_or_null("Bakery") as Bakery
	return b.sticks if b else null


func title() -> String:
	return "stand"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is BreadStick or held.bare() or _sticks() == null:
		_busy = false
		return null
	if _busy:
		return held
	if hit.is_empty() or hit.position.y > 0.35:
		return null
	var far := Vector2(hit.position.x - Clearing.FIRE.x, hit.position.z - Clearing.FIRE.z).length()
	if far < 0.52 or far > 1.25 or not f._near(hit.position):
		return null
	var at: Variant = _sticks().place_by_fire(hit.position)
	if at == null:
		return null
	_at = at
	return held


func begin(_on: Item, _p: Vector3) -> void:
	if not _busy:
		_busy = true
		_t = 0.0


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held as BreadStick
	if it.global_position.distance_to(t.origin) < 0.012 and _t > 0.5 or _t > 1.5:
		_busy = false
		_put.call_deferred(it)
	return t


func _put(it: BreadStick) -> void:
	if not is_instance_valid(it) or f.hand().held != it:
		return
	f.cook.kitchen.release(f.hand())
	_sticks().plant(it, _at)
	Sfx.play("soft", it.global_transform * Vector3(0, 0, BreadStick.BUTT), 0.6, 0.8)
	Sfx.buzz(15)


## first over its place, then down along itself into the ground
func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return _at.translated(-_at.basis.z * HIGH * smoothstep(0.52, 0.26, _t))


func work_at() -> Vector3:
	return _at * Vector3(0, 0, -0.1)


func near() -> float:
	return 0.75


func low() -> float:
	return 0.35
