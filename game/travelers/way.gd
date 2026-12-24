class_name Way
## Takes a place in space from wherever it is now to a goal, in a curve and in a given time, and then stays on the goal.
## The goal is a Callable that gives a Transform3D, so it may itself be moving.

var now := Transform3D()
var goal := Callable()
var _from := Transform3D()
var _high := Vector3.ZERO
var _t := 1.0
var _secs := 1.0
var _wait := 0.0
var quick := 1.0            # everything takes so much less time


func go(to: Callable, secs := 0.6, high := Vector3.ZERO, wait := 0.0) -> void:
	_from = now
	goal = to
	_high = high
	_secs = maxf(secs / quick, 0.001)
	_t = 0.0
	_wait = wait / quick


func jump(to: Callable) -> void:
	goal = to
	_t = 1.0
	now = to.call()


func busy() -> bool:
	return _t < 1.0


func frame(dt: float) -> Transform3D:
	if not goal.is_valid():
		return now
	if _wait > 0.0:
		_wait -= dt
		return now
	if _t >= 1.0:
		now = goal.call()
		return now
	_t = minf(1.0, _t + dt / _secs)
	var to: Transform3D = goal.call()
	var e := _t * _t * _t * (_t * (6.0 * _t - 15.0) + 10.0)
	var turn := minf(1.0, _t * 1.15)                         # the wrist gets there a little before the arm
	turn = turn * turn * (3.0 - 2.0 * turn)
	var q := _from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), turn)
	now = Transform3D(Basis(q), _from.origin.lerp(to.origin, e) + _high * sin(PI * e))
	return now
