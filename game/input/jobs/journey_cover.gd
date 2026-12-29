extends HandJob
## The roll of cloth hangs at the hoops of the cart: take hold of it, fold it open to both sides and pull it over them. Two pull faster. See journey/roof.gd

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
	if not Journey.on or held or f.other().held or hit.is_empty() or not hit.collider is StaticBody3D or not hit.collider.has_meta("cover"):
		return false
	_j = f.cook.kitchen.get_node("Journey")
	if not _j.hooped() or Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() > FlatHands.REACH + 0.2:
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
	return not _j.hooped()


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
	return _on_edge(h.side)


## the hands go along with the edge of the cloth, as far as an arm reaches
func _on_edge(side: float) -> Transform3D:
	var c := f.cook
	var apart := lerpf(0.26, 0.62, smoothstep(0.0, JourneyRoof.SPREAD, _much)) - 0.32 * smoothstep(JourneyRoof.SPREAD, JourneyRoof.SPREAD + 0.25, _much)      # first they fold it open to both sides
	var edge := _j._roof.edge(_much, _at.x * smoothstep(0.0, JourneyRoof.SPREAD, _much) + c.facing().x.x * side * apart) if _j._roof else _at
	var from := Vector3(c.head.x, c.head.y - 0.15, c.head.z)
	edge = from + (edge - from).limit_length(0.72)
	var me := ((from - edge) * Vector3(1, 0.3, 1)).normalized()
	var x := Vector3.UP.cross(me).normalized()
	return Transform3D(Basis(x, me.cross(x), me), edge + me * 0.07)


func left(_dt: float) -> Variant:
	var o := f.other()
	o.mood = "press"
	o.squeeze = 0.8
	return [_on_edge(o.side), 0.12]


func end(moved: float, seconds: float) -> void:
	_clicked = moved < 0.04 and seconds < 0.5 or _much > 0.5
	_t = 0.0
	for h in [f.hand(), f.other()]:
		h.squeeze = 0.0
		h.mood = "rest"


func busy() -> bool:
	return _clicked and _much < 1.0 and _t < 1.4
