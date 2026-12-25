extends HandJob
## The open carp goes down on the raked embers beside the fire, skin first: aim at them and press. Then its skin gets crisp.

const HIGH := 0.20

var _busy := false
var _t := 0.0
var _to := Transform3D()


func title() -> String:
	return "embers"


func _sea() -> Seafood:
	return f.cook.kitchen.get_node_or_null("Seafood") as Seafood


func fits(held: Item, hit: Dictionary) -> Item:
	var c := held as Carp
	if c == null or not c.opened() or c.cuts > 0 or c.root != c.id or _sea() == null or f.cook.kitchen.get_node_or_null("Fire") == null:
		_busy = false
		return null
	if _busy:
		return held
	if hit.is_empty() or _sea().lying or not f._near(hit.position):
		return null
	var p: Vector3 = hit.position
	if absf(p.x - Fire.PATCH.x) > Fire.HALF.x + 0.07 or absf(p.z - Fire.PATCH.z) > Fire.HALF.y + 0.07 or p.y > 0.4:
		return null
	return held


func begin(_on: Item, _at: Vector3) -> void:
	if _busy:
		return
	_busy = true
	_t = 0.0
	var z := f.hand().held.global_basis.z
	_to = Seafood.on_embers(PI * 0.5 if z.x > 0.0 else -PI * 0.5)


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held as Carp
	if _sea().lying:                                         # a friend was faster
		_busy = false
		return null
	if it.global_position.distance_to(t.origin) < 0.015 and _t > 0.62 or _t > 1.6:
		_busy = false
		_put.call_deferred(it)
	return t


func _put(it: Carp) -> void:
	if not is_instance_valid(it) or f.hand().held != it or _sea().lying:
		return
	f._let_go_left()
	f.cook.kitchen.release(f.hand())
	_sea().lay_on(it, _to.basis.get_euler().y)
	Sfx.buzz(20)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var t := _to
	t.origin.y += HIGH * smoothstep(0.60, 0.32, _t)
	return t


func work_at() -> Vector3:
	return _to.origin + Vector3.UP * 0.05


func near() -> float:
	return 0.80
