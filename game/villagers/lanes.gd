class_name Lanes
## How somebody of the village gets from one place to another on foot: round the houses, rather in the middle of a lane than along a wall, and on its
## right side where there is room for two. Worked out once from Clearing.room_at(), beside the game: covers() begins it, whoever asks first waits.

const CELL := 0.5
const BODY := 0.22                         # metres: closer to a wall nobody goes, unless the way ends there
const EASY := 0.9                          # with so much room on both sides it is as good as in the middle
const RIGHT := 0.50                        # so far beside the middle
const AROUND := 8.0                        # metres round the places they go to
static var _net: AStarGrid2D
static var _where := Rect2(40, 24, 66, 40)
static var _work := -1


## all the places they go to lie in there
static func covers(where: Rect2) -> void:
	if _net and _where.encloses(where):
		return
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)
	_net = null
	_where = where.grow(AROUND)
	_work = WorkerThreadPool.add_task(_makes)


static func _made() -> AStarGrid2D:
	if _work >= 0:
		WorkerThreadPool.wait_for_task_completion(_work)
		_work = -1
	if _net == null:
		_makes()
	return _net


static func _makes() -> void:
	var size := Rect2i(Vector2i((_where.position / CELL).floor()), Vector2i((_where.size / CELL).ceil()))
	_net = AStarGrid2D.new()
	_net.region = size
	_net.cell_size = Vector2(CELL, CELL)
	_net.offset = Vector2(CELL, CELL) * 0.5
	_net.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_net.update()
	for x in range(size.position.x, size.end.x):
		for y in range(size.position.y, size.end.y):
			var c := Vector2i(x, y)
			var room := Clearing.room_at(_net.get_point_position(c))
			if room < BODY:
				_net.set_point_solid(c)
			else:
				_net.set_point_weight_scale(c, 1.0 + 3.0 * (1.0 - clampf(room / EASY, 0.0, 1.0)))
	_shuts_pockets()


## a corner behind a porch that nobody gets out of is no place to begin from: only what hangs together with the most of the village stays open
static func _shuts_pockets() -> void:
	var seen := {}
	var most := {}
	var r := _net.region
	for x in range(r.position.x, r.end.x):
		for y in range(r.position.y, r.end.y):
			var first := Vector2i(x, y)
			if seen.has(first) or _net.is_point_solid(first):
				continue
			var here := {first: true}
			var open: Array[Vector2i] = [first]
			while open:
				var c: Vector2i = open.pop_back()
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n := c + d
					if r.has_point(n) and not here.has(n) and not _net.is_point_solid(n):
						here[n] = true
						open.append(n)
			seen.merge(here)
			if here.size() > most.size():
				most = here
	for c: Vector2i in seen:
		if not most.has(c):
			_net.set_point_solid(c)


## the way as points to walk through. The last one is `to`
static func way(from: Vector3, to: Vector3) -> Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	if open_between(a, b):
		return [to]
	var steps := _made().get_point_path(_open_near(a), _open_near(b), true)
	if steps.is_empty():
		return [to]
	var line: Array[Vector2] = [a]                                          # straight on as long as nothing is in between
	var i := 0
	while i < steps.size():
		var j := mini(i + 14, steps.size() - 1)
		while j > i and not open_between(line[-1], steps[j]):
			j -= 1
		line.append(steps[j])
		i = j + 1
	while line.size() > 2 and open_between(line[-2], b):
		line.pop_back()
	line.append(b)
	var out := []
	for k in range(1, line.size() - 1):
		var d := (line[k + 1] - line[k - 1]).normalized()
		var p := line[k] + Vector2(-d.y, d.x) * RIGHT
		if Clearing.room_at(p) < 0.35 or not open_between(Vector2(out[-1].x, out[-1].z) if out else a, p) or not open_between(p, line[k + 1]):
			p = line[k]
		out.append(Vector3(p.x, 0, p.y))
	var first := _round_the_frame(a, line[1])
	if first != Vector2.INF:
		out.push_front(Vector3(first.x, 0, first.y))
	var last := _round_the_frame(b, line[-2])
	if last != Vector2.INF:
		out.append(Vector3(last.x, 0, last.y))
	return out + [to]


## the first two steps out of a narrow door: a point between that has more room than the straight line, INF if that one is good
static func _round_the_frame(door: Vector2, lane: Vector2) -> Vector2:
	var far := minf(door.distance_to(lane), 1.4)
	var d := (lane - door).normalized()
	var best := _least_room(door, door + d * far)
	var out := Vector2.INF
	if best > BODY:
		return out
	for i in range(1, 5):
		for side: float in [-0.45, -0.3, -0.15, 0.15, 0.3, 0.45]:
			var p := door + d * far * i / 5.0 + Vector2(-d.y, d.x) * side
			var room := minf(_least_room(door, p), _least_room(p, door + d * far))
			if room > best + 0.02:
				best = room
				out = p
	return out


static func _least_room(a: Vector2, b: Vector2) -> float:
	var least := INF
	for i in 9:
		least = minf(least, Clearing.room_at(a.lerp(b, i / 8.0)))
	return least


## can one walk there in a straight line? The first and the last steps may be close to a wall
static func open_between(a: Vector2, b: Vector2) -> bool:
	var long := a.distance_to(b)
	var n := maxi(1, int(long / 0.2))
	for i in n + 1:
		var p := a.lerp(b, i / float(n))
		if Clearing.room_at(p) < (BODY if minf(p.distance_to(a), p.distance_to(b)) > 0.6 else -0.05):
			return false
	return true


static func _open_near(p: Vector2) -> Vector2i:
	var net := _made()
	var c := Vector2i((p / CELL).floor())
	var best := c
	var least := INF
	for x in range(-3, 4):
		for y in range(-3, 4):
			var q := c + Vector2i(x, y)
			if net.is_in_boundsv(q) and not net.is_point_solid(q):
				var o := net.get_point_position(q)
				var far := o.distance_to(p) + (0.0 if open_between(p, o) else 10.0)
				for i in range(1, 5):                                       # straight out of the door, not along its frame
					far += 4.0 * maxf(0.0, BODY - Clearing.room_at(p.lerp(o, i / 5.0)))
				if far < least:
					least = far
					best = q
	return best
