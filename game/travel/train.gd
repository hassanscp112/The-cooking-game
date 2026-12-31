class_name Train
extends Acts
## Two carts on the road: the open one with two horses in front, and the food cart hooked on behind it. A child of Travel, which drives the first cart and asks
## here for everything that has to do with the second one. As long as there is no food cart (`two()` is false) it does nothing at all.
##
## By hand, in any order that is possible (input/jobs/a_travel_*.gd):
##   roof     the straw roof is let down notch by notch, or lifted           kitchen_cart.high
##   wedges   both are pulled out from the wheels and hung up, or put back    `out`
##   pole     the two shafts are pushed together in the middle: now they are one pole, and the horses step back, one at each side of it      `pole`
##   bar      each horse has a bar on its back; it is drawn to the cart and hung into the rail there      `bars`, `tied`, for the first one Travel.hitched      (traces.gd)
##   reins    the rein of the second one is thrown to the bench too          `reins`      (harness.gd)
##   strap    a short rope ties the two collars together, and the end of the pole is lifted into it       `strap`, `lift`, `hung`      (couple.gd)
##   haul     when the first cart has driven out a few metres and waits, the food cart is pulled to it by its rope      `u`, `pulls`
##   loop     and the rope is laid over the hook at its back                 `hooked`
## From then on the rope pulls it: `u`, how far it is on its own way, comes out of how far the first one is.
##
## The food cart is made of the pieces it came in (journey/kitchen_comes.gd). While `apart()` they are what one sees; what lies on the counter, hangs on the posts
## and stands fast on it goes where they go.

const ROPE := 2.36                           # so long: from the end of one shaft to the hook and back to the end of the other
const HOOK := Vector3(-OpenCart.HALF.x - 0.745, 0.985, 0)      # on the open cart, at the end of its back board
const TIP := Vector3(2.335, 0.925, 0.31)     # the end of a short shaft, seen from the food cart, +x is where it goes
const WAITS := 9.0                           # there the first cart waits for the other one, metres of its way: just out of its old place, before the bend,
                                             # so that it stands straight and the driver has the horses right before them
const SLACK := 0.10                          # so much nearer it is pulled, or the loop wouldn't go over the hook
const PAIR := 0.47                           # two horses: each is so far from the pole in the middle
const OUTER := 0.86                          # three: one between the shafts, and one so far out at each side of it
const AHEAD := 3.1                           # so far before their place they wait until the pole is made: a cook needs room between it and them
const STALL := KitchenComes.STALL
const STRAW := 1.10                          # so far to each side the straw roof reaches
const LEADS := [Vector3(3.92, 0, 0.0), Vector3(2.80, 0, 0.66)]       # who pulls it walks backwards before it with the rope in both hands, and at the end beside it: on
                                             # the outer side, the first cart stands across the inner one
const HOLDS := [[Vector3(3.36, 1.13, -0.07), Vector3(3.42, 1.17, 0.08)], [Vector3(3.10, 1.09, 0.05), Vector3(2.96, 1.08, 0.12)]]      # right hand and left hand, there and there: never one rope over the other
const ASIDE := [2.9, 0.25]                   # metres before the end where one begins to step aside, and where one is there
const NOTCHES := KitchenComes.HEAVES
const FLAGS := 0.45                          # so far the little flags go down into the ridge on the road: the bridge is low
const BASKETS := 1.22                        # so low the hooks of the two baskets go with the roof
const EYES := 0.45                           # where the wedges hang at its back wall
const SPEEDS: Array[float] = [0.0, 1.05, 1.45, 1.75, 1.95]
const TELL := 0.12

var t: Travel
var traces: Array[Traces] = []               # what each of the two pulls with: 0 the first horse, 1 the second one
var couple: Couple                           # the rope between them
var pole := 0.0                              # 0 the shafts are apart as for one horse, 1 they are one pole
var out := 0.0                               # 0 both wedges are under its wheels, 1 they hang at its back wall
var bars: Array[float] = [0.0, 0.0]          # 0 the bar lies on that horse's back, 1 it is at the cart
var tied := false                            # that of the second horse hangs in its hook. The first one's: Travel.hitched
var reins := false                           # its rein lies on the bench, or a driver has it
var coil_of := 0                             # who has just taken that off its collar
var strap := false                           # the two horses are tied together
var strap_of := 0                            # who has the end of that rope in the hand
var lift := 0.0                              # so far somebody has lifted the end of the pole to it
var hung := false                            # and there it hangs
var hooked := false                          # the food cart hangs on the first one
var u := 0.0                                 # how far the food cart is, metres of its own way
var v := 0.0                                 # and how fast, while hands pull it
var pulls := {}                              # who has hold of it -> their place: 0 has the rope, the others push at its back
var way: TravelWay
var _from := 0.0                             # `u` where it stands in the camp
var _way_of: TravelWay
var _land := {}
var _shown := false
var _signs: Array[Array] = []                # [node, where it is on the cart, its interpolation mode]: what goes up and down with the roof
var _rides: Array[Array] = []                # the same for what lies on it
var _pieces := {}                            # name -> where it stood
var _table_at: Variant = null
var _late := false
var _told_lies := {}              # and where the host said they lie on it
var _wedges: Array[MeshInstance3D] = []
var _strand: Cords
var _peg: MeshInstance3D
var _wound := 1.0                            # 1 the rope is wound round the ends of the shafts, 0 it is where hands or the hook have it
var _apex := [Vector3.ZERO, Vector3.ZERO]    # there, seen from the food cart
var _calls := 0                              # the second horse is on its way: 1 to the cart, -1 home
var _here := false                           # it stands at the cart, or steps back there
var _gap := 0.0
var _step_v := 0.0
var _free := false                           # nobody stands where the two have to go
var _asks := 0.0                             # it waits so long already for somebody to go out of its way
var _held := 0.0                             # nobody has touched the roof for so long
var _sinks := false                          # and they were letting it down
var _bar_held: Array[float] = [0.0, 0.0]
var _pole_held := 0.0
var _told := 0.0
var _off := 0.0
var _grip := 0.0
var _clank := 1.0
var _tilt := Soft.new(Vector2.ZERO, 1.4, 0.40)
var _blocks: Array[Vector3] = []
var _hint := -1


# ------------------------------------------------------------ is there one?

func cart() -> KitchenComes:
	return t.journey.kitchen_cart


