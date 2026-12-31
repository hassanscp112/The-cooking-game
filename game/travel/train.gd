class_name Train
extends Acts
## Two carts on the road: the open one with two horses in front, and the food cart hooked on behind it. A child of Travel, which drives the first cart and asks
## here for everything that has to do with the second one. As long as there is no food cart (`two()` is false) it does nothing at all.
##
## By hand, each of it one hold (input/jobs/a_travel_*.gd):
##   roof      the straw roof is let down, or lifted                 kitchen_cart.high.      From then on it is a journey with two carts, and the second horse comes
##   pair      both horses are harnessed: the two shafts are pushed together in the middle, now they are one pole, and the horses step back, one at each side of
##             it      `pole`;      the bar on each one's back is drawn to the cart      `bars`, `tied`, for the first one Travel.hitched      (traces.gd);      its rein
##             thrown to the bench      `reins`, Travel.reins      (harness.gd);      a short rope ties the two together, and carries the end of the pole      `hung`      (couple.gd)
##   kitchen   when the first cart has driven out a little, the food cart is rolled to right behind it, and its rope laid over the hook there      roll_kitchen.gd, `hooked`
## From then on it goes in the track of the first one: `u`, how far it is, comes out of how far that one is. At home again it is unhooked and rolled to its place.
##
## The food cart is made of the pieces it came in (journey/kitchen_comes.gd). While `apart()` they are what one sees; what lies on the counter, hangs on the posts
## and stands fast on it goes where they go.

const ROPE := 3.20                           # so long: from the end of one shaft to the hook and back to the end of the other
const HOOK := Vector3(-OpenCart.HALF.x - 0.745, 0.985, 0)      # on the open cart, at the end of its back board
const TIP := Vector3(2.335, 0.925, 0.31)     # the end of a short shaft, seen from the food cart, +x is where it goes
const PAIR := 0.47                           # two horses: each is so far from the pole in the middle. The first one is the left one, so its reins stay where they are
const OUTER := 0.86                          # three: one between the shafts, and one so far out at each side of it
const AHEAD := 3.1                           # so far before their place they wait until the pole is made: a cook needs room between it and them
const STALL := KitchenComes.STALL
const STRAW := 1.10                          # so far to each side the straw roof reaches
const NOTCHES := KitchenComes.HEAVES
const FLAGS := 0.45                          # so far the little flags go down into the ridge on the road: the bridge is low
const BASKETS := 1.22                        # so low the hooks of the two baskets go with the roof
const NEARLY := 0.8                          # so far before its place one already takes up the bar behind it
const APART := 0.15                          # so much further from the middle they stand while they wait
const STEPS := 2.2                            # so fast two horses step back beside the pole, metres a second

var t: Travel
var roll: RollKitchen                        # the food cart moved by hand
var traces: Array[Traces] = []               # what each of the two pulls with: 0 the first horse, 1 the second one
var couple: Couple                           # the rope between them
var pole := 0.0                              # 0 the shafts are apart as for one horse, 1 they are one pole
var bars: Array[float] = [0.0, 0.0]          # 0 the bar lies on that horse's back, 1 it is at the cart
var tied := false                            # that of the second horse hangs in its hook. The first one's: Travel.hitched
var reins := false                           # its rein lies on the bench, or a driver has it
var coil_of := 0                             # who has just taken that off its collar
var strap_of := 0                            # who has the end of the rope between the two in the hand
var strap := false                           # it is on the other one's collar
var lift := 0.0                              # so far somebody has lifted the end of the pole to it
var hung := false                            # and there it hangs
var at_work := {}                            # who harnesses -> what of it, so that two friends never do the same. See a_travel_pair.gd
var hooked := false                          # the food cart hangs on the first one
var hooked_at := 0.0                         # there the first one stood when that was done
var came_back := false                       # it is home from a journey and the first one isn't yet: that comes next, and not the hook again
var u := 0.0                                 # how far the food cart is on the way of the first one, metres
var v := 0.0                                 # and how fast it rolls
var horse_blocks: Array[Vector3] = []        # where nobody walks, because the second horse stands there
var _shown := false
var _signs: Array[Array] = []                # [node, where it is on the cart, its interpolation mode]: what goes up and down with the roof
var _rides: Array[Array] = []                # the same for what lies on it
var _pieces := {}                            # name -> where it stood
var _table_at: Variant = null
var _late := false
var _told_lies := {}                         # and where the host said they lie on it
var _strand: Cords
var _peg: MeshInstance3D
var _wound := 1.0                            # 1 the rope is wound round the ends of the shafts, 0 it is where hands or the hook have it
var _led := 0.0                              # so long somebody has had it, seconds
var _apex := [Vector3.ZERO, Vector3.ZERO]    # there, seen from the food cart
var rope_of := 0                             # who has it in both hands
var _calls := 0                              # the second horse is on its way: 1 to the cart, -1 home
var _here := false                           # it stands at the cart, or steps back there
var _gap := 0.0
var _step_v := 0.0
var _free := false                           # nobody stands where the two have to go
var _beside := 0.0                           # 1 the first horse stands left of the middle, as one of two
var _wears := false                          # it has a bar behind it, too
var _held := 0.0                             # nobody has touched the roof for so long
var _sinks := false                          # and they were letting it down
var _bar_held: Array[float] = [0.0, 0.0]
var _pole_held := 0.0
var _clank := 1.0
var _tilt := Soft.new(Vector2.ZERO, 1.4, 0.40)
var _blocks: Array[Vector3] = []
var _turned := 0.0                           # what its wheels have turned, metres
var _spun_was := 0.0
var _jolt := Transform3D()                   # where it still is, seen from where it should be: it changes over from hands to horses, and nothing may jump
var _was_at := Transform3D()
var _mix := 0.0
var _fresh := false
var _land := {}


