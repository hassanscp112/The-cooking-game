extends HandJob
## Slices on to the sheesh. The stack sits on the bar, right on the meat: a click leans on it once, holding goes on by itself until the stack is used up.
## Moving while you hold makes it quicker. Every push squeezes what is there into one dense piece and presses four more on.

const WAITS := 0.030             # so far over the meat it waits
const EACH := 4
const PUSH := 0.46               # seconds one push takes
const QUICK := 1.0               # so much quicker with a hand that moves, at most
const COMES := 0.16              # seconds until it sits on the meat, and so many more for every metre it has to go
const A_METRE := 0.45
const ABOVE := 0.42              # the top of a tall tower is out of the picture from here on: until you press, it is carried low then, else one saw nothing but arms

var _w: Shawarma
var _seat: Shawarma.Seat
var _gap := WAITS
var _push := 0.0                 # 0 to 1: how far this push is
var _pressed := false            # its meat is on already
var _keen := 0.0                 # how much the hand moves
var _works := false              # the button is down, or the last push isn't over
var _down := false
var _from := Transform3D()
var _t := 0.0
var _comes := COMES
var _grips := [Transform3D(), Transform3D()]          # how it was carried before, and how the hands press it now
var _press := [Transform3D(), Transform3D()]
var _s: Slices


func title() -> String:
	return "press"


func motion() -> String:
	return "hold"


func fits(held: Item, hit: Dictionary) -> Item:
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	var seat := _w.seat_near(hit.collider) if _w and held is Slices and not hit.is_empty() else null
	if seat == null or seat.coming.is_empty() and seat.roll.room() <= 0:
		_carry()
		return null
	_seat = seat
	return held


## the right palm lies flat behind the stack and pushes, the left one holds it from below
func _hold() -> void:
	var s: Slices = f.hand().held
	if _s == s:
		return
	_grips = [f.hand().use, f.other().use]
	_s = s
	var high := s.lift + s.kinds.size() * Roll.THICK                                # as high as the stack was when it came
	var inv := _pose().basis.inverse()
	var up := inv * Vector3.UP
	for i in 2:
		var h: Hand = [f.hand(), f.other()][i]
		var arm := inv * (f.cook.shoulder(h.side) - _pose().origin)
		var near := Vector3(arm.x, 0, arm.z).normalized()
		var y := Vector3.UP
		var z := near
		var c := Vector3.UP * high + near * 0.050
		var spot := Vector3(0, -0.0185, -0.044)
		if i == 1:
			var to_me := inv * f.cook.facing().z
			y = (to_me * 0.70 - up * 0.72).normalized()
			z = (to_me * 0.72 + up * 0.70).normalized()
			c = y * 0.134 + Vector3.UP * high * 0.72
			spot = Vector3(0.0, -0.018, -0.034)
		_press[i] = Grips._at(Basis(y.cross(z), y, z), c, spot)
		f.cook.kitchen.shift(h, _press[i], 0.26)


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
	_gap = lerpf(_gap, WAITS, 1.0 - exp(-dt * 12.0))
	var cam := f.cook.camera.global_transform.affine_inverse() * _seat.point(_seat.roll.top() + WAITS, 0.0, 0.0)
	if cam.y > -cam.z * (ABOVE if _s else ABOVE - 0.08):
		_carry()
		return null
	_hold()
	return _pose()


func begin(_on: Item, _at: Vector3) -> void:
	_gap = WAITS
	_push = 0.0
	_pressed = false
	_keen = 0.0
	_works = true
	_down = true
	_t = 0.0
	_from = f.hand().held.global_transform
	_comes = COMES + A_METRE * _from.origin.distance_to(_pose().origin)


func frame(dt: float, drag: Vector2) -> Transform3D:
	var s := f.hand().held as Slices
	if s == null or _seat.away or not _seat.turns():                              # somebody lifted it off the spit
		_works = false
		return s.global_transform if s else f.hand().aim
	_hold()
	_t += dt
	_gap = WAITS * (1.0 - smoothstep(0.0, _comes, _t))
	_keen = lerpf(_keen, clampf(drag.length() / maxf(dt, 0.001) * 1.6, 0.0, 1.0), 1.0 - exp(-dt * 7.0))
	if _t > _comes and _works and (_seat.coming.is_empty() or not _pressed):
		_push += dt / PUSH * (1.0 + QUICK * _keen)
		if _push >= 0.45 and not _pressed:
			_pressed = true
			if _seat.roll.room() > 0:
				_w.press(_seat, s, EACH)
				Sfx.buzz(24)
		if _push >= 1.0:
			_push = 0.0
			_pressed = false
			_works = _down and _seat.roll.room() > 0
	_seat.roll.push(sin(PI * minf(1.0, _push * 1.1)))
	if s.kinds.is_empty() and _seat.coming.is_empty():
		_works = false
		_s = null
		f.cook.kitchen.vanish(s)
	var far := smoothstep(0.0, _comes, _t)
	var at := _from.interpolate_with(_pose(), far)
	if far < 1.0:                                                                  # up in front of the meat and then over it, not through it
		var up := _pose().origin.y - _from.origin.y
		at.origin += _seat.side(PI) * minf(0.24, maxf(0.0, up) * 0.55) * sin(PI * far)
		at.origin.y += maxf(0.0, up) * 0.20 * sin(PI * far)
	return at


func _pose() -> Transform3D:
	var y := _seat.along()
	var x := _seat.side(deg_to_rad(90.0) if absf(y.y) < 0.5 else deg_to_rad(180.0))
	var b := Basis(x, y, x.cross(y))
	var s := f.hand().held as Slices
	return Transform3D(b, _seat.point(_seat.roll.top() + _gap - (s.lift if s else 0.0), 0.0, 0.0))


func pace() -> float:
	return 0.0


func work_at() -> Vector3:
	return _seat.point(clampf(_seat.roll.top(), 0.10, Roll.LONG - 0.10), 0.0, 0.0)


func near() -> float:
	return 0.62


func low() -> float:
	return 0.10 if _seat.stands() else 0.18


func busy() -> bool:
	return _works


func end(_moved: float, _seconds: float) -> void:
	_down = false
