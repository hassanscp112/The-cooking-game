class_name TripodJob
extends RoadJob
## The tripod and its pot, packed onto the cart or set up over the ground, in one go and in your own hands: you run there, take the pot by its handle, carry it
## over and hang it up, run for the poles, fold them, lay them on their hooks. Or the other way round. Let go, and what you carry is set down where you are;
## hold again, and it goes on from there. A friend who does the same takes what you don't have. Two files in input/jobs/ are made of this:
## a_travel_pack.gd and a_travel_set_up.gd. Where things belong, travel/travel.gd says.

enum { GO, TAKE, BRING, PUT, OPEN, DOWN }

const PLACES := {travel_poles = ["stand", "cart"], cauldron = ["chain", "cart"]}
const ON_LEG := 1.15             # where a hand has a leg, metres from its foot
const FOLDS := 0.42              # seconds until the poles are together, or apart
const ROUND := 1.60              # so far from the middle of the fire you go round it, when the poles stand there
const SHOULDERS := 0.42          # seconds for swinging the poles up before a short way
const ARRIVES := 0.50            # seconds from there until it is over its place
const NEAR := 0.62               # so near to its place it is already on its way out of the carrying arms

var packs := false
var _it: Item                    # what it is about right now
var _do := GO
var _st := 0.0                   # seconds since this step began
var _here := 0.0                 # and since you stand there for it
var _gone := 9.0                 # seconds since the hands let go of something
var _way := Vector3.ZERO         # and which way they came away from it
var _goal := Transform3D()         # where it comes to
var _turn := 0.0
var _aimed := false              # `_goal` is right
var _legs_ := 0.0                # how far the poles are open


func packs_up() -> bool:
	return packs


func its_own(it: Item) -> bool:
	var t_ := _travel()
	return t_ != null and it in [t_.pot, t_.poles]


func knocks() -> int:
	return 2


func far() -> float:
	return 9.0


## the two things, in the order in which they go
func _things(t_: Travel) -> Array[Item]:
	return [t_.pot, t_.poles] if packs else [t_.poles, t_.pot]


func _place(it: Item) -> String:
	return PLACES[it.kind][1 if packs else 0]


func _is_there(t_: Travel, it: Item) -> bool:
	return t_.stands() if it == t_.poles and not packs else it.where == _place(it)


## The pot goes before the poles it hangs from, and comes after them
func _can(t_: Travel, it: Item) -> bool:
	return it.holders.is_empty() and (t_.pot.where != "chain" or it == t_.pot if packs else it == t_.poles or t_.stands())


func _choose(t_: Travel) -> Item:
	var left_ := _things(t_).filter(func(it: Item) -> bool: return not _is_there(t_, it))
	for it: Item in left_:
		if _can(t_, it) and not _a_friend_is_at(t_, it):
			return it
	for it: Item in left_:                                   # somebody else has the first one: be ready for the next
		if it.holders.is_empty():
			return it
	return null


func _a_friend_is_at(t_: Travel, it: Item) -> bool:
	var p := _before(t_, it)
	var mine := f.cook.place.distance_to(p)
	return f.cook.kitchen.cooks.values().any(func(c: Cook) -> bool: return c != f.cook and not c.sits.is_valid() and c.place.distance_to(p) < minf(0.9, mine))


func part() -> float:
	var t_ := _travel()
	if t_ == null:
		return 0.0
	var all := 0.0
	for it in _things(t_):
		if _is_there(t_, it):
			all += 0.5
		elif on and it == _it:
			var gone := clampf(1.0 - f.cook.place.distance_to(_beside(t_, it)) / 6.0, 0.0, 1.0)
			all += 0.5 * {GO: 0.0, TAKE: 0.10 * minf(1.0, _here / 0.4), BRING: 0.15 + 0.55 * gone, PUT: 0.80, OPEN: 0.85 + 0.14 * _legs_, DOWN: 0.3}[_do]
		elif it.holders:
			all += 0.2
	return minf(all, 0.999) if all < 0.9999 else 1.0


## what one looks at to mean it
func _looked_at(t_: Travel, it: Item) -> bool:
	if it.where == "":
		return it.holders.is_empty() and Travel.off(f, it.global_transform * Vector3(0, 0.1, 0), it.global_transform * Vector3(0, 2.0 if it == t_.poles else 0.6, 0)) < 0.30
	if it == t_.pot:
		return it.where == "cart" and Travel.off(f, it.global_transform * Vector3(0, 0.1, 0), it.global_transform * Vector3(0, 0.6, 0)) < 0.30
	if it.where == "cart":
		return Travel.off(f, it.global_transform * Vector3(0, 0.2, 0), it.global_transform * Vector3(0, 2.1, 0)) < 0.24
	return range(3).any(func(i: int) -> bool:
		var leg := t_.poles.global_transform * t_.poles.leg_now(i)
		return Travel.off(f, leg * Vector3(0, 0.5, 0), leg * Vector3(0, 2.2, 0)) < 0.13)


