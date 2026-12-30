extends HandJob
## Two horses need one pole between them. You stand before the two shafts of the first cart, take one in each hand, and push them together in the middle. A click does
## it, or you move. See travel/train.gd (`pole`) and OpenCart.join

enum { TAKE, PUSH, DONE }

const LONG := 0.22               # how far you move for all of it, 1 = the height of the picture
const ON := 3.02                 # where the hands have them, from the hinge
const STANDS := 3.74             # and you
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
	return "side"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() and t.train.couple else null


func fits_place(held: Item, _hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid() or t.pole >= 1.0 or not t.t.wanted or not t.t.home() or t.t.moving:
		return false
	var me := t.t.cart.global_transform.affine_inverse() * Vector3(f.cook.place.x, 0, f.cook.place.y)
	if me.x < OpenCart.HALF.x + 1.6 or me.x > OpenCart.HALF.x + 5.2 or absf(me.z) > 2.2:
		return false
	return minf(Travel.off(f, _on(t, 1.6, 1.0), _on(t, 3.1, 1.0)), Travel.off(f, _on(t, 1.6, -1.0), _on(t, 3.1, -1.0))) < 0.26


func _on(t: Train, x: float, side: float) -> Vector3:
	return (t.t.cart.get_node("Shafts/Shaft_r" if side > 0.0 else "Shafts/Shaft_l") as Node3D).global_transform * Vector3(x, 0.062 if x > 2.9 else 0.02, 0.018 * side)


func begin(_item: Item, _at: Vector3) -> void:
	_t = 0.0
	_told = 0.0
	_self = false
	_what = TAKE
	_far = _train().pole


func lost() -> bool:
	var t := _train()
	return t == null or _what != DONE and t.t.moving


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t := _train()
	match _what:
		TAKE:
			if _t > 0.40 and f.hand().aim.origin.distance_to(_on(t, ON, -1.0 if f.hand().side > 0 else 1.0)) < 0.16 or _t > 1.4:
				_what = PUSH
				_t = 0.0
		PUSH:
			_told += dt
			_far = clampf(_far + (absf(drag.x) + absf(drag.y) * 0.5) / LONG, 0.0, 1.0)
			if _self:
				_far = move_toward(_far, 1.0, dt * lerpf(0.8, 1.5, sin(PI * _far)))
			if _told > 0.05 or _far >= 1.0:
				_told = 0.0
				t.act("join", [_far])
			if _far >= 1.0 and t.t.harness._joined > 0.985:
				Sfx.buzz(40)
				_what = DONE
				_t = 0.0
	return _hand_at(t, f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(_train(), f.other()), pace()]


## each hand has the shaft of its own side, for whoever looks at the cart
func _hand_at(t: Train, h: Hand) -> Transform3D:
	if _what == DONE:
		return PUT.lets_go(h, _was[h.number], _t)
	_was[h.number] = h.aim
	var x := t.t.cart.global_basis.x
	return h.clasp(_on(t, ON, -h.side), x, 0.026)


func pace() -> float:
	return lerpf(0.26, 0.12, smoothstep(0.1, 0.4, _t)) if _what == TAKE else lerpf(0.10, 0.03, smoothstep(0.0, 0.2, _t))


func stands() -> Variant:
	var t := _train()
	if t == null or _what == DONE:
		return null
	var p := t.t.cart.global_transform * Vector3(OpenCart.HALF.x + STANDS, 0, 0)
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var t := _train()
	return (_on(t, ON - 0.25, 1.0) + _on(t, ON - 0.25, -1.0)) * 0.5


func near() -> float:
	return 0.80


func low() -> float:
	return 0.62 if _what != DONE else 0.0


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 3.0 or _what == DONE and _t < 0.24


func forget() -> void:
	super()
	_what = DONE
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
