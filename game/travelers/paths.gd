class_name Paths
## Where a traveler can walk: round the fire, the pot's legs, the logs and the trunks. Everything is read from the camp itself
## (Clearing.camp()), so nothing here has to change when a log or the road is moved.

const CELL := 0.2
const FROM := Vector2(-6.0, 0.6)                 # the piece of the camp that has to be searched; the road is simply followed
const TO := Vector2(6.0, 15.4)
const ROOM := 0.27                               # from its middle to anything
const FIRE := 1.32                               # nobody comes nearer to the middle of their fire: the legs over it stand in here
const CLOSE := 0.61                              # so far from its parent a child sits,
const SMALL := 0.36                              # with its feet so far in front of the log's middle
const BEYOND := 7.0                              # they come from so far behind the gate, and go as far

static var _grid: AStarGrid2D
static var _circles: Array[Vector3] = []         # x, z, radius
static var _bars := []                           # [from, to, radius]
static var _more: Array[Vector3] = []            # from the kitchen
static var _tables: Array[Table] = []            # and its tables, those on this side of the cart


## the seats as a traveler needs them: at (where its feet are when it sits), stand (before the log), face, high (above its feet)
static func seats() -> Array:
	var out := []
	for s: Dictionary in Clearing.camp().seats:
		var on := Vector3(s.at[0], 0, s.at[2])
		var stand := Vector3(s.stand[0], 0, s.stand[2])
		var ahead := (stand - on).normalized()
		var at := on + ahead * Body.BEHIND
		out.append({at = at, stand = stand, face = Body.yaw_to(ahead), high = float(s.high) - height(at), log = Clearing.camp().bars[int(s.log)]})
	return out


## A place for a child on the same log: `along` 1 or -1, on which side of this seat
static func small_seat(seat: Dictionary, along: float) -> Dictionary:
	var l: Dictionary = seat.log
	var a := Vector3(l.a[0], 0, l.a[2])
	var way := (Vector3(l.b[0], 0, l.b[2]) - a).normalized()
	var ahead := dir_of(seat)
	var on := a + way * ((seat.at as Vector3 - ahead * Body.BEHIND - a).dot(way) + along * CLOSE)
	var out := Vector3(way.z, 0, -way.x)
	if out.dot(ahead) < 0.0:
		out = -out
	var at := on + out * SMALL
	return {at = at, stand = on + out * 0.68, face = Body.yaw_to(out + (Clearing.CAMP * Vector3(1, 0, 1) - on).normalized() * 0.5), high = float(seat.high) + height(seat.at) - height(at), log = l, on = on}


static func dir_of(seat: Dictionary) -> Vector3:
	return Body.dir(seat.face)


## on the log, not half beside it
static func fits_on(seat: Dictionary) -> bool:
	var a := Vector2(seat.log.a[0], seat.log.a[2])
	var b := Vector2(seat.log.b[0], seat.log.b[2])
	var on := (Vector2(seat.on.x, seat.on.z) - a).dot((b - a).normalized())
	return on > 0.13 and on < a.distance_to(b) - 0.13


static func height(p: Vector3) -> float:
	return Clearing.high(Vector2(p.x, p.z))


## in through the East gate, down the road and up to the camp; and on along the road, out through the West gate
static func way_in() -> Array:
	return _road("East") + _path_in()


## what is left of it for somebody who is already on it. Nothing if it isn't on the road any more
static func rest_of_way_in(from: Vector3) -> Array:
	var road := way_in()
	var p := Vector2(from.x, from.z)
	var best := 1.5
	var next := road.size()
	for i in road.size() - 1:
		var far := Geometry2D.get_closest_point_to_segment(p, Vector2(road[i].x, road[i].z), Vector2(road[i + 1].x, road[i + 1].z)).distance_to(p)
		if far < best:
			best = far
			next = i + 1
	return [] if p.distance_to(Vector2(road[-1].x, road[-1].z)) < 1.0 else road.slice(next)


static func way_out() -> Array:
	var in_ := _path_in()
	in_.reverse()
	var road := _road("West")
	road.reverse()
	return in_ + road


