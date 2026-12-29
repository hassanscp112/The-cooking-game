extends HandJob
## The tripod with no pot on it: a hand on each of two legs, together they go, and you have the bundle in your arms. A click does it, or you
## move your hands. See travel/travel.gd, and a_travel_put.gd for the way back

const LONG := 0.22
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _far := 1.0
var _told := 0.0
var _self := false
var _took := false


func title() -> String:
	return "fold"


func motion() -> String:
	return "side"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func walks() -> bool:
	return true


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _travel()
	if t == null:
		return false
	if held or f.other().held or f.cook.sits.is_valid() or not t.stands() or t.pot.where == "chain" or Travel.moving:
		return false
	var least := INF
	for i in 3:
		var leg := t.poles.global_transform * FoldTripod.leg(i, 1.0)
		least = minf(least, Travel.off(f, leg * Vector3(0, 0.5, 0), leg * Vector3(0, 2.3, 0)))
	return least < 0.11 and Vector2(t.spot().x - f.cook.place.x, t.spot().z - f.cook.place.y).length() < 2.0


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_far = 1.0
	_told = 0.0
	_self = false
	_took = false


func lost() -> bool:
	var t := _travel()
	return t == null or not _took and t.poles.where != "stand" or _took and f.hand().held != t.poles


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _travel()
	var h := f.hand()
	if _took:
		return PUT.carried(f.cook, t.poles)
	if _t > 0.34:                                            # first the hands are at the legs, then these move
		_told += dt
		_far = clampf(_far - (absf(drag.x) + maxf(0.0, -drag.y)) / LONG, 0.0, 1.0)
		if _self:
			_far = move_toward(_far, 0.0, dt * lerpf(2.4, 1.1, _far))
		if _far <= 0.0 and t.poles.open < 0.02:
			_took = true
			_t = 0.0
			for x: Hand in [h, f.other()]:
				var g := t.poles.easy_grip(x.side, Vector3.ZERO, t.poles.global_basis.inverse() * f._arm(t.poles.global_transform * Vector3(0, 1.0, 0), x.side))
				x.push = 0.0
				x.aim = t.poles.global_transform * g
				f.cook.kitchen.grab(x, t.poles, g)
			Sfx.play("wood", t.poles.global_transform * Vector3(0, 1.0, 0), 0.8)
			return t.poles.global_transform
		if _told > 0.07 or _far <= 0.0 and t.poles.spread > 0.0:
			_told = 0.0
			t.act("open", [_far])
	var p := PUT.hold(t.poles, f.cook, h.side)
	return h.clasp(p[0], p[1], 0.05)


func left(_dt: float) -> Variant:
	if _took:
		return null
	var o := f.other()
	var p := PUT.hold(_travel().poles, f.cook, o.side)
	return [o.clasp(p[0], p[1], 0.05), pace()]


func pace() -> float:
	if _took:
		return 0.0 if _t == 0.0 else 0.36
	return lerpf(0.22, 0.012, smoothstep(0.14, 0.36, _t))


func stands() -> Variant:
	var t := _travel()
	if t == null or _took:
		return null
	var p := t.spot() + t.cart.global_basis.z * lerpf(0.62, 0.86, t.poles.open)
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	return _travel().spot() + Vector3.UP * 1.30


func near() -> float:
	return 0.72


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return not _took and _t < 2.5 or _took and _t < 0.35


func forget() -> void:
	super()
	f.hand().push = 0.0
	f.other().push = 0.0
