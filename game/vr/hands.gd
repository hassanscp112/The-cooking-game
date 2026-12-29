class_name VrHands
extends RefCounted
## What your two real hands do in the kitchen: take hold of what they touch, keep it in the fist, put it down or throw it.
## Everything else (pouring, stirring, cutting, tipping pieces into the pot) comes from where the things then really are.
## `real` is where your own hand is, `at` where the hand in the game got to on its way there: it goes through nothing, see solid.gd.

const CLOSE := 0.55              # a finger pressed this far closes the hand,
const OPEN := 0.35               # and this far opens it again
const REACH := 0.055             # so near to the palm a thing has to be
const PALM := Vector3(0, -0.020, -0.030)     # the skin in the middle of the palm
const TIPS := [[Vector3(0, -0.018, -0.062), 0.012], [Vector3(0, -0.014, -0.092), 0.030]]      # what the fingers touch one can take too, but the palm comes first
const RESTS := 0.080             # on a tray in your other hand nothing gives way: the hand already rests on it when the palm is still so far off
const LATE := 0.15               # seconds: closed a moment too early it still catches
const STICK := 0.20              # how slanted the controller itself lies in a fist, radians
const BLADE := 0.72              # and a knife: its tip further forward, or the wrist would have to bend down
const THROW := 1.5               # metres a second: faster than this it flies
const LEVEL := 0.42              # radians: tilted less than this it is put down upright
const UPRIGHT := 0.21            # radians: so far off a blade still cuts straight down
const ASTRAY := 0.16             # metres: further than this no pot keeps a ladle from your hand
const HOME := 0.10               # so near to where it belongs it goes there by itself
const DOWN := 0.12               # so far above a table letting go still means putting down
const SWEEP := 0.045             # what lies this near to the palm comes along with the first piece
const MOST := 14                 # so many small pieces in one hand
const AGAIN := 22.0              # how quickly a hand that was held up comes back to yours
const TILTS := 0.21              # radians
const LOST := 0.26               # metres: held up further away than this,
const LONG := 0.30               # for so many seconds, it looks for another way
const SUNK := Vector2(0.008, 0.08)      # so does one that is stuck so deep in something for so long
const LEANS := Vector2(0.02, 0.07)      # metres: an open hand rests on a thing, and only pushes it away when yours goes on so much further

class One:
	var hand: Hand
	var real := Transform3D()        # where your own hand is
	var at := Transform3D()          # where the one in the game is
	var lag := Vector3.ZERO          # so far it was held up last time
	var twist := Quaternion()        # and turned like that against yours
	var level := Transform3D()       # held by both: how it lay when the second hand came, against what the two hands say
	var gripped := Transform3D()     # how it held its thing last time, in the space of that
	var goal := Transform3D()        # where what it holds wants to be
	var held_up := 0.0               # seconds
	var sunk := 0.0                  # seconds
	var solid: VrSolid
	var arm: VrArm
	var begin := false               # it holds something else than a moment ago
	var gave: Array[RID] = []        # what it has just let go of
	var racked := false              # it has just drawn a knife out of the rack
	var met := {}                    # body -> when it last touched it
	var closed := false
	var since := 9.0                 # seconds since it closed
	var near: Item                   # what it would take now
	var way: Array = []              # the last places of what it holds: [seconds, place, turn]
	var lean := STICK
	var thick := 0.013
	var pot: Item                    # what the ladle is in
	var astray := 0.0                # seconds: so long your hand is somewhere else than in that pot
	var picks := 0.0

var cook: VrCook
var ones: Array[One] = []
var _t := 0.0


func _k() -> Kitchen:
	return cook.kitchen


func _cuts() -> Node:
	return _k().get_node_or_null("Cuts")


## the room was turned under the hands by `turn`: they come along, nothing has flown anywhere
func moved(turn := Transform3D()) -> void:
	for o in ones:
		o.way.clear()
		if o.solid == null:
			continue
		var to := turn * o.at
		if o.solid.fits(turn * o.solid.at, _not_in_the_way(o)):
			o.at = to
			o.solid.jump(turn * o.solid.at)
			o.lag = turn.basis * o.lag
		else:
			o.held_up = 9.0


## where the hand is whose fist holds a controller like this
static func hand_of(at: Transform3D, side: float) -> Transform3D:
	return Grips.fist_at(-at.basis.z, at.basis.y, STICK, side, at.origin, 0.013)


