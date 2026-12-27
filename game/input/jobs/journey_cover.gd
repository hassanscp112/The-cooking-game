extends HandJob
## In the morning a cloth lies over what the wagon builder has finished in the night: take hold of it and pull it off. Two pull faster. See journey/roof.gd

var _j: Journey
var _much := 0.0
var _told := 0.0
var _t := 0.0
var _clicked := false
var _at := Vector3.ZERO


func title() -> String:
	return "pull"


func motion() -> String:
	return "down"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty() or not hit.collider is StaticBody3D or not hit.collider.has_meta("cover"):
		return false
	_j = f.cook.kitchen.get_node("Journey")
	if not _j.covered() or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > FlatHands.REACH + 0.2:
		return false
	_at = hit.position
	return true


func begin(_on: Item, _p: Vector3) -> void:
	_much = _j.pulled
	_told = _much
	_t = 0.0
	_clicked = false
	Sfx.play("rustle", _at, 0.7, 0.7)


func lost() -> bool:
	return not _j.covered()


func work_at() -> Vector3:
	return _at


func near() -> float:
	return 0.9


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_much = minf(1.0, _much + drag.length() * 1.3 + (dt / 0.8 if _clicked else 0.0))
	if _much - _told > 0.05 or _much >= 1.0 and _told < 1.0:
		_j.act("cover", [_much - _told])
		_told = _much
	var h := f.hand()
	h.mood = "press"
	h.squeeze = 0.8
	h.reach_to = null
	var me := (Vector3(f.cook.head.x, _at.y, f.cook.head.z) - _at).normalized()
	var x := Vector3.UP.cross(me).normalized()
	return Transform3D(Basis(x, me.cross(x), me), _at + me * (0.08 + 0.25 * _much) + Vector3.DOWN * 0.30 * _much)


func end(moved: float, seconds: float) -> void:
	_clicked = moved < 0.04 and seconds < 0.5 or _much > 0.5
	_t = 0.0
	f.hand().squeeze = 0.0
	f.hand().mood = "rest"


func busy() -> bool:
	return _clicked and _much < 1.0 and _t < 1.4
