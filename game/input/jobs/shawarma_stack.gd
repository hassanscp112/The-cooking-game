extends HandJob
## Slices on to the sheesh: with a stack in your hands hold and push it against the meat. Every push presses four more on. Pull back, push again.
## Only holding does it too, slower.

const REACH := 0.60              # metres along the bar for a movement as high as the picture
const FAR := 0.115               # so far off it waits
const ARMED := 0.040             # so far back it has to go before the next push counts
const EACH := 4
const IDLE := 0.55               # seconds without a movement until it goes by itself

var _w: Shawarma
var _seat: Shawarma.Seat
var _gap := FAR
var _want := FAR
var _v := 0.0
var _armed := true
var _still := 0.0
var _t := 0.0
var _grips := [Transform3D(), Transform3D()]          # how it was carried before, and how the hands press it now
var _press := [Transform3D(), Transform3D()]
var _s: Slices
var _thick := -1


func title() -> String:
	return "press"


func motion() -> String:
	return "down" if _seat and _seat.stands() else "out"


func fits(held: Item, hit: Dictionary) -> Item:
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	var seat := _w.seat_of(hit.collider) if _w and held is Slices and not hit.is_empty() else null
	if seat == null or seat.roll.kinds.size() >= Roll.SLICES:
		_carry()
		return null
	_seat = seat
	return held


## the right palm lies flat behind the stack and pushes, the left one holds it from below
func _hold() -> void:
	var s: Slices = f.hand().held
	if _s == s and _thick == s.kinds.size():
		return
	if _s != s:
		_grips = [f.hand().use, f.other().use]
	_s = s
	_thick = s.kinds.size()
	var inv := _pose().basis.inverse()
	var up := inv * Vector3.UP
	for i in 2:
		var h: Hand = [f.hand(), f.other()][i]
		var arm := inv * (f.cook.shoulder(h.side) - _pose().origin)
		var near := Vector3(arm.x, 0, arm.z).normalized()
		var y := Vector3.UP
		var z := near
		var c := Vector3.UP * _thick * Roll.THICK + near * 0.050
		var spot := Vector3(0, -0.0185, -0.044)
		if i == 1:
			var to_me := inv * f.cook.facing().z
			y = (to_me * 0.70 - up * 0.72).normalized()
			z = (to_me * 0.72 + up * 0.70).normalized()
			c = y * 0.134 + Vector3.UP * _thick * Roll.THICK * 0.5
			spot = Vector3(0.0, -0.018, -0.034)
		_press[i] = Grips._at(Basis(y.cross(z), y, z), c, spot)
		f.cook.kitchen.shift(h, _press[i], 0.26 if h.use.is_equal_approx(_grips[i]) else 0.16)


## and away from the meat it is carried as before
func _carry() -> void:
	if _s == null:
		return
	if is_instance_valid(_s):
		for i in 2:
			var h: Hand = [f.hand(), f.other()][i]
			if h.held == _s and h.use.is_equal_approx(_press[i]):
				f.cook.kitchen.shift(h, _grips[i], 0.30)
	_s = null


func hover(dt: float) -> Variant:
	_gap = lerpf(_gap, FAR, 1.0 - exp(-dt * 12.0))
	_hold()
	return _pose()


func begin(_on: Item, _at: Vector3) -> void:
	_gap = FAR
	_want = FAR
	_v = 0.0
	_armed = true
	_still = 0.0
	_t = 0.0


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _seat.away:                                                                # somebody lifted it off the spit
		return f.hand().held.global_transform
	var see := f.cook.camera.global_basis
	var away := _seat.along()                                                   # off the meat
	var go := Vector2(see.x.dot(away), -see.y.dot(away))
	go = go.normalized() if go.length() > 0.1 else Vector2(1, 0)
	_still = 0.0 if drag.length() > 0.001 else _still + dt
	if _still > IDLE:
		_t += dt
		_want = 0.045 - 0.060 * cos(_t * TAU / 0.80 + PI)
	else:
		_t = 0.0
		_want = clampf(_want + drag.dot(go) * REACH, -0.016, FAR)
	var e := Glide.ease_to(_gap, _v, _want, 0.10, dt)
	_gap = maxf(e.x, -0.012)
	_v = e.y
	var s: Slices = f.hand().held
	if _gap > ARMED:
		_armed = true
	elif _armed and _gap < 0.002 and not s.kinds.is_empty():
		_armed = false
		_w.press(_seat, s, EACH)
		Sfx.buzz(24)
	_hold()
	return _pose()


func _pose() -> Transform3D:
	var y := _seat.along()
	var x := _seat.side(deg_to_rad(90.0) if absf(y.y) < 0.5 else deg_to_rad(180.0))
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, _seat.point(_seat.roll.long() + maxf(_gap, 0.0), 0.0, 0.0))


func work_at() -> Vector3:
	return _seat.point(clampf(_seat.roll.long(), 0.10, Roll.LONG - 0.10), 0.0, 0.0)


func near() -> float:
	return 0.56


func low() -> float:
	return 0.10 if _seat.stands() else 0.18


func end(_moved: float, _seconds: float) -> void:
	var s: Slices = f.hand().held
	if s and s.kinds.is_empty():
		f.cook.kitchen.vanish(s)