func frame(dt: float) -> void:
	_t += dt
	if ones.is_empty():
		for h in cook.hands:
			var o := One.new()
			o.hand = h
			o.real = h.aim
			o.at = h.aim
			o.solid = VrSolid.new(h.number, cook.get_world_3d())
			o.solid.jump(o.at)
			o.arm = VrArm.new(h.side)
			ones.append(o)
	for n in 2:
		var o := ones[n]
		var s := cook.source.sides[n]
		var h := o.hand
		if s.seen:
			o.real = hand_of(cook.room * s.at, h.side)
		elif h.held == null:
			o.real = cook.rest_up(h.side)
		h.squeeze = s.closed
		o.since += dt
		if not o.closed and s.closed > CLOSE:
			o.closed = true
			o.since = 0.0
		elif o.closed and s.closed < OPEN:
			o.closed = false
			if h.held:
				_leave(o)
		if h.held == null:
			_look(o)
			if o.closed and o.since < LATE and o.near:
				_take(o, o.near)
	for o in ones:
		o.arm.frame(cook, o.at, dt, ones[1 - o.hand.number].arm)
		if o.hand.held and o.hand.held.holders.size() > 1:
			if o.hand.held.holders[1] == o.hand:                # both of them have moved by now
				_both(o.hand.held, dt)
		elif o.hand.held:
			_hold(o, dt)
		else:
			_empty(o, dt)
	for o in ones:
		var tray := VrTray.of(o)
		if tray:
			VrTray.catch_loose(_cuts().heap, tray, _speed(o)[0])
	_light()


# ---------------------------------------------------------------- what is in reach

func _look(o: One) -> void:
	var h := o.hand
	var tray := VrTray.of(ones[1 - h.number])
	var some := []                                             # [how near, thing, from where on the hand]
	if not o.closed or o.since < LATE:
		var p := o.at * PALM
		for it in _k().items:
			if it.card.has("hangs") or it.card.has("fixed") or it.afloat and it.by_spoon:
				continue
			var room := it.wide() + REACH + (0.6 if it.deep() > 0.0 else 0.20)
			if it.global_position.distance_squared_to(p) > room * room:
				continue
			var from := it.drawn().affine_inverse() * o.at
			var d := _gap(it, from * PALM)
			var by := PALM
			for tip: Array in TIPS:
				var e := _gap(it, from * (tip[0] as Vector3)) + float(tip[1])
				if e < d:
					d = e
					by = tip[0]
			if d < (RESTS if tray and it.inside == tray else REACH):
				some.append([d + maxf(0.0, (_there(it, from * by) - from * by).dot(from.basis.y)), it, by, d])      # what is behind the back of the hand comes last
	some.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var best: Item = null
	var least := RESTS
	for q: Array in some:
		if _open(o, q[1], q[2]):
			best = q[1]
			least = q[3]
			break
	o.near = best
	h.mood = "fist" if o.closed else "reach" if best else "rest"
	h.reach_to = null
	if best and not o.closed:
		h.grip = best.drawn().affine_inverse() * o.at
		h.near = 1.0 - clampf(least / REACH, 0.0, 1.0)
		h.reach_to = best


## nothing lies between this place on the hand and where it would take hold, nor where the fist would be then: nobody takes a tray by a handle that a board covers
func _open(o: One, it: Item, by: Vector3) -> bool:
	var at := it.drawn()
	var a := o.at * by
	var b := at * _there(it, at.affine_inverse() * a)
	var q := PhysicsRayQueryParameters3D.create(a, b.move_toward(a, 0.015), 1 | Item.LAYER, [it.get_rid()])
	if a.distance_to(b) >= 0.02 and not cook.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	var skip := _not_in_the_way(o)
	skip.append(it.get_rid())
	if it.holders or it.inside and it.inside == ones[1 - o.hand.number].hand.held:      # from one hand into the other, or off the tray in the other
		skip.append_array(ones[1 - o.hand.number].solid.walls())
	return not o.solid.covered(at * _fits(o, it, at.affine_inverse() * o.at), skip)


## the place where this hand would take hold of it, both in the thing's space
static func _there(it: Item, q: Vector3) -> Vector3:
	var least := INF
	var out := q
	var s := _stick(it.card) if it.deep() > 0.0 else {}
	for g: Dictionary in [s] if s else it.card.grips:
		var on := q
		if g.has("bar"):
			on = Geometry3D.get_closest_point_to_segment(q, g.bar, g.to)
		elif g.has("edge"):
			on = _on_edge(q, g)
		else:                                                     # anywhere on it: straight towards it
			var shapes := it.shapes()
			var d := ShapeMath.distance(shapes, q)
			var e := 0.004
			var up := Vector3(ShapeMath.distance(shapes, q + Vector3(e, 0, 0)) - d, ShapeMath.distance(shapes, q + Vector3(0, e, 0)) - d, ShapeMath.distance(shapes, q + Vector3(0, 0, e)) - d)
			on = q - up.normalized() * maxf(d, 0.0)
		if q.distance_to(on) < least:
			least = q.distance_to(on)
			out = on
	return out


static func _on_edge(q: Vector3, g: Dictionary) -> Vector3:
	var e: Vector2 = g.edge
	var on := Vector2(clampf(q.x, -e.x, e.x), clampf(q.z, -e.y, e.y))
	var in_ := Vector2(e.x - absf(on.x), e.y - absf(on.y))
	if in_.x < in_.y:
		on.x = e.x * (1.0 if on.x >= 0.0 else -1.0)
	else:
		on.y = e.y * (1.0 if on.y >= 0.0 else -1.0)
	return Vector3(on.x, float(g.y) - 0.015, on.y)


