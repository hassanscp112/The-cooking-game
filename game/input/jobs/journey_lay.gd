extends HandJob
## What you carry in both arms goes to the fire place with one press: the stones roll into a ring, leaves and wood lean together. See journey/campfire.gd

var _j: Journey
var _t := 0.0
var _done := false


func title() -> String:
	return "lay"


func motion() -> String:
	return "down"


func fits(held: Item, hit: Dictionary) -> Item:
	if not Journey.on or not held is JourneyLoad or hit.is_empty():
		return null
	_j = f.cook.kitchen.get_node("Journey")
	return held if _j.fire.here(hit.position, 0.35) and f._near(_j.fire.global_position + (Vector3(f.cook.place.x, 0, f.cook.place.y) - _j.fire.global_position).limit_length(0.5)) and _j.fire.can_lay((held as JourneyLoad).what()) else null


func begin(_o: Item, _at: Vector3) -> void:
	_t = 0.0
	_done = false


func work_at() -> Vector3:
	return _j.fire.global_position + Vector3.UP * 0.1


func near() -> float:
	return 1.25


func low() -> float:
	return 0.3


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var it := f.hand().held as JourneyLoad
	var c := f.cook
	var way := ((_j.fire.global_position - Vector3(c.place.x, 0, c.place.y)) * Vector3(1, 0, 1)).normalized()
	if it and _t > 0.30 and not _done:
		_done = true
		_j.act("lay", [it.id])
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way) * Basis(Vector3.RIGHT, -0.45 * smoothstep(0.1, 0.35, _t)), Vector3(c.place.x, _j.fire.global_position.y + lerpf(0.55, 0.38, smoothstep(0.0, 0.3, _t)), c.place.y) + way * 0.60)


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return not _done and _t < 0.8
