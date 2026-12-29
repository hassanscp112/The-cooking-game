class_name Throng
extends Node3D
## Many of one kind (trees, stones, tufts of grass), sorted into squares. The squares near the eye get the fine shape, those behind them a plainer one,
## and the far ones only a picture (lands/sprite.gdshader). Nothing is drawn that lies behind one's back.

const ONLY_MIRROR := 1 << 11
const BLOCK := 4                                             # so many squares by so many are looked at together
const WHOLE := 512.0                                         # a square of a country, see plot.gd
const ENDS := 128.0                                          # the squares by which single trees turn into clumps
const ROW := 20                                              # numbers for each: three rows of its place, a colour that stays white (without it this renderer reads rubbish), four for luck and its picture
var _cells := []                                             # [middle, how far it reaches, rows, middle of its square on the map]
var _cell := 0.0
var _until: Array = []                                       # how far each fineness goes
var _many: Array = []                                        # what draws each fineness: [node, multimesh] pairs
var _at := Vector3.INF
var _way := Vector3.ZERO
var _fov := 0.0
var _blocks := []                                            # blocks of squares: [room, smallest and biggest middle (z and y changed places), who is in it, middle, reach]
var _has: Array[PackedInt32Array] = []                       # which squares it shows now, for each fineness
var _ends := 0.0                                             # beyond this somebody else shows the same in clumps (a country's far land), 0: never
var gives_way := false                                       # it stands on a country's far land and makes room for the squares that are up
var without := {}                                            # those squares (Vector2i)


## its squares, cut out of all rows, and blocks of four by four of them. Only numbers, so it may happen beside the game
static func squares_of(told: Dictionary, rows: PackedFloat32Array) -> Dictionary:
	var cell: float = told.get("cell", 0.0)
	var out := []
	var blocks := {}
	for c: Array in told.cells:                              # x, y, z, reach, first, many
		var mid := Vector3(c[0], c[1], c[2])
		var on_map := (Vector2(floorf(c[0] / cell), floorf(c[2] / cell)) + Vector2(0.5, 0.5)) * cell if cell > 0.0 else Vector2(c[0], c[2])
		var key := Vector2i((on_map / maxf(cell * BLOCK, 64.0)).floor())
		if not blocks.has(key):
			blocks[key] = [AABB(mid, Vector3.ZERO), Vector3.INF, -Vector3.INF, PackedInt32Array(), Vector3.ZERO, 0.0]
		var b: Array = blocks[key]
		b[0] = b[0].merge(AABB(mid - Vector3.ONE * c[3], Vector3.ONE * c[3] * 2.0))
		b[1] = b[1].min(Vector3(on_map.x, on_map.y, mid.y))
		b[2] = b[2].max(Vector3(on_map.x, on_map.y, mid.y))
		b[3].append(out.size())
		out.append([mid, float(c[3]), rows.slice(int(c[4]) * ROW, int(c[4] + c[5]) * ROW), on_map])
	var room: AABB = blocks.values()[0][0]
	for b: Array in blocks.values():
		room = room.merge(b[0])
		b[4] = b[0].get_center()
		for k: int in b[3]:                                   # a ball round it all
			b[5] = maxf(b[5], b[4].distance_to(out[k][0]) + out[k][1])
	return {cells = out, blocks = blocks.values(), room = room}


func set_up(told: Dictionary, rows: PackedFloat32Array, kinds: Dictionary, mat: Callable, mirrored: Array) -> void:
	name = told.name
	_until = told.until
	_cell = told.get("cell", 0.0)
	_ends = told.get("ends", 0.0)
	gives_way = told.get("gives_way", false)
	var all: Dictionary = told.squares if told.has("squares") else squares_of(told, rows)
	_cells = all.cells
	_blocks = all.blocks
	var room: AABB = all.room
	for l: Array in told.lods:
		var pieces := []
		for part: String in l:
			var paint: String = told.paint if part == "sprite" else kinds[part][1]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = _quad() if part == "sprite" else kinds[part][0]
			mm.custom_aabb = room
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = mat.call(paint)
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.layers = 2
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # or it would let trees glide from one row of the buffer to the next, and keep everything twice
			if mirrored.has(paint):
				n.layers |= Mirror.LAYER
			add_child(n)
			pieces.append([n, mm])
		_many.append(pieces)