## how far a place is from where one can take hold of a thing, in its own space
static func _gap(it: Item, q: Vector3) -> float:
	var card := it.card
	var least := INF
	if it.deep() > 0.0:                                      # a long handle: anywhere along it
		var s := _stick(card)
		if s:
			return q.distance_to(Geometry3D.get_closest_point_to_segment(q, s.bar, s.to)) - float(s.r)
	for g: Dictionary in card.grips:
		if g.has("bar"):
			least = minf(least, q.distance_to(Geometry3D.get_closest_point_to_segment(q, g.bar, g.to)) - float(g.r))
		elif g.has("edge"):
			least = minf(least, q.distance_to(_on_edge(q, g)))
		else:
			least = minf(least, ShapeMath.distance(it.shapes(), q))
	return least


static func _stick(card: Dictionary) -> Dictionary:
	for s: Dictionary in card.solid:
		if s.has("bar"):
			return s
	return {}


## what a hand would take is lit up a little
func _light() -> void:
	for n in 2:
		var it := ones[n].near if ones[n].hand.held == null and not ones[n].closed else null
		if _lit[n] != it:
			if is_instance_valid(_lit[n]) and _lit[1 - n] != _lit[n]:
				_paint(_lit[n], null)
			if it:
				_paint(it, Paint.aimed(it.skin) if it.skin else null)
				cook.source.buzz(n, 0.12, 0.012)
			_lit[n] = it


static func _paint(it: Item, m: Material) -> void:
	if it.skin:
		it.skin.material_overlay = m


var _lit := [null, null]


# ---------------------------------------------------------------- taking

func _take(o: One, it: Item) -> void:
	var h := o.hand
	var other := ones[1 - h.number]
	var now := it.drawn()
	o.racked = it.shelved
	if other.hand.held == it and not (it.card.has("two") or it.card.has("left")):      # from one hand into the other
		_k().release(other.hand)
		other.way.clear()
		other.begin = true
	elif it.holders and it.holders[0].cook == cook:          # both hands on it: just as it is
		_k().grab(h, it, now.affine_inverse() * o.at)
		o.way.clear()
		o.begin = true
		other.begin = true
		cook.source.buzz(h.number, 0.45)
		return
	var g := now.affine_inverse() * o.at
	_k().grab(h, it, g)
	o.gripped = g
	o.begin = true
	if _at_edge(it, g):
		h._bar = {}
		h.use = _fits(o, it, g)
		h._grip_from = h.grip
		h._shift = 0.0
		h._shift_long = 0.12
		h.fingers.wrap(it.shapes(), h.use)
	else:
		_k().shift(h, _fits(o, it, g), 0.12)
	o.way.clear()
	o.pot = null
	o.picks = 0.0
	_paint(it, null)
	_lit[h.number] = null
	cook.source.buzz(h.number, 0.45)


## A board has a handle, but one can take it anywhere along its edge
static func _at_edge(it: Item, g: Transform3D) -> bool:
	if not (it.card.grips as Array).any(func(q: Dictionary) -> bool: return q.has("edge")):
		return false
	var p := g * Fingers.hollow(0.013)
	var bar := Grips.handle(it.card, p)
	return bar.is_empty() or p.distance_to(Geometry3D.get_closest_point_to_segment(p, bar.bar, bar.to)) > 0.075


## how it lies in the fist once it is held. `g`: how the hand touched it, both in the thing's space
func _fits(o: One, it: Item, g: Transform3D) -> Transform3D:
	var side := o.hand.side
	var bar := Grips.handle(it.card, g * Fingers.hollow(0.013))
	o.lean = STICK
	if bar.is_empty() or _at_edge(it, g):                     # food, a bowl: it stays as it is, and only comes into the palm
		var p := g * PALM
		var shapes := it.shapes()
		var d := ShapeMath.distance(shapes, p)
		var e := 0.004
		var out := Vector3(ShapeMath.distance(shapes, p + Vector3(e, 0, 0)) - d, ShapeMath.distance(shapes, p + Vector3(0, e, 0)) - d, ShapeMath.distance(shapes, p + Vector3(0, 0, e)) - d)
		if out.length() > 0.0001 and d < 0.2:
			g.origin -= out.normalized() * (d - 0.003)
		return g
	o.thick = float(bar.r)
	var on := g * Fingers.hollow(o.thick)
	var end := Grips.tip(it.card, bar)
	var c := Geometry3D.get_closest_point_to_segment(on, bar.bar, bar.to)
	if it.deep() > 0.0:
		var s := _stick(it.card)
		c = Geometry3D.get_closest_point_to_segment(on, s.bar.lerp(s.to, 0.12), s.to)
	if end == 0.0 or it.card.has("tray"):                     # a jug, a pot: nothing in it may spill, so it doesn't turn
		return Transform3D(g.basis, c - g.basis * Fingers.hollow(o.thick))
	var t := (bar.to - bar.bar as Vector3).normalized() * end
	var w := g.basis.z
	if it.kind in _cuts().BLADES:                             # the back of the blade to the wrist, always
		o.lean = BLADE
		w = Vector3.UP
	else:
		var thumb := -g.basis.x * side
		if t.dot(thumb) < 0.0:
			t = -t
	w = w - t * w.dot(t)
	w = w.normalized() if w.length() > 0.05 else t.cross(Vector3(0.3, 0.8, 0.5)).normalized()
	return Grips.fist_at(t, w, o.lean, side, c, o.thick)


