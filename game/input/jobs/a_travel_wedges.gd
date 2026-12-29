extends HandJob
## The two wedges behind the wheels of the food cart: on your knees behind it, a ring in each hand, you draw them out, and hang both on the eyes at its back wall.
## At the other place they go back under the wheels the same way. A click does it, or you pull. See travel/train.gd

const LONG := 0.30
const STANDS := -2.36            # so far behind its middle one kneels
const COMES := -2.95             # and there one goes down on one's knees: the straw roof hangs low
const BACK := [0.05, 0.50, 0.72]                  # seconds after it: one goes back, is out from under the straw, and stands
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _over := 0.0
var _far := 0.0                  # like Train.out
var _to := 1.0
var _told := 0.0
var _self := false
var _ended := false
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "wedges"


func motion() -> String:
	return "down" if _to > 0.5 else "up"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() else null


func _at() -> Transform3D:
	var t := _train()
	return t.cart().cart.global_transform if t._shown else KitchenComes.NEW


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid():
		return false
	var way := t.wedges_go()
	if way == 0:
		return false
	var at := _at()
	var me := at.affine_inverse() * Vector3(f.cook.place.x, at.origin.y, f.cook.place.y)
	if me.x > -1.2 or Vector2(me.x - STANDS, me.z).length() > 2.3:
		return false
	_to = 1.0 if way > 0 else 0.0
	var least := INF
	for side: float in [-1.0, 1.0]:
		var p := _ring(side)
		least = minf(least, Travel.off(f, p + Vector3.UP * 0.02, p + Vector3.UP * (0.10 if t.out < 0.5 else -0.16)))
	least = minf(least, Travel.off(f, _ring(-1.0), _ring(1.0)))
	return least < 0.17


func _ring(side: float) -> Vector3:
	var t := _train()
	if t._shown:
		return t.ring_at(side)
	return KitchenComes.NEW * (Train.RING * Vector3(1, 1, side)) if t.out <= 0.0 else t.ring_at(side)


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_over = 0.0
	_told = 0.0
	_self = false
	_ended = false
	_far = _train().out


func lost() -> bool:
	return _train() == null


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _ended:
		_over += dt
	elif _t > 0.62:                                          # first both hands are in the rings
		_told += dt
		var way := 1.0 if _to > 0.5 else -1.0
		_far = clampf(_far + way * (absf(drag.y) + absf(drag.x) * 0.3) / LONG, 0.0, 1.0)
		if _self:
			_far = move_toward(_far, _to, dt * lerpf(0.55, 1.0, sin(PI * _far)))
		if _told > 0.05 or _far == _to:
			_told = 0.0
			_train().act("wedge", [_far])
		if _far == _to:
			_ended = true
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


func _hand_at(h: Hand) -> Transform3D:
	if _ended:
		return PUT.lets_go(h, _was[h.number], _over) if _over < 0.24 else f.cook.rest_place(h.number)
	_was[h.number] = h.aim
	var at := _at()
	var side := -h.side * signf(f.cook.facing().x.dot(at.basis.z))      # its model looks the other way
	return h.clasp(_ring(side) - at.basis.x * 0.012, at.basis.z.lerp(Vector3.UP, 0.25).normalized(), 0.012)


func pace() -> float:
	return lerpf(0.26, 0.03, smoothstep(0.35, 0.62, _t))


func stands() -> Variant:
	if _ended and _over > BACK[1]:
		return null
	var p := _at() * Vector3(lerpf(STANDS, COMES, smoothstep(BACK[0], BACK[1], _over)) if _ended else lerpf(COMES, STANDS, smoothstep(0.18, 0.42, _t) if _far < 1.0 or _to < 0.5 else 1.0), 0, 0)
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	return _at() * Vector3(-1.50, lerpf(0.18, 0.55, smoothstep(0.4, 0.9, _far)), 0)


func near() -> float:
	return 0.80


func low() -> float:
	return lerpf(0.72, 0.42, smoothstep(0.4, 0.9, _far)) * (1.0 - smoothstep(BACK[1] - 0.05, BACK[2], _over))      # never up through the straw


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return not _ended and _t < 4.0 or _ended and _over < BACK[2]


func forget() -> void:
	super()
	_ended = true
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
