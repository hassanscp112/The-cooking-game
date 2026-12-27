extends HandJob
## A bundle in both arms: aim near its little flag and press, and it is set down where it belongs. Anywhere else on the ground it waits.

var _g: Gifts
var _spot := Transform3D()
var _busy := false
var _t := 0.0


func title() -> String:
	return "put"


func fits_place(held: Item, hit: Dictionary) -> bool:
	var e := f.cook.kitchen.get_node_or_null("Evening") as Evening
	_g = e.gifts if e else null
	var i := _g.loose(held) if _g and held else -1
	if i < 0:
		_busy = false
		return false
	if _busy:
		return true
	if hit.is_empty():
		return false
	var there := _g.place(_g.slots[i].id)
	var p := there.origin
	if Vector2(p.x - hit.position.x, p.z - hit.position.z).length() < 0.80 and f._near(p):
		_spot = there
		return true
	return hit.normal.y > 0.75 and not hit.collider is Item and f._near(hit.position) and Item.near_ground(hit.position, 0.4) and _at(hit.position)


func _at(at: Vector3) -> bool:
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(at.x, at.z) - feet
	var p := feet + way.normalized() * clampf(way.length(), 0.62, 1.1)
	_spot = Transform3D(Basis(Vector3.UP, f.cook.yaw), Vector3(p.x, Clearing.high(p) + 0.005, p.y))
	return true


func begin(_on: Item, _where: Vector3) -> void:
	if not _busy:
		_busy = true
		_t = 0.0


func hover(dt: float) -> Variant:
	if not _busy:                                            # low at your side, or it would hide the very place you aim at
		var it_ := f.hand().held
		return Transform3D(f.cook.facing(), f.cook.head + f.cook.facing() * Vector3(f.hand().side * (0.14 + it_.wide()), -1.06, -0.36)) if it_ else null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held
	if it and (_t > 1.4 or it.global_position.distance_to(t.origin) < 0.02 and _t > 0.35):
		_busy = false
		Sfx.play("thud", t.origin, 0.6)
		f.cook.kitchen.release.call_deferred(f.other())
		f.cook.kitchen.release.call_deferred(f.hand())
	return t


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return Transform3D(_spot.basis, _spot.origin + Vector3.UP * (0.004 + 0.12 * smoothstep(0.45, 0.0, _t)))


func work_at() -> Vector3:
	return _spot.origin + Vector3.UP * 0.2


func near() -> float:
	return 0.9
