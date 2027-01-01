extends HandJob
## The bucket may stand on the ground, anywhere: aim there and press. The slanted edge of a paving stone is good enough to aim at, and on its way
## down it doesn't matter any more what kind of ground one looks at.

var _spot := Vector3.ZERO
var _busy := false
var _t := 0.0


func title() -> String:
	return "put"


func fits(held: Item, hit: Dictionary) -> Item:
	if not held is Bucket or hit.is_empty() or hit.collider is Item or hit.normal.y < (0.2 if _busy else 0.6) or not Item.near_ground(hit.position, 0.4) or not f._near(hit.position):
		_busy = false
		return null
	if not _busy and f.cook.kitchen.ask("pours", held):      # something is in it: a click puts it down, a long press empties it, see throw_out.gd
		return null
	return held


func begin(on: Item, at: Vector3) -> void:
	if _busy:
		return
	var feet := Vector2(f.cook.place.x, f.cook.place.y)
	var way := Vector2(at.x, at.z) - feet
	var p := feet + way.normalized() * clampf(way.length(), 0.45, 0.85)
	_spot = Vector3(p.x, 0, p.y)
	for i in 8:                                              # it stands on the highest ground under its edge
		var e := p + Vector2.from_angle(i * TAU / 8.0) * on.round_part()
		var high := Clearing.high(e)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(e.x, high + 0.35, e.y), Vector3(e.x, high - 0.1, e.y), 1)
		var ground := f.cook.get_world_3d().direct_space_state.intersect_ray(ray)      # a stone or a root may lie there
		_spot.y = maxf(_spot.y if i else -9.0, maxf(high, ground.position.y if ground else -9.0))
	_busy = true
	_t = 0.0


func hover(dt: float) -> Variant:
	if not _busy:
		return null
	var t := frame(dt, Vector2.ZERO)
	var it := f.hand().held
	if _t > 1.4 or it.global_position.distance_to(t.origin) < 0.012 and _t > 0.3:
		_busy = false
		f.cook.kitchen.knock(it, "wood", 0.25)
		f.cook.kitchen.release.call_deferred(f.hand())
	return t


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	return Transform3D(Basis(Vector3.UP, f.cook.yaw), _spot + Vector3.UP * (0.004 + 0.10 * smoothstep(0.45, 0.0, _t)))


func work_at() -> Vector3:
	return _spot + Vector3.UP * 0.1
