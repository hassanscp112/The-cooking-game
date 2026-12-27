class_name VrHands
extends RefCounted
## What your two real hands do in the kitchen: take hold of what they touch, keep it in the fist, put it down or throw it.
## Everything else (pouring, stirring, cutting, tipping pieces into the pot) comes from where the things then really are.
## Nothing here pushes a hand about. Only what it holds gives way: a knife stops on the board, a ladle on the bottom of the pot.

const CLOSE := 0.55              # a finger pressed this far closes the hand,
const OPEN := 0.35               # and this far opens it again
const REACH := 0.055             # so near to the palm a thing has to be
const PALM := Vector3(0, -0.020, -0.030)     # the skin in the middle of the palm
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

class One:
	var hand: Hand
	var real := Transform3D()        # where your own hand is
	var closed := false
	var since := 9.0                 # seconds since it closed
	var near: Item                   # what it would take now
	var way: Array = []              # the last places of what it holds: [seconds, place, turn]
	var lean := STICK
	var thick := 0.013
	var pot: Item                    # what the ladle is in
	var picks := 0.0

var cook: VrCook
var ones: Array[One] = []
var _t := 0.0


func _k() -> Kitchen:
	return cook.kitchen


func _cuts() -> Node:
	return _k().get_node_or_null("Cuts")


## the room was turned under the hands: nothing has flown anywhere
func moved() -> void:
	for o in ones:
		o.way.clear()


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
		h.aim = o.real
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
		if o.hand.held:
			_hold(o, dt)
	_light()


# ---------------------------------------------------------------- what is in reach

func _look(o: One) -> void:
	var h := o.hand
	var best: Item = null
	var least := REACH
	if not o.closed or o.since < LATE:
		var p := o.real * PALM
		for it in _k().items:
			if it.card.has("hangs") or it.card.has("fixed") or it.afloat and it.by_spoon:
				continue
			var room := it.wide() + REACH + (0.6 if it.deep() > 0.0 else 0.15)
			if it.global_position.distance_squared_to(p) > room * room:
				continue
			var d := _gap(it, it.drawn().affine_inverse() * p)
			if d < least:
				least = d
				best = it
	o.near = best
	h.mood = "fist" if o.closed else "reach" if best else "rest"
	h.reach_to = null
	if best and not o.closed:
		h.grip = best.drawn().affine_inverse() * o.real
		h.near = 1.0 - clampf(least / REACH, 0.0, 1.0)
		h.reach_to = best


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
			var e: Vector2 = g.edge
			var on := Vector2(clampf(q.x, -e.x, e.x), clampf(q.z, -e.y, e.y))
			var in_ := Vector2(e.x - absf(on.x), e.y - absf(on.y))
			if in_.x < in_.y:
				on.x = e.x * (1.0 if on.x >= 0.0 else -1.0)
			else:
				on.y = e.y * (1.0 if on.y >= 0.0 else -1.0)
			least = minf(least, q.distance_to(Vector3(on.x, float(g.y) - 0.015, on.y)))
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
	if other.hand.held == it and not it.card.has("two"):     # from one hand into the other
		_k().release(other.hand)
		other.way.clear()
	elif it.holders and it.holders[0].cook == cook:          # both hands on it: just as it is
		_k().grab(h, it, now.affine_inverse() * o.real)
		o.way.clear()
		cook.source.buzz(h.number, 0.45)
		return
	var g := now.affine_inverse() * o.real
	_k().grab(h, it, g)
	_k().shift(h, _fits(o, it, g), 0.12)
	o.way.clear()
	o.pot = null
	o.picks = 0.0
	_paint(it, null)
	_lit[h.number] = null
	cook.source.buzz(h.number, 0.45)


## how it lies in the fist once it is held. `g`: how the hand touched it, both in the thing's space
func _fits(o: One, it: Item, g: Transform3D) -> Transform3D:
	var side := o.hand.side
	var bar := Grips.handle(it.card, g * Fingers.hollow(0.013))
	o.lean = STICK
	if bar.is_empty():                                        # food, a bowl: it stays as it is, and only comes into the palm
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


# ---------------------------------------------------------------- holding

func _hold(o: One, dt: float) -> void:
	var h := o.hand
	var it := h.held
	if h._bar:
		h.fingers.fist(o.thick, clampf(o.lean, 0.0, Grips.LEAN))
	if it.holders.size() > 1:
		if it.holders[1] == h:                                 # both of them have moved by now
			var low := _too_low(it, it.wanted().orthonormalized())
			if low > 0.0:
				for q in ones:
					q.hand.aim.origin.y += low
			_remember(o, it.wanted())
			_remember(ones[1 - h.number], it.wanted())
		return
	var want := (o.real * h.grip.affine_inverse()).orthonormalized()
	if it.kind in _cuts().BLADES:
		want = _blade(it, want)
	elif it.kind == "ladle":
		want = _in_the_pot(o, it, want)
	else:
		want.origin.y += maxf(0.0, _too_low(it, want))
	h.aim = want * h.grip
	_remember(o, o.real * h.grip.affine_inverse())
	if it is Food:
		_gather(o, it, dt)


