class_name CatPaths
extends RefCounted
## Where on the counter a kitten fits, and how it gets there between everything that stands around.
## It asks the solid shapes, so it knows every station, crate and bowl without a list, also those that are built later.

const CELL := 0.06                              # so fine that the narrow way between the board and the edge counts
const HALF := Vector2(1.62, 0.665)               # so far out its feet may stand
const LOW := 0.055                               # it steps over a spoon and walks across a board
const TALL := 0.27
const AT_ONCE := 18                              # places looked at in one physics step: the whole counter in about a second
const SITS := 0.125                              # round place it needs to sit or lie in
const REACH := 1.1                               # so far it hops at most,
const HIGHEST := 0.42                            # and so high: over a pot, not over the tall jugs
const STEP := 1.8                                # a detour as long as this is better than a step onto something

var space: PhysicsDirectSpaceState3D
var grid := AStarGrid2D.new()
var _wide := Vector2i(int(HALF.x / CELL) * 2 + 1, int(HALF.y / CELL) * 2 + 1)
var _turn := 0
var _high := _box(Vector3(0.082, TALL - LOW, 0.082))
var _flat := _box(Vector3(0.082, LOW - 0.012, 0.082))
var _round := _can(SITS)
var _above := _box(Vector3(0.16, 0.30, 0.16))


func _init(world: World3D) -> void:
	space = world.direct_space_state
	grid.region = Rect2i(Vector2i.ZERO, _wide)
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = -Vector2(_wide - Vector2i.ONE) * 0.5 * CELL
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()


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


func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p - grid.offset) / CELL).round()).clamp(Vector2i.ZERO, _wide - Vector2i.ONE)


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


## does something stand between these eyes and a kitten that sits here?
func hidden(p: Vector2, eyes: Vector3) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(eyes, Vector3(p.x, Kitchen.TOP + 0.13, p.y), 1 | Item.LAYER)).is_empty()


## the way there, without corners. Empty: there is none. `near`: then as near as one gets
func way(from: Vector2, to: Vector2, near := false) -> PackedVector2Array:
	var a := cell(from)
	var b := cell(to)
	if a == b:
		return PackedVector2Array([to])
	var shut := grid.is_point_solid(a)                       # something was put down right on it: it still gets out
	grid.set_point_solid(a, false)
	var p := grid.get_point_path(a, b, near)
	grid.set_point_solid(a, shut)
	if p.size() < 2:
		return PackedVector2Array()
	p[0] = from
	if cell(p[p.size() - 1]) == b:
		p[p.size() - 1] = to
	var short := PackedVector2Array([p[0]])                  # straight on wherever nothing is in between
	var k := 0
	while k < p.size() - 1:
		var far := k + 1
		var round_ := 0.0                                    # how much the way is so far, corner by corner
		for j in range(k + 1, p.size()):
			round_ += _much(p[j - 1], p[j])
			if j > k + 1 and _much(p[k], p[j]) <= round_ * 1.03:
				far = j
		short.append(p[far])
		k = far
	var soft := PackedVector2Array()
	for i in range(1, short.size()):
		if i < short.size() - 1:
			var most := CELL * 0.8
			soft.append(short[i] + (short[i - 1] - short[i]).limit_length(most))
			soft.append(short[i] + (short[i + 1] - short[i]).limit_length(most))
		else:
			soft.append(short[i])
	return soft


## there is no way from here to `to`: the nearest free place to hop to over whatever stands around, and in y how high it has to jump. INF: none.
## It must be one from where it can walk on. `any`: or else simply the nearest
func hop(from: Vector2, to: Vector2, any := false) -> Vector3:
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
		var high := _jump(from, p)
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


## how long the straight way is, counting more what it has to step over. INF: something stands there
func _much(a: Vector2, b: Vector2) -> float:
	var n := maxi(1, ceili(a.distance_to(b) / (CELL * 0.5)))
	var sum := 0.0
	for i in range(1, n + 1):
		var c := cell(a.lerp(b, float(i) / n))
		if i < n and grid.is_point_solid(c):
			return INF
		sum += grid.get_point_weight_scale(c)
	return sum / n * a.distance_to(b)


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