func horse() -> Horse:
	return cart().horse if is_instance_valid(cart().horse) else null


## The food cart stands in the camp, ready, and the first cart beside it as the storage
func there() -> bool:
	return t != null and t.cart != null and t.way != null and cart() != null and cart().stage == KitchenComes.DONE and t.journey.stand != Transform3D.IDENTITY and horse() != null


## Hooking the food cart on behind is not made as easy as the rest yet: only the tests switch it on
static var built := false


## Two carts are on their way, or somebody packs the second one: its roof is not up, or it isn't at its place. As long as its roof is up the kitchen stays at home,
## and one rides out with the first cart and one horse, as before
func two() -> bool:
	return there() and (cart().high < 1.0 or out > 0.0 or hooked or tied or rolled())


## how many horses are before the first cart
func many() -> int:
	return 2 if two() else 1


## So far to the right of the middle a horse walks, less than nothing: to the left. `n`: 0 the first one, `of`: how many there are. The middle of all of them is always
## the middle of the cart: one between the shafts, two left and right of the pole, three: one between the shafts and one at each side
static func side(n: int, of: int) -> float:
	match of:
		2:
			return PAIR if n == 0 else -PAIR
		3:
			return [0.0, -OUTER, OUTER][n]
	return 0.0


func horse_of(n: int) -> Horse:
	return horse() if n else t.horse


## it stands at its place, and somebody can put something on it
func in_place(n: int) -> bool:
	return second_ready() if n else t.ready_for_it()


## it is joined to the cart
func fast(n: int) -> bool:
	return tied if n else t.hitched


## it has left its place in the camp
func rolled() -> bool:
	return u > _from + 0.0005


## it isn't the kitchen of the camp any more: one sees its pieces
func apart() -> bool:
	return two() and (cart().high < 1.0 or out > 0.0 or rolled())


func ready_to_go() -> bool:
	return not two() or pole >= 1.0 and tied and reins and strap and hung and second_ready() and (hooked or t.s < WAITS - 0.06)


## the same in a few words, "": they can go
func holds_us() -> String:
	return "" if ready_to_go() else "Harness the horses first"


## where the first cart has to stop, INF: nowhere
func holds() -> float:
	return INF if not two() or hooked else WAITS


## so much longer than the first cart it is behind that one's back
func longer() -> float:
	return 6.6 if two() and hooked else 0.0


## the line goes another way than it did
func changed() -> void:
	_land.clear()


func has(n: Node3D) -> bool:
	return two() and (n == cart().cart or n == horse())


func begin() -> void:
	out = 0.0
	pole = 0.0
	bars = [0.0, 0.0]
	tied = false
	reins = false
	coil_of = 0
	strap = false
	strap_of = 0
	lift = 0.0
	hung = false
	hooked = false
	v = 0.0
	pulls.clear()
	_calls = 0
	_here = false
	u = _from


## the journey is over, or begins anew: everything is where it was in the camp
func home_again() -> void:
	if _shown:
		_put_back()
		_show(false)
	if cart() and cart().stage == KitchenComes.DONE:
		cart().high = 1.0
	if there() and (_here or _calls != 0):
		_home()
	begin()


func over() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	for w in _wedges:
		if is_instance_valid(w):
			w.queue_free()
	_wedges.clear()
	if is_instance_valid(_peg):
		_peg.queue_free()


func _make() -> void:
	if couple:
		return
	var here := t.journey.land()
	for n in 2:
		traces.append(Traces.new(self, n, here.night if here else null))
		add_child(traces[n])
	couple = Couple.new(self, here.night if here else null)
	add_child(couple)
	_strand = Cords.new()
	add_child(_strand)
	_peg = MeshInstance3D.new()                               # a flat iron on the end of the back board, a pin stands on it
	_peg.name = "Train_Hook"
	_peg.mesh = Pieces.rods([[HOOK + Vector3(0.05, -0.015, 0), HOOK + Vector3(0.0, -0.025, 0), 0.014], [HOOK + Vector3(0, -0.035, 0), HOOK + Vector3(0, 0.055, 0), 0.010], [HOOK + Vector3(0, 0.050, 0), HOOK + Vector3(0, 0.062, 0), 0.015]])
	traces[0]._metal(_peg, t.cart)


# ------------------------------------------------------------ its way

func _find_way() -> void:
	if _way_of == t.way:
		return
	_way_of = t.way
	_land.clear()
	way = t.way.behind(Vector2.ZERO)
	_from = KitchenComes.along(way, Vector2.ZERO)
	u = _from


static func ahead() -> float:
	return -float(ThinCart.info().axles[0][0])


static func after() -> float:
	return float(ThinCart.info().axles[1][0])


func _flat(w: TravelWay, far: float, a: float, b: float) -> Transform2D:
	var p := w.at(far + a)
	var q := w.at(far - b)
	var d := (p - q).normalized()
	return Transform2D(d, d.orthogonal() * -1.0, q.lerp(p, b / (a + b)))


## how long the rope has to be when the first cart is at `s` and this one at `at_u`
func _needs(s: float, at_u: float) -> float:
	var hook := _flat(t.way, s, OpenCart.AXLES, OpenCart.AXLES) * Vector2(HOOK.x, 0)
	var f := _flat(way, at_u, ahead(), after())
	return hook.distance_to(f * Vector2(TIP.x, TIP.z)) + hook.distance_to(f * Vector2(TIP.x, -TIP.z))


## so far it is when the rope is tight
func behind(s: float) -> float:
	var lo := s + way.more - 7.5
	var hi := s + way.more - 4.0
	for i in 22:
		var mid := (lo + hi) * 0.5
		if _needs(s, mid) > ROPE:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## where hands pull it to
func goal() -> float:
	return behind(t.s) + SLACK


# ------------------------------------------------------------ the second horse

func second_ready() -> bool:
	return _here and _gap <= 0.0


## The way of the first horse from its place to the cart when that is the storage, or back: [points, where it looks in the end]
func first_walks(come: bool, in_front: bool) -> Array:
	if come:
		var to := t._harness_at(t._gap)
		return [[Vector3(-7.55, 0, 0.35), Vector3(-7.35, 0, 2.6), Vector3(-6.75, 0, 4.3), to[0]], to[1]]
	var at := Places.at("horse")
	var p: Array = [Vector3(-7.2, 0, 5.4), Vector3(-7.7, 0, 3.4), Vector3(-7.7, 0, 0.6), at.origin]
	return [([t._harness_at(AHEAD if two() else 2.6)[0]] if in_front else []) + p, at.basis.get_euler().y]