# ------------------------------------------------------------ is there one?

func cart() -> KitchenComes:
	return t.journey.kitchen_cart


func horse() -> Horse:
	return cart().horse if is_instance_valid(cart().horse) else null


## The food cart stands in the camp, ready, and the first cart beside it as the storage
func there() -> bool:
	return t != null and t.cart != null and t.way != null and cart() != null and cart().stage == KitchenComes.DONE and t.journey.stand != Transform3D.IDENTITY and horse() != null


## Two carts are on their way, or somebody packs the second one: its roof is not up, or it isn't at its place. As long as its roof is up the kitchen stays at home,
## and one rides out with the first cart and one horse
func two() -> bool:
	return there() and (cart().high < 1.0 or hooked or tied or rolled())


## The two horses stand there for the cart, or could. While the first cart is rolled home by hand they are on their own way
func paired() -> bool:
	return two() and not (t.rolls and t.rolls.on)


## how many horses are before the first cart
func many() -> int:
	return 2 if paired() else 1


## So far to the right of the middle a horse walks, less than nothing: to the left. `n`: 0 the first one, `of`: how many there are. The middle of all of them is always
## the middle of the cart: one between the shafts, two left and right of the pole, three: one between the shafts and one at each side
static func side(n: int, of: int) -> float:
	match of:
		2:
			return -PAIR if n == 0 else PAIR
		3:
			return [0.0, -OUTER, OUTER][n]
	return 0.0


func horse_of(n: int) -> Horse:
	return horse() if n else t.horse


## it stands at its place, and somebody can put something on it. `nearly`: it makes its last step, and what trails behind it is already there
func in_place(n: int, nearly := 0.0) -> bool:
	return (_here and _gap <= nearly) if n else (t.harnessed() and t._gap <= nearly)


## it is joined to the cart
func fast(n: int) -> bool:
	return tied if n else t.hitched


## it has left its place in the camp
func rolled() -> bool:
	return hooked or roll != null and roll.on


## it isn't the kitchen of the camp any more: one sees its pieces
func apart() -> bool:
	return two() and (cart().high < 1.0 or rolled())


## the horses can go, with or without the food cart behind them
func ready_to_go() -> bool:
	return not two() or pole >= 1.0 and tied and reins and t.hitched and t.reins and hung and second_ready() and t.ready_for_it()


## the same in a few words, "": they can go
func holds_us() -> String:
	return "" if ready_to_go() else "Harness the horses first" if not roll.on or not roll.arrived() else "Lay the rope over the hook first"


## so much longer than the first cart it is behind that one's back
func longer() -> float:
	return 6.6 if two() and hooked else 0.0


## the line goes another way than it did
func changed() -> void:
	_land.clear()


func has(n: Node3D) -> bool:
	return two() and (n == cart().cart or n == horse())


func begin() -> void:
	pole = 0.0
	bars = [0.0, 0.0]
	tied = false
	reins = false
	coil_of = 0
	strap = false
	strap_of = 0
	lift = 0.0
	hung = false
	at_work.clear()
	hooked = false
	rope_of = 0
	u = 0.0
	v = 0.0
	_turned = 0.0
	_mix = 0.0
	_calls = 0
	_here = false
	_beside = 0.0
	_wears = false
	_free = false
	_sinks = false
	if roll:
		roll.begin()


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
	for b in _blocks + horse_blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	horse_blocks.clear()
	if is_instance_valid(_peg):
		_peg.queue_free()


