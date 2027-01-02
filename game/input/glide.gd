class_name Glide
extends RefCounted
## Moves something the way a calm hand would: it never jumps, it goes on from the speed and the push it already has, and it eases in and out.
## `reach` is at a goal at an exact moment and moves along with it from then on.
## `follow` does the same with its own clock, or, for a goal that hops about, runs after it loosely.

const HOP := 0.03                # a goal that jumps further than this in one frame is a new goal
const TWIST := 0.15              # the same, radians
const STOPS := 4.0               # metres a second: a knife that comes down on the board stops this suddenly, and is still on its way to the same goal
const ROLLS := 0.34              # and its blade lies down on it within one frame
const FLEES := 9.0               # metres a second, the fastest a goal may move
const SPINS := 30.0              # radians a second

var x := Transform3D()           # where it is
var v := Vector3.ZERO            # metres a second
var w := Vector3.ZERO            # radians a second
var _a := Vector3.ZERO           # how both of these are changing
var _aw := Vector3.ZERO
var _g := Transform3D()          # the goal a frame ago
var _gv := Vector3.ZERO
var _gw := Vector3.ZERO
var _e := Vector3.ZERO           # how far off the goal, and how fast that changes
var _ev := Vector3.ZERO
var _r := Vector3.ZERO
var _rv := Vector3.ZERO
var _step := 0                   # 0 new goal, 1 seen once, 2 on the way
var _left := 0.0


## A place that is no place (something divided by nothing, or one that was never found) would stay in here for good, spread to what the hand
## touches and from there to all friends. So nobody goes there, and the log says who asked for it
static func lost(at: Transform3D, who: String) -> bool:
	if at.is_finite():
		return false
	push_error("no place for %s: %s" % [who, at])
	return true


func set_to(at: Transform3D) -> void:
	if lost(at, "a hand"):
		return
	x = at.orthonormalized()
	v = Vector3.ZERO
	w = Vector3.ZERO
	turn_to()
	_a = Vector3.ZERO
	_aw = Vector3.ZERO


## the same movement goes on, only measured from somewhere else on the thing
func moved_to(at: Transform3D) -> void:
	if lost(at, "a hand"):
		return
	x = at.orthonormalized()
	turn_to()


## everything it is about turned round the middle: that from which it is measured has turned the other way
func turned_by(b: Basis) -> void:
	x = Transform3D(b, Vector3.ZERO) * x
	v = b * v
	w = b * w
	_a = b * _a
	_aw = b * _aw
	_g = Transform3D(b, Vector3.ZERO) * _g
	_gv = b * _gv
	_gw = b * _gw
	_e = b * _e
	_ev = b * _ev
	_r = b * _r
	_rv = b * _rv


## it goes on as before, only no faster down than this, metres a second
func sinks_no_more(most: float) -> void:
	v.y = maxf(v.y, -most)
	_a.y = maxf(_a.y, 0.0)


## no later than in so many seconds: you stop here, and what is on a longer way would fly on without you
func there_by(secs: float) -> void:
	_left = minf(_left, secs)


## the goal is a different one from now on
func turn_to() -> void:
	_step = 0


## be there in `left` seconds
func reach(goal: Transform3D, left: float, dt: float) -> void:
	if dt <= 0.0 or lost(goal, "a hand on its way"):
		return
	goal = goal.orthonormalized()
	if _step == 0:                                             # one frame just on as before, to see how the goal moves
		_step = 1
		_g = goal
		if left > dt * 1.01:
			x.origin += v * dt
			x.basis = _spin(w * dt) * x.basis
			return
	var gv := (goal.origin - _g.origin) / dt
	var gw := _turned(goal.basis * _g.basis.inverse()) / dt
	if gv.length() > FLEES or gw.length() > SPINS:              # no goal moves like that: it is another one. From here to there, or the hand would leap as far as the goal did
		gv = Vector3.ZERO
		gw = Vector3.ZERO
		_g = goal
		_step = 1
	if _step == 1:
		_step = 2
		_e = x.origin - _g.origin
		_ev = (v - gv).limit_length((_e.length() * 4.0 + 0.35) / maxf(left, dt))      # a hand that was rushing off somewhere else would swing far past it first, and through the table
		_r = _turned(x.basis * _g.basis.inverse())
		_rv = w - gw
	if left <= dt * 1.01:
		_e = Vector3.ZERO
		_ev = Vector3.ZERO
		_r = Vector3.ZERO
		_rv = Vector3.ZERO
		_a = Vector3.ZERO
		_aw = Vector3.ZERO
	else:
		var p := _soft(_e, _ev, _a, left, dt)
		_e = p[0]
		_ev = p[1]
		_a = p[2]
		var q := _soft(_r, _rv, _aw, left, dt)
		_r = q[0]
		_rv = q[1]
		_aw = q[2]
	x = Transform3D(_spin(_r) * goal.basis, goal.origin + _e)
	v = gv + _ev
	w = gw + _rv
	_g = goal
	_gv = gv
	_gw = gw


