extends HandJob
## The last stone lies beside its gap in the ring: a push, and it is closed. See journey/campfire.gd

var _j: Journey
var _much := 0.0
var _told := 0.0
var _t := 0.0
var _clicked := false


func title() -> String:
	return "push"


func motion() -> String:
	return "up"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty():
		return false
	_j = f.cook.kitchen.get_node("Journey")
	return _j.fire.can_push() and _j.fire.here(hit.position, 0.25) and Vector2(work_at().x - f.cook.place.x, work_at().z - f.cook.place.y).length() < 1.35 and f._near(_j.fire.to_global(_j.fire.ring_place(CampFire.LAST).origin).lerp(Vector3(f.cook.place.x, 0, f.cook.place.y), 0.25))


func begin(_on: Item, _at: Vector3) -> void:
	_much = _j.fire.closes
	_told = _much
	_t = 0.0
	_clicked = false


func work_at() -> Vector3:
	return _j.fire.to_global(_j.fire.ring_place(CampFire.LAST).origin)


func near() -> float:
	return 0.95


func low() -> float:
	return 0.45


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _t > 0.2:
		_much = minf(1.0, _much + drag.length() * 2.6 + (dt * 2.2 if _clicked else 0.0))
	if _much - _told > 0.12 or _much >= 1.0 and _told < 1.0:
		_told = _much
		_j.act("push", [_much])
		Sfx.play("scrape", work_at(), 0.35)
	var h := f.hand()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.3
	var at := work_at()
	var way := ((_j.fire.global_position - at) * Vector3(1, 0, 1)).normalized()
	var z := (-way + Vector3.UP * 0.55).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), at - way * 0.17 + Vector3.UP * 0.10)


## a click does it too, and more than half way it goes the rest by itself: nobody may be left with a gap as thin as a hair
func end(moved: float, _seconds: float) -> void:
	_clicked = moved < 0.03 or _much > 0.4
	_t = minf(_t, 0.3)
	f.hand().squeeze = 0.0


func busy() -> bool:
	return _clicked and _much < 1.0 and _t < 1.2
