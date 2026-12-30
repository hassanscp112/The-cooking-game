extends HandJob
## The two horses stand side by side. From the front you take the short rope that hangs from the collar of the second one, and hang it into the ring on the collar
## of the first: now they turn together. A click does it, or you move to the side. See travel/train.gd and travel/traces.gd

enum { TAKE, BRING, DONE }

const STANDS := 0.86             # so far before the rings: between the two heads
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _far := 0.0                  # 0 at the second horse, 1 at the ring of the first
var _what := DONE
var _self := false
var _was := Transform3D()


func title() -> String:
	return "harness"


func motion() -> String:
	return "side"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() and t.train.traces else null


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid() or not t.second_ready() or not t.t.hitched or t.strap or t.strap_of or Travel.moving:
		return false
	var a := t.traces.ring_of_second()
	var b := t.traces.ring_of_first()
	var me := Vector3(f.cook.place.x, 0, f.cook.place.y) - (a + b) * 0.5 * Vector3(1, 0, 1)
	if me.length() > 2.6 or -me.dot(t.horse().global_basis.z) < 0.55:
		return false
	return minf(Travel.off(f, a, b), Travel.off(f, a, t.traces.strap_end())) < 0.20


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_far = 0.0
	_self = false
	_what = TAKE


func lost() -> bool:
	var t := _train()
	return t == null or _what != DONE and (not t.second_ready() or not t.t.hitched or t.strap)


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _train()
	var h := f.hand()
	match _what:
		TAKE:
			if _t > 0.42 and h.aim.origin.distance_to(t.traces.strap_end()) < 0.14 or _t > 1.1:
				t.act("take_strap", [true])
				_next(BRING)
		BRING:
			_far = clampf(_far + (absf(drag.x) + absf(drag.y) * 0.5) / 0.30, 0.0, 1.0)
			if _self:
				_far = move_toward(_far, 1.0, dt * lerpf(1.2, 2.4, sin(PI * _far)))
			if _far >= 1.0 and _t > 0.30:
				t.act("strap", [])
				Sfx.buzz(40)
				_next(DONE)
	if _what == DONE:
		return PUT.lets_go(h, _was, _t)
	_was = h.aim
	var a: Vector3 = t.traces.strap_end() if _what == TAKE else t.traces.held_first()
	var p := a.lerp(t.traces.ring_of_first() + Vector3.DOWN * 0.03, _far) - t.horse().global_basis.z * 0.10 * sin(PI * _far)
	return h.clasp(p, Vector3.UP.lerp(t.horse().global_basis.x, 0.7 * _far).normalized(), 0.014)


func _next(what: int) -> void:
	_what = what
	_t = 0.0


func pace() -> float:
	return {TAKE: 0.26, BRING: lerpf(0.10, 0.05, _far)}.get(_what, 0.12)


func stands() -> Variant:
	var t := _train()
	if t == null or _what == DONE:
		return null
	var p := (t.traces.ring_of_first() + t.traces.ring_of_second()) * 0.5 - t.horse().global_basis.z * STANDS
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var t := _train()
	return (t.traces.ring_of_first() + t.traces.ring_of_second()) * 0.5 + Vector3.DOWN * 0.05


func near() -> float:
	return 0.76


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 3.0 or _what == DONE and _t < 0.24


func forget() -> void:
	super()
	var t := _train()
	if t and t.strap_of == f.cook.peer and not t.strap:      # called away: it hangs there again
		t.act("take_strap", [false])
	_what = DONE
	f.hand().push = 0.0