## `time`: seconds until it is there, or as good as there when it is `loose`. `brisk`: the goal itself moves as suddenly as a chopping knife, that is no
## new goal: once it is there it stays exactly on it
func follow(goal: Transform3D, time: float, dt: float, loose := false, brisk := false) -> void:
	if dt <= 0.0 or lost(goal, "a hand that follows"):
		return
	if loose:
		_run_after(goal.orthonormalized(), time, dt)
		return
	if _step == 0:
		_left = time
	elif _step == 2 and (((goal.origin - _g.origin) - _gv * dt).length() > (maxf(HOP, STOPS * dt) if brisk else HOP) or (_turned(goal.basis.orthonormalized() * _g.basis.inverse()) - _gw * dt).length() > (ROLLS if brisk else TWIST)):
		_step = 0
		_left = maxf(_left, time * 0.7)
	reach(goal, _left, dt)
	_left = maxf(0.0, _left - dt)


func _run_after(goal: Transform3D, time: float, dt: float) -> void:
	_step = 0
	var o := 7.5 / maxf(time, 0.03)
	var p := _spring(x.origin - goal.origin, v, _a, o, dt)
	x.origin = goal.origin + p[0]
	v = p[1]
	_a = p[2]
	var q := _spring(_turned(x.basis * goal.basis.inverse()), w, _aw, o, dt)
	x.basis = _spin(q[0]) * goal.basis
	w = q[1]
	_aw = q[2]


## a spring that never swings over and whose pull also starts softly
static func _spring(e: Vector3, s: Vector3, a: Vector3, o: float, t: float) -> Array[Vector3]:
	var k := exp(-o * t)
	var c1 := s + e * o
	var c2 := (a + s * (2.0 * o) + e * (o * o)) * 0.5
	var p := e + (c1 + c2 * t) * t
	var d := c1 + c2 * (2.0 * t)
	return [p * k, (d - p * o) * k, (c2 * 2.0 - d * (2.0 * o) + p * (o * o)) * k]


## one step along the smoothest way (least jerk) that brings place, speed and push to zero after `n` seconds
static func _soft(e: Vector3, s: Vector3, a: Vector3, n: float, t: float) -> Array[Vector3]:
	var c3 := (e * -20.0 - s * (12.0 * n) - a * (3.0 * n * n)) / (2.0 * n * n * n)
	var c4 := (e * 30.0 + s * (16.0 * n) + a * (3.0 * n * n)) / (2.0 * n * n * n * n)
	var c5 := (e * -12.0 - s * (6.0 * n) - a * (n * n)) / (2.0 * n * n * n * n * n)
	return [e + (s + (a * 0.5 + (c3 + (c4 + c5 * t) * t) * t) * t) * t,
		s + (a + (c3 * 3.0 + (c4 * 4.0 + c5 * (5.0 * t)) * t) * t) * t,
		a + (c3 * 6.0 + (c4 * 12.0 + c5 * (20.0 * t)) * t) * t]


static func _turned(b: Basis) -> Vector3:
	var q := b.get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var s := Vector3(q.x, q.y, q.z)
	var n := s.length()
	return s * (2.0 * atan2(n, q.w) / n) if n > 1e-7 else Vector3.ZERO


static func _spin(r: Vector3) -> Basis:
	var n := r.length()
	return Basis(r / n, n) if n > 1e-7 else Basis()


## the same for a single number: [value, speed] after one frame
static func ease_to(now: float, speed: float, goal: float, time: float, dt: float) -> Vector2:
	var o := 4.74 / maxf(time, 0.02)
	var k := exp(-o * dt)
	var e := now - goal
	var c := speed + e * o
	return Vector2(goal + (e + c * dt) * k, (speed - c * (o * dt)) * k)