# ---------------------------------------------------------------- going there without going through anything

## What held it up lets go softly, it doesn't snap back
func _wish(o: One, want: Transform3D, dt: float) -> Transform3D:
	var k := exp(-dt * AGAIN)
	if o.twist.get_angle() > 0.01:
		want.basis = Basis(want.basis.get_rotation_quaternion() * Quaternion().slerp(o.twist, k))
	if o.lag.length_squared() > 0.000001:
		want.origin += o.lag * k
	return want


static func _behind(o: One, to: Transform3D) -> void:
	o.lag = o.at.origin - to.origin
	o.twist = (to.basis.get_rotation_quaternion().inverse() * o.at.basis.get_rotation_quaternion()).normalized()
	if o.twist.w < 0.0:
		o.twist = -o.twist


func _empty(o: One, dt: float) -> void:
	_dress(o, o.arm.hand(o.hand, o.at, false))
	o.hand.aim = _go(o, o.real, dt, 1.0 if o.closed else smoothstep(LEANS.x, LEANS.y, o.lag.length()))


func _hold(o: One, dt: float) -> void:
	var h := o.hand
	var it := h.held
	if h._bar:
		h.fingers.fist(o.thick, clampf(o.lean, 0.0, Grips.LEAN))
	var back := h.grip.affine_inverse()
	var want := (o.real * back).orthonormalized()
	if it.kind in _cuts().BLADES:
		want = _blade(it, want)
	elif it.kind == "ladle":
		want = _in_the_pot(o, it, want, dt)
	o.goal = want
	if not h.grip.is_equal_approx(o.gripped):                 # just taken: the hand turns until the thing lies well in the fist, and then both go to where your hand is, as far as there is room.
		o.at = (o.at * o.gripped.affine_inverse() * h.grip).orthonormalized()      # Turning the thing in the hand would swing a ladle through the table it lies on
		o.solid.at = o.at
		o.solid.touches()
		o.gripped = h.grip
		_behind(o, want * h.grip)
	var own := o.arm.hand(h, o.at, not h._bar.is_empty())
	var thing := _shapes_of(it)
	var met := _met(it)
	_dress(o, own + _placed(thing[0], back), _placed(met, back) if thing[0] != met else [])
	h.aim = _go(o, want * h.grip, dt)
	_remember(o, h.aim * back)
	if it is Food:
		_gather(o, it, dt)


## a pot in both hands: it goes about as one with them
func _both(it: Item, dt: float) -> void:
	var o := ones[it.holders[0].number]
	var p := ones[it.holders[1].number]
	for q in [o, p]:
		q.hand.aim = q.real
		if q.hand._bar:
			q.hand.fingers.fist(q.thick, clampf(q.lean, 0.0, Grips.LEAN))
	var to := it.wanted().orthonormalized()
	if o.begin or p.begin:                                    # two hands are never quite equally high: what lay level on the table stays level in them
		o.level = to.affine_inverse() * it.global_transform.orthonormalized()
		var off := o.level.basis.get_rotation_quaternion()
		o.level.basis = Basis(Quaternion().slerp(off, minf(1.0, TILTS / maxf(off.get_angle(), 0.001))))
		o.level.origin = o.level.origin.limit_length(0.06)
	to = to * o.level
	var own: Array = _placed(o.arm.hand(o.hand, o.at, true), o.hand.grip) + _placed(p.arm.hand(p.hand, p.at, true), p.hand.grip)
	var thing := _shapes_of(it)
	if o.begin or p.begin:
		o.solid.at = it.global_transform
		o.lag = Vector3.ZERO
		o.twist = Quaternion()
		o.begin = true
	p.begin = false
	p.solid.dress([])
	_dress(o, thing[0] + own, thing[1])
	var got := o.solid.go(_wish(o, to, dt), _not_in_the_way(o), dt)
	o.lag = got.origin - to.origin
	o.twist = Quaternion()
	_feel(o)
	for q in [o, p]:
		q.at = got * q.hand.grip
		q.hand.aim = q.at
		_remember(q, got)
		q.gripped = q.hand.grip
	p.lag = p.at.origin - p.real.origin


## a thing as the other hand meets it: it doesn't go through what lies on a tray either
func _met(it: Item) -> Array:
	var met: Array = _shapes_of(it)[1]
	return met + VrTray.shapes(it) if it.card.has("left") and it.cargo else met


static func _placed(parts: Array, by: Transform3D) -> Array:
	return parts.map(func(q: Array) -> Array: return [q[0], by * (q[1] as Transform3D), q[2]])


