extends RoadJob
## The food cart is moved by hand: the first cart has driven out a little and stands, and you bring the food cart to right behind it, by its rope over your shoulder,
## and lay the rope over the hook. At home again it goes the other way: off the hook, and to where it is a kitchen. Where it has to be pushed back you have its two
## shafts. Let go and it stops; hold again and you go on. See travel/roll_kitchen.gd and travel/train.gd

enum { UNHOOK, STEP_IN, ROLL, ASIDE, LAY }

const HANDS := Vector3(2.29, 0.925, 0.31)      # on the ends of the two shafts, from the food cart
const BESIDE := Vector2(-0.38, 0.70)           # and there you stand to lay the rope over the hook, seen from that
const FAR := 2.4                 # so far ahead one looks
const LONG := 0.34               # seconds until the rope is off its hook
const LAYS := 0.55               # and until it is on it

var _do := STEP_IN
var _here := 0.0
var _side := 1.0
var _asked := false
var _done := false
var _way := 1                    # 1 to the hook, -1 home


func _roll() -> RollKitchen:
	var t_ := _travel()
	return t_.train.roll if t_ and t_.train.two() else null


func word() -> String:
	return "Bring the kitchen cart" if _way > 0 else "Bring the kitchen home"


func far() -> float:
	return 16.0


## To the hook for the road, home for the camp: RollKitchen.goal() says which
func allowed() -> bool:
	return not on or _done or _travel() != null and _travel().packing == (_way > 0)


func part() -> float:
	var r := _roll()
	if r == null:
		return 1.0 if _done and on else 0.0
	if _done and (on or (r.train().hooked if _way > 0 else not r.on)):
		return 1.0
	_done = false                                             # that was another time
	if not r.on:
		return 0.04 * minf(1.0, _here / LONG) if on else 0.0
	return 0.05 + r.part() * (0.80 if _way > 0 else 0.94) + (0.14 * minf(1.0, _here / LAYS) if on and _do == LAY else 0.0)


func why_not() -> String:
	var r := _roll()
	if r == null or on or _done or not r.none or r.fits():
		return ""
	return "Drive out a little further first" if _way > 0 and r.t.s < Travel.START + 7.0 else "There is no way in from here" if _way < 0 else "Drive a little nearer first" if r.there().origin.distance_to(r.here().origin) > 14.0 else "There is no room behind the cart here"


func means(hit: Dictionary) -> bool:
	var r := _roll()
	if r == null or Travel.moving or r.t.seats.values().has(0) or r.who not in [0, f.cook.peer] or r.goal() == 0 or not (r.none or r.plan or r.fits()):
		return false
	_way = r.goal()
	var at := r.here()
	var meant: bool = not hit.is_empty() and hit.collider.has_meta("kitchen_cart")
	for z: float in [-1.0, 1.0]:
		meant = meant or off(at * Vector3(1.5, 0.75, 0.30 * z), at * Vector3(Train.TIP.x, Train.TIP.y, Train.TIP.z * z)) < 0.20
	if r.train().hooked:
		meant = meant or off(at * Vector3(Train.TIP.x, Train.TIP.y, 0), r.t.cart.global_transform * Train.HOOK) < 0.25
	else:
		meant = meant or Travel.off(f, at * Vector3(-1.4, 0.7, 0), at * Vector3(1.6, 0.7, 0), 15.0) < 0.55      # (one sees from far away what is still missing)
	var b := r.there()                                       # and its outline
	return meant or Travel.off(f, b * Vector3(-1.4, 0.8, 0), b * Vector3(1.4, 0.8, 0), 20.0) < 0.70


# ------------------------------------------------------------ what is done

func starts() -> void:
	var r := _roll()
	_here = 0.0
	_asked = false
	_done = false
	_do = UNHOOK if r.train().hooked else ASIDE if r.arrived() else STEP_IN
	var hook := r.t.cart.global_transform * Train.HOOK
	_side = 1.0
	if _do != STEP_IN:                                         # at the side where you are, if there is room
		_side = signf((r.here().affine_inverse() * Vector3(f.cook.place.x, hook.y, f.cook.place.y)).z)
		_side = 1.0 if _side == 0.0 else _side
		if not _free(_beside()):
			_side = -_side


func stops() -> void:
	var r := _roll()
	if r == null:
		return
	if r.on and r.who == f.cook.peer:
		r.act("rolled", [r.l])
	if r.train().rope_of == f.cook.peer and not r.train().hooked:
		r.train().act("rope", [false])


func _step(to: int) -> void:
	_do = to
	_here = 0.0


func works(dt: float) -> void:
	var r := _roll()
	var tr := r.train()
	_here += dt
	match _do:
		UNHOOK:
			if not faces_it() or not has_it() and _here < 0.8:
				_here = minf(_here, 0.02)
			elif _here > LONG and r.plan:
				r.act("let_out", r.plan.tell())
				tr.act("rope", [true])
				Sfx.buzz(40)
				_step(STEP_IN)
		STEP_IN:
			if not r.fits():
				if r.plan and not _asked:
					_asked = true
					r.act("let_out", r.plan.tell())
				elif _here > 1.5:                                   # the host says no, or it isn't there yet
					_asked = false
					_here = 0.0
			elif r.who == 0 and faces_it() and _here > 0.05:
				r.act("take", [true])
			elif r.who == f.cook.peer and _here > 0.15 and has_it(0.09):
				_step(ROLL)
		ROLL:
			if r.on and r.who == f.cook.peer:
				var pulls := r.path.way(r.l + 0.02) > 0.0
				if pulls != (tr.rope_of == f.cook.peer) and tr.rope_of in [0, f.cook.peer]:      # the rope pulls, but it can't push
					tr.act("rope", [pulls])
					_here = 0.0
				if _here > 0.10 and has_it(0.10) or _here > 0.45:
					r.pull(f.cook.place.distance_to(spot()))
				if r.arrived():
					Sfx.buzz(50)
					var ends_here := r.homeward()
					_done = ends_here
					r.act("rolled", [r.path.long()])
					if not ends_here:
						if tr.rope_of == 0:
							tr.act("rope", [true])
						if not _free(_beside()):
							_side = -_side
						_step(ASIDE)
			elif _here > 0.6:
				_step(STEP_IN)
		ASIDE:
			if tr.rope_of == 0:
				tr.act("rope", [true])
			if faces_it():
				_step(LAY)
		LAY:
			if _here > LAYS:
				_done = true
				tr.act("hook", [])


