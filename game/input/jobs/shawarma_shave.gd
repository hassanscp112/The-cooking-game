extends HandJob
## The long knife on a roll of shawarma. It peels off the brown outside in one ribbon that tears and falls into the pan.
## A click is one stroke. Holding goes on by itself: along the meat to its end, back with the blade lifted, and again, while the roll turns slowly along.
## Moving while you hold leads the knife: along the meat faster and deeper, back, or round it. The wheel or a second finger turns the spit.

const REACHES := 1.05            # metres along the roll for a movement as high as the picture
const ROUND := 2.2               # and radians round it
const FAST := 0.80               # metres a second at most
const THIN := 0.0050
const THICK := 0.0095
const SPOT := Vector3(0, -0.0255, -0.225)    # the place of the edge that lies on the meat
const CALM := 0.27               # metres a second by itself
const HOME := 0.72               # and back, lifted
const BAND := 0.46               # so long are its strokes on the tower, where the whole roll doesn't fit into the picture. Lying, they go from end to end
const ONE := 0.27                # metres one click shaves
const SLOWLY := 0.066            # the roll turns along so fast by itself: about 0.3 radians a second
const LEAN := 0.16               # radians: the blade's back is a little off the meat, so that its edge bites

var _w: Shawarma
var _seat: Shawarma.Seat
var _at := Vector3.ZERO          # where one points
var _s := 0.0
var _v := 0.0
var _want := 0.0
var _a := 0.0                    # round the roll, as the frame sees it
var _av := 0.0
var _awant := 0.0
var _d := 0.13                   # how far the blade is from the middle
var _up := 1.0                   # 1 lifted off, 0 on the meat
var _saw := 0.0
var _steps := PackedFloat32Array()
var _tell := 0.0
var _going := false
var _one := false                # it was only a click: this stroke is finished, then it lifts
var _did := 0.0                  # metres of this stroke
var _from := 0.0                 # on the tower: where its strokes begin
var _back := false               # on its way to where the next stroke begins
var _led := 9.0                  # seconds since the hand moved it along the meat
var _tip := 0.0                 # which way across the roll the blade points


func title() -> String:
	return "shave"


func motion() -> String:
	return "hold"


func fits(held: Item, hit: Dictionary) -> Item:
	if held == null or held.kind != "long_knife" or hit.is_empty():
		return null
	_w = f.cook.kitchen.get_node_or_null("Shawarma")
	var seat := _w.seat_of(hit.collider) if _w else null
	if seat == null or seat.roll.kinds.is_empty():
		return null
	_seat = seat
	_at = hit.position
	return held


func hover(dt: float) -> Variant:
	if _seat.away:
		_up = 1.0
		return null
	var w := _seat.where(_at)
	var k := 1.0 - exp(-dt * 16.0)
	_s = lerpf(_s, _clamp_s(w.x), k)
	_a = lerpf(_a, clampf(w.y, _seat.from, _seat.to), k)
	_up = 1.0
	_d = _surface(_s)
	_point()
	return _pose()


func begin(_on: Item, at: Vector3) -> void:
	var w := _seat.where(at)
	_s = _clamp_s(w.x)
	_want = _s
	_a = clampf(w.y, _seat.from, _seat.to)
	_awant = _a
	_v = 0.0
	_av = 0.0
	_d = _surface(_s)
	_steps.clear()
	_tell = 0.0
	_going = true
	_one = false
	_did = 0.0
	_led = 9.0
	_from = _s
	if (_end() - _s) * _seat.way < BAND * 0.7:
		_from = _clamp_s(_end() - BAND * _seat.way)
	_back = (_ends() - _s) * _seat.way < 0.12                                # no room left for a stroke: it begins further back
	_point()


func _end() -> float:
	return _clamp_s(_seat.roll.long() + 0.02 if _seat.way > 0.0 else -0.02)


## where a stroke ends, and where the next one begins
func _ends() -> float:
	var e := _end()
	return clampf(_from + BAND * _seat.way, minf(_from, e), maxf(_from, e)) if _seat.stands() and not _one else e


func _starts() -> float:
	var all := _clamp_s(0.01 if _seat.way > 0.0 else _seat.roll.long() - 0.01)
	return clampf(_from, minf(all, _end()), maxf(all, _end())) if _seat.stands() else all


func _clamp_s(s: float) -> float:
	return clampf(s, -0.035, _seat.roll.long() + 0.035)


func _surface(s: float) -> float:
	var r := _seat.roll
	return maxf(r.touch(clampf(s, 0.0, r.long()), _a - _seat.angle()), Roll.LEAST)


