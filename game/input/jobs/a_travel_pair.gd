extends RoadJob
## Two horses are made ready in one go: you push the two shafts together, now they are one pole, and the horses step back beside it. You take up the bar behind each
## of them and hook it to the cart, throw its rein back to the bench, tie the two together from the front, and hang the end of the pole into that rope. Nobody runs
## round for it more than they have to, and a friend who does it too takes what is still left. See travel/train.gd. One horse: a_travel_harness.gd

enum { POLE, LEFT, FRONT, RIGHT }                              # the four pieces, see Train.piece
enum { GO, JOIN, DRAW, HOOKED, COIL, SWING, THROW, TAKE, BRING, BEND, LIFT }

const ON := 3.02                 # where the hands have the two shafts, from their hinge,
const STANDS := 3.74             # and you
const SIDE := 0.80               # so far from a bar you kneel
const AT_POLE := 2.93            # where a hand has the pole when it goes up
const BEFORE := 0.90             # so far before the rings on the collars you stand, between the two heads
const TURN := 4.75               # round their heads one goes here, from the hinge

var _what := -1                  # which piece you are at, -1: none
var _do := GO
var _here := 0.0
var _far := 0.0
var _last := -1


func _train() -> Train:
	var t_ := _travel()
	return t_.train if t_ and t_.train.two() and t_.home() and t_.train.couple else null


func word() -> String:
	return "Harness the horses" if _comes() else "Call the horses"


## they are there, or on their way
func _comes() -> bool:
	var r := _train()
	return r == null or r.t.wanted or r.t.harnessed()


func knocks() -> int:
	return 4


func far() -> float:
	return 10.0


func part() -> float:
	var r := _train()
	return 0.0 if r == null else (r.piece(0) + r.piece(1) + r.piece(2) + r.piece(3)) * 0.25


func why_not() -> String:
	var r := _train()
	if r == null or not _comes():
		return ""
	if r.cart().high > 0.0:
		return "Let the roof down first"
	return "" if r._here and r.t.harnessed() else "The horses are still coming"


func means(hit: Dictionary) -> bool:
	var r := _train()
	if r == null or Travel.moving or r.t.rolls.on:
		return false
	var t_ := r.t
	for h: Horse in [t_.horse, r.horse()]:
		if hit and hit.collider is Node and (h.is_ancestor_of(hit.collider) or hit.collider == h):
			return true
	for z: float in [-1.0, 1.0]:
		if off(_shaft(z, 0.3), _shaft(z, 3.0)) < 0.24:
			return true
	for n in 2:
		var bar := r.traces[n].bar_at(r.bars[n])
		if off(bar * Vector3(-Traces.HALF, 0, 0), bar * Vector3(Traces.HALF, 0, 0)) < 0.20:
			return true
	return false


# ------------------------------------------------------------ places

func _bed() -> Transform3D:
	return _travel().cart.global_transform


func _shaft(side: float, x: float) -> Vector3:
	return _travel().cart.on_shaft(x, side)


## which horse, of the two pieces at the sides
func _n() -> int:
	return 1 if _what == RIGHT else 0


func _out() -> float:
	return _train().traces[_n()].outer()


## where you stand for this piece, seen from the cart
func _place(what: int, collar := false) -> Vector2:
	var r := _train()
	if what == POLE:
		return Vector2(OpenCart.HALF.x + STANDS, 0)
	if what == FRONT:
		return Vector2(Travel.HORSE - Harness.RING.z + BEFORE, 0)
	var n := 1 if what == RIGHT else 0
	var z := r.side(n, 2)
	if collar:
		return Vector2(Travel.HORSE - Harness.COIL.z, z + signf(z) * (Harness.COIL.x + 0.62))
	return Vector2(OpenCart.HALF.x + 0.46, z + signf(z) * SIDE)


func _me() -> Vector2:
	var p := _bed().affine_inverse() * Vector3(f.cook.place.x, _bed().origin.y, f.cook.place.y)
	return Vector2(p.x, p.z)


func _out_there(p: Vector2) -> Vector2:
	return flat(_bed() * Vector3(p.x, 0, p.y))