func _may(t_: Travel) -> bool:
	return not Travel.moving and t_.gait == 0


func fits_place(held: Item, hit: Dictionary) -> bool:
	var t_ := _travel()
	if t_ == null or held or not _may(t_):
		return false
	_it = _choose(t_)
	_do = GO
	return _it != null and super(held, hit)


func begin(it: Item, p: Vector3) -> void:
	_do = GO
	_gone = 9.0
	_step(GO)
	super(it, p)


func starts() -> void:
	_travel().act("means", [packs])
	_it = _choose(_travel())


func _step(to: int) -> void:
	_do = to
	_st = 0.0
	_here = 0.0
	_aimed = false
	_faced = false


var _faced := false              # you have turned to it


## let go too soon: what one carries is set down here
func stops() -> void:
	if _it and f.hand().held == _it:
		_step(DOWN)
		_on_the_ground()


# ------------------------------------------------------------ where you stand

func spot() -> Variant:
	var t_ := _travel()
	if t_ == null or _it == null:
		return null
	return _beside(t_, _it) if _do in [BRING, PUT, OPEN] else _before(t_, _it)


## to take it
func _before(t_: Travel, it: Item) -> Vector2:
	var own := it.global_transform
	if it.where != "":
		return _at_place(t_, it, it.where)
	var mid := flat(own * Vector3(0, (FoldTripod.HANDS[0] + FoldTripod.HANDS[1]) * 0.5 if it == t_.poles else 0.0, 0))
	var way := f.cook.place - mid
	if it == t_.poles:                                       # from the side: it lies there
		var along := flat(own.basis.y).normalized()
		way -= along * way.dot(along)
		return mid + (way.normalized() if way.length() > 0.05 else Vector2.DOWN) * 0.42
	if _side.is_empty() or _side[0] != it or absf(_side[1] - _st) > 0.25 or mid.distance_to(_side[2]) > 0.1:
		_side = [it, _st, mid, _nearest_to(flat(t_.spot()), mid)]
	return _side[3]


var _side := []                  # which thing, when, where it was, and from where one takes it


## From which side it is taken: the one you get to soonest, round the fire and the legs of its tripod if they are between
func _nearest_to(fire: Vector2, thing_: Vector2) -> Vector2:
	var me := f.cook.place
	var best := thing_ + (me - thing_).normalized() * 0.56
	var least := INF
	for i in 12:
		var p := thing_ + Vector2.from_angle(TAU * i / 12.0) * 0.56
		if not _free(p):
			continue
		var far_ := me.distance_to(p)
		if not _clear(me, p):
			var turn := _turns(fire, ROUND, p)
			far_ = absf(turn) * ROUND + absf(p.distance_to(fire) - ROUND) if _open(fire, ROUND, (me - fire).normalized(), turn) else far_ + 20.0
		if far_ < least:
			least = far_
			best = p
	return best


## to put it there
func _beside(t_: Travel, it: Item) -> Vector2:
	return _at_place(t_, it, _place(it))


static func _at_place(t_: Travel, it: Item, where: String) -> Vector2:
	var on_cart := t_.cart.global_basis
	if it == t_.pot:
		return flat(t_.pot_hook().origin - on_cart.x * 0.70) if where == "cart" else flat(t_.spot() + t_.yard().basis.z * 0.78)
	if where == "cart":
		return flat(t_.poles_at("cart") * Vector3(0, (FoldTripod.HANDS[0] + FoldTripod.HANDS[1]) * 0.5, 0) - on_cart.z * 0.56)
	return flat(t_.spot() + t_.yard().basis.z * lerpf(0.62, 0.86, t_.poles.open if t_.poles.where == "stand" else 0.0))


## the cart, and the horse before it
func in_between() -> Array:
	var t_ := _travel()
	var ahead := Travel.HORSE + 1.5 if t_.harnessed() else OpenCart.HALF.x
	var mid := (ahead - OpenCart.HALF.x) * 0.5
	return [t_.cart.global_transform * Transform3D(Basis(), Vector3(mid, 0, 0)), Vector2((ahead + OpenCart.HALF.x) * 0.5, OpenCart.HALF.y)]