func frame(dt: float, drag: Vector2) -> Transform3D:
	if _seat.away:                                                          # somebody lifted it off the spit
		_up = 1.0
		return f.hand().held.global_transform
	var right := f.cook.camera.global_basis.x.dot(_seat.along())
	var down := -f.cook.camera.global_basis.y.dot(_seat.along())
	var led := (drag.x * right + drag.y * down) * REACHES
	_want = _clamp_s(_want + led)
	_led = 0.0 if absf(led) > 0.0008 else _led + dt
	if _led == 0.0:
		_back = false
		var far := (_want - _from) * _seat.way
		_from = _want - clampf(far, 0.0, BAND) * _seat.way                     # its strokes come along to where you lead it
	if _going:
		_by_itself(led, dt)
	_want = clampf(_want, _s - 0.22, _s + 0.22)                              # it never runs far behind
	var round_ := _seat.side(_a + PI * 0.5)
	var see := Vector2(f.cook.camera.global_basis.x.dot(round_), -f.cook.camera.global_basis.y.dot(round_))
	var over := drag.dot(see.normalized()) if see.length() > 0.2 else 0.0
	_awant = clampf(_awant + over * ROUND, _seat.from, _seat.to)
	var was := _s
	var e := Glide.ease_to(_s, _v, _want, 0.13, dt)
	_v = clampf(e.y, -FAST, FAST)
	_s = clampf(e.x, was - FAST * dt, was + FAST * dt)
	var ae := Glide.ease_to(_a, _av, _awant, 0.16, dt)
	_a = ae.x
	_av = ae.y
	if f.turn != 0.0:
		_turn_spit(f.turn, dt)
	var went := (_s - was) * _seat.way
	if went > 0.0004:
		_up = move_toward(_up, 0.0, dt / 0.09)
	elif went < -0.0004 or not _going:
		_up = move_toward(_up, 1.0, dt / 0.10)
	if went > 0.0:
		_did += went
	if _one and (_did > ONE or (_ends() - _s) * _seat.way < 0.012 and not _back):
		_going = false
		_one = false
	var fast := absf(_s - was) / maxf(dt, 0.001)
	var thin := lerpf(THIN, THICK, smoothstep(0.10, 0.70, fast))
	var had := _d
	var goal := _surface(_s + 0.012 * _seat.way) - thin * (1.0 - _up)
	_d = lerpf(_d, goal, 1.0 - exp(-absf(went) / 0.022 - dt * (9.0 if _up > 0.3 else 1.5)))
	if went > 0.0 and _up < 0.35:
		_steps.append_array([was, _s, _a - _seat.angle(), had, _d])
		_saw += went
	_tell += dt
	if _tell > 0.07 and not _steps.is_empty() or not f.cook.kitchen.linked():
		_tell = 0.0
		_send()
	return _pose()


## Nobody has to move: it goes on calmly along the meat, then back for the next stroke
func _by_itself(led: float, dt: float) -> void:
	if led * _seat.way < 0.0 or _led > 0.0 and _led < 0.25 and not _one:       # you have just led it somewhere
		return
	if _back:
		_want = move_toward(_want, _starts() if not _one else _clamp_s(_ends() - ONE * _seat.way), HOME * dt)
		_back = absf(_want - (_starts() if not _one else _clamp_s(_ends() - ONE * _seat.way))) > 0.002 or absf(_s - _want) > 0.03
	else:
		_want = _clamp_s(_want + CALM * dt * _seat.way)
		if (_ends() - _s) * _seat.way < 0.012 and not _one:
			_back = true
	if not _one and absf(_seat.on.speed) < 0.2:
		_seat.on.shove(SLOWLY * (signf(_seat.on.speed) if _seat.on.speed != 0.0 else 1.0), dt)


func _send() -> void:
	if not _steps.is_empty():
		_w.shave(_seat, _steps)
		_steps = PackedFloat32Array()


func _turn_spit(by: float, dt: float) -> void:
	_seat.on.shove(clampf(by / maxf(dt, 0.005) * 0.12, -1.2, 1.2), 0.15)


## The blade points away from whoever holds it and across in front of them, wherever they stand round the meat
func _point() -> void:
	var h := f.hand()
	var arm := _seat.point(_s, _a, _d) - f.cook.shoulder(h.side)
	var want := Vector3(arm.x, 0.0, arm.z).normalized() * 0.7 - f.cook.facing().x * h.side
	var is_ := _seat.side(_a).cross(_seat.along() * _seat.way).dot(want)
	if _tip == 0.0 or absf(is_) > 0.15:
		_tip = signf(is_) if is_ != 0.0 else 1.0


func _pose() -> Transform3D:
	var n := _seat.side(_a)
	var m := _seat.along() * _seat.way
	var t := n.cross(m) * _tip
	var y := -m * cos(LEAN) + n * sin(LEAN)
	var b := Basis(y.cross(-t), y, -t)
	var lift := 0.030 * smoothstep(0.0, 1.0, _up)
	var p := _seat.point(_s, _a, _d + lift) + t * 0.030 * sin(_saw * TAU / 0.13)      # it is drawn to and fro as it goes along
	return Transform3D(b, p - b * SPOT)


func work_at() -> Vector3:
	return _seat.point(lerpf(_s, _seat.roll.long() * 0.5, 0.72), _a, 0.10) + Vector3.DOWN * 0.06


func near() -> float:
	return 0.66 if _seat.stands() else 0.52


func low() -> float:
	return 0.45 if _seat.stands() else 0.20


func end(moved: float, seconds: float) -> void:
	_one = seconds < 0.28 and moved < 0.03
	_going = _one
	_send()


func busy() -> bool:
	return _one or _up < 0.9