func _make() -> void:
	if couple:
		return
	roll = RollKitchen.new()
	roll.name = "Roll"
	roll.kitchen = kitchen
	roll.t = t
	add_child(roll)
	var here := t.journey.land()
	for n in 2:
		traces.append(Traces.new(self, n, here.night if here else null))
		add_child(traces[n])
	couple = Couple.new(self, here.night if here else null)
	add_child(couple)
	_strand = Cords.new()
	add_child(_strand)
	add_child(AfterHands.new(func(dt: float) -> void:
		if there():
			_rope(dt)))
	_peg = MeshInstance3D.new()                               # a flat iron on the end of the back board, a pin stands on it
	_peg.name = "Train_Hook"
	_peg.mesh = Pieces.rods([[HOOK + Vector3(0.05, -0.015, 0), HOOK + Vector3(0.0, -0.025, 0), 0.014], [HOOK + Vector3(0, -0.035, 0), HOOK + Vector3(0, 0.055, 0), 0.010], [HOOK + Vector3(0, 0.050, 0), HOOK + Vector3(0, 0.062, 0), 0.015]])
	traces[0]._metal(_peg, t.cart)


## What hangs in somebody's hands is drawn when those have moved, or it is always a little behind them
class AfterHands extends Node:
	var _does: Callable

	func _init(does: Callable) -> void:
		name = "After_Hands"
		process_priority = 101
		_does = does

	func _process(dt: float) -> void:
		_does.call(dt)


# ------------------------------------------------------------ its way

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
	var f := _flat(t.way, at_u, ahead(), after())
	return hook.distance_to(f * Vector2(TIP.x, TIP.z)) + hook.distance_to(f * Vector2(TIP.x, -TIP.z))


## So far along the way of the first cart the food cart is when that one is at `s`: the rope is tight
func behind(s: float) -> float:
	var lo := s - 7.5
	var hi := s - 4.0
	for i in 22:
		var mid := (lo + hi) * 0.5
		if _needs(s, mid) > ROPE:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## where it stands then
func bed(far: float) -> Transform3D:
	return t.way.bed(far, ahead(), after(), _land)


## where it is now
func stands() -> Transform3D:
	return cart().cart.global_transform if _shown else KitchenComes.NEW


# ------------------------------------------------------------ the two horses come and go

func second_ready() -> bool:
	return _here and _gap <= 0.0


## So far to the right of the middle this one stands when it is `gap` before its place. Waiting they stand a little further apart: a cook has to be between them
func beside(n: int, gap: float) -> float:
	if n == 0 and _beside <= 0.0:
		return 0.0
	return (side(n, 2) + signf(side(n, 2)) * APART * smoothstep(0.5, 2.4, gap)) * (_beside if n == 0 else 1.0)


## The way of the first horse from its place to the cart when that is the storage, or back: [points, where it looks in the end]. It goes first when they come
func first_walks(come: bool, in_front: bool) -> Array:
	if come:
		_beside = float(two())
		var to := t._harness_at(t._gap)
		var z := t.horse.position.z
		return [[Vector3(-7.55, 0, 0.35), Vector3(-7.35, 0, 2.6), Vector3(-6.75, 0, 4.3)].filter(func(p: Vector3) -> bool: return p.z > z + 0.3) + [to[0]], to[1]]
	var at := Places.at("horse")
	return [([t._harness_at(maxf(t._gap + 0.7, 2.6))[0]] if in_front else []) + [Vector3(-7.2, 0, 5.4), Vector3(-7.7, 0, 3.4), Vector3(-7.7, 0, 0.6), at.origin], at.basis.get_euler().y]


## and last when they go home
func first_may_go() -> bool:
	return not there() or not _here and (_calls == 0 or _calls == -1 and horse().position.distance_to(t.horse.position) > 2.2)


## So far before its place the first horse belongs now. With two it waits further ahead until the pole is made, and it doesn't step in where the shafts are still one
func first_goal(dt: float) -> float:
	var want := float(two())
	if t._gap >= Travel.BACK - 0.02:                          # (only out there, before the shafts)
		_beside = move_toward(_beside, want, dt * 1.2)
	if two():
		return AHEAD if _beside < 1.0 or not _free else 0.0
	return AHEAD if pole > 0.0 else Travel.BACK if _beside > 0.0 else 0.0


## One picture further on the way from `gap` to `goal`: [gap, how fast it changes]. More than 0: away from the cart
static func steps(gap: float, fast_: float, goal: float, back: float, dt: float) -> Array:
	var left := goal - gap
	if absf(left) < 0.001:
		return [goal, 0.0]
	fast_ = move_toward(fast_, signf(left) * minf(1.5 if left > 0.0 else back, sqrt(2.0 * 0.8 * absf(left)) + 0.05), dt * 2.0)
	return [move_toward(gap, goal, absf(fast_) * dt) if fast_ * left > 0.0 else gap, fast_]