static func _quad() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## sorts them anew when the eye has moved or turned. True: it had to
func see(cam: Camera3D) -> bool:
	var p := cam.global_position
	var w := -cam.global_basis.z
	if p.distance_to(_at) < 2.5 and w.dot(_way) > 0.99 and absf(cam.fov - _fov) < 1.0:
		return false
	_at = p
	_way = w
	_fov = cam.fov
	var got: Array[PackedInt32Array] = []                    # which squares each fineness gets
	for l in _many:
		got.append(PackedInt32Array())
	var half := deg_to_rad(cam.fov) * 0.5
	var wide := atan(tan(half) * 1.7778) + 0.20
	var q := Vector2(p.x, p.z)
	for b: Array in _blocks:                                 # most blocks lie behind one's back or are all of one fineness: that spares looking at every square
		var corner := Vector2(b[1].x, b[1].y)
		if without and without.has(Vector2i((corner / WHOLE).floor())):
			continue
		if _ends > 0.0 and q.distance_to(((corner / ENDS).floor() + Vector2(0.5, 0.5)) * ENDS) - ENDS * 0.71 >= _ends:
			continue
		var band := _band(b[1], b[2], p, q) if _cell > 0.0 else -1
		if band >= _many.size():
			continue
		var to: Vector3 = b[4] - p
		var d := to.length()
		var in_it: bool = d < b[5]
		if not in_it:
			var off := w.angle_to(to)
			var reach := asin(b[5] / d)
			if off > wide + reach:
				continue
			if band >= 0 and off < wide - reach:
				got[band].append_array(b[3])
				continue
		for k: int in b[3]:
			var c: Array = _cells[k]
			to = c[0] - p
			d = to.length()
			var near: float = d - c[1]
			if near > 0.0 and w.angle_to(to) > wide + asin(minf(c[1] / d, 1.0)):
				continue
			if band >= 0:
				got[band].append(k)
				continue
			if _cell > 0.0:                                    # by the square and not by who stands in it: a tree's shape and its picture may be two crowds, and one must begin where the other ends
				near = maxf(q.distance_to(c[3]) - _cell * 0.71, absf(to.y) - 40.0)
			for i in _until.size():
				if near < _until[i]:
					got[i].append(k)
					break
	_put(got)
	return true


func _put(got: Array[PackedInt32Array]) -> void:
	for i in _many.size():
		if _has.size() > i and got[i] == _has[i]:              # mostly nothing has changed, and handing the rows over is the dear part
			continue
		var rows := PackedFloat32Array()
		for k in got[i]:
			rows.append_array(_cells[k][2])
		for one: Array in _many[i]:
			one[0].visible = rows.size() > 0                     # with none of them it would still draw its shape once
			one[1].instance_count = rows.size() / ROW
			if rows:
				one[1].buffer = rows
	_has = got


## the one fineness all of a block has, or -1 if it has several. One more than there are: too far away for anything
func _band(least: Vector3, most: Vector3, p: Vector3, q: Vector2) -> int:
	var low := Vector2(maxf(maxf(least.x - q.x, q.x - most.x), 0.0), maxf(maxf(least.y - q.y, q.y - most.y), 0.0)).length() - _cell * 0.71
	var high := Vector2(maxf(absf(least.x - q.x), absf(most.x - q.x)), maxf(absf(least.y - q.y), absf(most.y - q.y))).length() - _cell * 0.71
	low = maxf(low, maxf(maxf(least.z - p.y, p.y - most.z), 0.0) - 40.0)
	high = maxf(high, maxf(absf(least.z - p.y), absf(most.z - p.y)) - 40.0)
	for i in _until.size():
		if low < _until[i]:
			return i if high < _until[i] else -1
	return _many.size()
