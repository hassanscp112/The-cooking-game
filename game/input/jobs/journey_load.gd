extends HandJob
## Both arms full from a heap, with one press: the stones for the ring, or leaves, sticks and wood. See journey/campfire.gd

var _b: StaticBody3D
var _t := 0.0
var _took := false


func title() -> String:
	return "take"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty() or not hit.collider is StaticBody3D or not hit.collider.has_meta("heap") or not f._near(hit.collider.global_position):
		return false
	if f.other().held:
		return false
	_b = hit.collider
	return true


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_took = false


func work_at() -> Vector3:
	return _b.global_position + Vector3.UP * 0.25


func near() -> float:
	return 1.0


func low() -> float:
	return 0.25


## where the arms wait: before your body
func _pose() -> Transform3D:
	var c := f.cook
	var way := (_b.global_position - Vector3(c.place.x, 0, c.place.y)) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else -c.facing().z
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), Vector3(c.head.x, maxf(_b.global_position.y + 0.42, c.head.y - 0.66), c.head.z) + way * 0.52)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if h.held == null and not _took:
		h.mood = "reach"
		if _t < 0.22:
			return Transform3D(_pose().basis, _b.global_position + Vector3.UP * 0.30)
		_took = true
		var k := f.cook.kitchen
		var id := k.new_id()
		(k.get_node("Journey") as Journey).act("load", [_b.get_meta("heap"), id, _pose()])
		var it := k.thing(id) as JourneyLoad
		for x in [h, f.other()]:
			k.grab(x, it, it.under(x.side))
	return _pose()


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return _t < 1.3 and is_instance_valid(_b) and not (f.hand().held is JourneyLoad and (f.hand().held as JourneyLoad).full())