func _call(come: bool) -> void:
	var stable := kitchen.get_node("Stable") as Stable
	var h := horse()
	stable.goes(h)
	h.led = Callable()
	h.pace = 4.4 if come else 2.4
	h.brisk = 2.2 if come else 0.7
	if come:
		_gap = AHEAD
		var to := t._harness_at(AHEAD, 1)
		h.walk([Vector3(-7.15, 0, 1.75), Vector3(-6.95, 0, 3.6), to[0]], to[1])
	elif not t.home():
		h.walk(t._leads_home(h, STALL), deg_to_rad(-75.0))
	else:
		var p := h.position
		h.walk(([p + Vector3(0, 0, 0.7 if _gap > 2.0 else 1.2), Vector3(-7.35, 0, p.z + 0.5)] if _here else []) + [Vector3(-7.7, 0, 2.6), STALL], deg_to_rad(-75.0))
	_here = false
	_calls = 1 if come else -1


func _stands_here(at_once := false, gap := 0.0) -> void:
	var h := horse()
	(kitchen.get_node("Stable") as Stable).goes(h)
	if at_once:
		_gap = gap
		var to := t._harness_at(gap, 1)
		h.stand_at(to[0], to[1])
	h.led = _lead
	h.pace = 1.25
	h.brisk = 0.7
	_here = true
	_calls = 0
	_step_v = 0.0
	if not h.is_in_group("passes"):
		h.add_to_group("passes")


func _home() -> void:
	var h := horse()
	h.led = Callable()
	h.pace = 1.25
	h.brisk = 0.7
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


func _mind_second(dt: float) -> void:
	var wanted := t.wanted and two() or tied
	if wanted and not _here and _calls != 1:
		if t.harnessed() or t._calls == 1 and t.horse.position.z > 2.4:      # the first one goes first: its place is the further one
			_call(true)
	elif not wanted and _calls != -1 and (_here or _calls == 1):
		_call(false)
	if _calls != 0 and not horse().walking():
		if _calls == 1:
			_stands_here()
		else:
			_home()
	var come := pole >= 1.0 and _here and t.harnessed() and wanted
	_free = come and (_free or not _somebody_between())
	if _here and (_gap > 0.0 or not come):
		var was := _gap
		var to := steps(_gap, _step_v, 0.0 if _free else AHEAD, STEPS, dt)
		_gap = to[0]
		_step_v = to[1]
		if _gap <= 0.0 and was > 0.0:
			horse().nod()


## A cook who stands between their two heads gets room: each of them takes its head to the outside, and beside each other neither looks round to the middle far
func _heads() -> void:
	var pair := two() and _here and t.harnessed() and not t.moving
	var mid := RoadJob.flat(couple.middle()) if pair and couple else Vector2.INF
	var room := pair and (at_work.values().has(2) or kitchen.cooks.values().any(func(c: Cook) -> bool: return c.place.distance_to(mid) < 1.05))
	for n in 2:
		var h := horse() if n else t.horse
		if h == null:
			continue
		var out := -1.0 if n else 1.0
		var from := 0.30 * out if room else -0.12 * out
		h.turns = Vector2(minf(from, 1.2 * out), maxf(from, 1.2 * out)) if pair else Vector2(-1.75, 1.75)


## what the hands have put together, and what falls when they let go of it
func _mind_harness(dt: float) -> void:
	for n in 2:
		_bar_held[n] += dt
		if fast(n):
			bars[n] = 1.0
		elif bars[n] > 0.0 and _bar_held[n] > 0.35:             # nobody has it: down on the ground again
			bars[n] = maxf(0.0, bars[n] - dt * 4.0)
			if bars[n] == 0.0:
				Sfx.play("wood_knock", traces[n].grip(0.0), 0.5, 1.2)
	if tied and not _here:
		tied = false
	if not _here:
		reins = false
	if not side_by_side():
		strap = false
	if t.rolls and t.rolls.who:                               # whoever rolls the cart home has a shaft in each hand
		pole = maxf(0.0, pole - dt * 2.2)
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
	if rope_of and not kitchen.cooks.has(rope_of):
		rope_of = 0
	for who: int in at_work.keys():
		if not kitchen.cooks.has(who):
			at_work.erase(who)


## a cook stands where the two have to go: behind them, or between them
func _somebody_between() -> bool:
	var p := t.way.at(t.s + Travel.HORSE)
	var at := Transform3D(Basis(Vector3.UP, t._horse_yaw(t.s)), Vector3(p.x, 0, p.y)).affine_inverse()
	for c: Cook in kitchen.cooks.values():
		var q := at * Vector3(c.place.x, 0, c.place.y)
		if absf(q.x) < PAIR + 0.55 and q.z > 1.0 - AHEAD and q.z < 1.35:
			return true
	return false


## The second horse always has the bar behind it that it pulls with, the first one since it has been one of two
func wears(n: int) -> bool:
	return there() and (n == 1 or _wears)


# ------------------------------------------------------------ and are harnessed: a_travel_pair.gd

## somebody has begun with this piece of it, -1: is done with all
func _may_claim(_who: int, _what: int) -> bool:
	return two()


