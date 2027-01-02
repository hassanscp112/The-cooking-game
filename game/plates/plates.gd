class_name Plates
extends Node
## Lays the plates in their pile, and knows what a plate takes. How food comes onto one: input/jobs/ has nothing to do with it, it is taking and putting
## (input/flat_hands.gd), with this as its judge.

const FIRST := 36160             # their numbers, see "Numbers" in the README
const MANY := 6
const UP := 0.0145               # so much higher stands one in the other
const OVER := 1.15               # food may be that much wider than the plate and hang over its rim: a fish, a steak on its bone. A whole leg is for the board

var kitchen: Kitchen


func _ready() -> void:
	set_physics_process(false)
	lay()
	kitchen.left.connect(_falls)


func lay() -> void:
	for i in MANY:
		if kitchen.by_id.has(FIRST + i):
			continue
		var at := home(i)
		if not kitchen._laid.any(func(p: Array) -> bool: return p[1] == FIRST + i):
			kitchen._laid.append(["dinner_plate", FIRST + i, at])
		kitchen.make("dinner_plate", FIRST + i, at)


## a little turned each, as somebody puts them down
func home(i: int) -> Transform3D:
	var at := Places.on_counter("plates", 0.002 + UP * i)
	var j := kitchen.get_node_or_null("Journey") as Journey
	if Journey.on and j:
		at = j.place_of(FIRST, at).translated(Vector3.UP * UP * i) if j._lies().has(FIRST) else at
	return at * Transform3D(Basis(Vector3.UP, i * 2.1), Vector3(0.0015 * sin(i * 2.4), 0, 0.0015 * cos(i * 2.4)))


var _falling: Array = []         # [what, the plate, seconds]: out of the pan or off the turner, over a plate somebody holds


## A plate in a hand pushes nothing, so what falls onto it would fall through: it is caught, and lies there from then on
func _falls(o: Item, _from: Item, into: Item) -> void:
	if is_one(into) and into.holders and fits_on(into, o):
		_falling.append([o, into, 0.0])
		set_physics_process(true)


func _physics_process(dt: float) -> void:
	for f: Array in _falling.duplicate():
		f[2] += dt
		var o: Variant = f[0]
		var v: Variant = f[1]
		if not is_instance_valid(o) or not is_instance_valid(v) or o.inside or o.holders or v.holders.is_empty() or f[2] > 1.5:
			_falling.erase(f)
			continue
		var p: Vector3 = v.global_transform.affine_inverse() * o.global_position
		if p.y < 0.035:
			_falling.erase(f)
			(kitchen.get_node("Cuts").heap as Heap).lay(v, o, place_on(v, o, v.global_basis.inverse() * o.global_basis, o.global_position), [], 0.004)
	set_physics_process(not _falling.is_empty())


## a plate food is served on
static func is_one(it: Variant) -> bool:
	return is_instance_valid(it) and it is Item and (it.card.get("serves", false) or it.kind in ["plate", "flat_plate"])


## Does this go onto a plate? Any food does that isn't far too big for it, or still hangs on something
static func fits_on(v: Variant, o: Variant) -> bool:
	if not is_one(v) or not is_instance_valid(o) or not o is Item or o == v or is_one(o):
		return false
	var it := o as Item
	if it.card.has("hangs") or it.card.has("two") or it.card.has("fixed") or it is Animal or it is Dough:
		return false
	if not (it.card.get("food", false) or it.card.has("goes_in") or Ware.of(it).how == "bite" and Ware.can(it)):
		return false
	return minf(it.wide(), it.round_part()) < (v as Item).round_part() * OVER


# ---------------------------------------------------------------- where food lies on one

const FULL := 0.085              # so high above the plate nothing more is laid on by itself