## the second one goes first: it stands nearer to the road
func first_may_come() -> bool:
	return not two() or _here or _calls == 1 and horse().position.z > 3.3


func _call(come: bool) -> void:
	var stable := kitchen.get_node("Stable") as Stable
	var h := horse()
	stable.goes(h)
	h.led = Callable()
	h.pace = 2.2
	if come:
		var to := t._harness_at(AHEAD, 1)
		_gap = AHEAD
		h.walk([Vector3(-7.15, 0, 1.75), Vector3(-6.9, 0, 3.3), Vector3(-5.9, 0, 4.4), to[0]], to[1])
	else:
		h.walk(([t._harness_at(AHEAD + 0.8, 1)[0]] if _here else []) + [Vector3(-6.6, 0, 5.6), Vector3(-7.4, 0, 2.9), STALL], deg_to_rad(-75.0))
	_here = false
	_calls = 1 if come else -1


func _stands_here(at_once := false) -> void:
	var h := horse()
	(kitchen.get_node("Stable") as Stable).goes(h)
	if at_once:
		_gap = 0.0
		var to := t._harness_at(0.0, 1)
		h.stand_at(to[0], to[1])
	h.led = _lead
	h.pace = 1.25
	_here = true
	_calls = 0
	if not h.is_in_group("passes"):
		h.add_to_group("passes")


func _home() -> void:
	var h := horse()
	h.led = Callable()
	h.pace = 1.25
	h.remove_from_group("passes")
	_here = false
	_calls = 0
	_gap = 0.0
	(kitchen.get_node("Stable") as Stable).goes(h)
	h.stand_at(STALL, deg_to_rad(-75.0))
	(kitchen.get_node("Stable") as Stable).stays(h)


func _lead(_dt: float) -> void:
	var h := horse()
	var to := t._harness_at(_gap, 1)
	h.speed = t.v if _gap <= 0.0 else _step_v
	h._turning = t.horse._turning
	h.yaw = to[1]
	h.position.x = to[0].x
	h.position.z = to[0].z


## The two wait before the cart until the shafts are one pole. Then both step back at the same moment, as soon as nobody stands there
func may_step_back() -> bool:
	return not two() or _free


func _mind_second(dt: float) -> void:
	var wanted := t.wanted and two() or tied
	if wanted and not _here and _calls != 1:
		_call(true)
	elif not wanted and _calls != -1 and (_here and _gap >= AHEAD or _calls == 1) and t._calls == 0 and not t.harnessed():      # the first one goes home first
		_call(false)
	if _calls != 0 and not horse().walking():
		if _calls == 1:
			_stands_here()
		else:
			_home()
	var come := pole >= 1.0 and _here and t.harnessed() and (_gap > 0.0 or t._gap > 0.0) and (wanted or t.hitched)
	_free = come and (_free or not _somebody_between())
	_asks = _asks + dt if come and not _free else 0.0
	if _asks > 1.5 and _asks - dt <= 1.5:
		horse().nod()
		t.horse.nod()
		cart().say("The two horses want to step back in there.")
	if _here:
		var goal_ := 0.0 if pole >= 1.0 and (wanted or t.hitched) else AHEAD
		if _gap != goal_ and (goal_ > _gap or _free):            # `_step_v` is how fast it walks: back to the cart is less than nothing
			var left := goal_ - _gap
			_step_v = move_toward(_step_v, signf(left) * minf(Travel.STEPS_BACK, sqrt(2.0 * 0.35 * absf(left)) + 0.04), dt * 0.8)
			_gap = move_toward(_gap, goal_, absf(_step_v) * dt)
			if _gap == goal_:
				_step_v = 0.0
				horse().nod()
	for n in 2:
		_bar_held[n] += dt
		if fast(n):
			bars[n] = 1.0
		elif bars[n] > 0.0 and _bar_held[n] > 0.35:             # nobody has it: it slides back onto the horse
			bars[n] = maxf(0.0, bars[n] - dt * 2.0)
	if tied and not _here:
		tied = false
	if not tied:
		reins = false
	if not tied or not t.hitched:                             # they part again
		strap = false
	_pole_held += dt
	if not strap:
		hung = false
	if hung:
		lift = 1.0
	elif lift > 0.0 and (_pole_held > 0.30 or not strap):     # nobody holds it: it sinks to the ground
		lift = maxf(0.0, lift - dt * 1.6)
		if lift == 0.0:
			Sfx.play("wood_knock", couple.pole_end(), 0.7, 0.8)
	if strap_of and (strap or not _here or not kitchen.cooks.has(strap_of)):
		strap_of = 0
	if coil_of and (reins or not _here or not kitchen.cooks.has(coil_of)):
		coil_of = 0


## a cook stands where the two have to go: behind them, or between them
func _somebody_between() -> bool:
	var p := t.way.at(t.s + Travel.HORSE)
	var at := Transform3D(Basis(Vector3.UP, t._horse_yaw(t.s)), Vector3(p.x, 0, p.y)).affine_inverse()
	for c: Cook in kitchen.cooks.values():
		var q := at * Vector3(c.place.x, 0, c.place.y)
		if absf(q.x) < PAIR + 0.55 and q.z > 1.0 - AHEAD and q.z < 1.35:
			return true
	return false


func _may_join(_who: int, much: float) -> bool:
	return is_finite(much) and two() and pole < 1.0 and t.home() and not t.moving


## the two shafts are pushed together in the middle
func _do_join(_who: int, much: float) -> void:
	if not is_finite(much) or pole >= 1.0:
		return
	if pole <= 0.0 and much > 0.0:
		Sfx.play("creak", t.cart.global_transform * Vector3(OpenCart.HALF.x + 0.1, 0.8, 0), 0.5)
	pole = maxf(pole, clampf(much, 0.0, 1.0))
	if pole >= 1.0:
		var end := t.cart.global_transform * Vector3(OpenCart.HALF.x + 2.9, 0.1, 0)
		Sfx.play("wood_knock", end, 0.9, 1.1)
		Sfx.play("iron", end, 0.4, 1.3)


func _may_draw(_who: int, n: int, much: float) -> bool:
	return is_finite(much) and (n == 0 or n == 1) and two() and pole >= 1.0 and in_place(n) and not fast(n)


