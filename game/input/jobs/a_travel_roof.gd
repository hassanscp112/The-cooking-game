extends HandJob
## The straw roof of the food cart, for the road: both hands at its edge, up a little so that the tongues let go, and down it comes by one notch. Three
## times, two are faster. At the other place it is lifted again the same way. Move the way it goes, or a click is one notch. See travel/train.gd, and
## a_kitchen_roof.gd for the first time

const EDGE := 1.03               # so far out the hands take the thick edge of the straw, as in a_kitchen_roof.gd
const LOW := 1.31                # so high they take it while the roof is down: just under the thick straw, only its thin tips hang lower
const LONG := 0.30               # how far you move for one notch, 1 = the height of the picture
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _x := 0.0
var _side := -1.0
var _way := 0                    # -1 down, 1 up
var _much := 0.0                 # what we haven't told yet
var _told := 0.0
var _t := 0.0
var _over := 0.0
var _left := 0.0                 # so much of a notch goes on by itself after a click
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "lift" if _way > 0 else "lower"


func motion() -> String:
	return "up" if _way > 0 else "down"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() else null


func _at() -> Transform3D:
	var t := _train()
	return t.cart().cart.global_transform if t._shown else KitchenComes.NEW


func _high() -> float:
	return LOW + KitchenComes.raised(_train().cart().high)


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid():
		return false
	var way := t.roof_goes()
	if way == 0:
		return false
	var at := _at()
	var me := at.affine_inverse() * Vector3(f.cook.place.x, at.origin.y, f.cook.place.y)
	if absf(me.x) > 2.4 or absf(me.z) > 2.6 or absf(me.z) < KitchenComes.wide() + 0.2:
		return false
	var side := signf(me.z)
	var a := at * Vector3(-1.45, _high() + 0.04, side * EDGE)
	var b := at * Vector3(1.45, _high() + 0.04, side * EDGE)
	if Travel.off(f, a, b) > 0.20:
		return false
	var from := f.cook.camera.project_ray_origin(f.at)
	var p := Geometry3D.get_closest_points_between_segments(from, from + f.cook.camera.project_ray_normal(f.at) * 5.0, a, b)
	_x = clampf((at.affine_inverse() * p[1]).x, -1.35, 1.35)
	_side = side
	_way = way
	return way > 0 or t.t.nobody_eats()


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_over = 0.0
	_much = 0.0
	_left = 0.0


func lost() -> bool:
	return _train() == null


func _done() -> bool:
	return _train().roof_goes() != _way


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	if _done():
		_over += dt
	elif _t > 0.30:
		var by := maxf(0.0, -drag.y * _way) / LONG / Train.NOTCHES
		var high := _train().cart().high + _much * _way
		var over := KitchenComes.in_heave(high) > KitchenComes.FALLS or _way < 0 and KitchenComes.in_heave(high) < 0.001      # up over its notch, or down onto the tongues: slowly
		if _way > 0 and KitchenComes.caught(high):               # it settles by itself, and the hands go down with it
			by = 0.0
			_left = 0.0
		if _left > 0.0:
			var more := minf(_left, dt * (0.62 if _way > 0 else 0.16 if over else 0.48))
			_left -= more
			by += more
		if over:
			by = minf(by, dt * 0.20)
		_much += by
		_told += dt
		if _much > 0.0 and (_told > 0.05 or _left <= 0.0):
			_told = 0.0
			_train().act("sink", [_much * _way])
			_much = 0.0
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


func _hand_at(h: Hand) -> Transform3D:
	if _done():
		return PUT.lets_go(h, _was[h.number], _over)
	_was[h.number] = h.aim
	var at := _at()
	var x := _x + h.side * signf(f.cook.facing().x.dot(at.basis.x)) * 0.27
	return h.clasp(at * Vector3(x, _high(), _side * EDGE), at.basis.x.normalized(), 0.030)


func pace() -> float:
	return lerpf(0.24, 0.04, smoothstep(0.10, 0.35, _t))


func stands() -> Variant:
	if _done():
		return null
	var p := _at() * Vector3(_x, 0, _side * lerpf(1.46, 1.34, smoothstep(0.30, 0.80, _train().cart().high)))      # a little closer once there is room under it, or the arms get too long
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	return _at() * Vector3(_x, LOW - 0.06 + 0.78 * _train().cart().high, _side * 0.9)      # where the hands are


func near() -> float:
	return 0.62


func end(_moved: float, _seconds: float) -> void:
	if not _done():
		var k := _train().cart().high * Train.NOTCHES
		_left = 0.0 if _way > 0 and KitchenComes.caught(k / Train.NOTCHES) else absf((floorf(k + 1.001) if _way > 0 else ceilf(k - 0.001) - 1.0) - k) / Train.NOTCHES


func busy() -> bool:
	return (_left > 0.0 or _way > 0 and KitchenComes.caught(_train().cart().high)) and _t < 4.0 and not _done() or _done() and _over < 0.22


func forget() -> void:
	super()
	_left = 0.0
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