func spot() -> Variant:
	if _train() == null:
		return null
	if not on or _what < 0:
		return f.cook.place if on else _out_there(_place(POLE))
	return _out_there(_place(_what, _do in [COIL, SWING, THROW]))


func stands() -> Variant:
	return past_kitchen(_next_to())


## Round the carts and the horses, never between a horse and what it pulls
func _next_to() -> Variant:
	if not on or _what < 0:
		return null
	var to := _place(_what, _do in [COIL, SWING, THROW])
	var me := _me()
	var r := _train()
	if _what == POLE:
		return _round(_bed() * Transform3D(Basis(), Vector3(1.45, 0, 0)), Vector2(1.45 + OpenCart.HALF.x, 0.62), _out_there(to))
	if r.pole >= 1.0 and me.x < OpenCart.HALF.x + STANDS + 0.4 and me.x > OpenCart.HALF.x + 2.4 and absf(me.y) < 1.15 and t < 90.0 and not (r.second_ready() and r.t.ready_for_it()):      # out from before the pole: to the side first, they want to step back in there
		return _out_there(Vector2(OpenCart.HALF.x + STANDS - 0.15, 1.35 * (signf(to.y) if to.y else 1.0)))
	var heads := OpenCart.HALF.x + TURN
	if _what == FRONT:
		if absf(me.y) > 0.30 and me.x < heads - 0.25:            # round its head, and then in between the two
			return _out_there(Vector2(heads, 1.30 * signf(me.y)) if absf(me.y) < 1.15 or me.x > heads - 1.6 else Vector2(heads - 1.2, 1.36 * signf(me.y)))
		return _out_there(to if absf(me.y) < 0.30 else Vector2(heads, 0))
	if absf(me.y) < 1.0 or me.y * to.y < 0.0:                 # from between them, or from the other side
		if absf(me.y) < 0.35 and me.x < heads - 0.35:
			return _out_there(Vector2(heads, 0))
		if me.x > heads - 0.9:
			return _out_there(Vector2(heads, 1.36 * signf(to.y)) if me.y * signf(to.y) < 1.05 else to)
		if me.x > OpenCart.HALF.x:
			return _out_there(Vector2(heads, 1.36 * signf(me.y)))
		return _round(_bed(), Vector2(OpenCart.HALF.x + 0.5, OpenCart.HALF.y + 0.3), _out_there(to))
	return _out_there(to)


# ------------------------------------------------------------ what is done

func starts() -> void:
	_last = -1
	if not _comes():
		_travel().act("means", [true])
		Sfx.play("snort", _travel().horse.global_position + Vector3.UP * 1.4, 0.7)
		return
	_choose()


func stops() -> void:
	var r := _train()
	if r == null:
		return
	if r.t.coil_of == f.cook.peer and not r.t.reins:            # called away: it hangs there again
		r.t.act("coil", [false])
	if r.coil_of == f.cook.peer and not r.reins:
		r.act("coil", [false])
	if r.strap_of == f.cook.peer and not r.strap:
		r.act("take_strap", [false])
	if r.at_work.has(f.cook.peer):
		r.act("claim", [-1])
	_what = -1


## What is still to be done, isn't somebody else's, and is nearest from here
func _choose() -> void:
	var r := _train()
	var best := -1
	var least := INF
	for what: int in [POLE, LEFT, FRONT, RIGHT]:
		if r.piece(what) >= 1.0 or r.at_work.keys().any(func(who: int) -> bool: return who != f.cook.peer and r.at_work[who] == what):
			continue
		if what == POLE:
			best = what
			break
		if r.pole < 1.0:                                       # a friend is at it
			continue
		var cost := _me().distance_to(_place(what))
		if what == FRONT and _last < LEFT:                     # they have to step back first, and not onto your feet
			cost += 9.0
		elif what != FRONT and _me().y * _place(what).y < 0.0:
			cost += 3.0
		if cost < least:
			least = cost
			best = what
	if best != _what:
		_what = best
		r.act("claim", [best])
	_step(GO)


func _step(to: int) -> void:
	_do = to
	_here = 0.0
	_far = 0.0