## a bar is drawn from its horse's back to the cart
func _do_draw(_who: int, n: int, much: float) -> void:
	if n < 0 or n > 1 or fast(n) or not is_finite(much):
		return
	if bars[n] <= 0.0 and much > 0.0:
		Sfx.play("rope", traces[n].grip(0.0), 0.5)
	bars[n] = clampf(much, 0.0, 1.0)
	_bar_held[n] = 0.0


func _may_tie(_who: int, n: int, on: bool) -> bool:
	return (n == 0 or n == 1) and two() and on != fast(n) and not t.moving and (pole >= 1.0 and in_place(n) if on else t.home() and not t.loaded())


func _do_tie(_who: int, n: int, on: bool) -> void:
	if n == 1:
		tied = on
	else:
		t.hitched = on
		if not on:
			t.reins = false
	bars[n] = 1.0
	_bar_held[n] = 0.0
	Sfx.play("iron", traces[n].hook(), 0.6, 0.9)
	Sfx.play("wood_tap", traces[n].hook(), 0.5)
	if on and horse_of(n):
		horse_of(n).shake()


func _may_coil(_who: int, takes: bool) -> bool:
	return two() and second_ready() and tied and not reins and (coil_of == 0 if takes else true)


## the rein of the second horse, coiled up at its left: somebody takes it off there,
func _do_coil(who: int, takes: bool) -> void:
	coil_of = who if takes else 0
	if takes:
		Sfx.play("rope", t.harness.coil(1), 0.7)


func _may_reins(_who: int) -> bool:
	return two() and second_ready() and tied and not reins and not t.moving


## and throws it to the bench
func _do_reins(_who: int) -> void:
	reins = true
	coil_of = 0
	Sfx.play("whoosh", horse().global_position + Vector3.UP * 1.3, 0.35, 1.5)
	Sfx.play("leather", t.cart.global_transform * Vector3(Travel.BENCH_X, 1.2, 0), 0.6)


## both are joined to the cart: now one can tie them to each other
func side_by_side() -> bool:
	return two() and tied and t.hitched and second_ready() and t.ready_for_it()


func _may_take_strap(who: int, takes: bool) -> bool:
	return side_by_side() and not strap and (strap_of == 0 if takes else strap_of == who)


## the short rope that hangs at the second one's collar: a hand has its end,
func _do_take_strap(who: int, takes: bool) -> void:
	strap_of = who if takes else 0
	if takes:
		Sfx.play("rope", couple.end(), 0.5, 1.2)


func _may_strap(_who: int) -> bool:
	return side_by_side() and not strap and not t.moving


## and hangs it into the ring on the first one's collar
func _do_strap(_who: int) -> void:
	strap = true
	strap_of = 0
	Sfx.play("iron", couple.ring(0), 0.6, 1.3)
	Sfx.play("leather", couple.ring(0), 0.5)


func _may_hang(_who: int, much: float) -> bool:
	return is_finite(much) and side_by_side() and strap and not hung and not t.moving


## The end of the pole is lifted into that rope, so that the two carry it between them
func _do_hang(_who: int, much: float) -> void:
	if hung or not is_finite(much):
		return
	lift = clampf(much, 0.0, 1.0)
	_pole_held = 0.0
	if lift >= 1.0:
		hung = true
		Sfx.play("wood_tap", couple.pole_end(), 0.7)
		Sfx.play("rope", couple.pole_end(), 0.6)
		horse().nod()
		t.horse.nod()


# ------------------------------------------------------------ roof and wedges

## Which way does the roof go now? -1 down for the road, 1 up, 0: it is where it belongs
func roof_goes() -> int:
	if not there() or not built or pulls or hooked and t.place == "camp" or t.moving:
		return 0
	if rolled():
		return 1 if t.place != "camp" and cart().high < 1.0 else 0
	if t.loaded():
		return -1 if cart().high > 0.0 else 0
	return 1 if cart().high < 1.0 else 0


func _may_sink(_who: int, much: float) -> bool:
	return is_finite(much) and there() and signf(much) == roof_goes() and (much > 0.0 or cart().high < 1.0 or t.nobody_eats())


## Somebody lifts the roof a little, as in the camp when it was new (KitchenComes.raised), or lets it down the same way back: up over its notch, the iron tongues
## tip out, and down to the next one
func _do_sink(_who: int, much: float) -> void:
	if not there() or not is_finite(much):
		return
	var k := cart()
	_held = 0.0
	_sinks = much < 0.0
	if much > 0.0 and not KitchenComes.caught(k.high):
		k.high = minf(k.high + minf(much, 0.4), (floorf(k.high * NOTCHES + 0.001) + KitchenComes.FALLS + 0.001) / NOTCHES)
		if KitchenComes.caught(k.high):
			Sfx.play("iron", k.cart.global_position + Vector3.UP * 1.1, 0.7, 1.25)
			Sfx.buzz(30)
	elif much < 0.0:
		var n := ceilf(k.high * NOTCHES - 0.001) - 1.0
		k.high = maxf(k.high + maxf(much, -0.4), maxf(0.0, (n + 0.002) / NOTCHES))
		if k.high * NOTCHES < n + 0.004 and kitchen.host():
			act("rests", [int(n)])


## the host says where it lies, or it would lie a notch lower for one of us
func _may_rests(who: int, n: int) -> bool:
	return who == 1 and n >= 0 and n <= NOTCHES and there()


func _do_rests(_who: int, n: int) -> void:
	var k := cart()
	k.high = n / float(NOTCHES)
	Sfx.play("wood_knock", k.cart.global_position + Vector3.UP * 1.5, 0.8, 1.0 + 0.10 * k.high)
	Sfx.buzz(30)
	_tilt.speed += Vector2(0.0, 0.05)
	if n == 0 or n == NOTCHES:
		Sfx.play("creak", k.cart.global_position + Vector3.UP * 1.6, 0.6)


## Nobody has it: it settles on the tongues, or slips down to the notch below
func _settle(dt: float) -> void:
	var k := cart()
	var n := floorf(k.high * NOTCHES + 0.001)
	if absf(k.high * NOTCHES - n) < 0.0015:
		return
	if KitchenComes.caught(k.high):
		if _held > (0.30 if _sinks else 0.04):
			k.high = minf((n + 0.999) / NOTCHES, k.high + dt * 0.16)
			if k.high * NOTCHES > n + 0.998 and kitchen.host():
				act("rests", [int(n) + 1])
	elif _held > 0.35:
		k.high = maxf((n + 0.002) / NOTCHES, k.high - dt * 0.8)
		if k.high * NOTCHES < n + 0.004 and kitchen.host():
			act("rests", [int(n)])