func _do_claim(who: int, what: int) -> void:
	if what < 0:
		at_work.erase(who)
	else:
		at_work[who] = what


func _may_join(_who: int, much: float) -> bool:
	return is_finite(much) and t.home() and not t.moving


## The two shafts are pushed together in the middle, or, for one horse, apart again. When two push it goes by whoever is further
func _do_join(_who: int, much: float) -> void:
	if not is_finite(much) or not there() or (much > pole) != two():
		return
	var was := pole
	pole = clampf(much, 0.0, 1.0)
	if was in [0.0, 1.0] and pole != was:
		Sfx.play("creak", t.cart.global_transform * Vector3(OpenCart.HALF.x + 0.1, 0.8, 0), 0.5)
	if pole >= 1.0 and was < 1.0:
		var end := t.cart.global_transform * Vector3(OpenCart.HALF.x + 2.9, 0.1, 0)
		Sfx.play("wood_knock", end, 0.9, 1.1)
		Sfx.play("iron", end, 0.4, 1.3)


func _may_draw(_who: int, n: int, much: float) -> bool:
	return is_finite(much) and (n == 0 or n == 1) and two() and in_place(n, NEARLY) and not fast(n)


## a bar is taken up from the ground to the hook at the cart
func _do_draw(_who: int, n: int, much: float) -> void:
	if n < 0 or n > 1 or fast(n) or not is_finite(much):
		return
	if bars[n] <= 0.0 and much > 0.0:
		Sfx.play("rope", traces[n].grip(0.0), 0.5)
	bars[n] = clampf(much, 0.0, 1.0)
	_bar_held[n] = 0.0


func _may_tie(_who: int, n: int) -> bool:
	return (n == 0 or n == 1) and two() and not fast(n) and in_place(n)


func _do_tie(_who: int, n: int) -> void:
	if n == 1:
		tied = true
	else:
		t.hitched = true
	bars[n] = 1.0
	_bar_held[n] = 0.0
	Sfx.play("iron", traces[n].hook(), 0.6, 0.9)
	Sfx.play("wood_tap", traces[n].hook(), 0.5)
	if horse_of(n):
		horse_of(n).shake()


func _may_coil(_who: int, takes: bool) -> bool:
	return two() and second_ready() and not reins and (coil_of == 0 if takes else true)


## the rein of the second horse, coiled up at its right: somebody takes it off there,
func _do_coil(who: int, takes: bool) -> void:
	coil_of = who if takes else 0
	if takes:
		Sfx.play("rope", t.harness.coil(1), 0.7)


func _may_reins(_who: int, back: bool) -> bool:
	return back and two() and second_ready() and not reins and not t.moving


## and throws it to the bench
func _do_reins(_who: int, back: bool) -> void:
	reins = back
	coil_of = 0
	Sfx.play("whoosh", horse().global_position + Vector3.UP * 1.3, 0.35, 1.5)
	Sfx.play("leather", t.cart.global_transform * Vector3(Travel.BENCH_X, 1.2, 0), 0.6)


## both stand at the pole: now one can tie them to each other
func side_by_side() -> bool:
	return two() and second_ready() and t.ready_for_it() and _beside >= 1.0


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


## how far one of the four pieces of it is: 0 the pole, 1 the first horse, 2 the front, 3 the second horse
func piece(n: int) -> float:
	match n:
		0:
			return pole
		1:
			return 0.5 * float(t.hitched) + 0.5 * float(t.reins)
		2:
			return 0.4 * float(strap) + 0.6 * float(hung)
	return 0.5 * float(tied) + 0.5 * float(reins)


## Both are let out: a hand takes the first bar off its hook, the pole goes down, and the other one slips off
func let_out() -> void:
	tied = false
	reins = false
	t.hitched = false
	t.reins = false
	strap = false
	hung = false
	_free = false
	_bar_held = [1.0, 1.0]
	_pole_held = 1.0
	Sfx.play("iron", traces[0].hook(), 0.6, 0.8)
	Sfx.play("leather", couple.middle(), 0.8)


func _may_free(_who: int) -> bool:
	return two() and t.home() and not t.moving and (tied or t.hitched)


func _do_free(_who: int) -> void:
	let_out()


# ------------------------------------------------------------ the roof

## Which way does the roof go now? -1 down for the road, 1 up, 0: it is where it belongs. Down only when you are packing: else a cook would see the ring all evening
func roof_goes() -> int:
	if not there() or rolled() or t.moving or not t.home():
		return 0
	var high := cart().high
	if high >= 1.0:
		return -1 if t.loaded() or t.packing and (t.poles.where == "cart" or t.pot.where == "cart") else 0
	return -1 if high > 0.0 and _sinks else 1


