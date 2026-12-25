class_name HoldOn
## An empty hand that holds on to something soft whose end moves about: a strip of skin, the edge of a bread. Like Hand.clasp(), but once its
## thumb points one way it stays that way, and it never swings round, however the end twists.

var _t := Vector3.ZERO           # where the thumb points
var _w := Vector3.ZERO           # where the wrist lies
var _what := -1.0
var _new := true


## Is this another end than the last time? Then the hand lets go and has to travel
func fresh(what: float) -> bool:
	_new = what != _what
	_what = what
	return _new


## Ask fresh() first
func at(h: Hand, place: Vector3, along: Vector3, r: float) -> Transform3D:
	along = along.normalized()
	var d := (h.cook.shoulder(h.side) - place + h.cook.facing() * Vector3(h.side * 0.12, -0.22, 0.10)).normalized()
	if _t == Vector3.ZERO:
		_t = along if Grips.strain(along, d, Vector3.UP, h.side) < Grips.strain(-along, d, Vector3.UP, h.side) else -along
		_w = d
	if along.dot(_t) < 0.0:
		along = -along
	_t = along if _new else _t.slerp(along, 0.35).normalized()
	var to := d - _t * d.dot(_t)
	_w = _w - _t * _w.dot(_t)
	_w = _w.normalized() if _w.length() > 0.05 else _t.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	if to.length() > 0.05 and _w.dot(to) > -0.98 * to.length():
		_w = _w.slerp(to.normalized(), smoothstep(0.05, 0.40, to.length()) * (1.0 if _new else 0.35)).normalized()
	h.mood = "steady"
	h.reach_to = null
	h.push = r * 10.0                                          # friends hear of it this way
	return Grips.fist_at(_t, _w, Grips.lean_for(_t, d), h.side, place, r)