## 1: the wedges can go out, -1: they can go back under the wheels, 0: neither
func wedges_go() -> int:
	if not there() or not built or pulls or t.moving:
		return 0
	if rolled():
		return -1 if t.place != "camp" and out > 0.0 else 0
	if out >= 1.0:
		return -1 if not t.loaded() else 0
	return 1 if t.loaded() else -1 if out > 0.0 else 0


func _may_wedge(_who: int, much: float) -> bool:
	return is_finite(much) and wedges_go() != 0


func _do_wedge(_who: int, much: float) -> void:
	if not is_finite(much):
		return
	var was := out
	out = clampf(much, 0.0, 1.0)
	if was <= 0.0 and out > 0.0:
		Sfx.play("wood", cart().cart.global_transform * Vector3(-1.4, 0.1, 0), 0.8, 0.9)
		_tilt.speed += Vector2(-0.12, 0.0)
	elif was < 1.0 and out >= 1.0:
		Sfx.play("wood_knock", cart().cart.global_transform * Vector3(-1.5, 0.5, 0), 0.6, 1.1)
	elif was > 0.0 and out <= 0.0:
		Sfx.play("wood_knock", cart().cart.global_transform * Vector3(-1.4, 0.1, 0), 0.9, 0.8)
		_tilt.speed += Vector2(0.18, 0.0)


# ------------------------------------------------------------ pulled by hand

## why it can't be pulled yet, "": now
func held_up() -> String:
	if not two() or hooked or t.home():
		return "no"
	if t.moving or t.s < WAITS - 0.1:
		return "no"
	if cart().high > 0.0:
		return "Let its roof down first."
	if out < 1.0:
		return "Pull the wedges out from its wheels first."
	return ""


func _may_grab(who: int, on: bool) -> bool:
	return not on or not pulls.has(who) and pulls.size() < 4 and held_up() == ""


func _do_grab(who: int, on: bool) -> void:
	if not on:
		pulls.erase(who)
		return
	if pulls.has(who):
		return
	var n := 0
	var c: Cook = kitchen.cooks.get(who)
	if c and (cart().cart.global_transform.affine_inverse() * Vector3(c.place.x, 0, c.place.y)).x < 0.0:      # who stands behind it pushes
		n = 1
	while n in pulls.values():
		n += 1
	pulls[who] = n


## where this cook stands at it, seen from it, and where their hands are: [feet, right hand, left hand]
func at_cart(who: int) -> Array:
	var n: int = pulls.get(who, 0)
	if n == 0:
		var e := aside()
		return [(LEADS[0] as Vector3).lerp(LEADS[1], e), (HOLDS[0][0] as Vector3).lerp(HOLDS[1][0], e), (HOLDS[0][1] as Vector3).lerp(HOLDS[1][1], e)]
	if n == 1:                                               # behind it, between its two baskets
		return [Vector3(-OpenCart.HALF.x - 0.74, 0, 0), Vector3(-OpenCart.HALF.x - 0.03, 0.90, 0.17), Vector3(-OpenCart.HALF.x - 0.03, 0.90, -0.17)]
	var z := -1.0 if n == 2 else 1.0                          # and at its sides, with both hands on the edge of the counter
	var e := KitchenComes.wide() + 0.03
	return [Vector3(-1.32, 0, z * (e + 0.52)), Vector3(-0.98 if z < 0.0 else -1.30, 0.96, z * e), Vector3(-1.30 if z < 0.0 else -0.98, 0.96, z * e)]


## how far whoever pulls it has stepped aside already: between the two carts there is no room for them in the end
func aside() -> float:
	return smoothstep(ASIDE[0], ASIDE[1], goal() - u)


## and how far they have turned round to the hook: evenly over the same stretch, or one's head would be spun
func turned() -> float:
	return clampf(inverse_lerp(ASIDE[0] + 0.2, ASIDE[1] - 0.2, goal() - u), 0.0, 1.0)


## it is near enough for its loop to go over the hook
func arrived() -> bool:
	return two() and not hooked and rolled() and u >= goal() - 0.02


func _may_loop(who: int) -> bool:
	return pulls.get(who, -1) == 0 and arrived()


func _do_loop(_who: int) -> void:
	hooked = true
	pulls.clear()
	v = 0.0
	_off = 0.0
	Sfx.play("rope", t.cart.global_transform * HOOK, 0.8)
	Sfx.play("wood_tap", t.cart.global_transform * HOOK, 0.5)
	Sfx.buzz(40)


@rpc("authority", "unreliable_ordered")
func _where(far: float, fast: float, who: Dictionary) -> void:
	if not two() or hooked:
		return
	pulls = who
	_off = far + fast * 0.05 - u
	v = fast


func runs() -> Vector3:
	return cart().cart.global_basis.x * v


func _haul(dt: float) -> void:
	for who: int in pulls.keys():
		if not kitchen.cooks.has(who):
			pulls.erase(who)
	var led := 0 in pulls.values()
	_grip = minf(_grip + dt, 1.0) if led else 0.0
	var left := goal() - u
	var want: float = SPEEDS[mini(pulls.size(), 4)] if led and _grip > 0.55 and held_up() == "" else 0.0
	want = minf(want, sqrt(2.0 * 0.45 * maxf(0.0, left)) + 0.03)
	if kitchen.host():
		v = move_toward(v, want, dt * (0.75 if want > v else 2.2))
	var step := minf(v * dt, maxf(0.0, left))
	if not kitchen.host():
		var e := _off * (1.0 - exp(-4.0 * dt))
		_off -= e
		step += e
	elif left <= 0.001:
		v = 0.0
	u = clampf(u + step, _from, maxf(u, goal()))
	if kitchen.host():
		_told += dt
		if _told > TELL and (v > 0.0 or pulls) and kitchen.linked() and multiplayer.get_peers():
			_told = 0.0
			_where.rpc(u, v, pulls)


# ------------------------------------------------------------ every frame, asked for by Travel after the first cart has its place