## Nobody walks through the fire, and beside the first one a small table stands, too: then you go round the other way
func stands() -> Variant:
	var to: Variant = _where_to()
	if to != null and _do == BRING and _st < SHOULDERS and _swing > 1.2 and f.cook.place.distance_to(_beside(_travel(), _it)) < 2.6:
		return f.cook.place + (to - f.cook.place).limit_length(0.05)      # first the long poles are round and up, then you go: on a short way they would fly past you
	return to


func _where_to() -> Variant:
	var t_ := _travel()
	if t_ == null or not on or spot() == null:
		return null
	var to: Vector2 = super.stands()                         # round the cart, if it is in between
	var fire := flat(t_.spot())
	if _st < _seen_at or to.distance_to(_seen_to) > 0.6:      # (where one stands at the cart moves along a little while one runs)
		_seen_to = to
		_corner = to if _clear(f.cook.place, to) else _by_one_corner(fire, to)
		_turned = _corner == to
	_seen_at = _st
	if _corner.is_finite():
		_turned = _turned or f.cook.place.distance_to(_corner) < 0.08      # from here it is free, even if one brushes along something
		return to if _turned else _corner
	if _clear(f.cook.place, to):
		return to
	for far_: float in [1.05, 1.3, ROUND]:                   # as close to the fire as one gets round it
		if far_ == ROUND or _open(fire, far_, (f.cook.place - fire).normalized(), _turns(fire, far_, to)):
			return _about(fire, far_, to)
	return to


var _corner := Vector2.INF       # where one turns on the way,
var _turned := false             # one has been there,
var _seen_to := Vector2.INF      # to this place
var _seen_at := 0.0


## With one turn on the way: the shortest one. INF: it takes more than that
func _by_one_corner(fire: Vector2, to: Vector2) -> Vector2:
	var me := f.cook.place
	var best := Vector2.INF
	var least := INF
	for far_: float in [0.8, 1.1, 1.5, 2.0]:
		for i in 20:
			var p := fire + Vector2.from_angle(TAU * i / 20.0) * far_
			var long := me.distance_to(p) + p.distance_to(to)
			if long < least and me.distance_to(p) > 0.15 and _free(p) and _roomy(me, p) and _roomy(p, to):
				least = long
				best = p
	return best


## nothing stands in the straight way there, nor right beside it, where one would brush along it and stay behind
func _roomy(a: Vector2, b: Vector2) -> bool:
	var out := (b - a).normalized().orthogonal() * 0.13
	return _clear(a, b) and range(2, 8).all(func(n: int) -> bool: return _free(a.lerp(b, n / 9.0) + out) and _free(a.lerp(b, n / 9.0) - out)) and (_free(a + out) and _free(a - out) or a == f.cook.place)


## nothing stands in the straight way there
func _clear(a: Vector2, b: Vector2) -> bool:
	return range(1, 9).all(func(n: int) -> bool: return _free(a.lerp(b, n / 9.0)))


# ------------------------------------------------------------ what the hands do

func frame(dt: float, drag: Vector2) -> Transform3D:
	_st += dt
	_gone += dt
	var t_ := _travel()
	if _do == DOWN:
		return _sets_down()
	if on:
		if _do in [BRING, PUT] and f.hand().held != _it:       # a friend took it
			_step(GO)
		if _do == GO and _here == 0.0 or _it == null:
			_it = _choose(t_)
		if _it:
			t_.shows(_it, _place(_it))
	return super(dt, drag)


func lost() -> bool:
	return _travel() == null or _do != DOWN and super()


