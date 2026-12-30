extends HandJob
## Two carts are moved by hand when the kitchen has come: you go between the shafts, take one in each hand, and pull (or, with the old cart, push). Friends
## take hold at the back, then it goes faster. Hold it, or a click, and you go on until it stands or you walk away. See journey/kitchen_comes.gd

const FAR := 3.6                 # from so far you go to the shafts by yourself
const AHEAD := 1.2
const PUT = preload("res://input/jobs/a_travel_put.gd")

var _t := 0.0
var _self := false
var _on := false                 # we have asked for a place at it
var _over := 0.0                 # since we let go
var _was := [Transform3D(), Transform3D()]
var _at := KitchenComes.NONE     # which cart


func title() -> String:
	var k := _cart()             # there is none in the endless game, and every job is asked for its title there too
	return "pull" if k and k.stage == KitchenComes.MOVED else "push"


func motion() -> String:
	return "hold"


func walks() -> bool:
	return true


func _cart() -> KitchenComes:
	return (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart


func fits_place(held: Item, hit: Dictionary) -> bool:
	if not Journey.on or held or f.other().held or f.cook.sits.is_valid():
		return false
	var k := _cart()
	var it := k.to_move()
	if it == null or not _means(k, it, hit):
		return false
	var front := it.global_transform * Vector3(OpenCart.HALF.x + 2.4, 0, 0)
	if Vector2(front.x - f.cook.place.x, front.z - f.cook.place.y).length() > FAR and 0 not in k.pulls.values():
		return false
	return k.held_up() == ""


## one of its shafts, or the cart itself
func _means(k: KitchenComes, it: Node3D, hit: Dictionary) -> bool:
	if not hit.is_empty():
		if k.stage == KitchenComes.MOVED and hit.collider.has_meta("kitchen_cart"):
			return true
		if k.stage == KitchenComes.FREE and k._travel().is_cart(hit.collider):
			return true
	var shafts := (it.get_node("Shafts") as Node3D).global_transform
	for z: float in [-0.37, 0.37]:
		if Travel.off(f, shafts * Vector3(0.1, 0, z), shafts * Vector3(2.95, 0.04, z)) < 0.20:
			return true
	return false


func begin(_it: Item, _p: Vector3) -> void:
	_t = 0.0
	_over = 0.0
	_self = false
	_on = true
	_at = _cart().stage
	_cart().act("grab", [true])


func _has() -> bool:
	return _on and _cart().pulls.has(f.cook.peer)


func lost() -> bool:
	return false


func frame(dt: float, _drag: Vector2) -> Transform3D:
	_t += dt
	if _on and (_cart().stage != _at or _t > 0.8 and not _has()):
		_on = false                                            # it stands
	if not _on:
		_over += dt
	return _hand_at(f.hand())


func left(_dt: float) -> Variant:
	return [_hand_at(f.other()), pace()]


func _hand_at(h: Hand) -> Transform3D:
	if not _on or not _has():
		return PUT.lets_go(h, _was[h.number], _over) if not _on else f.cook.rest_place(h.number)
	_was[h.number] = h.aim
	var k := _cart()
	var to := k.to_move().global_transform
	var all := k.at_cart(f.cook.peer)
	var p: Vector3 = all[1 if h.side > 0.0 else 2]
	if k.pulls[f.cook.peer] == 0:                            # as high as the shafts are now
		var s := (k.to_move().get_node("Shafts") as Node3D).global_transform
		p = s * Vector3(p.x - OpenCart.HALF.x, 0.0, p.z)
		return h.clasp(p, s.basis.x.normalized(), 0.034)
	return h.clasp(to * p, to.basis.z.normalized(), 0.026)


func pace() -> float:
	return lerpf(0.24, 0.03, smoothstep(0.15, 0.55, _t))


func stands() -> Variant:
	if not _on or not _has():
		return null
	var k := _cart()
	var p: Vector3 = k.to_move().global_transform * (k.at_cart(f.cook.peer)[0] as Vector3) + k.runs() * 0.05
	return Vector2(p.x, p.z)


func work_at() -> Vector3:
	var k := _cart()
	if not _on or not _has():
		return f.cook.head - f.cook.gaze().z
	var to := k.to_move().global_transform                    # one looks where one goes, over one's own hands
	var p := to * (k.at_cart(f.cook.peer)[0] as Vector3)
	var on := to.basis.x * (1.0 if k.stage == KitchenComes.MOVED or k.pulls[f.cook.peer] != 0 else -1.0)
	return p + on * AHEAD + Vector3.UP * 1.00


func near() -> float:
	return AHEAD


func end(_moved: float, seconds: float) -> void:
	_self = seconds < 0.35
	if not _self:
		_gone()


func _gone() -> void:
	if _on:
		_on = false
		_cart().act("grab", [false])


func busy() -> bool:
	return _self and _on or not _on and _over < 0.2


func forget() -> void:
	super()
	_gone()
	for h: Hand in [f.hand(), f.other()]:
		h.push = 0.0
