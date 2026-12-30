extends HandJob
## The straw roof of the food cart is lifted: both hands under its edge, and up, three times. It catches at every notch. Two lift faster.
## An iron tongue at each post falls into the next notch when it is high enough, and the roof settles on it. Move up, or a click is one heave. See journey/kitchen_comes.gd

const EDGE := 1.03               # so far out the hands take the thick edge of the straw
const LOW := 1.31                # so high they take it while the roof is down: just under the straw, so that the fingers go into it
const LONG := 0.30               # how far you move for one heave, 1 = the height of the picture
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _x := 0.0
var _side := -1.0
var _much := 0.0                 # what we haven't told yet
var _t := 0.0
var _over := 0.0
var _left := 0.0                 # so much of a heave goes on by itself after a click
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "lift"


func motion() -> String:
	return "up"


func walks() -> bool:
	return true


func _cart() -> KitchenComes:
	return (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or f.other().held or hit.is_empty() or f.cook.sits.is_valid():
		return false
	var k := _cart()
	if k.stage != KitchenComes.IN or k.high >= 1.0 or not hit.collider.has_meta("kitchen_cart") or hit.position.y < 1.05:
		return false
	if absf(f.cook.place.x) > 2.6 or absf(f.cook.place.y) > 2.6 or absf(f.cook.place.y) < KitchenComes.wide() + 0.2:
		return false
	_side = signf(f.cook.place.y)
	_x = clampf(hit.position.x, -1.45, 1.45)
	return true


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_over = 0.0
	_much = 0.0
	_left = 0.0


func _done() -> bool:
	return _cart().stage != KitchenComes.IN or _cart().high >= 1.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _done():
		_over += dt
	elif _t > 0.30:
		var up := maxf(0.0, -drag.y) / LONG / KitchenComes.HEAVES
		if KitchenComes.caught(_cart().high):      # it settles by itself, and the hands go down with it
			up = 0.0
			_left = 0.0
		if _left > 0.0:
			var by := minf(_left, dt * 0.62)
			_left -= by
			up += by
		_much += up
		if _much > 0.02 or _much > 0.0 and _left <= 0.0:
			_cart().act("heave", [_much])
			_much = 0.0
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


func _hand_at(h: Hand) -> Transform3D:
	if _done():
		return PUT.lets_go(h, _was[h.number], _over)
	_was[h.number] = h.aim
	var x := _x + h.side * f.cook.facing().x.x * 0.27
	return h.clasp(Vector3(x, LOW + KitchenComes.raised(_cart().high), _side * EDGE), Vector3.RIGHT, 0.030)


func pace() -> float:
	return lerpf(0.24, 0.04, smoothstep(0.10, 0.35, _t))


func stands() -> Variant:
	return null if _done() else Vector2(_x, _side * lerpf(1.46, 1.34, smoothstep(0.30, 0.80, _cart().high)))      # a little closer once there is room under it, or the arms get too long


func work_at() -> Vector3:
	return Vector3(_x, LOW - 0.06 + 0.78 * _cart().high, _side * 0.9)


func near() -> float:
	return 0.62


func end(_moved: float, _seconds: float) -> void:
	if not _done():
		var k := _cart().high * KitchenComes.HEAVES
		_left = (floorf(k + 0.001) + 1.0 - k) / KitchenComes.HEAVES if not KitchenComes.caught(_cart().high) else 0.0


func busy() -> bool:
	return (_left > 0.0 or KitchenComes.caught(_cart().high)) and _t < 4.0 and not _done() or _done() and _over < 0.22


func forget() -> void:
	super()
	_left = 0.0
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
