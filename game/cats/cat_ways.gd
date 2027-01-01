class_name CatWays
extends CatGrid
## Where on the ground of the camp a cat can walk, and where it may sit without being in anybody's way.
## Trunks, logs, water and the fire come from the camp itself (Clearing), stations and tables from the kitchen. What else stands about, a crate,
## a barrow, a horse, it finds by asking the solid shapes, a few squares in every step of the physics.

const CELL := 0.20
const FROM := Vector2(-9.6, -13.6)                # the piece of the land they live in: x, z
const TO := Vector2(8.0, 10.6)
const ROOM := 0.13                               # from its middle to anything
const LOW := 0.10                                # over the ground: lower things it steps over
const TALL := 0.34
const AT_ONCE := 2                               # squares looked at in one physics step: all of them in less than a minute,
const AT_FIRST := 60                             # but quicker the first time
const LANE := Rect2(-1.9, -2.35, 3.8, 1.65)      # where the cooks go to and fro behind the counter
const APART := 0.48                              # so far from where people stand, sit or work it sits down

var space: PhysicsDirectSpaceState3D
var kitchen: Kitchen
var _land := PackedInt32Array()                  # the squares where nothing of the land itself is in the way
var _things := {}                                # square: true. Something stands about there
var _turn := 0
var _rounds := 0
var _known := -1                                 # so many stations and tables are in the net
var _keep := PackedVector2Array()                # places people need: nobody sits there
var _body := _box(Vector3(0.17, TALL - LOW, 0.17))
var _bed := _box(Vector3(0.36, TALL - LOW, 0.36))
var _whole := _box(Vector3.ONE)


func _init(k: Kitchen) -> void:
	kitchen = k
	space = k.get_world_3d().direct_space_state
	lay(FROM, Vector2i((TO - FROM) / CELL) + Vector2i.ONE, CELL)
	_read_land()
	_keep_free()


func _keep_free() -> void:
	_keep.clear()
	for what: String in Places.GROUND:
		var g := Places.ground(what)
		for who: String in ["cook", "helper"]:
			if g.has(who):
				_keep.append(g[who])
	for t: String in Places.TABLES:
		_keep.append(Places.stand(t))
	var c := Clearing.camp()
	for s: Dictionary in c.seats:
		_keep.append(Vector2(s.stand[0], s.stand[2]))
		_keep.append(Vector2(s.at[0], s.at[2]))
	for p: Array in c.path_in:
		_keep.append(Vector2(p[0], p[2]))


static func _box(size: Vector3) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = BoxShape3D.new()
	(q.shape as BoxShape3D).size = size
	q.collision_mask = 1 | Item.LAYER
	return q


## what is there for good: the trunks, the logs, the fire, the water, the edge of the land
func _read_land() -> void:
	var c := Clearing.camp()
	grid.fill_solid_region(grid.region, true)
	var free := {}
	for y in _wide.y:
		for x in _wide.x:
			var p := grid.get_point_position(Vector2i(x, y))
			if Clearing.room_at(p) > 0.05 and Clearing.water_at(p) == -INF:
				free[Vector2i(x, y)] = true
	for r: Array in c.circles:
		_strike(free, Vector2(r[0], r[1]), r[2] + ROOM)
	for f: Array in [c.fire, c.camp_fire]:
		_strike(free, Vector2(f[0], f[2]), c.ring + 0.32)
	_strike(free, Vector2(c.embers[0], c.embers[2]), 0.42)
	for b: Dictionary in c.bars:
		var a := Vector2(b.a[0], b.a[2])
		var e := Vector2(b.b[0], b.b[2])
		var n := ceili(a.distance_to(e) / 0.15)
		for i in n + 1:
			_strike(free, a.lerp(e, float(i) / n), b.r + ROOM)
	for i: Vector2i in free:
		_land.append(i.y * _wide.x + i.x)


func _strike(free: Dictionary, p: Vector2, r: float) -> void:
	if p.x < FROM.x - r or p.y < FROM.y - r or p.x > TO.x + r or p.y > TO.y + r:
		return
	var a := cell(p - Vector2(r, r))
	var b := cell(p + Vector2(r, r))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			if grid.get_point_position(Vector2i(x, y)).distance_to(p) < r:
				free.erase(Vector2i(x, y))


func _at(i: int) -> Vector2i:
	return Vector2i(i % _wide.x, i / _wide.x)


