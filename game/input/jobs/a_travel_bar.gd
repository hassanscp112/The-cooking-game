extends HandJob
## The second horse stands beside the first and has its bar on its back. Both hands take it there, you go back along the horse with it while the two ropes run off
## its ends, and hang it into the chain at the front of the cart. A click does it, or you pull. The same place undoes it again as long as something still has
## to go off the cart. See travel/train.gd and travel/traces.gd

enum { DRAW, REACH, TIE, UNDO, DONE }

const LONG := 0.45               # how far you move for all of it, 1 = the height of the picture
const APART := 0.10              # the hands from the middle of the bar
const SIDE := 0.80               # and you from it
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _far := 0.0
var _told := 0.0
var _what := DONE
var _self := false
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "harness"


func motion() -> String:
	return "down"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() and t.train.traces else null


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid() or not t.second_ready() or t.t.moving or t.tied and (not t.t.home() or t.t.loaded()):
		return false
	var bar := t.traces.bar_at(t.bar)
	if Vector2(bar.origin.x - f.cook.place.x, bar.origin.z - f.cook.place.y).length() > 2.2:
		return false
	if (Vector3(f.cook.place.x, 0, f.cook.place.y) - t.horse().position).dot(t.horse().global_basis.x) > -0.3:      # at its left, where nobody else stands
		return false
	return Travel.off(f, bar * Vector3(-Traces.HALF, 0, 0), bar * Vector3(Traces.HALF, 0, 0)) < 0.16


func begin(_on: Item, _p: Vector3) -> void:
	_t = 0.0
	_told = 0.0
	_self = false
	_what = UNDO if _train().tied else DRAW
	_far = _train().bar


func lost() -> bool:
	var t := _train()
	return t == null or _what != DONE and not t.second_ready()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _train()
	match _what:
		DRAW:
			if _t > 0.34:
				_told += dt
				_far = clampf(_far + (absf(drag.y) + absf(drag.x) * 0.5) / LONG, 0.0, 1.0)
				if _self:
					_far = move_toward(_far, 1.0, dt * lerpf(0.55, 0.95, sin(PI * _far)))
				if _told > 0.05 or _far >= 1.0:
					_told = 0.0
					t.act("draw", [_far])
				if _far >= 1.0 and t.traces.drawn > 0.985:
					_next(REACH)
		REACH:
			t._bar_held = 0.0                                     # one hand has the bar, the other goes for the chain
			_told += dt
			if _told > 0.1:
				_told = 0.0
				t.act("draw", [1.0])
			if _t > 0.42:
				t.act("tie", [true])
				Sfx.buzz(40)
				_next(TIE)
		TIE:
			if _t > 0.46:
				_next(DONE)
		UNDO:
			if _t > 0.40:
				t.act("tie", [false])
				_next(DONE)
	return _hand_at(t, f.hand())


func _next(what: int) -> void:
	_what = what
	_t = 0.0


func left(_dt: float) -> Variant:
	return [_hand_at(_train(), f.other()), pace()]


## the hand nearer to the cart does up the chain, the other one keeps the bar
func _hand_at(t: Train, h: Hand) -> Transform3D:
	if _what == DONE:
		return PUT.lets_go(h, _was[h.number], _t)
	_was[h.number] = h.aim
	var to_cart := -t.t.cart.global_basis.x
	var behind: bool = f.cook.facing().x.dot(to_cart) * h.side > 0.0
	if behind and _what in [REACH, TIE, UNDO]:
		return h.clasp(t.traces.chain_end(), Vector3.UP.lerp(t.t.cart.global_basis.x, 0.3).normalized(), 0.012)
	var along := t.traces.along()
	var far := APART if behind == (_what == DRAW) else -APART      # one behind the other
	return h.clasp(t.traces.grip(far if _what == DRAW else -APART), along, 0.024)


func pace() -> float:
	match _what:
		DRAW:
			return lerpf(0.26, 0.03, smoothstep(0.12, 0.36, _t))
		REACH:
			return lerpf(0.20, 0.06, smoothstep(0.10, 0.40, _t))
	return lerpf(0.12, 0.04, smoothstep(0.0, 0.2, _t))


## beside the bar, and back along the horse with it
func stands() -> Variant:
	var t := _train()
	if t == null or _what == DONE:
		return null
	var p := t.traces.bar_at(t.traces.drawn).origin - t.horse().global_basis.x * SIDE
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var t := _train()
	return t.traces.grip(0.0) + Vector3.UP * 0.05


func near() -> float:
	return 0.74


func low() -> float:
	var t := _train()
	return 0.50 * smoothstep(0.5, 1.0, t.traces.drawn) if t and _what != DONE else 0.0


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 4.0 or _what == DONE and _t < 0.24


func forget() -> void:
	super()
	_what = DONE
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