## You are still running there while it is already clear what comes: only here everything goes on from one thing to the next
func works(dt: float) -> void:
	var r := _train()
	_here += dt
	if _what < 0:
		_choose()
		return
	for who: int in r.at_work:                                # two at the same piece: the one who was here longer stays
		if who < f.cook.peer and r.at_work[who] == _what and _do == GO:
			_choose()
			return
	if _do == GO and r.piece(_what) >= 1.0:
		_last = _what
		_choose()
		return
	match _what:
		POLE:
			_pole(r, dt)
		FRONT:
			_front(r, dt)
		_:
			_side(r, dt)


func _pole(r: Train, dt: float) -> void:
	if _do == GO:
		if faces_it() and has_it(0.10) and _here > 0.05:
			_step(JOIN)
			_far = r.pole
	else:
		_far = minf(1.0, _far + dt * 2.1 * lerpf(0.7, 1.3, sin(PI * _far)))
		if tell(dt, dt, 1.0 - _far) > 0.0 or _far >= 1.0 and r.pole < 1.0:
			r.act("join", [_far])
		if _far >= 1.0 and r.t.harness._joined > 0.985:
			Sfx.buzz(40)
			_last = POLE
			_choose()


func _side(r: Train, dt: float) -> void:
	var n := _n()
	var own: Acts = r if n else r.t                             # the first horse's reins are Travel's
	var thrown: bool = r.reins if n else r.t.reins
	match _do:
		GO:
			if r.fast(n) or not thrown and _last == FRONT:         # from the front you come by its collar first
				_step(COIL)
			elif r.in_place(n, Train.NEARLY) and faces_it() and has_it(0.10):
				_step(DRAW)
		DRAW:
			_far = minf(1.0, _far + dt * 2.3 * lerpf(0.7, 1.3, sin(PI * _far)))
			if tell(dt, dt, 1.0 - _far) > 0.0 or _far >= 1.0 and r.bars[n] < 1.0:
				r.act("draw", [n, _far])
			if _far >= 1.0 and r.traces[n].drawn > 0.985 and r.in_place(n):
				r.act("tie", [n])
				Sfx.buzz(40)
				_step(HOOKED)
		HOOKED:
			if _here > 0.14:
				_next(r, n)
		COIL:
			if thrown:
				_next(r, n)
			elif faces_it() and _here > 0.10 and has_it(0.12):
				own.act("coil", [true])
				_step(SWING)
		SWING:
			if _here > 0.32:
				own.act("reins", [true])
				Sfx.buzz(35)
				_step(THROW)
		THROW:
			if _here > 0.12:
				_next(r, n)


## the other half of this side, or on to the next piece
func _next(r: Train, n: int) -> void:
	_last = _what
	if not r.fast(n):
		_step(GO)
	elif r.piece(_what) < 1.0:
		_step(COIL)
	else:
		_choose()


func _front(r: Train, dt: float) -> void:
	match _do:
		GO:
			if r.strap:
				_step(BEND)
			elif r.side_by_side() and faces_it() and has_it(0.12):
				r.act("take_strap", [true])
				_step(BRING)
		BRING:
			_far = minf(1.0, _far + dt * 3.2 * lerpf(0.7, 1.3, sin(PI * _far)))
			if _far >= 1.0 and has_it(0.10):
				r.act("strap", [])
				Sfx.buzz(30)
				_step(BEND)
		BEND:                                                    # one hand down to the end of the pole, the other to the bow of the rope
			if _here > 0.12 and has_it(0.12):
				_step(LIFT)
		LIFT:
			_far = minf(1.0, _far + dt * 2.0 * lerpf(0.7, 1.3, sin(PI * _far)))
			if tell(dt, dt, 1.0 - _far) > 0.0:
				r.act("hang", [minf(_far, 0.995)])
			if _far >= 1.0 and r.t.harness.up > 0.95:
				r.act("hang", [1.0])
				Sfx.buzz(40)
				_last = FRONT
				_choose()


# ------------------------------------------------------------ the hands