## a few squares in every physics step; and all anew when a station has come or gone
func look() -> void:
	var many := kitchen.blocks.size() * 100 + kitchen.tables.size() + Places.times * 1000000      # a player has moved a station
	if many != _known:
		if _known >= 0 and many / 1000000 != _known / 1000000:
			_keep_free()
		_known = many
		_rounds = 0
		_turn = 0
		for i in _land:
			grid.set_point_solid(_at(i), _things.has(_at(i)) or _built(grid.get_point_position(_at(i))))
	for i in AT_ONCE if _rounds > 0 else AT_FIRST:
		var at := _at(_land[_turn])
		_turn += 1
		if _turn >= _land.size():
			_turn = 0
			_rounds += 1
		var p := grid.get_point_position(at)
		if _hits(_body, p):
			_things[at] = true
		else:
			_things.erase(at)
		grid.set_point_solid(at, _things.has(at) or _built(p))
		grid.set_point_weight_scale(at, 2.5 if LANE.has_point(p) else 1.0)      # through there only if it has to


func _built(p: Vector2) -> bool:
	for t in kitchen.tables:
		if t.gap(p) < ROOM:
			return true
	for b in kitchen.blocks:
		if p.distance_squared_to(Vector2(b.x, b.y)) < pow(maxf(b.z - 0.12, 0.05), 2.0):
			return true
	return false


func _hits(q: PhysicsShapeQueryParameters3D, p: Vector2) -> bool:
	q.transform.origin = Vector3(p.x, Clearing.high(p) + (LOW + TALL) * 0.5, p.y)
	return not space.intersect_shape(q, 1).is_empty()


func clear(p: Vector2) -> bool:
	return not grid.is_point_solid(cell(p))


## nobody needs this place
func calm(p: Vector2, apart := APART, in_lane := false) -> bool:
	if LANE.has_point(p) and not in_lane:
		return false
	for k in _keep:
		if k.distance_squared_to(p) < apart * apart:
			return false
	return true


## is there room for a whole body that lies at this place and looks there? ahead, behind: how far it reaches
func fits(p: Vector2, look: float, ahead: float, behind: float) -> bool:
	var on := Vector2(-sin(look), -cos(look))
	for k: float in [ahead, 0.0, -behind]:
		if _built(p + on * k):
			return false
	var d := kitchen.get_node_or_null("CatDish") as Node3D
	if d:                                                    # the wood round their dish is lower than what the boxes here notice
		var at := Vector2(d.global_position.x, d.global_position.z)
		if Geometry2D.get_closest_point_to_segment(at, p + on * ahead, p - on * behind).distance_to(at) < CatDish.WOOD + 0.12:
			return false
	(_whole.shape as BoxShape3D).size = Vector3(0.30, TALL - LOW, ahead + behind)
	_whole.transform.basis = Basis(Vector3.UP, look)
	return not _hits(_whole, p + on * (ahead - behind) * 0.5)


## the best of some places round here, at least and at most so far away. `cost`: how little it likes one, INF is never. INF: there is none
func place(around: Vector2, least: float, most: float, cost: Callable, luck: RandomNumberGenerator, apart := APART, in_lane := false, tries := 40) -> Vector2:
	var all: Array[Vector3] = []
	for i in tries:
		var p := around + Vector2.from_angle(luck.randf() * TAU) * sqrt(luck.randf_range(least * least, most * most))
		if p.x < FROM.x or p.y < FROM.y or p.x > TO.x or p.y > TO.y or not clear(p) or not calm(p, apart, in_lane):
			continue
		var much: float = cost.call(p)
		if much < INF:
			all.append(Vector3(much, p.x, p.y))
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	for a in all:
		if not _hits(_bed, Vector2(a.y, a.z)):
			return Vector2(a.y, a.z)
	return Vector2.INF


## is the way still open?
func open(along: PackedVector2Array, from: Vector2) -> bool:
	var a := from
	for b in along:
		var n := ceili(a.distance_to(b) / CELL)
		for i in range(1, n + 1):
			var p := a.lerp(b, float(i) / n)
			if p.distance_to(from) > 1.5:                    # what is further away can wait
				return true
			if cell(p) != cell(from) and grid.is_point_solid(cell(p)) and _hits(_body, p):
				return false
		a = b
	return true
