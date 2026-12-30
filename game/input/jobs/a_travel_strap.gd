extends HandJob
## The two horses stand side by side at the pole. From the front you take the short rope that hangs at the collar of the second one, and hang its end into the ring of the
## first. Then one hand lifts the end of the pole from the ground, the other draws the rope over it, and the pole hangs between the two: now they turn together.
## A click does it all, or you move. See travel/train.gd and travel/couple.gd

enum { TAKE, BRING, BEND, LIFT, DONE }

const STANDS := 0.90             # so far before the rings: between the two heads
const ON := 2.93                 # where a hand has the pole, from its hinge
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _far := 0.0                  # 0 at the second horse, 1 at the ring of the first
var _what := DONE
var _self := false
var _was := [Transform3D(), Transform3D()]
var _told := 0.0
var _two := false                # both hands are at work


func title() -> String:
	return "harness"


func motion() -> String:
	return "side"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() and t.train.couple else null


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid() or not t.side_by_side() or t.hung or t.strap_of or Travel.moving:
		return false
	var a := t.couple.ring(1)
	var b := t.couple.ring(0)
	var me := Vector3(f.cook.place.x, 0, f.cook.place.y) - (a + b) * 0.5 * Vector3(1, 0, 1)
	if me.length() > 2.6 or -me.dot(t.horse().global_basis.z) < 0.55:
		return false
	return minf(Travel.off(f, a, b), minf(Travel.off(f, a, t.couple.end()), Travel.off(f, t.couple.middle(), t.couple.pole_end()))) < 0.22


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_far = 0.0
	_told = 0.0
	_self = false
	_two = _train().strap
	_what = BEND if _two else TAKE


func lost() -> bool:
	var t := _train()
	return t == null or _what != DONE and (not t.side_by_side() or t.hung or t.strap and _what in [TAKE, BRING])


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _train()
	var much := absf(drag.x) + absf(drag.y)
	match _what:
		TAKE:
			if _t > 0.42 and f.hand().aim.origin.distance_to(t.couple.end()) < 0.14 or _t > 1.1:
				t.act("take_strap", [true])
				_next(BRING)
		BRING:
			_far = clampf(_far + much / 0.25, 0.0, 1.0)
			if _self:
				_far = move_toward(_far, 1.0, dt * lerpf(1.2, 2.4, sin(PI * _far)))
			if _far >= 1.0 and _t > 0.30:
				t.act("strap", [])
				Sfx.buzz(30)
				_next(BEND)
		BEND:                                                 # one hand down to the end of the pole, the other to the bow of the rope
			if _t > 0.24:
				_two = true
			if _t > 0.80 and f.hand().aim.origin.distance_to(_on_pole(t)) < 0.16 or _t > 1.8:
				_far = 0.0
				_next(LIFT)
		LIFT:
			_told += dt
			_far = clampf(_far + much / 0.30, 0.0, 1.0)
			if _self:
				_far = move_toward(_far, 1.0, dt * lerpf(0.7, 1.3, sin(PI * _far)))
			if _told > 0.05 or _far >= 1.0:
				_told = 0.0
				t.act("hang", [minf(_far, 0.995)])
			if _far >= 1.0 and t.t.harness.up > 0.975:
				t.act("hang", [1.0])
				Sfx.buzz(40)
				_next(DONE)
	return _hand_at(t, f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(_train(), f.other()), pace()] if _two else null


func _on_pole(t: Train) -> Vector3:
	return t.couple.shafts() * Vector3(ON, 0.050, 0)


## the first hand has the end of the rope, and then the pole; the other one the bow of the rope
func _hand_at(t: Train, h: Hand) -> Transform3D:
	if _what == DONE:
		return PUT.lets_go(h, _was[h.number], _t)
	_was[h.number] = h.aim
	var x := t.t.cart.global_basis.x
	var z := t.t.cart.global_basis.z
	if h != f.hand():
		return h.clasp(t.couple.bow() + x * 0.012, z, 0.014)
	if _what == BEND or _what == LIFT:
		return h.clasp(_on_pole(t), x, 0.040)
	var a: Vector3 = t.couple.end()
	var p := a if _what == TAKE else (t.couple.ring(1) + Vector3.DOWN * 0.035).lerp(t.couple.ring(0) + Vector3.DOWN * 0.03, _far) + x * 0.11 * sin(PI * _far)
	return h.clasp(p, Vector3.UP.lerp(z, 0.5 * sin(PI * _far)).normalized(), 0.014)


func _next(what: int) -> void:
	_what = what
	_t = 0.0


func pace() -> float:
	return {TAKE: 0.26, BRING: lerpf(0.10, 0.05, _far), BEND: 0.24, LIFT: lerpf(0.12, 0.035, smoothstep(0.0, 0.25, _t))}.get(_what, 0.12)


func stands() -> Variant:
	var t := _train()
	if t == null or _what == DONE:
		return null
	var p := t.couple.middle() - t.horse().global_basis.z * STANDS
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var t := _train()
	var m := t.couple.middle() + Vector3.DOWN * 0.05
	return m.lerp(t.couple.pole_end(), 0.65) if _what in [BEND, LIFT] else m


func low() -> float:
	var t := _train()
	return 0.60 * (1.0 - smoothstep(0.1, 0.9, t.t.harness.up)) if t and _what in [BEND, LIFT] else 0.0


func near() -> float:
	return 0.76


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 3.5 or _what == DONE and _t < 0.24


func forget() -> void:
	super()
	var t := _train()
	if t and t.strap_of == f.cook.peer and not t.strap:      # called away: it hangs there again
		t.act("take_strap", [false])
	_what = DONE
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