## why it can't go there yet, "": it can
func roof_waits() -> String:
	if t.hitched or tied:
		return "Unharness the horse%s first" % ("s" if two() else "")
	return "Somebody is still eating" if roof_goes() < 0 and cart().high >= 1.0 and not t.nobody_eats() else ""


func _may_sink(_who: int, much: float) -> bool:
	return is_finite(much) and roof_goes() != 0 and roof_waits() == ""


## Somebody lifts the roof a little, as in the camp when it was new (KitchenComes.raised), or lets it down the same way back: up over its notch, the iron tongues
## tip out, and down to the next one
func _do_sink(_who: int, much: float) -> void:
	if not there() or not is_finite(much) or much == 0.0:
		return
	var k := cart()
	_held = 0.0
	_sinks = much < 0.0
	if _sinks and k.high >= 1.0:                              # now the horses know that both carts go
		t.packing = true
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
		_sinks = n == NOTCHES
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


# ------------------------------------------------------------ hooked on, and off again: a_travel_kitchen.gd

func _may_rope(who: int, takes: bool) -> bool:
	return two() and not hooked and (rope_of == 0 if takes else rope_of == who)


## somebody has its rope in both hands
func _do_rope(who: int, takes: bool) -> void:
	rope_of = who if takes else 0
	if takes:
		Sfx.play("rope", cart().cart.global_transform * TIP, 0.7)


func _may_hook(_who: int) -> bool:
	return two() and not hooked and not t.moving and roll.arrived() and not roll.homeward()


## and lays it over the hook of the first cart: from now on that pulls
func _do_hook(_who: int) -> void:
	keeps()
	hooked = true
	hooked_at = t.s
	u = behind(t.s)
	v = 0.0
	rope_of = 0
	roll.begin()
	Sfx.play("rope", t.cart.global_transform * HOOK, 0.8)
	Sfx.play("wood_tap", t.cart.global_transform * HOOK, 0.5)
	Sfx.buzz(40)


func comes_off() -> void:
	hooked = false
	v = 0.0
	Sfx.play("rope", t.cart.global_transform * HOOK, 0.8)
	Sfx.play("wood_tap", t.cart.global_transform * HOOK, 0.4, 0.9)


## From the next picture on somebody else says where the cart stands: what little there is between the two it makes up for softly
func keeps() -> void:
	_was_at = cart().cart.global_transform if _shown else KitchenComes.NEW
	_mix = 1.0
	_fresh = true


## it stands where it is a kitchen: what lies on it is the camp's again
func is_home() -> void:
	v = 0.0
	came_back = true
	_unload()


# ------------------------------------------------------------ every frame, asked for by Travel after the first cart has its place

func follows(dt: float) -> void:
	if not there():
		return
	_make()
	came_back = came_back and not t.moving and not t.home()
	_wears = _wears or two()
	if t._calls == 1 and not two():
		_wears = false
	_mind_second(dt)
	_heads()
	_mind_harness(dt)
	roll.goes(dt)
	var was := u
	if hooked:
		u = behind(t.s)
		v = (u - was) / dt if dt > 0.0 else 0.0
		_turned += u - was
	else:
		v = roll.v * roll.path.way(roll.l) if roll.on and roll.path else 0.0
		_turned += roll.spun - _spun_was
	_spun_was = roll.spun
	_held += dt
	_settle(dt)
	if apart() != _shown:
		if _shown:
			_put_back()
		_show(not _shown)
	if _shown:
		_place(dt)
	_stand_in_the_way()
	roll.looks_for_it()
	if absf(v) > 0.05 and not (hooked and absf(t.v) < 0.05):
		_sounds(dt)


## The food cart in its pieces, or whole as it is in the camp
func _show(pieces: bool) -> void:
	_shown = pieces
	var k := cart()
	for n: Node3D in t.journey._hidden:
		n.visible = not pieces
	for n: Node3D in k.cart.get_children():
		n.visible = pieces or n in k._poles
	k._load.visible = false
	for n: Node3D in k._lids.get_children():                 # its own slate and book are really there now
		if n.has_meta("copy"):
			n.visible = false
	(k._parts.Wheel_Chocks as Node3D).visible = false
	k._hull.process_mode = Node.PROCESS_MODE_INHERIT if pieces else Node.PROCESS_MODE_DISABLED
	k._hull.collision_layer = 1 if pieces else 0
	(k._hull.get_child(1) as CollisionShape3D).disabled = pieces
	(k._hull.get_child(2) as CollisionShape3D).disabled = pieces
	var many_: int = (t.journey.land().get_node("Solid_Cart") as Node).get_child_count() if t.journey.land() else 0
	for i in t.journey._asleep.size():                       # as long as it stands there its counter stays solid under what lies on it
		if i >= many_:
			t.journey._asleep[i].disabled = pieces
	if pieces:
		_turned = 0.0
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


## the roof is as high as somebody has it, in the model's metres down
func _down() -> float:
	return float(ThinCart.info().sink) - KitchenComes.raised(cart().high)


