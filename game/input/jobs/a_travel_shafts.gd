extends HandJob
## The horse stands before the cart: both hands take a shaft at its end, lift it to the collar, and do up the leather loop and the chain. The other
## shaft comes along, they are one piece. A click does it, or you move up. The same place undoes it again, while something still has to go off the
## cart. See travel/travel.gd and travel/harness.gd
## The horse that came with the food cart is undone the same way: then what stands here for Travel is KitchenComes, see journey/kitchen_comes.gd

enum { LIFT, TIE, UNDO, DONE }

const PUT = preload("res://input/jobs/a_travel_put.gd")
const LONG := 0.24               # how far you move for all of it, 1 = the height of the picture
const ON := [2.78, 2.38]         # where the hands have it, from its hinge

var _t := 0.0
var _far := 0.0
var _told := 0.0
var _what := DONE
var _self := false
var _was := [Transform3D(), Transform3D()]
var _ours := false               # it is the food cart, with the horse that came with it
var _side := 1.0                 # which of the two: 1 the travelers' side of the cart


func title() -> String:
	return "harness"


func motion() -> String:
	return "up"


## the one whose shafts they are: Travel, or KitchenComes
func _travel() -> Variant:
	if _ours:
		var j := f.cook.kitchen.get_node("Journey") as Journey
		return j.kitchen_cart if j.kitchen_cart and j.kitchen_cart.cart else null
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t if t and t.cart else null


func walks() -> bool:
	return true


func fits_place(held: Item, _hit: Dictionary) -> bool:
	_ours = Journey.on and (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart.stage == KitchenComes.PAID
	var t: Variant = _travel()
	if t == null:
		return false
	if held or f.other().held or f.cook.sits.is_valid() or not t.ready_for_it() or Travel.moving or t.hitched and (t.loaded() or not t.home()):
		return false
	if not _ours and t.train.two():                             # then they are one pole, see a_travel_pole.gd
		return false
	_side = signf((t.cart.global_transform.affine_inverse() * Vector3(f.cook.place.x, 0, f.cook.place.y)).z)
	var tip := _on_shaft(t, ON[0])
	if Vector2(tip.x - f.cook.place.x, tip.z - f.cook.place.y).length() > 1.9:
		return false
	if t.hitched:
		return Travel.off(f, tip, t.harness.ring_at(_side)) < 0.16
	return minf(Travel.off(f, _on_shaft(t, 1.5), tip), Travel.off(f, tip, t.harness.ring_at(_side))) < 0.22


func _on_shaft(t: Variant, x: float) -> Vector3:
	return (t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(x, 0.03 if x > 2.6 else 0.008, (KitchenComes.WIDE if _ours else 0.366) * _side)


func begin(_on: Item, _at: Vector3) -> void:
	_t = 0.0
	_told = 0.0
	_self = false
	_what = UNDO if _travel().hitched else LIFT
	_far = _travel().shaft


func lost() -> bool:
	var t: Variant = _travel()
	return t == null or _what != DONE and not t.ready_for_it()


func frame(dt: float, drag: Vector2) -> Transform3D:
	_t += dt
	var t: Variant = _travel()
	match _what:
		LIFT:
			if _t > 0.28:
				_told += dt
				_far = clampf(_far + (absf(drag.y) + absf(drag.x) * 0.5) / LONG, 0.0, 1.0)
				if _self:
					_far = move_toward(_far, 1.0, dt * lerpf(1.5, 2.2, sin(PI * _far)))
				if _told > 0.07 or _far >= 1.0:
					_told = 0.0
					t.act("lift", [_far])
				if _far >= 1.0 and t.harness.up > 0.985:
					t.act("hitch", [true])
					Sfx.buzz(40)
					_what = TIE
					_t = 0.0
		TIE:
			if _t > 0.50:
				_what = DONE
				_t = 0.0
		UNDO:
			if _t > 0.35:
				t.act("hitch", [false])
				_what = DONE
				_t = 0.0
	return _hand_at(t, f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(_travel(), f.other()), pace()]


## the hand nearer to the horse's head does up the chain, the other one keeps the shaft up
func _hand_at(t: Variant, h: Hand) -> Transform3D:
	if _what == DONE:
		return PUT.lets_go(h, _was[h.number], _t)
	_was[h.number] = h.aim
	var ahead: bool = f.cook.facing().x.dot(t.cart.global_basis.x) * h.side > 0.0
	var along := (t.cart.get_node("Shafts") as Node3D).global_basis.x.normalized()
	if ahead and _what != LIFT:
		var p: Vector3 = t.harness.chain_end(_side)
		return h.clasp(p, Vector3.UP.lerp(along, 0.3).normalized(), 0.012)
	h.mood = "steady"
	return h.clasp(_on_shaft(t, ON[0 if ahead else 1]), along, 0.034)


func pace() -> float:
	if _what == LIFT:
		return lerpf(0.24, 0.03, smoothstep(0.10, 0.34, _t))
	return lerpf(0.16, 0.05, smoothstep(0.0, 0.2, _t))


func stands() -> Variant:
	var t: Variant = _travel()
	if t == null or _what == DONE:
		return null
	var p: Vector3 = t.cart.global_transform * Vector3(OpenCart.HALF.x + (ON[0] + ON[1]) * 0.5, 0, _side * 1.02)
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var t: Variant = _travel()
	return (_on_shaft(t, ON[0]) + _on_shaft(t, ON[1])) * 0.5 + Vector3.UP * 0.10


func near() -> float:
	return 0.70


func low() -> float:
	return 0.62 * (1.0 - smoothstep(0.0, 0.75, _travel().shaft)) if _what == LIFT and _travel() else 0.0


func end(_moved: float, _seconds: float) -> void:
	_self = true


func busy() -> bool:
	return _what != DONE and _t < 2.5 or _what == DONE and _t < 0.24


func forget() -> void:
	super()
	_what = DONE
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
