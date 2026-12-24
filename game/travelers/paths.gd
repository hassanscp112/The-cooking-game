class_name Paths
## Where a traveler can walk: round the fire, the pot's legs, the logs and the trunks. Everything is read from the camp itself
## (Clearing.camp()), so nothing here has to change when a log or the road is moved.

const CELL := 0.2
const FROM := Vector2(-5.0, 0.9)                 # the piece of the camp that has to be searched; the road is simply followed
const TO := Vector2(5.0, 11.4)
const ROOM := 0.27                               # from its middle to anything
const POT := 1.32                                # the legs over the fire stand in here
const FAR := 19.0                                # so far down the road the mist has it

static var _grid: AStarGrid2D
static var _circles: Array[Vector3] = []         # x, z, radius
static var _bars := []                           # [from, to, radius]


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


static func height(p: Vector3) -> float:
	return Clearing.high(Vector2(p.x, p.z))


## out of the mist, down the road and up to the camp; and on along the road, the other way
static func way_in() -> Array:
	return _road(1.0) + _path_in()


static func way_out() -> Array:
	var in_ := _path_in()
	in_.reverse()
	var road := _road(-1.0)
	road.reverse()
	return in_ + road


static func _path_in() -> Array:
	var out := []
	for v: Array in Clearing.camp().path_in:
		out.append(Vector3(v[0], 0, v[2]))
	return [out[0], out[out.size() / 2], out[-1]]


## one end of the road, from far away to where the path into the camp leaves it. It walks on the camp's side of the middle
static func _road(end: float) -> Array:
	var c := Clearing.camp()
	var turn := Vector2(c.path_in[0][0], c.path_in[0][2])
	var out := []
	var last := Vector2.INF
	var list: Array = c.road.duplicate()
	list.sort_custom(func(p: Array, q: Array) -> bool: return p[0] * end > q[0] * end)
	for v: Array in list:
		var p := Vector2(v[0], v[1])
		var d := p.distance_to(turn)
		if d < FAR and d > 2.2 and (p.x - turn.x) * end > 0.0 and p.distance_to(last) > 1.9:
			out.append(Vector3(p.x, 0, p.y - 0.35))
			last = p
	return out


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
	_circles.append(Vector3(c.fire[0], c.fire[2], POT - ROOM))
	var all := Rect2(FROM, TO - FROM).grow(2.0)
	for r: Array in c.circles:
		if all.has_point(Vector2(r[0], r[1])):
			_circles.append(Vector3(r[0], r[1], r[2]))
	for b: Dictionary in c.bars:
		var x := Vector2(b.a[0], b.a[2])
		var y := Vector2(b.b[0], b.b[2])
		if all.has_point(x) or all.has_point(y):
			_bars.append([x, y, float(b.r)])


static func _net() -> AStarGrid2D:
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(Vector2i.ZERO, Vector2i((TO - FROM) / CELL))
		_grid.cell_size = Vector2(CELL, CELL)
		_grid.offset = FROM
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for y in _grid.region.size.y:
			for x in _grid.region.size.x:
				var i := Vector2i(x, y)
				if not open(_grid.get_point_position(i)):
					_grid.set_point_solid(i)
	return _grid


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
		for k in range(i, steps.size()):
			if _clear(here, steps[k]):
				far = k
		here = steps[far]
		out.append(Vector3(here.x, 0, here.y))
		i = far + 1
	return out


static func _clear(a: Vector2, b: Vector2) -> bool:
	var n := maxi(2, ceili(a.distance_to(b) / 0.1))
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if not open(p, ROOM - 0.03) and p.distance_to(a) > 0.35 and p.distance_to(b) > 0.35:
			return false
	return true