## where it stands or rolls now, on the ground
func _pose_now() -> Transform3D:
	if hooked:
		return bed(u)
	if not roll.on:
		return KitchenComes.NEW
	var p := roll.pose()
	var d := Vector2.from_angle(p.z)
	var a := Vector2(p.x, p.y) + d * ahead()
	var b := Vector2(p.x, p.y) - d * after()
	var beside_ := Vector2(-d.y, d.x) * 0.62
	var h := t._ground_under(a, b, beside_)
	var x := Vector3(a.x - b.x, (h[0] + h[1] - h[2] - h[3]) * 0.5, a.y - b.y).normalized()
	var z := Vector3(beside_.x * 2, (h[1] + h[3] - h[0] - h[2]) * 0.5, beside_.y * 2).normalized()
	var y := z.cross(x).normalized()
	var pose := Transform3D(Basis(x, y, x.cross(y)), Vector3(p.x, lerpf((h[2] + h[3]) * 0.5, (h[0] + h[1]) * 0.5, after() / (ahead() + after())), p.y))
	var flat_ := RollPath.flat(KitchenComes.NEW)               # its place in the camp is flat: softly off it, and onto it again
	return KitchenComes.NEW.interpolate_with(pose, smoothstep(0.0, 1.0, Vector2(p.x - flat_.x, p.y - flat_.y).length() + absf(angle_difference(p.z, flat_.z))))


func _place(dt: float) -> void:
	var k := cart()
	var pose := _pose_now()
	if _fresh:
		_fresh = false
		_jolt = pose.affine_inverse() * _was_at
	if _mix > 0.0:
		pose = pose * Transform3D().interpolate_with(_jolt, smoothstep(0.0, 1.0, _mix))
		_mix = maxf(0.0, _mix - dt / 0.4)
	if rolled():
		_load_up(pose)
	_tilt.follow(Vector2(clampf(_pulled(dt) * -0.010, -0.02, 0.02) if rolled() else 0.0, 0.0), dt)
	k.cart.global_transform = pose * Transform3D(Basis(Vector3.BACK, _tilt.now.x) * Basis(Vector3.RIGHT, _tilt.now.y), Vector3.ZERO)
	k.cart.reset_physics_interpolation()
	for n: String in k._parts:
		if n.begins_with("Wheel_") and n != "Wheel_Chocks":
			(k._parts[n] as Node3D).rotation.z = _turned / float(ThinCart.info().pivots[n][1])
		elif n.begins_with("Catch_"):
			(k._parts[n] as Node3D).rotation.x = -signf((k._parts[n] as Node3D).position.z) * KitchenComes.tongue(k.high)
	k._lids.position.y = -_down()
	(k._parts.Cart_Flags as Node3D).position.y = float(ThinCart.info().pivots.Cart_Flags[1]) - FLAGS * smoothstep(1.0, 0.4, k.high)
	(k._hull.get_child(3) as Node3D).position.y = 1.75 + KitchenComes.raised(k.high)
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
	if _table_at != null:
		for r in _rides:
			if is_instance_valid(r[0]):
				(r[0] as Node3D).global_transform = moved * (r[1] as Transform3D)
		var on_it := t.journey._pieces()
		for piece_: String in _pieces:
			on_it.pose(piece_, moved * (_pieces[piece_] as Transform3D))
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
func _load_up(pose: Transform3D) -> void:
	if _table_at != null:
		return
	var back := Transform3D()
	if _late:                                                # it was on the road already when we came: things are where they are now
		back = (pose * KitchenComes.NEW.affine_inverse()).affine_inverse()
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


## (also what lies at the very edge of the counter, and on the board over its short shafts)
static func _aboard(p: Vector3) -> bool:
	return p.y > Kitchen.TOP - 0.08 and p.y < 2.3 and p.x > -2.50 and p.x < Kitchen.TABLE.x + 0.25 and absf(p.z) < Kitchen.TABLE.y + 0.32


func _put_back() -> void:
	_unload()
	_lies_again(_signs)


static func _lies_again(them: Array[Array]) -> void:
	for r in them:
		if is_instance_valid(r[0]):
			var n := r[0] as Node3D
			n.global_transform = r[1]
			n.physics_interpolation_mode = r[2]
			if n is Item:
				n.on_the_road = false
				n.settle()
			n.reset_physics_interpolation()
	them.clear()


## what went along lies in the camp as it did
func _unload() -> void:
	if _table_at == null:
		return
	_lies_again(_rides)
	var on_it := t.journey._pieces()
	for piece_: String in _pieces:
		on_it.pose(piece_, _pieces[piece_])
		on_it.up.erase(piece_)
	_pieces.clear()
	kitchen.tables[0].at = _table_at
	_table_at = null
	var many_: int = (t.journey.land().get_node("Solid_Cart") as Node).get_child_count() if t.journey.land() else 0
	for i in t.journey._asleep.size():                       # (its roof is still down, see _show)
		t.journey._asleep[i].disabled = i >= many_ and apart()
	if t.journey.kitten():
		t.journey.kitten().ride(null)