func works(dt: float) -> void:
	var t_ := _travel()
	_here += dt
	if _do == TAKE and not _faced:
		_faced = faces_it()
		_here = 0.0
		return
	match _do:
		GO:
			if _it and _can(t_, _it):
				_step(TAKE)
				_legs_ = t_.poles.open
			elif _it:                                              # the other thing has to go first: maybe nobody does it
				_here = 0.0
		TAKE:
			if not _it.holders.is_empty():
				_step(GO)
			elif _it == t_.poles and t_.poles.where == "stand":
				if _here > 0.18:                                    # first the hands are at the legs, then these move
					_legs_ = maxf(0.0, _legs_ - dt / FOLDS)
					if tell(dt, dt, _legs_ * FOLDS) > 0.0 or _legs_ <= 0.0 and t_.poles.spread > 0.0:
						t_.act("open", [_legs_])
				if _legs_ <= 0.0 and t_.poles.open < 0.02:      # its poles are in the hands already
					_takes_it()
			elif _here > 0.14 and _hands_there() or _here > 1.2:
				_takes_it()
		BRING:
			var to := _over(t_)
			if _here > 0.05 and _it.global_position.distance_to(to.origin) < 0.06 and _it.global_basis.y.dot(to.basis.y) > 0.99 or _here > 0.8:
				_do = PUT
				_st = 0.0
		OPEN:
			if _here > 0.12:
				_legs_ = minf(1.0, _legs_ + dt / FOLDS)
				if tell(dt, dt, (1.0 - _legs_) * FOLDS) > 0.0 or _legs_ >= 1.0:
					t_.act("open", [_legs_])
				if _legs_ >= 1.0:
					Sfx.buzz(45)
					_lets_go_of(Vector3.ZERO)
					_step(GO)


var _swing := 0.0                # how far it still goes through the air, turning counted in
var _far := INF                  # how far you still are from where you stand for it


func _hands_there() -> bool:
	return [f.hand(), f.other()].all(func(h: Hand) -> bool: return h.shown.origin.distance_to((_it.global_transform * _grip(h)).origin) < 0.05)


func _takes_it() -> void:
	var k := f.cook.kitchen
	var at_ := _it.global_transform
	for h: Hand in [f.hand(), f.other()]:
		var g := _grip(h)
		h.push = 0.0
		h.aim = at_ * g
		k.grab(h, _it, g)
	if f.hand().held == _it:
		if _it is FoldTripod:
			Sfx.play("wood", at_ * Vector3(0, 1.0, 0), 0.8)
		_step(BRING)
	else:
		_step(GO)


func _grip(h: Hand) -> Transform3D:
	if _it is Hung:
		return (_it as Hung).under(h.side)
	var at_ := _it.global_transform
	return (_it as FoldTripod).easy_grip(h.side, Vector3.ZERO, at_.basis.inverse() * f._arm(at_ * Vector3(0, 1.0, 0), h.side))


## while both have it. Near its place it already goes there out of the arms, so nothing stops in between
func thing(dt: float) -> Transform3D:
	var t_ := _travel()
	if _do == PUT:
		if _st > 0.08 and _it.global_position.distance_to(_goal.origin) < 0.03 or _st > 0.30:
			_let_go(t_)
			return f.hand().aim
		return _goal
	if _st == 0.0:                                           # just taken: from here it goes on
		_far = INF
		return _it.global_transform
	var to := carried(f.cook, _it) if _it is FoldTripod else carried_low(f.cook, _it)
	var far_ := f.cook.place.distance_to(_beside(t_, _it))
	if _do == BRING and far_ < NEAR and _far >= NEAR:
		f._r.there_by(ARRIVES)
	_far = far_
	if _do == BRING and far_ < NEAR:                         # over the fire: the nearer you are the further out, for arms only reach so far
		to = _over(t_) if packs else to.interpolate_with(_over(t_), smoothstep(NEAR, 0.16, far_))
	return _swings(to)


func _swings(to: Transform3D) -> Transform3D:
	_swing = _it.global_transform.translated_local(_it.shapes_middle()).origin.distance_to(to * _it.shapes_middle()) + 0.5 * _it.global_basis.get_rotation_quaternion().angle_to(to.basis.get_rotation_quaternion())
	return to


## A full pot hangs low before you, however far you look down: one still sees where one goes
static func carried_low(c: Cook, it: Item) -> Transform3D:
	var see := c.facing()
	var yaw := atan2(see.z.x, see.z.z) + (0.0 if it.global_basis.x.dot(see.x) >= 0.0 else PI)
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(c.place.x, c.head.y - 0.70 - Hung.BAIL, c.place.y) - see.z * 0.50)


## A thing as long as that goes over the shoulder, its feet low before you
static func carried(c: Cook, it: FoldTripod) -> Transform3D:
	var s := 1.0 if c.hands[0].use.origin.y >= c.hands[1].use.origin.y else -1.0      # over the shoulder of the hand that is nearer to its top
	var see := c.facing()
	var y := Vector3(0.42 * s, 0.55, 0.72).normalized()
	var x := Vector3(s, 0, 0)
	x = (x - y * x.dot(y)).normalized()
	var b := see * Basis(x, y, x.cross(y))
	return Transform3D(b, c.head + see * Vector3(0.05 * s, -0.50, -0.46) - b * Vector3(0, (FoldTripod.HANDS[0] + FoldTripod.HANDS[1]) * 0.5, 0))


