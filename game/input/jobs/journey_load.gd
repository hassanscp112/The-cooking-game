extends HandJob
## The first stone, stick, log or handful of leaves for the fire, onto both arms with one press. All the others come along by themselves while one
## runs past them, see Journey._scoop

const ROUND := 0.45              # so near to one of them you may point

var _j: Journey
var _i := -1
var _at := Vector3.ZERO
var _t := 0.0
var _took := false


func title() -> String:
	return "take"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty() or f.other().held or hit.collider is Item:
		return false
	_j = f.cook.kitchen.get_node("Journey")
	if _j.fire.complete() or absf(hit.position.y - Clearing.high(Vector2(hit.position.x, hit.position.z))) > 0.4:
		return false
	_i = _j.fire.near(hit.position, ROUND)
	if _i < 0:
		return false
	_at = CampFire.scatter()[_i].at.origin
	return f._near(_at)


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_took = false


func work_at() -> Vector3:
	return _at + Vector3.UP * 0.15


func near() -> float:
	return 1.0


func low() -> float:
	return 0.25


## where the arms wait: before your body
func _pose() -> Transform3D:
	var c := f.cook
	var way := (_at - Vector3(c.place.x, 0, c.place.y)) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else -c.facing().z
	return Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), Vector3(c.head.x, maxf(_at.y + 0.42, c.head.y - 0.66), c.head.z) + way * 0.52)


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var h := f.hand()
	if h.held == null and not _took:
		h.mood = "reach"
		if _t < 0.16:
			return Transform3D(_pose().basis, _at + Vector3.UP * 0.18)
		_took = true
		var k := f.cook.kitchen
		var id := k.new_id()
		_j.act("open", [id, _pose(), _i])
		var it := k.thing(id) as JourneyLoad
		for x in [h, f.other()]:
			k.grab(x, it, it.under(x.side))
	return _pose()


func end(_moved: float, _seconds: float) -> void:
	pass


func busy() -> bool:
	return _t < 0.36