func _dress(o: One, parts: Array, thing := []) -> void:
	o.solid.dress(parts, thing, o.arm.upper(o.at) if o.hand.held == null or o.hand.held.holders.size() < 2 else [])
	var it := o.hand.held
	o.solid.gathers(it is Food and _cuts().heap.bit(it))
	o.solid.thin = it != null and it.kind in _cuts().BLADES
	if o.begin:
		o.begin = false
		if o.hand.held == null or o.hand.held.holders.size() < 2:
			o.solid.at = o.at
		var tray := VrTray.of(ones[1 - o.hand.number])
		if tray:                                                 # what it has just taken from there doesn't lie there any more
			ones[1 - o.hand.number].solid.holds(_placed(_met(tray), tray.holders[0].grip.affine_inverse()))
		o.solid.begin(o.gave, ones[1 - o.hand.number].solid.walls()[1], o.racked)
		o.racked = false
		o.gave.clear()


func _go(o: One, to: Transform3D, dt: float, push := 1.0) -> Transform3D:
	var skip := _not_in_the_way(o)
	o.at = o.solid.go(_wish(o, to, dt), skip, dt, push)
	_feel(o)
	o.held_up = o.held_up + dt if o.at.origin.distance_to(to.origin) > LOST else 0.0
	o.sunk = o.sunk + dt if o.solid.sunk > SUNK.x else 0.0
	if o.held_up > LONG or o.sunk > SUNK.y:
		_another_way(o, to, skip, dt)
	_behind(o, to)
	return o.at


## Your own hand is somewhere else altogether, under the table, behind a post: then this one goes there again from your chest
func _another_way(o: One, to: Transform3D, skip: Array[RID], dt: float) -> void:
	o.held_up = minf(o.held_up, LONG - 0.20)
	var was := o.solid.at
	var enough := 1.0 if o.sunk > SUNK.y else 0.5
	o.sunk = 0.0
	for from: Vector3 in [Vector3(o.hand.side * 0.16, -0.36, -0.20), Vector3(o.hand.side * 0.20, -0.20, -0.30), Vector3(o.hand.side * 0.30, -0.50, 0.0)]:
		var chest := Transform3D(to.basis, cook.head + cook.facing() * from)
		if not o.solid.fits(chest, skip):
			continue
		o.solid.jump(chest)
		for i in 4:
			o.solid.go(to, skip, dt)
		if o.solid.sunk < VrSolid.DEEP and o.solid.at.origin.distance_to(to.origin) < was.origin.distance_to(to.origin) * enough:
			o.at = o.solid.at
			o.held_up = 0.0
			o.arm.start_anew()
			o.pot = null
			others_ways += 1
			if o.hand.held and o.hand.held.kind in _cuts().BLADES:
				for id: int in _cuts().slits.keys():
					_cuts()._shut(id)
			return
	o.solid.jump(was)


var others_ways := 0             # how often that was needed


## what a hand may be in: what swims, the pot its ladle is in, the food its blade is just going through, small pieces it gathers
func _not_in_the_way(o: One) -> Array[RID]:
	var out: Array[RID] = []
	var it := o.hand.held
	var blade: bool = it != null and it.kind in _cuts().BLADES
	var picks: bool = it is Food and _cuts().heap.bit(it)
	var p := o.at.origin
	for f in _k().items:
		if f.afloat:
			out.append(f.get_rid())
		elif f is Food and (blade or picks) and f.collision_layer == Item.LAYER and f.global_position.distance_squared_to(p) < 0.36:
			if _cuts().slits.has(f.id) or (_cuts().heap.bit(f) if picks else _cuts_into(o, it, f)):
				out.append(f.get_rid())
	if is_instance_valid(o.pot):
		out.append(o.pot.get_rid())
	var other := ones[1 - o.hand.number]
	if it and it.is_vessel() and it != other.hand.held:            # the other one reaches into it
		var there := other.hand.held.global_position if other.hand.held else other.at * PALM
		var d := there - it.global_position
		if Vector2(d.x, d.z).length() < it.round_part() and d.y > -0.02 and there.y < _k().rim_of(it) + 0.15:
			out.append_array(other.solid.walls())
	return out


## Does this blade go into that food, edge first? With its flat side it only pushes it
func _cuts_into(o: One, knife: Item, f: Food) -> bool:
	if _cuts()._skid.has(f.id):                                # too small to be cut again, or its own half: the blade slides off it until it is lifted
		return false
	var n := knife.global_basis.x
	var d := n.dot(knife.global_position)
	var s := f.span(n)
	if d < s.x + 0.001 or d > s.y - 0.001:
		return false
	var e: Array = _cuts().edge_of(knife)
	if e.all(func(q: Vector3) -> bool: var p := knife.global_transform * q; return p.y < _ground(p, knife) + 0.003):      # its whole edge is on the board: there is nothing left to cut
		return false
	var mid := ((e[0] as Vector3) + (e[1] as Vector3)) * 0.5
	var goes := o.goal * mid - knife.global_transform * mid
	return goes.length() < 0.002 or absf(goes.dot(knife.global_basis.y)) > goes.length() * 0.35