## Where it goes first: a little above its place, or from under the board. And with that where its place is, `_goal`: the same end stays at the same hand
func _over(t_: Travel) -> Transform3D:
	var where := _place(_it)
	if not _aimed:
		_aimed = true
		_turn = 0.0
		if _it == t_.poles:
			if where == "cart":
				_turn = 0.0 if _it.global_basis.y.dot(t_.cart.global_basis.x) <= 0.0 else PI
				t_.poles.turn = _turn
			_goal = t_.poles_at(where)
		else:
			var way := t_.cart.global_basis.x if where == "cart" else -t_.yard().basis.z
			var yaw := atan2(-way.x, -way.z) + (0.0 if _it.global_basis.x.dot(f.cook.facing().x) >= 0.0 else PI)
			_turn = yaw if where == "chain" else wrapf(yaw - t_.pot_hook().basis.get_euler().y, -PI, PI)
			_goal = t_.pot_at(where, _turn)
	var out := _goal
	match [_it.kind, where]:
		["cauldron", "chain"]:
			out.origin += Vector3.UP * 0.07
		["cauldron", "cart"]:                                 # over the point of the hook, from behind
			out.origin += -t_.cart.global_basis.x * 0.10 + Vector3.UP * 0.035
		["travel_poles", "cart"]:
			out.origin += Vector3.UP * 0.17 - t_.cart.global_basis.z * 0.03
		_:
			out.origin += Vector3.UP * 0.05
	return out


func _let_go(t_: Travel) -> void:
	var where := _place(_it)
	_releases()
	var out := Vector3.ZERO
	if where == "cart" and _it == t_.pot:                     # under the cart's back board there is no room above the handle: there the hands come out towards you
		out = -t_.cart.global_basis.x + Vector3.UP * 0.12
	_lets_go_of(out)
	t_.act("lay", [_it.id, where, _turn, flat(t_.spot())])
	Sfx.buzz(30)
	_legs_ = 0.0
	_step(OPEN if where == "stand" else GO)


func _releases() -> void:
	_it.follow(0.0)
	f._bare = true                                           # from here on it is work for empty hands
	for h: Hand in [f.other(), f.hand()]:
		h.aim = h.shown                                         # as one sees it: on its way there it may have taken another hold
		if h.held == _it:
			f.cook.kitchen.release(h)
	var inv := f.cook.global_frame().affine_inverse()
	f._r.set_to(inv * f.hand().aim)                          # both go on from where they are, not from where the thing is
	f._l.set_to(inv * f.other().aim)


func _lets_go_of(out: Vector3) -> void:
	_gone = 0.0
	_way = out.normalized()
	for h: Hand in [f.hand(), f.other()]:
		_was[h.number] = h.aim
		_from[h.number] = f.cook.global_frame().affine_inverse() * h.aim


var _from := [Transform3D(), Transform3D()]      # the same, seen from the cook


## An open hand goes straight back from what it held, a hand's breadth, before it hangs down again. Or one saw it turn over on the spot
static func lets_go(h: Hand, from: Transform3D, secs: float, out := Vector3.ZERO) -> Transform3D:
	h.push = 0.0
	h.mood = "busy"
	return Transform3D(from.basis, from.origin + (out if out else from.basis.y.normalized()) * 0.11 * smoothstep(0.0, 0.26, secs))


func holds(h: Hand) -> Variant:
	var t_ := _travel()
	if _do == OPEN or _do == TAKE and _it == t_.poles and t_.poles.where == "stand":
		var p := on_leg(t_.poles, f.cook, h.side)
		return h.clasp(p[0], p[1], 0.05)
	if _do == TAKE and not _faced:
		return null
	if _do == TAKE:
		h.push = 0.0
		h.mood = "reach"
		h.reach_to = _it
		h.near = smoothstep(0.0, 0.18, _here)
		return _it.global_transform * _grip(h)
	h.reach_to = null
	return null


func _hand(h: Hand) -> Transform3D:
	if on and _gone < 0.22 and _do == GO:                      # first it stays where the thing is, then it goes along with you
		var from: Transform3D = _was[h.number]
		return lets_go(h, from.interpolate_with(f.cook.global_frame() * (_from[h.number] as Transform3D), smoothstep(0.02, 0.15, _gone)), _gone, _way)
	return super(h)


