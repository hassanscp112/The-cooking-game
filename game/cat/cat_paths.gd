class_name CatPaths
extends CatGrid
## Where on the counter a kitten fits, and how it gets there between everything that stands around.
## It asks the solid shapes, so it knows every station, crate and bowl without a list, also those that are built later.

const CELL := 0.06                              # so fine that the narrow way between the board and the edge counts
static var HALF: Vector2:                        # so far out its feet may stand
	get:
		return Kitchen.TABLE - Vector2(0.10, 0.075)
const LOW := 0.055                               # it steps over a spoon and walks across a board
const TALL := 0.27
const AT_ONCE := 10                              # places looked at in one physics step: the whole counter in about two seconds
const SITS := 0.125                              # round place it needs to sit or lie in
const REACH := 1.1                               # so far it hops at most,
const HIGHEST := 0.42                            # and so high: over a pot, not over the tall jugs
const STEP := 1.8                                # a detour as long as this is better than a step onto something

var space: PhysicsDirectSpaceState3D
var _turn := 0
var _high := _box(Vector3(0.082, TALL - LOW, 0.082))
var _flat := _box(Vector3(0.082, LOW - 0.012, 0.082))
var _round := _can(SITS)
var _above := _box(Vector3(0.16, 0.30, 0.16))
var _flying := _box(Vector3(0.11, 0.14, 0.11))


func _init(world: World3D) -> void:
	space = world.direct_space_state
	var many := Vector2i(int(HALF.x / CELL) * 2 + 1, int(HALF.y / CELL) * 2 + 1)
	lay(-Vector2(many - Vector2i.ONE) * 0.5 * CELL, many, CELL)


func _box(size: Vector3) -> PhysicsShapeQueryParameters3D:
	var s := BoxShape3D.new()
	s.size = size
	return _query(s)


func _can(r: float) -> PhysicsShapeQueryParameters3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = TALL - 0.012
	return _query(s)


func _query(s: Shape3D) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.margin = 0.0
	q.collision_mask = 1 | Item.LAYER
	return q


func _hits(q: PhysicsShapeQueryParameters3D, p: Vector2, from: float, to: float) -> bool:
	q.transform.origin = Vector3(p.x, Kitchen.TOP + (from + to) * 0.5, p.y)
	return not space.intersect_shape(q, 1).is_empty()


## a few places in every physics step
func look(times := AT_ONCE) -> void:
	for i in times:
		var c := Vector2i(_turn % _wide.x, _turn / _wide.x)
		_turn = (_turn + 1) % (_wide.x * _wide.y)
		_see(c)


## all of it at once: only at the start
func look_at_all() -> void:
	look(_wide.x * _wide.y)


func _see(c: Vector2i) -> void:
	var p := grid.get_point_position(c)
	var solid := _hits(_high, p, LOW, TALL)
	grid.set_point_solid(c, solid)
	if not solid:
		grid.set_point_weight_scale(c, STEP if _hits(_flat, p, 0.012, LOW) else 1.0)


## nothing stands or lies here, not even a spoon. `less`: it may be this much tighter
func roomy(p: Vector2, less := 0.0) -> bool:
	(_round.shape as CylinderShape3D).radius = SITS - less
	return not _hits(_round, p, 0.012, TALL)


## how high its feet are here
func ground(p: Vector2) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, Kitchen.TOP + LOW + 0.01, p.y), Vector3(p.x, Kitchen.TOP - 0.05, p.y), 1 | Item.LAYER)
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else Kitchen.TOP


## the best place there is. `cost`: how little it likes one, lower is better, INF is never
## On a full counter most places are too tight to sit on, so it tries many. `more`: what comes on top of that and takes longer to find out, never less than 0
func best(cost: Callable, more: Callable, tries := 400) -> Vector2:
	var all: Array[Vector3] = []
	for y in _wide.y:
		for x in _wide.x:
			var c := Vector2i(x, y)
			if not grid.is_point_solid(c):
				var p := grid.get_point_position(c)
				var much: float = cost.call(p)
				if much < INF:
					all.append(Vector3(much, p.x, p.y))
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var found := Vector2.INF
	var least := INF
	for a in all.slice(0, tries):
		if a.x >= least:
			break
		var p := Vector2(a.y, a.z)
		if roomy(p):
			var much: float = a.x + more.call(p)
			if much < least:
				least = much
				found = p
	return found