## [as it goes about, as the other hand meets it], seen from the thing. A blade's own shape ends a little above its edge: that far _blade() knows better
func _shapes_of(it: Item) -> Array:
	if it.kind not in _cuts().BLADES:
		return VrArm.thing(it)
	if not _blades.has(it.kind):
		var out := []
		var e: Array = _cuts().edge_of(it)
		var edge := maxf((e[0] as Vector3).y, (e[1] as Vector3).y) + 0.0022
		for q: Array in VrArm.thing(it)[0]:
			var b := q[0] as BoxShape3D
			var low := edge - ((q[1] as Transform3D).origin.y - b.size.y * 0.5) if b else 0.0
			if b and low > 0.0:
				var c := BoxShape3D.new()
				c.size = b.size - Vector3(0, low, 0)
				c.margin = 0.001
				out.append([c, (q[1] as Transform3D).translated_local(Vector3(0, low * 0.5, 0)), q[2]])
			else:
				out.append(q)
		_blades[it.kind] = out
	return [_blades[it.kind], _blades[it.kind]]


var _blades := {}


# ---------------------------------------------------------------- what it feels like

## Something new is touched: the hand feels it, and one hears it. Blade against blade rings, and grates as long as they slide along each other
func _feel(o: One) -> void:
	var n := o.hand.number
	var other := ones[1 - n]
	for t: Dictionary in o.solid.touched:
		var fresh: bool = _t - float(o.met.get(t.body, -9.0)) > 0.12
		o.met[t.body] = _t
		var fast: float = t.fast
		var held := o.hand.held
		if t.body in other.solid.walls():
			for w in o.solid.walls():
				other.met[w] = _t
			var both: bool = t.by == VrSolid.THING and t.body == other.solid.walls()[1] and held and other.hand.held
			if fresh and fast > 0.08:
				var loud := clampf(0.15 + fast * 0.30, 0.15, 1.0)
				if both:
					_k().knock(held, other.hand.held.card.sound, loud)
				elif held or other.hand.held:
					Sfx.play("soft", t.at, loud * 0.6)
				else:
					Sfx.play("slap", t.at, loud * 0.5)
				for q in 2:
					cook.source.buzz(q, clampf(0.25 + fast * 0.35, 0.25, 1.0) if both else 0.25, 0.03 if both else 0.015)
			elif both and _grates < _t and held.card.sound == "iron" and other.hand.held.card.sound == "iron":
				var slides := (_speed(o)[0] as Vector3) - (_speed(other)[0] as Vector3)
				slides -= (t.n as Vector3) * slides.dot(t.n)
				if slides.length() > 0.25:
					_grates = _t + 0.16
					Sfx.play("stir", t.at, clampf(slides.length() * 0.25, 0.06, 0.4), randf_range(1.15, 1.35))
					for q in 2:
						cook.source.buzz(q, 0.18, 0.05)
			continue
		if not fresh or fast < 0.12:
			continue
		cook.source.buzz(n, clampf(0.10 + fast * 0.22, 0.1, 0.7), 0.012 if fast < 0.6 else 0.025)
		if t.by == VrSolid.THING and held and fast > 0.25:
			var what: Object = t.what
			_k().knock(held, (what as Item).card.sound if what is Item else "wood", clampf(fast * 0.22, 0.08, 0.7))
		elif fast > 0.5:
			Sfx.play("soft", t.at, clampf(fast * 0.18, 0.08, 0.4))


var _grates := 0.0


# ---------------------------------------------------------------- holding

func _remember(o: One, at: Transform3D) -> void:
	o.way.append([_t, at.origin, at.basis.get_rotation_quaternion()])
	while o.way.size() > 2 and _t - float(o.way[0][0]) > 0.09:
		o.way.remove_at(0)


## how high it is right here for a thing that is this high now: a table, a board on it, or the ground
func _ground(p: Vector3, it: Item) -> float:
	var q := Vector2(p.x, p.z)
	var t := _k().table_at(q)
	var y := t.top if t.gap(q) < 0.005 and it.global_position.y > t.top - 0.02 else Clearing.high(q)
	for b in _k().having("tray"):
		if b != it and b.holders.is_empty() and b.global_basis.y.y > 0.95:
			var a: Vector3 = b.global_transform.affine_inverse() * p
			var s: Vector3 = b.card.tray
			if absf(a.x) < s.x and absf(a.z) < s.z and a.y > -0.12:
				y = maxf(y, b.global_position.y + s.y)
	return y