# ------------------------------------------------------------ the rope

func _rope(dt: float) -> void:
	var k := cart()
	var at := k.cart.global_transform if _shown else KitchenComes.NEW
	var a := at * Vector3(TIP.x, TIP.y, -TIP.z)               # its left shaft
	var b := at * TIP
	var lead: Cook = kitchen.cooks.get(rope_of)
	var used := hooked or lead != null
	_wound = move_toward(_wound, 0.0 if used else 1.0, dt / 0.45)
	_led = _led + dt if lead else 0.0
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
			_apex[i] = to if hooked or _apex[i] == Vector3.ZERO else (_apex[i] as Vector3).lerp(to, maxf(1.0 - exp(-20.0 * dt), smoothstep(0.10, 0.40, _led)))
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
	for b in _blocks + horse_blocks:
		kitchen.blocks.erase(b)
	_blocks.clear()
	horse_blocks.clear()
	var low := 1.0 - smoothstep(0.35, 0.70, cart().high) if two() else 0.0
	var at := cart().cart.global_transform
	if rolled():
		for x: float in [-1.35, -0.68, 0.0, 0.68, 1.35]:
			_block(at * Vector3(x, 0, 0), KitchenComes.wide() + 0.18)
	if low > 0.0:                                            # the straw hangs at breast height: nobody's head goes through it
		for x: float in [-1.05, -0.52, 0.0, 0.52, 1.05]:
			_block(at * Vector3(x, 0, 0), lerpf(KitchenComes.wide() + 0.18, STRAW + 0.17, low))
		for i in 4:
			_block(at * Vector3(2.15 if i % 2 else -2.15, 0, STRAW - 0.30 if i / 2 else 0.30 - STRAW), 0.50 * low)      # and its corners. In the middle of its front one walks with it
	if hooked and not t.moving:                              # and nobody through the rope between the two carts: one goes round
		var from := at * Vector3(TIP.x, 0, 0)
		var to := t.cart.global_transform * Vector3(HOOK.x, 0, 0)
		for e: float in [0.1, 0.4, 0.7, 1.0]:
			_block(from.lerp(to, e), lerpf(TIP.z, 0.0, e) + 0.27)
	if _here:
		for z: float in [-0.55, 0.05, 0.60]:
			var p := horse().global_transform * Vector3(0, 0, z)
			horse_blocks.append(Vector3(p.x, p.z, 0.46 + 0.0001 * horse_blocks.size() + 0.00007))
	kitchen.blocks.append_array(_blocks)
	kitchen.blocks.append_array(horse_blocks)


func _block(p: Vector3, r: float) -> void:
	_blocks.append(Vector3(p.x, p.z, r + 0.0001 * _blocks.size() + 0.00003))


func _sounds(dt: float) -> void:
	var at := cart().cart.global_position
	Travel.wheels("train_wheels", at, 0.30 + 0.35 * minf(1.0, absf(v) / Travel.TROT))
	_clank -= dt * absf(v)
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
	return {pole = pole, bars = bars.duplicate(), tied = tied, reins = reins, strap = strap, hung = hung, hooked = hooked, hooked_at = hooked_at, back = came_back, here = second_ready(), waits = _here, gap = _gap, calls = _calls,
		high = cart().high, sinks = _sinks, roll = roll.pack(), at_work = at_work.duplicate(), lies = lies()} if two() and roll else {}


func unpack(w: Dictionary) -> void:
	if not there() or not w.has("pole"):
		return
	_make()
	cart().high = w.high
	pole = w.pole
	bars.assign(w.bars)
	tied = w.tied
	reins = w.reins
	strap = w.strap
	hung = w.hung
	lift = float(hung)
	strap_of = 0
	coil_of = 0
	rope_of = 0
	at_work = w.at_work.duplicate()
	hooked = w.hooked
	hooked_at = w.hooked_at
	came_back = w.get("back", false)
	_sinks = w.sinks
	_wears = true
	_beside = 1.0
	roll.unpack(w.roll)
	_spun_was = roll.spun
	if hooked:
		u = behind(t.s)
	v = 0.0
	_mix = 0.0
	_fresh = false
	_late = _table_at == null and rolled()
	_told_lies = w.get("lies", {}) if _late else {}
	if w.here:
		_free = true
		if not second_ready():
			_stands_here(true)
	elif w.get("waits", false):
		if not _here:
			_stands_here(true, w.gap)
	elif _here and w.calls != 1:
		_home()
	for one in traces:
		one.jump()
	couple.jump()
	_wound = 0.0 if hooked else 1.0