const SHOWN := [Vector2(0, 0.21), Vector2(-0.055, 0.17), Vector2(0.055, 0.17), Vector2(0, 0.12), Vector2(0, 0.07)]      # its head, both its cheeks, its chest and its paws: to the side and up
const LIES := [Vector2(-0.07, 0.11), Vector2(0, 0.12), Vector2(0.07, 0.11), Vector2(-0.07, 0.04), Vector2(0.07, 0.04)]          # and when it lies


## the same for somebody who also takes a step to the left and to the right: the cart's posts are thin
func hidden_round(p: Vector2, eyes: Vector3, lying := false) -> float:
	return (hidden(p, eyes, lying) * 2.0 + hidden(p, eyes + Vector3(-0.2, 0, 0), lying) + hidden(p, eyes + Vector3(0.2, 0, 0), lying)) / 4.0


## how much of a kitten that sits here these eyes don't see, because something stands before it: 0 to 1
func hidden(p: Vector2, eyes: Vector3, lying := false) -> float:
	var side := (p - Vector2(eyes.x, eyes.z)).normalized().orthogonal()
	var n := 0
	for s: Vector2 in LIES if lying else SHOWN:
		var q := p + side * s.x
		n += int(not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, Vector3(q.x, Kitchen.TOP + s.y, q.y), 1 | Item.LAYER)).is_empty())
	return n / 5.0


## there is no way from here to `to`: the nearest free place to hop to over whatever stands around, and in y how high it has to jump. INF: none.
## It must be one from where it can walk on. `any`: or else simply the nearest. `hard`: there is no easy way, so it looks closer, and higher
func hop(from: Vector2, to: Vector2, any := false, hard := false) -> Vector3:
	var all: Array[Vector3] = []
	for y in _wide.y:
		for x in _wide.x:
			var p := grid.get_point_position(Vector2i(x, y))
			var far := p.distance_to(from)
			if far > 0.12 and far < REACH and not grid.is_point_solid(Vector2i(x, y)):
				all.append(Vector3(far + 0.4 * p.distance_to(to), p.x, p.y))
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	var second := Vector3.INF
	var tries := 40
	for a in all:
		var p := Vector2(a.y, a.z)
		if not roomy(p, 0.02):
			continue
		var high := _leap(from, p) if hard else _jump(from, p)
		if high < INF:
			if not way(p, to).is_empty():
				return Vector3(p.x, high, p.y)
			if any and second == Vector3.INF:
				second = Vector3(p.x, high, p.y)
		tries -= 1
		if tries == 0:
			break
	return second


## how high the middle of such a jump has to be. INF: something is too tall, or hangs there
func _jump(a: Vector2, b: Vector2) -> float:
	var n := maxi(2, ceili(a.distance_to(b) / 0.05))
	var high := 0.09
	for i in range(1, n):
		var t := float(i) / n
		var p := a.lerp(b, t)
		if _hits(_above, p, 0.40, 0.70):
			return INF
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, Kitchen.TOP + 0.55, p.y), Vector3(p.x, Kitchen.TOP, p.y), 1 | Item.LAYER)
		var hit := space.intersect_ray(q)
		if hit and p.distance_to(a) > 0.09:                  # out of a bowl that was put down on it, it just climbs
			high = maxf(high, (hit.position.y - Kitchen.TOP + 0.02) / (4.0 * t * (1.0 - t)))
	return high if high <= HIGHEST else INF


## the same, looked at closely all along the leap: from the corner behind the slate it comes out only past its edge
func _leap(a: Vector2, b: Vector2) -> float:
	var up := ground(a) - Kitchen.TOP
	var on := ground(b) - Kitchen.TOP
	for high: float in [0.25, 0.42, 0.62]:
		var free := true
		for i in range(2, 15):
			var t := i / 16.0
			var y := lerpf(up, on, t) + 4.0 * high * t * (1.0 - t)
			if _hits(_flying, a.lerp(b, t), y + 0.03, y + 0.17):
				free = false
				break
		if free:
			return high
	return INF


## is the way still open?
func open(along: PackedVector2Array, from: Vector2) -> bool:
	var a := from
	for b in along:
		var n := ceili(a.distance_to(b) / CELL)
		for i in range(1, n + 1):
			var p := a.lerp(b, float(i) / n)
			if cell(p) != cell(from) and grid.is_point_solid(cell(p)) and _hits(_high, p, LOW, TALL):      # it may brush the corner of a full cell
				return false
		a = b
	return true