# ------------------------------------------------------------ places and hands

func _beside(side := _side) -> Vector2:
	var r := _roll()
	var hook := r.here().affine_inverse() * (r.t.cart.global_transform * Train.HOOK)
	return flat(r.here() * Vector3(hook.x + BESIDE.x, 0, hook.z + BESIDE.y * side))


func spot() -> Variant:
	var r := _roll()
	if r == null:
		return null
	if on and _do in [UNHOOK, ASIDE, LAY]:
		return _beside()
	if not on and r.train().hooked:
		return _beside(1.0)
	var at := r.here()
	var lead := r.v * r.path.way(r.l) * 0.05 if r.on and r.path else 0.0      # (you go with it, not after it)
	return flat(at * Vector3(RollKitchen.MAN + lead, 0, 0))


## To the hook one goes beside both carts and the horses, an arm away from them: nobody gets through between the two. From the other side it goes round behind
func stands() -> Variant:
	if not on or _do != UNHOOK:
		return super()
	var at := _roll().here()
	var inv := at.affine_inverse()
	var me := inv * Vector3(f.cook.place.x, at.origin.y, f.cook.place.y)
	var to := _beside()
	var goal := inv * Vector3(to.x, at.origin.y, to.y)
	var mine := 1.0 if me.z > 0.0 else -1.0
	if absf(me.z) < 1.25 and me.x > goal.x + 0.9:            # out from beside the first cart
		return flat(at * Vector3(me.x, 0, 1.60 * mine))
	if mine != _side:
		return flat(at * Vector3(-2.80, 0, 1.60 * (mine if me.x > -2.35 else _side)))
	return flat(at * Vector3(goal.x, 0, 1.45 * _side)) if me.x > goal.x + 0.6 else super()


## round the food cart with its roof down
func in_between() -> Array:
	var r := _roll()
	return [r.here(), Vector2(2.10, Train.STRAW - 0.10)] if r and _do in [UNHOOK, STEP_IN] else []


## the rope over the right shoulder, both hands before the chest, where you see them
func _pulls(h: Hand, r: RollKitchen) -> Transform3D:
	var see := f.cook.facing()
	var tug := 0.028 * sin(r.l * TAU / 0.95)                     # and they pull with every step
	var p := f.cook.head + see * (Vector3(0.21, -0.29 + tug, -0.40 + tug) if h.side > 0.0 else Vector3(0.06, -0.37 + tug, -0.50 + tug))
	return h.clasp(p, (see * Vector3(-0.45, -0.60, -0.55)).normalized(), 0.014)


func holds(h: Hand) -> Variant:
	var r := _roll()
	if r == null:
		return null
	var tr := r.train()
	if f.cook.place.distance_to(spot()) > 0.8:               # on your way there you have it before you already
		return _pulls(h, r) if tr.rope_of == f.cook.peer else null
	var at := r.here()
	var along := at.basis.x.normalized()
	if _do == UNHOOK or _do == LAY or _do == ASIDE and faces_it():
		var pin := r.t.cart.global_transform * Train.HOOK
		var e := smoothstep(0.0, 0.55, _here / LAYS) if _do == LAY else 0.0
		var up := lerpf(0.05, 0.14, smoothstep(0.02, LONG, _here)) if _do == UNHOOK else lerpf(0.14, 0.03, smoothstep(0.5, 1.0, _here / LAYS))
		var near_ := Vector3(-0.09 if (h.side > 0.0) != (_side > 0.0) else 0.0, up, 0.03 * _side)      # one hand before the pin, one behind it
		var p := pin + at.basis * near_
		if _do != UNHOOK:
			p = p.lerp(f.cook.head + (p - f.cook.head) * Vector3(1, 0, 1) * 0.45 + Vector3.DOWN * 0.42, 1.0 - e)
		return h.clasp(p, at.basis.z.normalized(), 0.012)
	if tr.rope_of == f.cook.peer:
		return _pulls(h, r)
	if not faces_it():
		return null
	return h.clasp(at * (HANDS * Vector3(1, 1, h.side)), along, 0.026)


func pace() -> float:
	if _do == ROLL:
		return lerpf(0.16, 0.035, smoothstep(0.0, 0.30, _here))
	return calm(lerpf(0.20, 0.05, smoothstep(0.0, 0.25, _here)))


func eyes() -> Vector3:
	var r := _roll()
	if r == null:
		return super()
	if _do in [UNHOOK, ASIDE, LAY]:
		return r.t.cart.global_transform * Train.HOOK
	var ahead := flat(r.here().basis.x).normalized() * FAR
	return Vector3(f.cook.place.x + ahead.x, r.here().origin.y + 0.86, f.cook.place.y + ahead.y)


func eyes_near() -> float:
	return 0.80 if _do in [UNHOOK, ASIDE, LAY] else upright()      # (you stand upright)


func on_the_way() -> bool:
	return _do in [UNHOOK, STEP_IN] and super()