func follows(dt: float) -> void:
	if not there():
		return
	_make()
	_find_way()
	_mind_second(dt)
	var before := u
	if hooked:
		var to := behind(t.s)                                  # a rope only pulls. For friends the first cart may have come back a little to where the host has it
		u = maxf(to, minf(u, u if u - to > 0.5 else move_toward(u, to, dt * 0.15)))
		v = (u - before) / dt if dt > 0.0 else 0.0
	elif not t.home():
		_haul(dt)
	var k := cart()
	_held += dt
	_settle(dt)
	if apart() != _shown:
		if _shown:
			_put_back()
		_show(not _shown)
	if _shown:
		_place(dt)
	_rope(dt)
	_stand_in_the_way()
	_say_what_next()
	if v > 0.05 and not (hooked and t.v < 0.05):
		_sounds(dt)


## The food cart in its pieces, or whole as it is in the camp
func _show(pieces: bool) -> void:
	_shown = pieces
	var k := cart()
	var parts := k._parts.values()
	for n: Node3D in t.journey._hidden:
		n.visible = not pieces
	for n: Node3D in k.cart.get_children():
		n.visible = pieces or n in k._poles
	k._load.visible = false
	for n: Node3D in k._lids.get_children():                 # its own slate and book are really there now
		if n.has_meta("copy"):
			n.visible = false
	(k._parts.Wheel_Chocks as Node3D).visible = false
	if _wedges.is_empty():
		_split(k)
	k._hull.process_mode = Node.PROCESS_MODE_INHERIT if pieces else Node.PROCESS_MODE_DISABLED
	k._hull.collision_layer = 1 if pieces else 0
	(k._hull.get_child(1) as CollisionShape3D).disabled = pieces
	(k._hull.get_child(2) as CollisionShape3D).disabled = pieces
	var many: int = (t.journey.land().get_node("Solid_Cart") as Node).get_child_count() if t.journey.land() else 0
	for i in t.journey._asleep.size():                       # as long as it stands there its counter stays solid under what lies on it
		if i >= many:
			t.journey._asleep[i].disabled = pieces
	if pieces:
		if not _late:
			k.cart.global_transform = KitchenComes.NEW
		_signs.clear()
		for n: Node in t.journey.signs():
			if n is Node3D and n != t.journey.evening().rail:
				_signs.append([n, (n as Node3D).global_transform, n.physics_interpolation_mode])
		for h: Node3D in t.journey._hooks().slice(2):
			_signs.append([h, h.global_transform, h.physics_interpolation_mode])
		for r in _signs:
			r[0].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


## its two wedges are one mesh: each gets its own
func _split(k: KitchenComes) -> void:
	var from := k._parts.Wheel_Chocks as MeshInstance3D
	for side: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		m.name = "Wedge_%s" % ("l" if side < 0.0 else "r")
		m.mesh = _half(from.mesh, side, from.position.z)
		m.material_override = from.material_override
		m.layers = from.layers
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		from.get_parent().add_child(m)
		_wedges.append(m)


static func _half(from: Mesh, side: float, zero: float) -> ArrayMesh:
	var m := ArrayMesh.new()
	for i in from.get_surface_count():
		var a := from.surface_get_arrays(i)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for n in range(0, ix.size(), 3):
			if (at[ix[n]].z + at[ix[n + 1]].z + at[ix[n + 2]].z) / 3.0 * side + zero * side > 0.0:
				keep.append_array([ix[n], ix[n + 1], ix[n + 2]])
		a[Mesh.ARRAY_INDEX] = keep
		if keep:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A wedge on its way from under the wheel to the eye at the back wall, in the food cart's model: +x is to its back. `side` -1 or 1
func wedge_at(side: float, k: float) -> Transform3D:
	var zero: Vector3 = (cart()._parts.Wheel_Chocks as Node3D).position
	var ring := RING * Vector3(1, 1, side)
	var eye: Vector3 = _eye(side)
	var back := smoothstep(0.0, 0.45, k)                      # first straight out to the back,
	var up := smoothstep(0.35, 0.85, k)                       # then up, and it hangs from its ring
	var home := smoothstep(0.75, 1.0, k)
	var turn := Basis(Vector3.BACK, PI * 0.5 * smoothstep(0.40, 0.90, k))
	var p := Vector3(ring.x + 0.30 * back - (ring.x + 0.30 - eye.x - 0.012) * home, lerpf(ring.y, eye.y + 0.05 * sin(PI * home), up), lerpf(ring.z, eye.z, up))
	return Transform3D(turn, p - turn * (ring - zero))


const RING := Vector3(1.307, 0.050, 0.583)    # the ring at the back of a wedge, in the model


func _eye(side: float) -> Vector3:
	var e: Array = ThinCart.info().eyes[1 if side > 0.0 else 0]
	return Vector3(e[0] + 0.03, e[1] - 0.02, e[2])


## where a hand has the ring of a wedge now, in the world
func ring_at(side: float) -> Vector3:
	var zero: Vector3 = (cart()._parts.Wheel_Chocks as Node3D).position
	return (cart().cart.get_node("Turned") as Node3D).global_transform * (wedge_at(side, out) * (RING * Vector3(1, 1, side) - zero))


## the roof is as high as somebody has it, in the model's metres down
func _down() -> float:
	return float(ThinCart.info().sink) - KitchenComes.raised(cart().high)