## and for somebody who doesn't stay: from the road it goes on along the road, past the camp
static func way_on(from: Vector3) -> Array:
	var road := _road("East")
	var p := Vector2(from.x, from.z)
	var best := 1.5
	var next := -1
	for i in road.size() - 1:
		var far := Geometry2D.get_closest_point_to_segment(p, Vector2(road[i].x, road[i].z), Vector2(road[i + 1].x, road[i + 1].z)).distance_to(p)
		if far < best:
			best = far
			next = i + 1
	if next < 0:
		return way_out()
	var on := _road("West")
	on.reverse()
	return road.slice(next) + on


static func _path_in() -> Array:
	var out := []
	for v: Array in Clearing.camp().path_in:
		out.append(Vector3(v[0], 0, v[2]))
	return [out[0], out[out.size() / 2], out[-1]]


## one end of the road, from behind its gate to where the path into the camp leaves it. It walks on the camp's side of the middle
static func _road(gate: String) -> Array:
	var c := Clearing.camp()
	var there: Array = c.gates.filter(func(d: Dictionary) -> bool: return d.name == gate)[0].at
	var turn := Vector2(c.path_in[0][0], c.path_in[0][2])
	var at := _near(c.road, turn)
	var to := _near(c.road, Vector2(there[0], there[2]))
	var step := signi(to - at)
	var out := []
	var last := turn
	var more := BEYOND
	var i := at
	while i >= 0 and i < c.road.size() and more > 0.0:
		var p := Vector2(c.road[i][0], c.road[i][1])
		if (i - to) * step > 0:
			more -= p.distance_to(Vector2(c.road[i - step][0], c.road[i - step][1]))
		if p.distance_to(last) > 2.0:
			out.append(Vector3(p.x, 0, p.y - 0.35))
			last = p
		i += step
	out.reverse()
	return out


static func _near(line: Array, p: Vector2) -> int:
	var best := 0
	for i in line.size():
		if p.distance_squared_to(Vector2(line[i][0], line[i][1])) < p.distance_squared_to(Vector2(line[best][0], line[best][1])):
			best = i
	return best


## what the kitchen puts in the way (x, z, radius), when a new station is there
static func avoid(blocks: Array[Vector3], tables: Array[Table] = []) -> void:
	if blocks != _more or tables.size() != _tables.size():
		_more = blocks.duplicate()
		_tables = tables.duplicate()
		_circles.clear()
		_bars.clear()
		_grid = null


## a station stands somewhere else now: look at all of it again
static func forget() -> void:
	_circles.clear()
	_bars.clear()
	_grid = null


static func open(p: Vector2, room := ROOM) -> bool:
	_read()
	for c in _circles:
		if Vector2(c.x, c.y).distance_to(p) < c.z + room:
			return false
	for b: Array in _bars:
		if Geometry2D.get_closest_point_to_segment(p, b[0], b[1]).distance_to(p) < b[2] + room:
			return false
	return true


static func _read() -> void:
	if _circles:
		return
	var c := Clearing.camp()
	_circles.append(Vector3(c.camp_fire[0], c.camp_fire[2], FIRE - ROOM))
	var all := Rect2(FROM, TO - FROM).grow(2.0)
	for r: Array in c.circles:
		if all.has_point(Vector2(r[0], r[1])):
			_circles.append(Vector3(r[0], r[1], r[2]))
	for r in _more:                                          # the ring round the fire already keeps it off what stands in there
		if all.has_point(Vector2(r.x, r.y)) and Vector2(r.x, r.y).distance_to(Vector2(c.camp_fire[0], c.camp_fire[2])) > FIRE:
			_circles.append(r)
	for b: Dictionary in c.bars:
		var x := Vector2(b.a[0], b.a[2])
		var y := Vector2(b.b[0], b.b[2])
		if all.has_point(x) or all.has_point(y):
			_bars.append([x, y, float(b.r)])
	for t in _tables:
		if is_instance_valid(t) and t.spot and all.has_point(t.at):
			var r := minf(t.half.x, t.half.y)
			var long := t.half - Vector2(r, r)
			_bars.append([t.out(-long), t.out(long), r])


