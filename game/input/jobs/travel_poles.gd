extends HandJob
## The bundle of poles: press on it, and you carry it off the cart to its place; go on to the side, and it twists open like an umbrella, the chain
## runs down and the pot goes on the hook. The same the other way folds it up again and lays it on the cart. A click sets it up in one go;
## to fold it up you have to mean it.
## See travel/travel.gd

const LONG := 0.30               # how far you move to open it, 1 = the height of the picture
const NOTHING := Vector2(INF, INF)

enum { LIFT, TWIST, DONE }

var _what := DONE
var _up := true                  # it is being set up
var _far := 0.0                  # how far it is open
var _told := 0.0
var _self := false
var _t := 0.0
var _long := 0.0                 # how long the whole move has taken
var _goal := NOTHING


func title() -> String:
	return "poles"


func motion() -> String:
	return "side" if _up else "left"


func _travel() -> Travel:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func walks() -> bool:
	return true


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _travel()
	if t == null:
		return false
	if held or f.other().held or f.cook.sits.is_valid() or Travel.moving or t.gait > 0 or not t.wedged or not t.stands_here():
		return false
	_up = t.standing == 0 or t.spread < 1.0
	if not _up and t.home() and not t.nobody_eats():        # not while somebody waits for soup
		return false
	var least := INF
	if t.standing == 0 or t.poles.open < 0.5:
		for i in 9:
			least = minf(least, load("res://input/jobs/travel_wedge.gd").off(f, t.poles.global_transform * Vector3(0, lerpf(0.3, 2.1, i / 8.0), 0)) - 0.10)
	else:                                                    # it stands: a hand on one of the poles, not on the pot or its chain
		for l in t.poles._legs:
			for i in 9:
				least = minf(least, load("res://input/jobs/travel_wedge.gd").off(f, l.global_transform * Vector3(0, lerpf(0.7, 2.2, i / 8.0), 0)))
	var mid := Geometry3D.get_closest_point_to_segment(f.cook.head, t.poles.global_transform * Vector3(0, 0.3, 0), t.poles.global_transform * Vector3(0, 2.1, 0))
	if least > 0.10 or Vector2(mid.x - f.cook.place.x, mid.z - f.cook.place.y).length() > 2.4:
		return false
	return true


func begin(_on: Item, _at: Vector3) -> void:
	var t := _travel()
	_self = false
	_t = 0.0
	_long = 0.0
	_told = 0.0
	_far = t.spread if t.standing == 1 else 0.0
	_what = TWIST
	if t.standing == 0:
		_what = LIFT
		t.act("stand", [1])


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	_long += dt
	var t := _travel()
	_step(dt, t)
	match _what:
		LIFT:
			if t._lift >= 1.0 and _up or t._lift <= 0.0 and not _up:
				_what = TWIST if _up else DONE
				_t = 0.0
				if _up:
					Sfx.play("wood_knock", t.spot(), 0.9, 0.8)
					Sfx.buzz(20)
		TWIST:
			if _t > (0.18 if _up else 0.0):                      # a breath between the two
				_far = clampf(_far + drag.x / LONG * (1.0 if _up or drag.x < 0.0 else 0.5), 0.0, 1.0)
				if _self:
					_far = move_toward(_far, float(_up), dt / 0.75)
			_told += dt
			if _up and _far >= 1.0 or not _up and _far <= 0.0:
				_far = float(_up)
				t.act("open", [_far])
				_t = 0.0
				_what = DONE
				if not _up:
					_what = LIFT_LATER
			elif _told > 0.08 and absf(_far - t.spread) > 0.005:
				_told = 0.0
				t.act("open", [_far])
		LIFT_LATER:                                          # the pot goes home first, the legs come together, then you lay it on the cart
			if t._pot_t <= 0.0 and t.poles.chain <= 0.0 and t.poles.open <= 0.02:
				t.act("stand", [0])
				_what = LIFT
	var p := _hold(t, f.hand().side)
	return f.hand().clasp(p[0], p[1], 0.036)


const LIFT_LATER := 7


## the hands keep hold of it while it swings over
func pace() -> float:
	return lerpf(0.24, 0.0, smoothstep(0.10, 0.45, _long))


func left(_dt: float) -> Variant:
	var p := _hold(_travel(), f.other().side)
	return [f.other().clasp(p[0], p[1], 0.036), pace()]


## where you can reach the bundle best, metres from its feet
func _reach(t: Travel) -> float:
	var g := t.poles.global_transform
	var chest := f.cook.head + f.cook.facing() * Vector3(0, -0.40, -0.35)
	return clampf((chest - g.origin).dot(g.basis.y), 0.45, FoldTripod.LONG - 0.35)


## Where a hand has it. While it is a bundle one is over the other; when it opens, each has a leg of its own and they go apart
func _hold(t: Travel, side: float) -> Array:
	var g := t.poles.global_transform
	var y := g.basis.y
	var mid := _reach(t)
	var to_right := signf(t.cart.global_basis.x.dot(f.cook.facing().x))
	var lying := g * Vector3(0, mid + 0.22 * side * to_right, 0)
	if t._lift < 0.5 and t.poles.open <= 0.0:
		return [lying, y]
	var right := f.cook.facing().x
	var best := -1
	var most := -INF
	for i in 3:                                              # the leg that comes to stand on this side
		var a := FoldTripod.angle(i)
		var d := g.basis * Vector3(sin(a), 0, cos(a))
		var much := d.dot(right) * side + d.dot(f.cook.facing().z) * 0.4
		if much > most:
			most = much
			best = i
	var leg := g * t.poles._legs[best].transform
	var on := leg * Vector3(0, lerpf(1.22 + 0.10 * side, 1.30, t.poles.open), 0)
	var e := smoothstep(0.5, 0.95, t._lift)
	return [lying.lerp(on, e), y.slerp(leg.basis.y, e).normalized()]


## you go with it: beside the cart, or before the tripod
func _step(dt: float, t: Travel) -> void:
	var c := f.cook
	var from := t.spot()
	var goal := from + t.cart.global_basis.z.normalized() * lerpf(0.60, 0.98, t.poles.open)      # between the tripod and the cart
	goal = (t.cart.global_transform * Vector3(-0.2, 0, -1.42)).lerp(goal, smoothstep(0.25, 0.75, t._lift))
	var g := Vector2(goal.x, goal.z)
	c.place = c.kitchen.room_for(c.place, c.place.move_toward(g, dt * 4.2 * smoothstep(0.0, 0.25, _long)), c.stride.feet)
	c.stride.v = Vector2.ZERO
	c.stride.feet = lerpf(c.stride.feet, Clearing.high(c.place), 1.0 - exp(-12.0 * dt))


func work_at() -> Vector3:
	var t := _travel()
	var held := t.poles.global_transform * Vector3(0, _reach(t), 0)      # you look at your hands all the way over
	var stands := t.poles.global_position + Vector3.UP * lerpf(1.35, 1.12, t.poles.open)
	return held.lerp(stands, smoothstep(0.75, 1.0, t._lift))


func near() -> float:
	return 0.7


func end(_moved: float, _seconds: float) -> void:
	_self = _what != DONE and _moved < 0.03 and _up or _what == LIFT or _what == LIFT_LATER or _what == TWIST and (_far > 0.5) == _up
	if _what == TWIST and not _self:                         # not far enough: it falls back
		_travel().act("open", [float(not _up)])


func busy() -> bool:
	return _self and _what != DONE and _long < 6.0 or _what == DONE and _t < 0.25