func _place(dt: float) -> void:
	var k := cart()
	if rolled():
		_load_up()
		var pose := way.bed(u, ahead(), after(), _land)
		pose = KitchenComes.NEW.interpolate_with(pose, smoothstep(0.0, 0.8, u - _from))
		_tilt.follow(Vector2(clampf(_pulled(dt) * -0.010, -0.02, 0.02), 0.0), dt)
		var r: Vector2 = _tilt.now
		k.cart.global_transform = pose * Transform3D(Basis(Vector3.BACK, r.x) * Basis(Vector3.RIGHT, r.y), Vector3.ZERO)
		for n: String in k._parts:
			if n.begins_with("Wheel_") and n != "Wheel_Chocks":
				var w: Node3D = k._parts[n]
				w.rotation.z = (u - _from) / float(ThinCart.info().pivots[n][1])
	else:
		_tilt.follow(Vector2.ZERO, dt)
		k.cart.global_transform = KitchenComes.NEW * Transform3D(Basis(Vector3.BACK, _tilt.now.x) * Basis(Vector3.RIGHT, _tilt.now.y), Vector3.ZERO)
	k.cart.reset_physics_interpolation()
	k._lids.position.y = -_down()
	(k._parts.Cart_Flags as Node3D).position.y = float(ThinCart.info().pivots.Cart_Flags[1]) - FLAGS * smoothstep(1.0, 0.4, k.high)
	(k._hull.get_child(3) as Node3D).position.y = 1.75 + KitchenComes.raised(k.high)
	for n: String in k._parts:
		if n.begins_with("Catch_"):
			(k._parts[n] as Node3D).rotation.x = -signf((k._parts[n] as Node3D).position.z) * KitchenComes.tongue(k.high)
	for i in 2:
		_wedges[i].transform = wedge_at(-1.0 if i == 0 else 1.0, out)
	var moved := k.cart.global_transform * KitchenComes.NEW.affine_inverse()
	var baskets := t.journey._hooks().slice(2)
	var lids := moved * Transform3D(Basis(), Vector3.UP * k._lids.position.y)
	for r in _signs:
		if is_instance_valid(r[0]):
			var on_post: Transform3D = r[1]
			if r[0] is StaticBody3D and r[0] in baskets:                                  # their rings slide down the posts until they lie on the counter's edge
				on_post.origin.y += maxf(k._lids.position.y, minf(0.0, BASKETS - on_post.origin.y))
				(r[0] as Node3D).global_transform = moved * on_post
			else:
				(r[0] as Node3D).global_transform = lids * on_post
	if _rides:
		for r in _rides:
			if is_instance_valid(r[0]):
				(r[0] as Node3D).global_transform = moved * (r[1] as Transform3D)
		var on_it := t.journey._pieces()
		for piece: String in _pieces:
			on_it.pose(piece, moved * (_pieces[piece] as Transform3D))
		var kit := t.journey.kitten()
		if kit:
			kit.ride(moved)


var _was_v := 0.0
var _push := 0.0

## how fast it gets faster, a little softer than it is
func _pulled(dt: float) -> float:
	if dt > 0.0:
		_push = lerpf(_push, clampf((v - _was_v) / dt, -2.0, 2.0), 1.0 - exp(-6.0 * dt))
	_was_v = v
	return _push


## Before it rolls: what lies on it, the rail with the slips and what stands fast on its counter go along from now on
func _load_up() -> void:
	if _table_at != null:
		return
	var back := Transform3D()
	if _late:                                                # it was on the road already when we came: things are where they are now
		var pose := way.bed(u, ahead(), after(), _land)
		back = (KitchenComes.NEW.interpolate_with(pose, smoothstep(0.0, 0.8, u - _from)) * KitchenComes.NEW.affine_inverse()).affine_inverse()
	_late = false
	var table := kitchen.tables[0]
	_table_at = table.at
	table.at = Vector2(900, 900)                             # nobody runs into the counter that was there
	for c in t.journey._asleep:
		c.disabled = true
	var on_it := t.journey._pieces()
	_pieces.clear()
	var with := {}
	for piece: String in OnCart.ALL:
		if on_it.here(piece) and _aboard((on_it.line(piece).at as Transform3D).origin):
			var up := on_it.lift(piece)
			_pieces[piece] = up.base
			for it: Item in up.shelved:
				with[it] = true
			for n: Node3D in up.nodes:
				with[n] = true
	var rail := t.journey.evening().rail if t.journey.evening() else null
	if rail:
		_rides.append([rail, rail.global_transform, rail.physics_interpolation_mode])
	for p in kitchen.who("counter_takes"):
		for n: Node3D in p.counter_takes():
			if not with.has(n) and _aboard(n.global_position):
				_rides.append([n, n.global_transform, n.physics_interpolation_mode])
	for r in _rides:
		r[0].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for it in kitchen.items:
		var parked: Transform3D = _told_lies.get(it.id, back * it.global_transform)
		if it is TravelGear or it is Hung or it is Haul or it is Trug and it.hooked or with.has(it) or not it.holders.is_empty() or not _aboard(parked.origin):
			continue
		_rides.append([it, parked, it.physics_interpolation_mode])
		it.on_the_road = true
		it.settle()
	_told_lies = {}


static func _aboard(p: Vector3) -> bool:
	return p.y > Kitchen.TOP - 0.08 and p.y < 2.3 and absf(p.x) < Kitchen.TABLE.x + 0.10 and absf(p.z) < Kitchen.TABLE.y + 0.12


func _put_back() -> void:
	for r in _signs + _rides:
		if is_instance_valid(r[0]):
			var n := r[0] as Node3D
			n.global_transform = r[1]
			n.physics_interpolation_mode = r[2]
			if n is Item:
				n.on_the_road = false
				n.settle()
			n.reset_physics_interpolation()
	_signs.clear()
	_rides.clear()
	var on_it := t.journey._pieces()
	for piece: String in _pieces:
		on_it.pose(piece, _pieces[piece])
		on_it.up.erase(piece)
	_pieces.clear()
	if _table_at != null:
		kitchen.tables[0].at = _table_at
		_table_at = null
		for c in t.journey._asleep:
			c.disabled = false
		if t.journey.kitten():
			t.journey.kitten().ride(null)


# ------------------------------------------------------------ the rope

func _rope(dt: float) -> void:
	var k := cart()
	var at := k.cart.global_transform if _shown else KitchenComes.NEW
	var a := at * Vector3(TIP.x, TIP.y, -TIP.z)               # its left shaft
	var b := at * TIP
	var lead: Cook = null
	for who: int in pulls:
		if pulls[who] == 0:
			lead = kitchen.cooks.get(who)
	var used := hooked or lead != null and _grip > 0.12
	_wound = move_toward(_wound, 0.0 if used else 1.0, dt / 0.45)
	if used or _wound < 1.0:
		var m := _apex.duplicate()
		if hooked:
			var hook := t.cart.global_transform * HOOK
			var out_ := (hook - (a + b) * 0.5).normalized()      # round the pin
			m = [hook + out_ * 0.014 - at.basis.z * 0.012, hook + out_ * 0.014 + at.basis.z * 0.012]
		elif lead:
			m = [lead.hands[0].shown * Vector3(0, -0.02, 0), lead.hands[1].shown * Vector3(0, -0.02, 0)]      # each hand has the rope of its own side, for whoever faces the cart
		var inv := at.affine_inverse()
		for i in 2:
			var to: Vector3 = inv * (m[i] as Vector3) if used else _apex[i]
			_apex[i] = to if hooked or _apex[i] == Vector3.ZERO else (_apex[i] as Vector3).lerp(to, 1.0 - exp(-20.0 * dt))
	var p := PackedVector3Array()
	var m0: Vector3 = at * (_apex[0] as Vector3)
	var m1: Vector3 = at * (_apex[1] as Vector3)
	var each := maxf(0.05, (ROPE - m0.distance_to(m1)) * 0.5)
	var open := Cords.bow(a, m0, each, 14) + Cords.bow(m1, b, each, 14)
	var e := smoothstep(0.0, 1.0, _wound)
	for i in open.size():
		var w := i / float(open.size() - 1) * 3.0                # wound up: three times from shaft to shaft, round their ends
		var n := mini(int(w), 2)
		var f := w - n
		var over := a.lerp(b, f if n % 2 == 0 else 1.0 - f) + at.basis.x * (0.022 * (n - 1)) + Vector3.DOWN * (0.05 + 0.02 * n) * 4.0 * f * (1.0 - f)
		p.append(open[i].lerp(over, e) if e < 1.0 else over)
	var ropes := [p]
	for end: Vector3 in [a, b]:                               # and a knot of two turns round each end
		var knot := PackedVector3Array()
		for i in 17:
			var g := TAU * i / 8.0
			knot.append(end + (Vector3.UP * cos(g) + at.basis.z * sin(g)) * 0.040 + at.basis.x * (0.02 * i / 8.0 - 0.02))
		ropes.append(knot)
	_strand.show_ropes(at.origin, ropes)