## Where this lies on a plate, seen from the plate: turned like `b` (seen from it too), near to `p` (in the world), on the clay where there is room, or
## else on top of what is lowest. Something long rests on the rim
static func place_on(v: Item, o: Item, b: Basis, p: Vector3) -> Transform3D:
	var inv := v.global_transform.affine_inverse()
	b = _calm(o, b)
	var own := _room(o, Transform3D(b, Vector3.ZERO))
	var lowest := minf(own.position.y, _solid_low(o, b))
	var there: Array[AABB] = []
	for q in (v.cargo if v.cargo else v.kitchen.riders(v)):
		if q != o and not q.afloat:
			var a := _room(q, inv * q.global_transform)
			there.append(AABB(a.position + Vector3(0.003, 0, 0.003), (a.size - Vector3(0.006, 0, 0.006)).max(Vector3.ONE * 0.001)))
	var inner := _inner(v)
	var c := own.get_center()
	var reach := maxf(own.size.x, own.size.z) * 0.5
	var far := maxf(0.0, v.round_part() * 0.88 - reach)
	var want := Vector2((inv * p).x, (inv * p).z)
	var least := INF
	var win := Vector3.ZERO
	for k in 70:
		var q := (want.limit_length(far) + Vector2.from_angle(k * 2.39996) * 0.018 * sqrt(k)).limit_length(far)
		var y: float = inner[0][1] - own.position.y
		for a in there:
			if absf(a.get_center().x - q.x) < (a.size.x + own.size.x) * 0.5 and absf(a.get_center().z - q.y) < (a.size.z + own.size.z) * 0.5:
				y = maxf(y, a.end.y - lowest)                       # never into what lies below: meat would push a thin bread out from under it
		var cost := (y + own.position.y) * 6.0 + q.distance_to(want)
		if cost < least:
			least = cost
			win = Vector3(q.x - c.x, y, q.y - c.z)
	if Vector2(win.x + c.x, win.z + c.z).length() + reach > well(v):      # its ends may be over the rim
		for at in _points(o, b):
			win.y = maxf(win.y, _high(inner, Vector2(at.x + win.x, at.z + win.z).length()) - at.y)
	return Transform3D(b, win + Vector3.UP * 0.0006)


## how far below its middle its solid body reaches, turned like this. That is rounder than what one sees, and may reach lower
static func _solid_low(o: Item, b: Basis) -> float:
	var low := INF
	for n: Node in o.get_children():
		var c := n as CollisionShape3D
		if c == null or c.disabled or c.shape == null:
			continue
		var t := Transform3D(b, Vector3.ZERO) * c.transform
		if c.shape is ConvexPolygonShape3D:
			for p: Vector3 in (c.shape as ConvexPolygonShape3D).points:
				low = minf(low, (t * p).y)
		elif c.shape is CapsuleShape3D:
			var s := c.shape as CapsuleShape3D
			low = minf(low, t.origin.y - absf(t.basis.y.y) * maxf(0.0, s.height * 0.5 - s.radius) - s.radius)
		elif c.shape is BoxShape3D:
			var h := (c.shape as BoxShape3D).size * 0.5
			low = minf(low, t.origin.y - absf(t.basis.x.y) * h.x - absf(t.basis.y.y) * h.y - absf(t.basis.z.y) * h.z)
	return low


## how much of the plate it takes, seen from there. A handful of shaved meat is drawn strip by strip and has no shape that says so
static func _room(o: Item, t: Transform3D) -> AABB:
	return t * AABB(Vector3(-0.062, 0, -0.062), Vector3(0.124, 0.034, 0.124)) if o is Shavings else Heap._box(o, t)


## Turned the little bit further until it lies still there, as it would after rolling over by itself: a leg on its flat side. Or it would roll off the plate
static func _calm(o: Item, b: Basis) -> Basis:
	if not o is Food or o.wide() < 0.03:
		return b
	var pts := (o as Food)._pts
	var heavy := o.center_of_mass
	if o.center_of_mass_mode != RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
		var body := PhysicsServer3D.body_get_direct_state(o.get_rid())
		heavy = body.center_of_mass_local if body else Vector3.ZERO
	var high := func(d: Vector3) -> float:
		var out := -INF
		for p in pts:
			out = maxf(out, p.dot(d))
		return out - heavy.dot(d)
	var down := b.inverse() * Vector3.DOWN
	var at_ := down
	var least: float = high.call(at_)
	for side: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var h: float = high.call(side)
		if h < least * 0.55:                                     # a long neck held upright: nobody stands it on its end on a plate
			least = h
			at_ = side
	for step: float in [0.30, 0.12, 0.05, 0.02]:
		for again in 6:
			var x := at_.cross(Vector3.UP if absf(at_.y) < 0.9 else Vector3.RIGHT).normalized()
			var z := at_.cross(x)
			var win := at_
			for i in 8:
				var d := (at_ + (x * cos(TAU * i / 8.0) + z * sin(TAU * i / 8.0)) * step).normalized()
				var h: float = high.call(d)
				if h < least - 1e-5:
					least = h
					win = d
			if win == at_:
				break
			at_ = win
	var turn := (b * at_).cross(Vector3.DOWN)
	return b if turn.length() < 0.002 else (Basis(turn.normalized(), (b * at_).angle_to(Vector3.DOWN)) * b).orthonormalized()


