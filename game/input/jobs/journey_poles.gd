extends HandJob
## The bundle of poles beside the ring: pull it open, and it stands over the fire as the tripod. The pot goes up by itself. See journey/campfire.gd

var _j: Journey
var _much := 0.0
var _told := 0.0
var _t := 0.0
var _clicked := false


func title() -> String:
	return "tripod"


func motion() -> String:
	return "out"


func either() -> bool:
	return true


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or hit.is_empty() or not hit.collider is StaticBody3D or not hit.collider.has_meta("poles") or f.other().held:
		return false
	_j = f.cook.kitchen.get_node("Journey")
	return _j.fire.can_open() and Vector2(hit.position.x - f.cook.place.x, hit.position.z - f.cook.place.y).length() < FlatHands.REACH + 0.2


func begin(_on: Item, _at: Vector3) -> void:
	_much = _j.fire.poles
	_told = _much
	_t = 0.0
	_clicked = false


func lost() -> bool:
	return _j.fire == null or _j.fire.up


func work_at() -> Vector3:
	return _j.fire.global_position + Vector3.UP * lerpf(0.4, 1.0, _j.fire._poles_now)


func near() -> float:
	return 1.5


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_much = minf(1.0, _much + absf(drag.x) * 1.1 + absf(drag.y) * 0.5 + (dt / 1.1 if _clicked else 0.0))
	if _much - _told > 0.05 or _much >= 1.0 and _told < 1.0:
		_told = _much
		_j.act("poles", [_much])
		if fmod(_much, 0.2) < 0.06:
			Sfx.play("creak", work_at(), 0.3)
	return _on_pole(f.hand().side)


## a hand on one of the poles, a good metre up
func _on_pole(side: float) -> Transform3D:
	var h := f.hand() if f.hand().side == side else f.other()
	h.mood = "press"
	h.reach_to = null
	h.squeeze = 0.7
	var me := ((f.cook.head - _j.fire.global_position) * Vector3(1, 0, 1)).normalized()
	var right := Vector3.UP.cross(me).normalized()
	var best := _j.fire._rods[0]
	for r in _j.fire._rods:
		if (r.global_position + r.global_basis.y * 1.1 - best.global_position - best.global_basis.y * 1.1).dot(right) * side > 0.0:
			best = r
	var p := best.global_position + best.global_basis.y * 1.15
	var far := p - Vector3(f.cook.head.x, p.y, f.cook.head.z)
	p = Vector3(f.cook.head.x, p.y, f.cook.head.z) + far.limit_length(0.72)
	var z := (me + right * side * 0.4).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), p + z * 0.07)


func left(_dt: float) -> Variant:
	return [_on_pole(f.other().side), 0.10]


func end(moved: float, seconds: float) -> void:
	_clicked = moved < 0.04 and seconds < 0.5 or _much > 0.5 # more than half open they open by themselves
	_t = 0.0
	for h in [f.hand(), f.other()]:
		h.squeeze = 0.0
		h.mood = "rest"


func busy() -> bool:
	return _clicked and _much < 1.0 and _t < 1.6
