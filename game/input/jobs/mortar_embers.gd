extends HandJob
## Anything that grew goes down into the raked embers beside the fire: aim at them and press. It lies there with its palest side down;
## take it and lay it down again, and the next side burns. See mortar/cinders.gd

const HIGH := 0.16

var _busy := false
var _t := 0.0
var _to := Transform3D()


func title() -> String:
	return "embers"


func _cinders() -> Cinders:
	return f.cook.kitchen.get_node_or_null("Mortars/Cinders") as Cinders


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or _cinders() == null or not Cinders.burns(held) or f.cook.kitchen.get_node_or_null("Fire") == null:
		_busy = false
		return null
	if _busy:
		return held
	if hit.is_empty() or not Cinders.over(hit.position) or not f._near(hit.position):
		return null
	return held


func begin(_on: Item, at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_t = 0.0
	var h := f.hand()
	_to = _cinders().place_for(h.held as Food, at, f.cook.yaw)
	var arm := f._arm(_to.origin + Vector3.UP * HIGH, h.side)
	f.cook.kitchen.shift(h, h.held.use_grip(h.side, h.use, _to.basis.inverse() * arm), 0.25)


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held
	if it.global_position.distance_to(t.origin) < 0.012 and _t > 0.45 or _t > 1.4:
		_busy = false
		_put.call_deferred(it)
	return t


func _put(it: Food) -> void:
	if not is_instance_valid(it) or f.hand().held != it:
		return
	f.cook.kitchen.release(f.hand())
	_cinders().lay(it, _to)
	Sfx.buzz(18)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var t := _to
	t.origin.y += HIGH * smoothstep(0.45, 0.20, _t)
	return t


func work_at() -> Vector3:
	return _to.origin + Vector3.UP * 0.05


func near() -> float:
	return 0.80