## is there room for one more, without building a tower?
static func has_room(v: Item, o: Item) -> bool:
	var t := place_on(v, o, v.global_basis.inverse() * o.global_basis, v.global_position)
	return v.cargo.is_empty() or Heap._box(o, t).position.y < FULL


## how far out its bottom is flat
static func well(v: Item) -> float:
	var inner := _inner(v)
	return float(inner[2 if inner.size() > 2 else 0][0])


## So much of a bend it takes for a bread to lie in it, 0 to 1. `high`: how high the whole bend lifts it, so far from the middle
static func sag(v: Item, high: Callable) -> float:
	var inner := _inner(v)
	var out := 0.0
	for row: Array in inner:
		if row[0] > 0.06:
			out = maxf(out, (float(row[1]) - float(inner[0][1]) + 0.001) / float(high.call(row[0])))
	return minf(out, 1.0)


static func _points(o: Item, b: Basis) -> PackedVector3Array:
	if o is Flatbread:                                        # soft: it follows the plate
		return PackedVector3Array()
	if o is Food:
		return Transform3D(b, Vector3.ZERO) * (o as Food)._pts
	var out := PackedVector3Array()
	var box := Heap._box(o, Transform3D(b, Vector3.ZERO))
	for i in 8:
		out.append(box.get_endpoint(i))
	return out


## its upper side from the middle outwards: [how far out, how high], ...
static func _inner(v: Item) -> Array:
	var first: Dictionary = v.card.solid[0]
	return v.card.get("holds", [[0.0, first.get("floor", 0.0)]] + first.get("wall", []))


static func _high(inner: Array, r: float) -> float:
	if r <= float(inner[0][0]):
		return inner[0][1]
	for i in inner.size() - 1:
		if r < float(inner[i + 1][0]):
			return lerpf(inner[i][1], inner[i + 1][1], (r - float(inner[i][0])) / (float(inner[i + 1][0]) - float(inner[i][0])))
	return -1.0                                              # out over the rim: nothing there


# ---------------------------------------------------------------- the pile

static func at(k: Kitchen) -> Plates:
	return k.get_node_or_null("Plates") as Plates


## of two that stand in each other the upper one: that is the one a hand takes, and the one something is laid on
static func top(it: Item) -> Item:
	var all := at(it.kitchen) if it.card.get("serves", false) else null
	if all == null or not it.holders.is_empty() or it.inside:
		return it
	for o in all.own():
		if o != it and o.holders.is_empty() and o.inside == null and o.global_position.y > it.global_position.y and o.global_position.y < it.global_position.y + UP * (MANY + 1) \
				and Vector2(o.global_position.x - it.global_position.x, o.global_position.z - it.global_position.z).length() < 0.03:
			it = o
	return it


func own() -> Array[Item]:
	var out: Array[Item] = []
	for i in MANY:
		var o: Variant = kitchen.by_id.get(FIRST + i)
		if is_instance_valid(o):
			out.append(o)
	return out


## does it stand in the pile?
func piled(it: Item) -> bool:
	var d := it.global_position - home(0).origin
	return it.holders.is_empty() and it.inside == null and it.carrier == null and it.boss != Guests.NOBODY and Vector2(d.x, d.z).length() < 0.03 and d.y > -0.01 and d.y < UP * MANY + 0.01


## The place on top of it, for this one. `more`: so many others are on their way there already
func next_home(it: Item, more := 0) -> Transform3D:
	var n := more
	for o in own():
		if o != it and piled(o) and not (piled(it) and o.global_position.y > it.global_position.y):
			n += 1
	return home(mini(n, MANY - 1))


## an empty one that is put down at the pile goes onto it
func home_for(it: Item, hit: Dictionary) -> Variant:
	if it.kind != "dinner_plate" or it.cargo or hit.is_empty() or kitchen.ask("pours", it):
		return null
	var on: Variant = hit.collider
	var spot := home(0).origin
	var near := Vector2(hit.position.x - spot.x, hit.position.z - spot.z).length() < 0.12 and absf(hit.position.y - spot.y) < 0.14
	return next_home(it) if on is Item and on != it and on.kind == "dinner_plate" and piled(on) and on.cargo.is_empty() or near and not on is Item else null
