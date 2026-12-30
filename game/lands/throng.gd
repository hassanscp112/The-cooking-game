class_name Throng
extends Node3D
## Many of one kind (trees, stones, tufts of grass), sorted into squares. The squares near the eye get the fine shape, those behind them a plainer one,
## and the far ones only a picture (lands/sprite.gdshader). Nothing is drawn that lies behind one's back.

const ONLY_MIRROR := 1 << 11
const BLOCK := 4                                             # so many squares by so many are looked at together
const WHOLE := 512.0                                         # a square of a country, see plot.gd
const ENDS := 128.0                                          # the squares by which single trees turn into clumps
const SLACK := 1.25                                          # it sorts anew after so many metres, so what lies this close to the picture's edge is in, too
static var whole := false                                    # for tests: leaves nothing out (tests/lands.gd, `missing`)
const ROW := 20                                              # numbers for each: three rows of its place, a colour that stays white (without it this renderer reads rubbish), four for luck and its picture
var _cells := []                                             # [middle, how far it reaches, rows, middle of its square on the map, how high its feet stand, how thick and half how tall it is]
var _cell := 0.0
var _until: Array = []                                       # how far each fineness goes
var _many: Array = []                                        # what draws each fineness: [node, multimesh] pairs
var _at := Vector3.INF
var _way := Vector3.ZERO
var _fov := 0.0
var _blocks := []                                            # blocks of squares: [room, smallest and biggest middle (z and y changed places), who is in it, middle, half its size]
var _has: Array[PackedInt32Array] = []                       # which squares it shows now, for each fineness
var _ends := 0.0                                             # beyond this somebody else shows the same in clumps (a country's far land), 0: never
var gives_way := false                                       # it stands on a country's far land and makes room for the squares that are up
var without := {}                                            # those squares (Vector2i)


## its squares, cut out of all rows, and blocks of four by four of them. Only numbers, so it may happen beside the game
static func squares_of(told: Dictionary, rows: PackedFloat32Array) -> Dictionary:
	var cell: float = told.get("cell", 0.0)
	var out := []
	var blocks := {}
	for c: Array in told.cells:                              # x, y, z (of the feet), reach, first, many; how far above the feet the middle of what stands there is, how thick it is and half how tall
		var mid := Vector3(c[0], c[1] + (c[6] if c.size() > 6 else 0.0), c[2])
		var on_map := (Vector2(floorf(c[0] / cell), floorf(c[2] / cell)) + Vector2(0.5, 0.5)) * cell if cell > 0.0 else Vector2(c[0], c[2])
		var key := Vector2i((on_map / maxf(cell * BLOCK, 64.0)).floor())
		if not blocks.has(key):
			blocks[key] = [AABB(mid, Vector3.ZERO), Vector3.INF, -Vector3.INF, PackedInt32Array(), Vector3.ZERO, Vector3.ZERO]
		var b: Array = blocks[key]
		var thick: float = c[7] if c.size() > 8 else c[3]
		var tall: float = c[8] if c.size() > 8 else c[3]
		var half := Vector3(thick, tall, thick)
		b[0] = b[0].merge(AABB(mid - half, half * 2.0))
		b[1] = b[1].min(Vector3(on_map.x, on_map.y, c[1]))
		b[2] = b[2].max(Vector3(on_map.x, on_map.y, c[1]))
		b[3].append(out.size())
		out.append([mid, float(c[3]), rows.slice(int(c[4]) * ROW, int(c[4] + c[5]) * ROW), on_map, float(c[1]), thick, tall])
	var room: AABB = blocks.values()[0][0]
	for b: Array in blocks.values():
		room = room.merge(b[0])
		b[4] = b[0].get_center()
		b[5] = b[0].size * 0.5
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
	if p.distance_to(_at) < SLACK and w.dot(_way) > 0.99 and absf(cam.fov - _fov) < 1.0:
		return false
	_at = p
	_way = w
	_fov = cam.fov
	var got: Array[PackedInt32Array] = []                    # which squares each fineness gets
	for l in _many:
		got.append(PackedInt32Array())
	var half := deg_to_rad(cam.fov) * 0.5
	var wide := minf(atan(tan(half) * 1.7778) + 0.20, 1.5)
	var right := cam.global_basis.x * cos(wide) - w * sin(wide)      # the picture's two sides (and a bit more, because it is only sorted now and then): out of them, pointing away
	var left := -cam.global_basis.x * cos(wide) - w * sin(wide)
	var lean := signf(right.y)                                  # on a slope the sides lean, in the picture in the water the other way: so a thing's height counts for whichever shows more of it
	var high := half + absf(asin(clampf(w.y, -1.0, 1.0))) + 0.15       # the picture in the water looks up as far as one looks down
	var flat := Vector3(w.x, 0.0, w.z).normalized()
	var above := Vector3.UP * cos(high) - flat * sin(high) if high < 1.5 else Vector3.ZERO      # what lies above it: the crowns of the trees beside one
	var round_right := Vector2(right.x, right.z).length()       # a square is a round tin, a block of them a box
	var round_left := Vector2(left.x, left.z).length()
	var round_above := Vector2(above.x, above.z).length()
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
		var low := Vector3(to.x, -absf(to.y) * lean, to.z)
		if maxf(maxf(_beyond(right, low, b[5]), _beyond(left, low, b[5])), _beyond(above, to, b[5])) > SLACK and not whole:
			continue
		low.y = -low.y
		if band >= 0 and maxf(maxf(_beyond(right, low, -b[5]), _beyond(left, low, -b[5])), _beyond(above, to, -b[5])) < 0.0:
			got[band].append_array(b[3])
			continue
		for k: int in b[3]:
			var c: Array = _cells[k]
			to = c[0] - p
			low = Vector3(to.x, -absf(to.y) * lean, to.z)
			if maxf(maxf(right.dot(low) - round_right * c[5] - absf(right.y) * c[6], left.dot(low) - round_left * c[5] - absf(left.y) * c[6]), above.dot(to) - round_above * c[5] - above.y * c[6]) > SLACK and not whole:
				continue
			if band >= 0:
				got[band].append(k)
				continue
			var near: float = to.length() - c[1]
			if _cell > 0.0:                                    # by the square and not by who stands in it: a tree's shape and its picture may be two crowds, and one must begin where the other ends
				near = maxf(q.distance_to(c[3]) - _cell * 0.71, absf(c[4] - p.y) - 40.0)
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


## how many metres a box lies beyond a side of the picture. size: half of it. With less than nothing for its size: below 0 when all of it is within
static func _beyond(side: Vector3, to: Vector3, size: Vector3) -> float:
	return side.dot(to) - side.abs().dot(size)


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
