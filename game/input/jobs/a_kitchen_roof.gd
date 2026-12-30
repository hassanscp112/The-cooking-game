extends EasyJob
## The straw roof of the food cart is lifted: both hands under its edge, and up. It catches at three notches: an iron tongue at each post falls in when it
## is high enough, and the roof settles on it. Two lift faster. See journey/kitchen_comes.gd

const EDGE := 1.03               # so far out the hands take the thick edge of the straw
const LOW := 1.31                # so high they take it while the roof is down: just under the straw, so that the fingers go into it
const HEAVE := 0.42              # seconds for one of the three, alone

var _x := 0.0
var _side := -1.0


func word() -> String:
	return "Raise the roof"


func knocks() -> int:
	return KitchenComes.HEAVES


func _cart() -> KitchenComes:
	return (f.cook.kitchen.get_node("Journey") as Journey).kitchen_cart


func part() -> float:
	return 1.0 if _cart().stage > KitchenComes.IN else _cart().high


func means(hit: Dictionary) -> bool:
	var k := _cart()
	if k.stage != KitchenComes.IN or k.poles_out() or k.high >= 1.0 or hit.is_empty() or not hit.collider.has_meta("kitchen_cart"):
		return false
	var me := f.cook.place
	_side = signf(me.y) if absf(me.y) > 0.1 else -1.0
	_x = clampf(hit.position.x if absf(me.x) < 1.9 else me.x, -1.30, 1.30)
	return true


func in_between() -> Array:
	return [KitchenComes.NEW, Vector2(OpenCart.HALF.x, KitchenComes.wide())]


func spot() -> Variant:
	return Vector2(_x, _side * lerpf(1.46, 1.34, smoothstep(0.30, 0.80, _cart().high)))      # a little closer once there is room under it, or the arms get too long


func works(dt: float) -> void:
	if KitchenComes.caught(_cart().high):                      # it settles by itself, and the hands go down with it
		_much = 0.0
		return
	var m := tell(dt / HEAVE / KitchenComes.HEAVES, dt)
	if m > 0.0:
		_cart().act("heave", [m])


func holds(h: Hand) -> Variant:
	var x := _x + h.side * f.cook.facing().x.x * 0.27
	return h.clasp(Vector3(x, LOW + KitchenComes.raised(_cart().high), _side * EDGE), Vector3.RIGHT, 0.030)


func looks() -> Vector3:
	return Vector3(_x, LOW - 0.06 + 0.78 * _cart().high, _side * 0.9)


func near() -> float:
	return 0.62