# ------------------------------------------------------------ the rest

func _stand_in_the_way() -> void:
	for b in _blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	var low := 1.0 - smoothstep(0.35, 0.70, cart().high) if two() else 0.0
	if rolled():
		for x: float in [-1.35, -0.68, 0.0, 0.68, 1.35]:
			_block(cart().cart.global_transform * Vector3(x, 0, 0), KitchenComes.wide() + 0.18)
	if low > 0.0:                                            # the straw hangs at breast height: nobody's head goes through it
		for x: float in [-1.05, -0.52, 0.0, 0.52, 1.05]:
			_block(cart().cart.global_transform * Vector3(x, 0, 0), lerpf(KitchenComes.wide() + 0.18, STRAW + 0.17, low))
		for i in 4:
			_block(cart().cart.global_transform * Vector3(2.15 if i % 2 else -2.15, 0, STRAW - 0.30 if i / 2 else 0.30 - STRAW), 0.50 * low)      # and its corners. In the middle of its ends one kneels and pulls
	if hooked and not t.moving:                              # and nobody through the rope between the two carts: one goes round
		var from := cart().cart.global_transform * Vector3(TIP.x, 0, 0)
		var to := t.cart.global_transform * Vector3(HOOK.x, 0, 0)
		for e: float in [0.1, 0.4, 0.7, 1.0]:
			_block(from.lerp(to, e), lerpf(TIP.z, 0.0, e) + 0.27)
	if _here:
		for z: float in [-0.55, 0.05, 0.60]:
			_block(horse().global_transform * Vector3(0, 0, z), 0.46)
	kitchen.blocks.append_array(_blocks)


func _block(p: Vector3, r: float) -> void:
	_blocks.append(Vector3(p.x, p.z, r + 0.0001 * _blocks.size() + 0.00003))


## one line whenever the next thing is something new
func _say_what_next() -> void:
	var next := 0
	if t.place != "camp":
		next = 6 if cart().high <= 0.0 else 7
	elif hooked:
		next = 5
	elif not t.home() and t.s >= WAITS - 0.1 and not t.moving:
		next = 4 if held_up() == "" else 3
	elif t.loaded() and t.home():
		next = 1 if cart().high > 0.0 or out < 1.0 else 2 if pole < 1.0 else 8 if not (tied and t.hitched) else 10 if not (reins and t.reins) else 11 if not hung else 9
	if next == _hint:
		return
	var first := _hint < 0
	_hint = next
	var line: String = ["", "Let the straw roof down, and pull the wedges from its wheels.", "Now the horses. Push the two shafts together in the middle: they need one pole.", "Let the roof of the food cart down, and pull its wedges out.",
		"Take the rope of the food cart, and pull it here.", "It is hooked on. Up on the bench!", "Lift the straw roof again.", "", "Each horse has a bar on its back. Draw it back to the cart.", "All is ready. Up on the bench!",
		"Throw both reins to the bench.", "Tie the two horses together from the front, and hang the pole into the rope."][next]
	if line and not first:
		cart().say(line)


func _sounds(dt: float) -> void:
	var at := cart().cart.global_position
	Travel.wheels("train_wheels", at, 0.30 + 0.35 * minf(1.0, v / Travel.TROT))
	_clank -= dt * v
	if _clank < 0.0:
		_clank = randf_range(1.8, 4.5)
		_tilt.speed += Vector2(randf_range(-0.03, 0.03), randf_range(-0.05, 0.05))
		Sfx.play(["creak", "wood", "copper", "leather"].pick_random(), at + Vector3.UP * 0.8, 0.16, 0.9)


# ------------------------------------------------------------ a late friend

## where each thing lies on it, by its number, see Journey.lies()
func lies() -> Dictionary:
	var out_ := {}
	for r: Array in _rides:
		if is_instance_valid(r[0]) and r[0] is Item:
			out_[r[0].id] = r[1]
	return out_


func pack() -> Dictionary:
	return {out = out, pole = pole, bars = bars.duplicate(), tied = tied, reins = reins, strap = strap, hung = hung, hooked = hooked, u = u - _from, v = v, pulls = pulls.duplicate(), here = second_ready(), calls = _calls, high = cart().high, lies = lies()} if two() else {}


func unpack(w: Dictionary) -> void:
	if not two() or not w.has("out"):
		return
	_make()
	_find_way()
	out = w.out
	pole = w.pole
	bars.assign(w.bars)
	tied = w.tied
	reins = w.reins
	strap = w.strap
	hung = w.hung
	lift = float(hung)
	strap_of = 0
	coil_of = 0
	hooked = w.hooked
	pulls = w.pulls.duplicate()
	v = w.v
	cart().high = w.high
	_late = _table_at == null and w.u > 0.0005
	_told_lies = w.get("lies", {}) if _late else {}
	u = _from + w.u
	if w.here:
		if not second_ready():
			_stands_here(true)
	elif _here and w.calls != 1:
		_home()
	for one in traces:
		one.jump()
	couple.jump()
	_wound = 0.0 if hooked else 1.0