static func _net() -> AStarGrid2D:
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(Vector2i.ZERO, Vector2i((TO - FROM) / CELL))
		_grid.cell_size = Vector2(CELL, CELL)
		_grid.offset = FROM
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		_read()                                               # everything marks the cells under it: the same as asking open() for each cell,
		for c in _circles:                                    # but that took as long as a whole picture of the game, whenever a station was moved
			_fill(Vector2(c.x, c.y), Vector2(c.x, c.y), c.z + ROOM)
		for bar: Array in _bars:
			_fill(bar[0], bar[1], bar[2] + ROOM)
	return _grid


## all cells of the grid that are nearer than `far` to this line
static func _fill(a: Vector2, b: Vector2, far: float) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(far)
	var from := Vector2i(((box.position - FROM) / CELL).floor()).max(Vector2i.ZERO)
	var to := Vector2i(((box.end - FROM) / CELL).ceil()).min(_grid.region.size - Vector2i.ONE)
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var i := Vector2i(x, y)
			var p := _grid.get_point_position(i)
			if not _grid.is_point_solid(i) and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < far:
				_grid.set_point_solid(i)


static func _cell(p: Vector2) -> Vector2i:
	var g := _net()
	var i := Vector2i(((p - FROM) / CELL).round()).clamp(Vector2i.ZERO, g.region.size - Vector2i.ONE)
	if not g.is_point_solid(i):
		return i
	var best := i
	var near := INF
	for y in range(-6, 7):
		for x in range(-6, 7):
			var k := i + Vector2i(x, y)
			if g.is_in_boundsv(k) and not g.is_point_solid(k) and g.get_point_position(k).distance_to(p) < near:
				near = g.get_point_position(k).distance_to(p)
				best = k
	return best


## the points between here and there, without the first one
static func way(from: Vector3, to: Vector3) -> Array:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	if _clear(a, b):
		return [to]
	var steps := _net().get_point_path(_cell(a), _cell(b))
	if steps.is_empty():
		return [to]
	steps.append(b)
	var out := []
	var here := a
	var i := 0
	while i < steps.size():                              # straight on as far as one can see
		var far := i
		for k in range(steps.size() - 1, i, -1):
			if _clear(here, steps[k]):
				far = k
				break
		here = steps[far]
		out.append(Vector3(here.x, 0, here.y))
		i = far + 1
	return out


## where to stand `far` from something, on the side one comes from if that is free
static func beside(p: Vector3, far: float, from: Vector3) -> Vector3:
	var a := atan2(from.x - p.x, from.z - p.z)
	for i in 16:
		var q := p + Vector3(sin(a), 0, cos(a)) * far
		if open(Vector2(q.x, q.z)):
			return q
		a += PI / 8.0 * (i + 1) * (1 if i % 2 else -1)
	return p + Vector3(sin(a), 0, cos(a)) * far


static func _clear(a: Vector2, b: Vector2) -> bool:
	_read()
	var room := ROOM - 0.03
	var circles: Array[Vector3] = []                          # only what stands beside this line has to be looked at step by step
	for c in _circles:
		var m := Vector2(c.x, c.y)
		if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < c.z + room:
			circles.append(c)
	var bars := []
	for bar: Array in _bars:
		var two := Geometry2D.get_closest_points_between_segments(a, b, bar[0], bar[1])
		if two[0].distance_to(two[1]) < bar[2] + room + 0.01:
			bars.append(bar)
	if circles.is_empty() and bars.is_empty():
		return true
	var n := maxi(2, ceili(a.distance_to(b) / 0.1))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if p.distance_to(a) <= 0.35 or p.distance_to(b) <= 0.35:
			continue
		for c in circles:
			if Vector2(c.x, c.y).distance_to(p) < c.z + room:
				return false
		for bar: Array in bars:
			if Geometry2D.get_closest_point_to_segment(p, bar[0], bar[1]).distance_to(p) < bar[2] + room:
				return false
	return true