func holds(h: Hand) -> Variant:
	var r := _train()
	if r == null or _what < 0 or f.cook.place.distance_to(spot()) > 0.75 or _do != SWING and not faces_it():
		return null
	var ahead := _bed().basis.x.normalized()
	var right := _bed().basis.z.normalized()
	match _what:
		POLE:                                                  # each hand has the shaft of its own side, for whoever looks at the cart
			return h.clasp(_shaft(-h.side, ON), ahead, 0.026)
		FRONT:
			if _do in [BEND, LIFT]:
				return h.clasp(r.couple.shafts() * Vector3(AT_POLE, 0.050, 0), ahead, 0.040) if h == f.hand() else h.clasp(r.couple.bow() + ahead * 0.012, right, 0.014)
			if h != f.hand():
				return null
			var from := r.couple.ring(1) + Vector3.DOWN * 0.035
			var p := from.lerp(r.couple.ring(0) + Vector3.DOWN * 0.03, _far) + ahead * 0.11 * sin(PI * _far) if _do == BRING else r.couple.end()
			return h.clasp(p, Vector3.UP.lerp(right, 0.5 * sin(PI * _far)).normalized(), 0.014)
	var n := _n()
	if _do in [GO, DRAW, HOOKED] and not r.fast(n) or _do == HOOKED:      # one hand behind the other, as the bar lies away from you
		if not r.in_place(n, Train.NEARLY):
			return null
		var behind: bool = f.cook.facing().x.dot(-ahead) * h.side > 0.0
		return h.clasp(r.traces[n].grip((0.09 if behind else 0.24) * _out()), r.traces[n].along(), 0.024)
	if h != f.hand():
		return null
	h.mood = "steady"
	match _do:
		COIL:
			return h.clasp(r.t.harness.on_collar(r.t.harness.hangs(0.09, n), n), ahead, 0.035)
		SWING:                                                   # up and to you, and away from the cart: that is how one takes a run
			var to_it := r.t.harness.on_collar(r.t.harness.hangs(0.0, n), n) - f.cook.head
			to_it.y = 0.0
			return h.clasp(f.cook.head + to_it.normalized() * 0.42 + Vector3.DOWN * 0.13 + ahead * 0.16 * smoothstep(0.0, 0.32, _here), ahead.lerp(f.cook.facing() * Vector3.FORWARD, 0.35).normalized(), 0.03)
	return null


func pace() -> float:
	var usual: float = {GO: 0.20, COIL: 0.18, SWING: 0.24, THROW: 0.14, BRING: 0.07, BEND: 0.22}.get(_do, lerpf(0.10, 0.03, smoothstep(0.0, 0.2, _here)))
	return calm(usual) if _do in [GO, COIL, BEND, THROW] else usual


func eyes() -> Vector3:
	var r := _train()
	if r == null or _what < 0:
		return super()
	var n := _n()
	match _what:
		POLE:
			return (_shaft(1.0, ON - 0.25) + _shaft(-1.0, ON - 0.25)) * 0.5
		FRONT:
			var m := r.couple.middle() + Vector3.DOWN * 0.05
			return m.lerp(r.couple.pole_end(), 0.50) if _do in [BEND, LIFT] else m
	if _do in [GO, DRAW, HOOKED] and not (r.fast(n) and _do == GO):
		var bar := r.traces[n].grip(0.0) if r.in_place(n, Train.NEARLY) else _bed() * Vector3(OpenCart.HALF.x + 0.5, 0.05, r.side(n, 2))
		return bar + Vector3.UP * 0.05
	var c := r.t.harness.on_collar(r.t.harness.hangs(0.0, n), n)
	return c if _do != THROW else c.lerp(_bed() * Vector3(Travel.BENCH_X + 0.08, Travel.BENCH, 0), 0.45)      # the eyes go after the rope


func eyes_near() -> float:
	return 0.76


func eyes_low() -> float:
	var r := _train()
	if r == null:
		return 0.0
	match _what:
		POLE:
			return 0.62
		FRONT:
			return 0.52 * (1.0 - smoothstep(0.1, 0.9, r.t.harness.up)) if _do in [BEND, LIFT] else 0.0
		LEFT, RIGHT:
			return lerpf(0.72, 0.40, r.traces[_n()].drawn) if _do in [GO, DRAW, HOOKED] and not (_do == GO and r.fast(_n())) else 0.0
	return 0.0


## round their heads you run with your eyes on them
func watches() -> Variant:
	var r := _train()
	if r == null or _what < 0:
		return null
	return _bed() * Vector3(OpenCart.HALF.x + 2.6, 1.0, 0)
