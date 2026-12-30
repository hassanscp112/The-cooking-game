extends HandJob
## The food cart is pulled to the first one by its rope: you take the rope in both hands and walk ahead at its side, friends push behind. When it is near enough you
## lay the loop over the pin at the back of the first cart. Hold it, or a click, and you go on until it hangs there or you walk away. See travel/train.gd

const FAR := 3.4                 # from so far you go to it by yourself
const LAYS := [0.42, 0.70]       # seconds until the loop is over the pin, and until it lies round it
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _self := false
var _on := false                 # we have asked for a place at it
var _had := false                # and had the rope in our hands
var _over := 0.0                 # since we let go
var _lay := 0.0                  # since we began to lay the loop over the pin
var _was := [Transform3D(), Transform3D()]


func title() -> String:
	return "pull"


func motion() -> String:
	return "hold"


func walks() -> bool:
	return true


func _train() -> Train:
	var t := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return t.train if t and t.cart and t.train.two() else null


func _at() -> Transform3D:
	var t := _train()
	return t.cart().cart.global_transform if t._shown else KitchenComes.NEW


func fits_place(held: Item, hit: Dictionary) -> bool:
	var t := _train()
	if t == null or held or f.other().held or f.cook.sits.is_valid() or t.held_up() != "":
		return false
	var at := _at()
	var means: bool = not hit.is_empty() and hit.collider.has_meta("kitchen_cart")
	for z: float in [-1.0, 1.0]:
		means = means or Travel.off(f, at * Vector3(1.5, 0.75, 0.30 * z), at * Vector3(Train.TIP.x, Train.TIP.y, Train.TIP.z * z)) < 0.16
	means = means or Travel.off(f, at * Vector3(Train.TIP.x, Train.TIP.y - 0.05, -Train.TIP.z), at * Vector3(Train.TIP.x, Train.TIP.y - 0.05, Train.TIP.z)) < 0.20
	if not means:
		return false
	var front := at * (Train.LEADS[1] as Vector3)
	var me := at.affine_inverse() * Vector3(f.cook.place.x, at.origin.y, f.cook.place.y)
	return me.x < 0.0 or Vector2(front.x - f.cook.place.x, front.z - f.cook.place.y).length() < FAR


func begin(_it: Item, _p: Vector3) -> void:
	_t = 0.0
	_over = 0.0
	_lay = 0.0
	_self = false
	_on = true
	_had = false
	_train().act("grab", [true])


func _has() -> bool:
	return _on and _train().pulls.has(f.cook.peer)


func lost() -> bool:
	return _train() == null


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	var t := _train()
	if _on and (t.hooked or _t > 0.8 and not _has()):
		_on = false                                            # it hangs there
	if _on and _has() and t.pulls[f.cook.peer] == 0 and t.arrived() and t.v < 0.12:
		_lay += dt
		if _lay > LAYS[1]:
			t.act("loop", [])
	if not _on:
		_over += dt
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


func _hand_at(h: Hand) -> Transform3D:
	if not _on or not _has():
		return PUT.lets_go(h, _was[h.number], _over) if not _on or _had else f.cook.rest_place(h.number)      # it may hang there already, and we hear it only in the next frame
	_had = true
	_was[h.number] = h.aim
	var t := _train()
	var at := _at()
	var all := t.at_cart(f.cook.peer)
	var p: Vector3 = at * (all[1 if h.side > 0.0 else 2] as Vector3)
	if t.pulls[f.cook.peer] != 0:
		return h.clasp(p, at.basis.z.normalized() if t.pulls[f.cook.peer] == 1 else at.basis.x.normalized(), 0.026)
	if _lay > 0.0:                                           # up over the pin, and down round it
		var pin := t.t.cart.global_transform * Train.HOOK + at.basis * (Vector3(-0.02, 0, -0.02) if h.side > 0.0 else Vector3(-0.11, 0, 0.05))      # each half of the rope stays on its own side, however the two carts stand to each other
		var up := lerpf(0.13, 0.03, smoothstep(LAYS[0], LAYS[1], _lay))
		p = p.lerp(pin + Vector3.UP * up, smoothstep(0.0, LAYS[0], _lay))
	var along := (at.basis.x + Vector3.DOWN * 0.15).lerp(at.basis * (Train.HOLDS[1][1] - Train.HOLDS[1][0]), t.aside())
	return h.clasp(p, along.normalized(), 0.012)


func pace() -> float:
	return lerpf(0.26, 0.04, smoothstep(0.15, 0.55, _t))


func stands() -> Variant:
	if not _on or not _has():
		return null
	var t := _train()
	var p := _at() * (t.at_cart(f.cook.peer)[0] as Vector3) + t.runs() * 0.05
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	if not _on or not _has():
		return f.cook.head - f.cook.gaze().z
	var t := _train()
	var at := _at()
	var lead: bool = t.pulls[f.cook.peer] == 0
	var p := at * (t.at_cart(f.cook.peer)[0] as Vector3) + at.basis.x * 1.2 + Vector3.UP * 1.0      # one looks where one goes, over one's own hands
	if not lead:
		return p
	var me := at * (t.at_cart(f.cook.peer)[0] as Vector3)      # one looks at the cart that comes after one, and turns round to the hook as evenly as one steps aside
	var back := at * Vector3(1.75, 0.62, 0) - me
	var on := t.t.cart.global_transform * Train.HOOK - me
	var e := t.turned()
	var from := atan2(back.x, back.z)
	var round_ := angle_difference(from, atan2(on.x, on.z))
	if at.basis.z.dot(Vector3(sin(from + round_ * 0.5), 0, cos(from + round_ * 0.5))) > 0.0:      # over the side where the rope is
		round_ -= signf(round_) * TAU
	var far := lerpf(Vector2(back.x, back.z).length(), Vector2(on.x, on.z).length(), e)
	return me + Vector3(sin(from + round_ * e) * far, lerpf(back.y, on.y, e), cos(from + round_ * e) * far)


func near() -> float:
	return lerpf(2.2, 1.0, _train().aside()) if _lay <= 0.0 and _train() else 0.75


func end(_moved: float, seconds: float) -> void:
	_self = seconds < 0.35
	if not _self:
		_gone()


func _gone() -> void:
	if _on:
		_on = false
		if _train():
			_train().act("grab", [false])


func busy() -> bool:
	return _self and _on or not _on and _over < 0.22


func forget() -> void:
	super()
	_gone()
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
