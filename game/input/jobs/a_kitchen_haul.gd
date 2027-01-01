extends EasyJob
## Two carts are moved by hand when the kitchen has come: you go between the poles, take one in each hand and run: the old cart is pushed aside, the new one
## is pulled in. In the same go you turn round and push its two poles away under its floor, into their iron rings. Friends take hold at the back, then it
## goes faster. See journey/kitchen_comes.gd

const AHEAD := 1.2
const POLES := 0.22              # so much of the ring is putting the poles away
const PUSH := 1.25               # seconds for that
const TURNS := 0.35              # and until you have turned round to them
const ROOM := 4.50               # farther out one can't stand

var _at := KitchenComes.NONE     # which cart it was when it began
var _in := 0.0                   # seconds since it stands in the middle


func word() -> String:
	var k := _cart()
	return "" if k == null else "Push the old cart aside" if _stage() == KitchenComes.FREE else "Pull the new cart in" if _stage() == KitchenComes.MOVED else "Push the poles in"


func _cart() -> KitchenComes:
	return (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart


func _stage() -> int:
	return _at if on and _at != KitchenComes.IN else _cart().stage


func part() -> float:
	var k := _cart()
	if _stage() == KitchenComes.FREE:
		return k.back / KitchenComes.old_long() if k.stage == KitchenComes.FREE else 1.0
	if k.stage == KitchenComes.MOVED:
		return (1.0 - POLES) * inverse_lerp(KitchenComes.at_sale(), k._at_end, k.s)
	return 1.0 - POLES + POLES * minf(k.stowed[0], k.stowed[1]) if k.stage == KitchenComes.IN else 1.0


func why_not() -> String:
	return _cart().held_up() if _cart().stage in [KitchenComes.FREE, KitchenComes.MOVED] else ""


func means(hit: Dictionary) -> bool:
	var k := _cart()
	if k.stage == KitchenComes.IN:
		if not k.poles_out():
			return false
		return not hit.is_empty() and hit.collider.has_meta("kitchen_cart") or range(2).any(func(i: int) -> bool: return off(k._poles[i].global_transform.origin, k._poles[i].global_transform * Vector3(KitchenComes.OUT, 0, 0)) < 0.30)
	var it := k.to_move()
	if it == null:
		return false
	if not hit.is_empty() and (hit.collider.has_meta("kitchen_cart") if k.stage == KitchenComes.MOVED else k._travel() != null and k._travel().is_cart(hit.collider)):
		return true
	var shafts := (it.get_node("Shafts") as Node3D).global_transform
	return [-0.37, 0.37].any(func(z: float) -> bool: return off(shafts * Vector3(0.1, 0, z), shafts * Vector3(2.95, 0.04, z)) < 0.30)


func far() -> float:
	return 8.0


func in_between() -> Array:
	var k := _cart()
	return [k.to_move().global_transform if k.to_move() else KitchenComes.NEW, Vector2(OpenCart.HALF.x, OpenCart.HALF.y)] if not _has() and k.stage != KitchenComes.IN or k.stage == KitchenComes.IN and _in < 0.05 else []


func starts() -> void:
	_at = _cart().stage
	_in = 0.0
	if _at != KitchenComes.IN:
		_cart().act("grab", [true])


func stops() -> void:
	if _cart() and _cart().pulls.has(f.cook.peer):
		_cart().act("grab", [false])


func _has() -> bool:
	return on and _cart().pulls.has(f.cook.peer)


## where you stand at it, and where your hands are; until the host has said which place you have, it is the one between the poles
func _mine() -> Array:
	return _cart().at_cart(f.cook.peer)


func spot() -> Variant:
	var k := _cart()
	var p: Vector3
	if k.stage == KitchenComes.IN:
		p = KitchenComes.NEW * Vector3(_stand(), 0, 0)
	elif k.to_move():
		p = k.to_move().global_transform * (_mine()[0] as Vector3) + (k.runs() * 0.05 if _has() else Vector3.ZERO)
	else:
		return null
	return Vector2(p.x, p.z)


## So far before the cart's middle, between the poles or behind their ends: the old cart stands not far behind that
func _stand() -> float:
	return minf(KitchenComes.pole_at(0, _cart().stowed[0]).origin.x + KitchenComes.OUT + 0.30, ROOM)


func _pole(i: int) -> Transform3D:
	return KitchenComes.NEW * KitchenComes.pole_at(i, _cart().stowed[i])


func works(dt: float) -> void:
	var k := _cart()
	if k.stage != KitchenComes.IN:                             # the host counts how far it rolls, see KitchenComes._haul()
		return
	_in += dt
	if _in < TURNS:
		return
	var least := minf(k.stowed[0], k.stowed[1])
	var m := tell(dt / PUSH, dt, 1.0 - least)
	for i in 2 if m > 0.0 else 0:
		k.act("stow", [i, minf(1.0, maxf(k.stowed[i], least + m + 0.0001))])


func holds(h: Hand) -> Variant:
	var k := _cart()
	if k.stage == KitchenComes.IN:
		if f.cook.place.distance_to(spot()) > 1.0 or f.cook.gaze().z.dot(KitchenComes.NEW.basis.x) < 0.3:      # first round to it
			return null
		var i := 1 if h.side * f.cook.facing().x.dot(KitchenComes.NEW.basis.z) > 0.0 else 0
		var p := _pole(i)
		return h.clasp(p * Vector3(minf(KitchenComes.OUT - 0.10, _stand() - 0.42 - KitchenComes.pole_at(i, k.stowed[i]).origin.x), 0, 0), p.basis.x.normalized(), 0.032)
	if not _has() or f.cook.place.distance_to(spot()) > 0.9:
		return null
	var to := k.to_move().global_transform
	var p: Vector3 = _mine()[1 if h.side > 0.0 else 2]
	if k.pulls[f.cook.peer] == 0:                            # as high as the shafts are now
		var s := (k.to_move().get_node("Shafts") as Node3D).global_transform
		return h.clasp(s * Vector3(p.x - OpenCart.HALF.x, 0.0, p.z), s.basis.x.normalized(), 0.034)
	return h.clasp(to * p, to.basis.z.normalized(), 0.026)


func looks() -> Vector3:
	var k := _cart()
	if k.stage == KitchenComes.IN:
		return KitchenComes.NEW * Vector3(maxf(_stand() - 1.35, 0.9), 0.32, 0)
	if k.to_move() == null:
		return super()
	var to := k.to_move().global_transform                    # one looks where one goes, over one's own hands
	var ahead := to.basis.x * (1.0 if k.stage == KitchenComes.MOVED or k.pulls.get(f.cook.peer, 0) != 0 else -1.0)
	return to * (_mine()[0] as Vector3) + ahead * AHEAD + Vector3.UP


func near() -> float:
	return AHEAD if _cart().stage != KitchenComes.IN else 1.6


## down on your knees with the poles: under the straw there is no room to stand
func low() -> float:
	return lerpf(0.20, 0.80, smoothstep(0.15, 0.75, _cart().stowed[0])) if on and _cart().stage == KitchenComes.IN else 0.0
