class_name Peel
extends Item
## The baker's long wooden shovel. Its zero is where the front hand holds it, the middle of its blade lies BLADE in front of that, at -z.
## A flat dough or a pizza lies on it, or as many breads as there is room for, and goes with it wherever it is carried. The motions are in
## input/jobs/oven_peel.gd. Whatever else shall go on it needs flat_round(): how much room it takes, metres from its middle, 0 for not now. If it is
## longer than wide, footprint() too: half as long along its x, without its round ends, and as round as those are.

const BLADE := 0.85
const HALF := 0.175                      # half as wide as its blade
const UNDER := 0.004                     # the blade reaches so far below its zero, and so far above it
const OVER := 0.009
const FRONT := -0.60                     # the hand may hold it from here, close behind the blade
const END := 0.36                        # to here
const MOST := 6                          # things on it at once
const HANGS := 0.025                     # a bread may stick out over the edge of the blade so far
const APART := 0.008                     # so far from each other they lie at least, metres



## is it a thing for the peel at all?
static func carries(it: Item) -> bool:
	return it is Dough or it != null and it.has_method("flat_round")


## so much room this takes on it, metres from its middle, or 0 if the blade can't go under it now
static func room_of(it: Item) -> float:
	if it is Dough:
		return it.radius if it.bend.is_empty() else 0.0
	return it.flat_round() if it.has_method("flat_round") else 0.0


## its outline as it lies there, seen from above: [end, end, radius]
static func print_of(it: Item, t: Transform3D) -> Array:
	var c := Vector2(t.origin.x, t.origin.z)
	if not it.has_method("footprint"):
		return [c, c, room_of(it)]
	var s: Vector2 = it.footprint()
	var x := Vector2(t.basis.x.x, t.basis.x.z).normalized() * s.x
	return [c - x, c + x, s.y]


## metres of air between two of them, seen from above
static func between(a: Array, b: Array) -> float:
	if Geometry2D.segment_intersects_segment(a[0], a[1], b[0], b[1]) != null:
		return -a[2] - b[2]
	var p := Geometry2D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return p[0].distance_to(p[1]) - a[2] - b[2]


## how far something reaches from the middle of the blade, to the side and along it, when it lies `off` from there. `b`: how the blade lies
static func reaches(it: Item, t: Transform3D, off: Vector2, b: Basis) -> Vector2:
	var pr := print_of(it, Transform3D(b.inverse() * t.basis, Vector3(off.x, 0, off.y)))
	return Vector2(_edge(pr, 0), _edge(pr, 1))


## Where on the blade there is room for one more: [from its middle to the side and along it, how far it has to turn to lie like the first], or null.
## `b`: how the blade lies when it comes there
func room_for(it: Item, b: Basis) -> Variant:
	if it is Dough or cargo.any(func(o: Item) -> bool: return o is Dough) or cargo.size() >= MOST:
		return null
	var turn := 0.0
	var mine := b.inverse() * it.global_transform.basis
	for o in cargo:
		if _longish(o) and _longish(it):
			var x := Vector2(mine.x.x, mine.x.z)
			var y := Vector2(o.seat.basis.x.x, o.seat.basis.x.z)
			turn = -x.angle_to(y if x.dot(y) > 0.0 else -y)
			break
	var asked := [it.id, cargo.size(), snappedf(turn, 0.05), snappedf(mine.x.x, 0.05)]
	if asked == _asked:
		return _answer
	_asked = asked
	_answer = null
	mine = Basis(Vector3.UP, turn) * mine
	var there := cargo.map(func(o: Item) -> Array: return print_of(o, Transform3D(o.seat.basis, o.seat.origin + Vector3(0, 0, BLADE))))
	if _places.is_empty():                                   # the nearest to the middle first, rather beside each other than behind
		for i in range(-14, 15):
			for j in range(-14, 15):
				_places.append(Vector2(i, j) * 0.01)
		_places.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.length() + absf(p.y) * 0.1 < q.length() + absf(q.y) * 0.1)
	for off in _places:
		var pr := print_of(it, Transform3D(mine, Vector3(off.x, 0, off.y)))
		if maxf(_edge(pr, 0), _edge(pr, 1)) < HALF + HANGS and there.all(func(o: Array) -> bool: return between(pr, o) > APART):
			_answer = [off, turn]
			break
	return _answer


func _longish(it: Item) -> bool:
	return it.has_method("footprint") and it.footprint().x > 0.008


static func _edge(pr: Array, axis: int) -> float:
	return maxf(absf(pr[0][axis]), absf(pr[1][axis])) + pr[2]


var _asked := []
var _answer: Variant = null
static var _places: Array[Vector2] = []


func wide() -> float:
	return 0.10


## where the hand goes when it is `s` behind the zero
func grip_at(s: float, side: float, arm: Vector3) -> Transform3D:
	return Grips.best(card, side, Vector3(0, 0.014, clampf(s, FRONT, END)), arm)


func use_grip(side: float, _was: Transform3D, arm: Vector3) -> Transform3D:
	return grip_at(0.0, side, arm)


## the peel, when the middle of its blade is here and its handle points that way; `up`: how much the handle rises, radians
static func posed(blade: Vector3, way: Vector3, up := 0.0) -> Transform3D:
	var z := (way * cos(up) + Vector3.UP * sin(up)).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z), blade + z * BLADE)


func blade() -> Vector3:
	return global_transform * Vector3(0, 0, -BLADE)


func empty_out() -> void:
	super()
	piled = false


func _physics_process(dt: float) -> void:
	if mine() and not freeze and Clearing.over(global_position) < 0.6:    # fell to the ground: back to its place at the oven
		_lost += dt
		if _lost > 1.6:
			_lost = 0.0
			lean()
		return
	super(dt)


## it leans at the oven again
func lean() -> void:
	global_transform = home
	shelve(true)
	reset_physics_interpolation()
	kitchen._still[id] = false