## Where a hand has the leg that stands on its side: [place, along it]
static func on_leg(it: FoldTripod, c: Cook, side: float) -> Array:
	var g := it.global_transform
	var best := 0
	var most := -INF
	for i in 3:
		var a := deg_to_rad(Tripod.TURN[i])
		var much := (g.basis * Vector3(sin(a), 0, -cos(a))).dot(c.facing().x) * side
		if much > most:
			most = much
			best = i
	var leg := g * it.leg_now(best)
	return [leg * Vector3(0, ON_LEG, 0), leg.basis.y]


func pace() -> float:
	if f.hand().held and _do == BRING and _st == 0.0:
		return 0.0
	if f.hand().held:
		if _do != BRING:
			return {PUT: 0.14, DOWN: 0.24}.get(_do, 0.3)
		return maxf(0.30, minf(_swing * 0.55, INF if _far > NEAR else ARRIVES * 0.7))      # a long swing takes its time. But not where you stop: it would go on without you
	if _do == OPEN or _do == TAKE and _faced:
		return calm(lerpf(0.18, 0.04 if _do == TAKE else 0.012, smoothstep(0.04, 0.26, _here)))
	return calm(0.20, 0.26)                                  # they only come along with you


# ------------------------------------------------------------ set down on the way

func _on_the_ground() -> void:
	var c := f.cook
	var see := c.facing()
	var t_ := _travel()
	if _it == t_.pot:
		var p := c.place + Vector2(-see.z.x, -see.z.z) * 0.56
		_goal = Transform3D(_it.global_basis.orthonormalized(), Vector3(p.x, Clearing.high(p) + 0.012, p.y))
		return
	var mid := c.place + Vector2(-see.z.x, -see.z.z) * 0.50
	var s := 1.0 if _it.global_basis.y.dot(see.x) >= 0.0 else -1.0
	var a := flat(see.x * s).normalized()
	var feet := mid - a * 0.96
	var head := mid + a * 1.44
	var p := Vector3(feet.x, Clearing.high(feet) + 0.11, feet.y)
	var y := (Vector3(head.x, Clearing.high(head) + 0.11, head.y) - p).normalized()
	var z := y.cross(Vector3.UP).normalized()
	_goal = Transform3D(Basis(y.cross(z), y, z), p)


func _sets_down() -> Transform3D:
	if f.hand().held == _it and (_st > 0.12 and _it.global_position.distance_to(_goal.origin) < 0.03 or _st > 0.75):
		_drop()
	if f.hand().held == _it:
		return _goal
	_do = GO
	on = false
	over = 0.0
	return _hand(f.hand())


func _drop() -> void:
	_releases()
	_lets_go_of(Vector3.ZERO)
	_it.laid = true
	f.cook.kitchen.knock(_it, "wood" if _it is FoldTripod else "bail", 0.6)


func busy() -> bool:
	return _do == DOWN or super()


## called away in the middle of it: it falls where it is
func forget() -> void:
	super()
	if _it and is_instance_valid(_it) and f.hand().held == _it:
		_drop()
	_do = GO
	for h: Hand in [f.hand(), f.other()]:
		h.reach_to = null


# ------------------------------------------------------------ where you look

## where it is taken from, or where it goes
func _here_or_there() -> String:
	return _it.where if _do in [GO, TAKE] else _place(_it)


func eyes() -> Vector3:
	var t_ := _travel()
	if t_ == null or _it == null:
		return f.cook.head - f.cook.gaze().z
	if _it == t_.poles and _here_or_there() == "stand":
		return t_.spot() + Vector3.UP * 1.30
	if _do in [GO, TAKE]:
		return _it.global_transform * _it.shapes_middle()
	return (_goal if _aimed else t_.pot_at(_place(_it)) if _it == t_.pot else t_.poles_at("cart")) * _it.shapes_middle()


func eyes_near() -> float:
	return {"": 0.60, "cart": 0.68}.get(_here_or_there(), 0.72) if _it else 1.0


func eyes_low() -> float:
	return 0.0 if _it == null else 0.45 if _here_or_there() == "" else 0.22 if _it is Hung and _here_or_there() == "cart" else 0.0


## (it is set down where you are. And your eyes stay with the hands until these have let go, or you would drag them round with you)
func looks() -> Vector3:
	if _do == GO and _gone < 0.13 and on:
		return _seen
	_seen = _goal * _it.shapes_middle() if _do == DOWN else super()
	return _seen


var _seen := Vector3.ZERO


func near() -> float:
	return 0.60 if _do == DOWN else super()


func low() -> float:
	return 0.45 if _do == DOWN else super()