## A blade stands upright unless you really lean it, stops on the board along its whole edge, and stays in the cut it has begun
func _blade(it: Item, at: Transform3D) -> Transform3D:
	var e: Array = _cuts().edge_of(it)
	var roll := asin(clampf(at.basis.x.y, -1.0, 1.0))
	var up := at.basis.y.y > 0.3
	if up and absf(at.basis.z.y) < 0.8:
		at.basis = at.basis * Basis(Vector3.BACK, -clampf(roll, -UPRIGHT, UPRIGHT))
	for id: int in _cuts().slits:
		var s: RefCounted = _cuts().slits[id]
		if not is_instance_valid(s.food):
			continue
		var n: Vector3 = s.food.side_from_whole(s.dir).normalized()
		if n.dot(at.basis.x) < 0.0:
			n = -n
		if n.dot(at.basis.x) < 0.6:
			continue
		var mid: Vector3 = ((e[0] as Vector3) + (e[1] as Vector3)) * 0.5
		var on := at * mid
		at.basis = Basis(Quaternion(at.basis.x, n)) * at.basis
		at.origin = on - at.basis * mid
		var off: float = s.dir.dot(s.food.into_whole(on)) - s.d
		var there: Vector3 = s.food.side_from_whole(s.dir).normalized()
		at.origin -= there * off
		break
	if up:                                                     # each end of the edge on its own: so pressing down lays the whole blade on the board
		var a := at * (e[0] as Vector3)
		var b := at * (e[1] as Vector3)
		var a2 := Vector3(a.x, maxf(a.y, _ground(a, it) + 0.0008), a.z)
		var b2 := Vector3(b.x, maxf(b.y, _ground(b, it) + 0.0008), b.z)
		if a2 != a or b2 != b:
			var r := Basis(Quaternion((b - a).normalized(), (b2 - a2).normalized()))
			at.basis = r * at.basis
			at.origin = (a2 + b2) * 0.5 - at.basis * (((e[0] as Vector3) + (e[1] as Vector3)) * 0.5)
	return at.orthonormalized()


## The bowl of a ladle that went in over the rim stays inside until it is lifted out over it again, and its stick leans on the rim, not through it
func _in_the_pot(o: One, it: Item, at: Transform3D, dt: float) -> Transform3D:
	var p := at.origin
	var leans := 1.0 - clampf(at.basis.y.y, -1.0, 1.0) ** 2        # held slanted, its lowest place is the side of the bowl
	var low := sqrt((it.deep() ** 2) * (1.0 - leans) + (it.round_part() ** 2) * leans)
	if not is_instance_valid(o.pot):
		o.pot = null
	if o.pot == null and o.hand._shift >= 1.0:                 # while it still turns into the fist it goes nowhere
		var is_in := _k().vessel_at(it.global_position, it)
		if is_in and is_in.round_part() > it.round_part() + 0.02 and is_in not in _k().in_hands():
			o.pot = is_in
	if o.pot == null:
		return at
	var v := o.pot
	var c := v.global_position
	var rim := _k().rim_of(v)
	if p.y - it.deep() * 0.5 > rim + 0.01:
		if Vector2(p.x - c.x, p.z - c.z).length() > v.round_part() and it.global_position.y > rim:
			o.pot = null
		elif it.global_position.y > rim:
			return at
	var wall: Array = v.card.solid[0].wall
	var deep := p.y - c.y - it.deep() * 0.5
	var wide: float = wall[0][0]
	for i in wall.size() - 1:
		if deep >= float(wall[i][1]):
			wide = lerpf(wall[i][0], wall[i + 1][0], clampf((deep - float(wall[i][1])) / maxf(0.001, float(wall[i + 1][1]) - float(wall[i][1])), 0.0, 1.0))
	var room := maxf(0.01, wide - it.round_part() - 0.004)
	var off := Vector2(p.x - c.x, p.z - c.z).limit_length(room)
	var q := Vector3(c.x + off.x, maxf(p.y, c.y + float(v.card.solid[0].floor) + low + 0.004), c.z + off.y)
	o.astray = o.astray + dt if Vector2(q.x - p.x, q.z - p.z).length() > ASTRAY else 0.0
	if o.astray > LONG * 0.5:                                    # you are long somewhere else
		o.pot = null
		o.astray = 0.0
		return at
	at.origin = q
	var s := _stick(it.card)
	if s.is_empty():
		return at
	var free_ := float(wall[-1][0]) - float(s.r) - 0.002
	for i in 4:                                                  # where the stick passes the rim it has to be inside of it
		var a := at * (s.bar as Vector3)
		var b := at * (s.to as Vector3)
		if (a.y - rim) * (b.y - rim) >= 0.0:
			break
		var on := a.lerp(b, (rim - a.y) / (b.y - a.y))
		var d := Vector2(on.x - c.x, on.z - c.z)
		var over := d.length() - free_
		if over <= 0.0:
			break
		var in_ := -d.normalized() * over
		var was := Vector2(at.origin.x - c.x, at.origin.z - c.z)
		var now := (was + in_).limit_length(room)                 # first the whole ladle moves over, as far as its bowl has room,
		at.origin += Vector3(now.x - was.x, 0, now.y - was.y)
		in_ -= now - was
		if in_.length() > 0.0005:                                  # then it is held steeper
			var arm := on - at.origin
			var to := arm + Vector3(in_.x, 0, in_.y)
			at.basis = Basis(Quaternion(arm.normalized(), to.normalized())) * at.basis
	return at.orthonormalized()


## one cut piece in the hand: those beside it come along, and as long as the hand stays closed it gathers more
func _gather(o: One, it: Food, dt: float) -> void:
	var heap: Heap = _cuts().heap
	o.picks -= dt
	if o.picks > 0.0 or it.cargo.size() >= MOST or not heap.bit(it):
		return
	o.picks = 0.03
	var p := o.at * PALM
	if p.y > _ground(p, it) + 0.10:
		return
	var more := heap.near(p, SWEEP)
	if more and more != it and heap.add(it, more):
		cook.source.buzz(o.hand.number, 0.18, 0.012)


