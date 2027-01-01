extends RoadJob
## The straw roof of the food cart comes down for the road: both hands at its edge, up a little so that the iron tongues let go, and down by one notch, three times.
## Two are faster. At home it is lifted again the same way. See travel/train.gd, and a_kitchen_roof.gd for the first time. It is always done where the food cart is
## a kitchen: a place to cook somewhere else isn't there yet

const EDGE := 1.03               # so far out the hands take the thick edge of the straw, as in a_kitchen_roof.gd
const LOW := 1.31                # so high they take it while the roof is down: just under the thick straw, only its thin tips hang lower
const FAST := 1.25               # so much of the whole way in a second,
const SLOW := 0.30               # and over the tongues, or down onto them

var _x := 0.0
var _side := -1.0
var _way := 0                    # -1 down, 1 up


func word() -> String:
	return "Raise the roof" if _way > 0 else "Let the roof down"


func knocks() -> int:
	return Train.NOTCHES


func far() -> float:
	return 5.5


## Down for the road, up for the camp: which of them it can be says Train.roof_goes()
func allowed() -> bool:
	return not on or _travel() != null and _travel().packing == (_way < 0)


func _train() -> Train:
	var t_ := _travel()
	return t_.train if t_ and t_.train.there() else null


func part() -> float:
	var r := _train()
	return 0.0 if r == null else r.cart().high if _way > 0 else 1.0 - r.cart().high


func why_not() -> String:
	var r := _train()
	return r.roof_waits() if r and part() < 1.0 else ""


func _high() -> float:
	return LOW + KitchenComes.raised(_train().cart().high)


func means(_hit: Dictionary) -> bool:
	var r := _train()
	var way := r.roof_goes() if r else 0
	if way == 0:
		return false
	var me := f.cook.place
	if absf(me.x) > 5.0 or absf(me.y) < KitchenComes.wide() + 0.2:
		return false
	var side := signf(me.y)
	var a := Vector3(-1.45, _high() + 0.04, side * EDGE)
	var b := Vector3(1.45, _high() + 0.04, side * EDGE)
	if off(a, b) > 0.35 and off(Vector3(-1.4, 0.55, side * KitchenComes.wide()), Vector3(1.4, 0.55, side * KitchenComes.wide())) > 0.25:      # its edge, or the side of the cart below the counter
		return false
	_x = clampf(me.x, -1.30, 1.30)
	_side = side
	_way = way
	return true


func in_between() -> Array:
	return [KitchenComes.NEW, Vector2(OpenCart.HALF.x, KitchenComes.wide())]


func spot() -> Variant:
	var r := _train()
	return null if r == null else Vector2(_x, _side * lerpf(1.46, 1.34, smoothstep(0.30, 0.80, r.cart().high)))      # a little closer once there is room under it, or the arms get too long


func works(dt: float) -> void:
	var high := _train().cart().high + _much * _way
	if _way > 0 and KitchenComes.caught(high):                # it settles by itself, and the hands go down with it
		_much = 0.0
		return
	var over_ := KitchenComes.in_heave(high) > KitchenComes.FALLS or _way < 0 and KitchenComes.in_heave(high) < 0.001
	var m := tell(dt * (SLOW if over_ else FAST), dt)
	if m > 0.0:
		_train().act("sink", [m * _way])


func holds(h: Hand) -> Variant:
	if _train() == null or f.cook.place.distance_to(spot()) > 0.7 or not faces_it():
		return null
	return h.clasp(Vector3(_x + h.side * f.cook.facing().x.x * 0.27, _high(), _side * EDGE), Vector3.RIGHT, 0.030)


func pace() -> float:
	return calm(lerpf(0.20, 0.04, smoothstep(0.05, 0.30, t - REACH_IT)))


func eyes() -> Vector3:
	return super() if _train() == null else Vector3(_x, LOW - 0.06 + 0.78 * _train().cart().high, _side * 0.9)


func eyes_near() -> float:
	return 0.62
