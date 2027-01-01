extends RoadJob
## The horse is let out of its harness: a hand on the shaft, the other one opens the chain, and the shafts go down. Your own horse, as long as the cart hasn't left
## its place, and the one that brought the food cart: then what stands here for Travel is KitchenComes, see journey/kitchen_comes.gd

const ON := [2.78, 2.38]         # where the hands have it, from its hinge
const LONG := 0.45

var _here := 0.0
var _side := 1.0                 # at which side of the cart, 1: its z


func word() -> String:
	return "Unharness the horses" if _pair() else "Unharness the horse"


func far() -> float:
	return 6.0


## The horse that brought the food cart has nothing to do with the sign
func allowed() -> bool:
	var w := _whose()
	return not w.is_empty() and (not w[0] is Travel or not w[0].packing)


## [the one whose horse it is, half as wide as its shafts are apart], or []
func _whose() -> Array:
	var j := f.cook.kitchen.get_node("Journey") as Journey
	if j.kitchen_cart and j.kitchen_cart.cart and (j.kitchen_cart.stage == KitchenComes.PAID or on and _kitchen):
		return [j.kitchen_cart, KitchenComes.WIDE]
	var t_ := f.cook.kitchen.get_node_or_null("Travel") as Travel
	return [t_, 0.366] if t_ and t_.cart and t_.home() and not Travel.moving else []


var _kitchen := false


## two of them are before the first cart
func _pair() -> Train:
	var w := _whose()
	return w[0].train if w and w[0] is Travel and w[0].train.two() else null


func _tied(w: Array) -> bool:
	var two := _pair()
	return w[0].hitched or two != null and two.tied


## the bar behind the one at your side
func _bar(two: Train) -> Traces:
	return two.traces[1 if _side > 0.0 else 0]


func part() -> float:
	var w := _whose()
	return 0.0 if w.is_empty() else 1.0 if not _tied(w) else minf(0.95, _here / LONG) if on else 0.0


func means(_hit: Dictionary) -> bool:
	var w := _whose()
	if w.is_empty() or not _tied(w) or not w[0].ready_for_it():
		return false
	_side = signf((w[0].cart.global_transform.affine_inverse() * Vector3(f.cook.place.x, 0, f.cook.place.y)).z)
	var two := _pair()
	if two and range(2).any(func(n: int) -> bool: return Travel.off(f, two.traces[n].grip(-0.3), two.traces[n].grip(0.3)) < 0.22):
		return true
	return [-1.0, 1.0].any(func(z: float) -> bool: return Travel.off(f, _on_shaft(w, 0.3, z), _on_shaft(w, 2.9, z)) < 0.24)


func _on_shaft(w: Array, x: float, side: float) -> Vector3:
	return (w[0].cart.get_node("Shafts") as Node3D).global_transform * Vector3(x, 0.03 if x > 2.6 else 0.008, w[1] * side)


func starts() -> void:
	_here = 0.0
	_kitchen = _whose()[0] is KitchenComes


func works(dt: float) -> void:
	var w := _whose()
	if _here > 0.0 or has_it():
		_here += dt
	if _here >= LONG and w and _tied(w):
		if _pair():
			_pair().act("free", [])
		else:
			w[0].act("hitch", [false])
		Sfx.buzz(40)


func holds(h: Hand) -> Variant:
	var w := _whose()
	if w.is_empty() or f.cook.place.distance_to(spot()) > 0.8:
		return null
	var ahead: bool = f.cook.facing().x.dot(w[0].cart.global_basis.x) * h.side > 0.0
	var way := (w[0].cart.get_node("Shafts") as Node3D).global_basis.x.normalized()
	if _pair():                                              # both hands have the bar of this one, and lift it off its hook
		var bar := _bar(_pair())
		return h.clasp(bar.grip((0.24 if ahead else 0.09) * bar.outer()) + Vector3.UP * 0.05 * smoothstep(0.1, LONG, _here), bar.along(), 0.024)
	if ahead:
		return h.clasp(w[0].harness.chain_end(_side), Vector3.UP.lerp(way, 0.3).normalized(), 0.012)
	return h.clasp(_on_shaft(w, ON[1], _side), way, 0.034)


func pace() -> float:
	return calm(lerpf(0.18, 0.04, smoothstep(0.0, 0.2, _here)))


func spot() -> Variant:
	var w := _whose()
	if w.is_empty():
		return null
	if _pair():
		return flat(w[0].cart.global_transform * Vector3(OpenCart.HALF.x + 0.46, 0, _side * (Train.PAIR + 0.80)))
	var p: Vector3 = w[0].cart.global_transform * Vector3(OpenCart.HALF.x + (ON[0] + ON[1]) * 0.5, 0, _side * 1.02)
	return Vector2(p.x, p.z)


func eyes() -> Vector3:
	var w := _whose()
	if _pair():
		return _bar(_pair()).grip(0.0) + Vector3.UP * 0.05
	return super() if w.is_empty() else (_on_shaft(w, ON[0], _side) + _on_shaft(w, ON[1], _side)) * 0.5 + Vector3.UP * 0.10


## as low as one bends for the bars of two
func eyes_low() -> float:
	return 0.40 if _pair() else 0.0