# ---------------------------------------------------------------- letting go

func _speed(o: One) -> Array:
	if o.way.size() < 2:
		return [Vector3.ZERO, Vector3.ZERO]
	var a: Array = o.way[0]
	var b: Array = o.way[-1]
	var secs := maxf(float(b[0]) - float(a[0]), 0.008)
	var q: Quaternion = (b[2] as Quaternion) * (a[2] as Quaternion).inverse()
	if q.w < 0.0:
		q = -q
	var ang := q.get_angle()
	return [((b[1] as Vector3) - (a[1] as Vector3)) / secs, q.get_axis() * ang / secs if ang > 0.001 else Vector3.ZERO]


## how far it would fall from here until it stands on something. Less than nothing: it is in there already
func _fall(it: Item, at: Transform3D) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	var but: Array[RID] = [it.get_rid()]
	for c in it.cargo:
		but.append(c.get_rid())
	q.exclude = but
	var space := cook.get_world_3d().direct_space_state
	for up: float in [0.10, 0.04, 0.01]:                      # from a little above, but not out of the things beside it
		var least := 1.0
		q.motion = Vector3.DOWN * (0.30 + up)
		for c in it.get_children():
			if c is CollisionShape3D and c.shape:
				q.shape = c.shape
				q.transform = Transform3D(at.basis, at.origin + Vector3.UP * up) * (c as CollisionShape3D).transform
				least = minf(least, space.cast_motion(q)[0])
		if least > 0.0:
			return least * (0.30 + up) - up
	return 0.0


## near enough to where it belongs: the board beside the knives, a knife in its slot. There it fits to the millimetre
func _home(it: Item, at: Transform3D) -> bool:
	if it is Food or it.deep() > 0.0 or it.home.origin == Vector3.ZERO or at.origin.distance_to(it.home.origin) > HOME:
		return false
	if it.kind not in _cuts().BLADES and at.basis.get_rotation_quaternion().angle_to(it.home.basis.get_rotation_quaternion()) > LEVEL:
		return false
	for other in _k().items:
		if other != it and other not in it.cargo and other.global_position.distance_to(it.home.origin) < 0.03:
			return false
	return true


func _leave(o: One) -> void:
	var h := o.hand
	var it := h.held
	if it.holders.size() > 1:                                 # the other hand keeps it, just as it is now
		var rest := ones[1 - h.number]
		var at := it.global_transform
		_k().release(h)
		rest.hand.grip = at.affine_inverse() * rest.at
		rest.begin = true
		o.begin = true
		o.gave.assign([it.get_rid()] + rest.solid.walls())      # the fingers that open are still round its handle: they push nothing away
		rest.gave.assign(o.solid.walls())
		rest.hand.use = rest.hand.grip
		rest.hand._shift = 1.0
		rest.gripped = rest.hand.grip
		rest.way.clear()
		return
	o.begin = true
	o.gave.assign([it.get_rid()] + it.cargo.map(func(c: Item) -> RID: return c.get_rid()))
	var s := _speed(o)
	var v: Vector3 = s[0]
	if v.length() > THROW and it.cargo.is_empty():
		_k().toss(h, v.limit_length(11.0), (s[1] as Vector3).limit_length(14.0))
		cook.source.buzz(h.number, 0.3)
		return
	var tray := VrTray.of(ones[1 - h.number])
	if tray and VrTray.under(tray, it):
		VrTray.lay(_cuts().heap, tray, h)
		o.gave.append(ones[1 - h.number].solid.walls()[1])      # what glides to its place there meets the fingers that have just opened
		cook.source.buzz(h.number, 0.2, 0.02)
		cook.source.buzz(1 - h.number, 0.12, 0.02)
		return
	var at := it.global_transform
	var placed := _home(it, at)
	if placed:
		at = it.home
		it.global_transform = at
	elif not it is Food and it.deep() == 0.0 and it.kind not in _cuts().BLADES:      # those just fall over onto their side
		var tilt := at.basis.y.angle_to(Vector3.UP)
		if tilt < LEVEL and tilt > 0.001:
			at.basis = Basis(Quaternion(at.basis.y, Vector3.UP)) * at.basis
		var seat := _k().seat_for(it, at.origin)
		if Vector2(seat.x - at.origin.x, seat.z - at.origin.z).length() < 0.12:
			at.origin = Vector3(seat.x, maxf(at.origin.y, seat.y), seat.z)      # a pot on its fire, not beside it
		var fall := _fall(it, at)
		if fall < DOWN and tilt < LEVEL:
			at.origin.y += 0.002 - fall
			placed = true
			it.global_transform = at.orthonormalized()
	_k().release(h)
	if not placed:
		it.linear_velocity = v.limit_length(1.2)
	it.laid = at.origin.y < 0.6
	if placed:
		_k().knock(it, "wood", clampf(0.2 + it.mass * 0.12, 0.2, 0.5))
	cook.source.buzz(h.number, 0.2, 0.02)
