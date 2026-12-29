extends HandJob
## The food cart stands in the middle of the camp: its two poles come off and are pushed away under its floor, into their iron loops. A hand behind the
## other on the pole, and push it in: move away from you, or a click does it. See journey/kitchen_comes.gd

const LONG := 0.85               # how far you move for a whole pole, 1 = the height of the picture
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _i := 0
var _k := 0.0
var _told := 0.0
var _t := 0.0
var _over := 0.0
var _self := false
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "push"


func motion() -> String:
	return "up"


func walks() -> bool:
	return true


func _cart() -> KitchenComes:
	return (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart


func fits_place(held: Item, _hit: Dictionary) -> bool:
	if not Journey.on or held or f.other().held or f.cook.sits.is_valid():
		return false
	var k := _cart()
	if k.stage != KitchenComes.IN:
		return false
	var least := 0.24
	for i in 2:
		if k.stowed[i] >= 1.0:
			continue
		var p := k._poles[i].global_transform
		var end_ := p * Vector3(KitchenComes.OUT, 0, 0)
		if Vector2(end_.x - f.cook.place.x, end_.z - f.cook.place.y).length() > 2.6:
			continue
		var off := Travel.off(f, p * Vector3(0.9, 0, 0), end_)
		if off < least:
			least = off
			_i = i
	return least < 0.24


func begin(_on: Item, _at: Vector3) -> void:
	_k = _cart().stowed[_i]
	_told = _k
	_t = 0.0
	_over = 0.0
	_self = false


func _done() -> bool:
	return _cart().stage != KitchenComes.IN or _cart().stowed[_i] >= 1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _done():
		_over += dt
	elif _t > 0.35:
		_k = maxf(_k, _cart().stowed[_i])
		_k = minf(1.0, _k + drag.length() / LONG + (dt * (0.24 if _k < 0.18 else 0.34) if _self else 0.0))
		if _k - _told > 0.02 or _k >= 1.0:
			_told = _k
			_cart().act("stow", [_i, _k])
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


## the pole where it is for us, a bit ahead of what the others know
func _pole() -> Transform3D:
	return KitchenComes.NEW * KitchenComes.pole_at(_i, maxf(_k, _cart().stowed[_i]))


func _hand_at(h: Hand) -> Transform3D:
	if _done():
		return PUT.lets_go(h, _was[h.number], _over)
	_was[h.number] = h.aim
	var p := _pole()
	var in_ := smoothstep(0.18, 1.0, _k)
	var ahead := h.side * (1.0 if _i else -1.0) < 0.0          # the hand away from the pole is the one in front, or the arms cross
	return h.clasp(p * Vector3(KitchenComes.OUT - (lerpf(0.38, 0.20, in_) if ahead else lerpf(0.12, 0.05, in_)), 0.0, 0.0), p.basis.x.normalized(), 0.032)


func pace() -> float:
	return lerpf(0.24, 0.03, smoothstep(0.10, 0.40, _t))


func stands() -> Variant:
	if _done():
		return null
	var p := _pole()
	var end_ := p * Vector3(KitchenComes.OUT + 0.24, 0, 0)
	var side := KitchenComes.NEW.basis.z * (0.36 if _i else -0.36)
	return Vector2(end_.x + side.x, end_.z + side.z)


func work_at() -> Vector3:
	return _pole() * Vector3(KitchenComes.OUT - 0.5, 0, 0) if not _done() else f.cook.head - f.cook.gaze().z


func near() -> float:
	return 0.75


func low() -> float:
	return lerpf(0.30, 0.62, smoothstep(0.2, 1.0, _k)) if not _done() else 0.0


func end(_moved: float, _seconds: float) -> void:
	_self = true
	_t = maxf(_t, 0.0)


func busy() -> bool:
	return _over < 0.22 and _t < 8.0


func forget() -> void:
	super()
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