func _remember(o: One, at: Transform3D) -> void:
	o.way.append([_t, at.origin, at.basis.get_rotation_quaternion()])
	while o.way.size() > 2 and _t - float(o.way[0][0]) > 0.09:
		o.way.remove_at(0)


## how high it is right here: a table, a board on it, or the ground
func _ground(p: Vector3, but: Item) -> float:
	var q := Vector2(p.x, p.z)
	var t := _k().table_at(q)
	var y := t.top if t.gap(q) < 0.005 and p.y > t.top - 0.35 else Clearing.high(q)
	for it in _k().having("tray"):
		if it != but and it.holders.is_empty() and it.global_basis.y.y > 0.95:
			var a: Vector3 = it.global_transform.affine_inverse() * p
			var s: Vector3 = it.card.tray
			if absf(a.x) < s.x and absf(a.z) < s.z and a.y > -0.12:
				y = maxf(y, it.global_position.y + s.y)
	return y


## how deep it would be in the table
func _too_low(it: Item, at: Transform3D) -> float:
	var low := INF
	for c in it.get_children():
		if c is CollisionShape3D and c.shape:
			low = minf(low, -ShapeMath.reach(c.shape, at * (c as CollisionShape3D).transform, Vector3.DOWN))
	return _ground(at * it.shapes_middle(), it) - low if low < INF else 0.0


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
		at.origin -= there * clampf(off, -0.03, 0.03)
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
	else:
		at.origin.y += maxf(0.0, _too_low(it, at))
	return at.orthonormalized()


## The bowl of a ladle that went in over the rim stays inside until it is lifted out over it again
func _in_the_pot(o: One, it: Item, at: Transform3D) -> Transform3D:
	var p := at.origin
	if not is_instance_valid(o.pot):
		o.pot = null
	if o.pot == null and o.hand._shift >= 1.0:                 # while it still turns into the fist it goes nowhere
		var v := _k().vessel_at(p, it)
		if v and v.round_part() > it.round_part() + 0.02 and v not in _k().in_hands():
			o.pot = v
	if o.pot:
		var v := o.pot
		var rim := _k().rim_of(v)
		if p.y - it.deep() * 0.5 > rim + 0.01:
			if Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() > v.round_part():
				o.pot = null
			return at
		var wall: Array = v.card.solid[0].wall
		var deep := p.y - v.global_position.y - it.deep() * 0.5
		var wide: float = wall[0][0]
		for i in wall.size() - 1:
			if deep >= float(wall[i][1]):
				wide = lerpf(wall[i][0], wall[i + 1][0], clampf((deep - float(wall[i][1])) / maxf(0.001, float(wall[i + 1][1]) - float(wall[i][1])), 0.0, 1.0))
		var off := Vector2(p.x - v.global_position.x, p.z - v.global_position.z).limit_length(maxf(0.01, wide - it.round_part() - 0.004))
		var q := Vector3(v.global_position.x + off.x, maxf(p.y, v.global_position.y + float(v.card.solid[0].floor) + it.deep() + 0.004), v.global_position.z + off.y)
		if q.distance_to(p) > ASTRAY:                             # you are long somewhere else: rather through the wall than the hand torn off
			o.pot = null
			return at
		at.origin = q
		return at
	at.origin.y += maxf(0.0, _too_low(it, at))
	return at


## one cut piece in the hand: those beside it come along, and as long as the hand stays closed it gathers more
func _gather(o: One, it: Food, dt: float) -> void:
	var heap: Heap = _cuts().heap
	o.picks -= dt
	if o.picks > 0.0 or it.cargo.size() >= MOST or not heap.bit(it):
		return
	o.picks = 0.03
	var p := o.real * PALM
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
		rest.hand.grip = at.affine_inverse() * rest.real
		rest.hand.use = rest.hand.grip
		rest.hand._shift = 1.0
		rest.way.clear()
		return
	var s := _speed(o)
	var v: Vector3 = s[0]
	if v.length() > THROW and it.cargo.is_empty():
		_k().toss(h, v.limit_length(11.0), (s[1] as Vector3).limit_length(14.0))
		cook.source.buzz(h.number, 0.3)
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
