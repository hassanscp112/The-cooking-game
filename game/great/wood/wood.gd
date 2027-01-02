class_name GreatWood
extends ForestFloor
## The whole first forest, 6.6 x 6.6 km. Nothing of it is stored but what a place needs to be made: the land's ground to a metre, its water, its damp,
## its trees and ways (one file, 20 MB). WoodMaker (tools/art/great/wood/maker, C++) makes the pieces of 32 m from that beside the picture, just ahead
## of whoever rides, always the same ones at the same place. What the floor looks like, and how a piece is put up, is all ForestFloor's.
const LAND := "res://assets/great/wood/first.land"
const MIDDLE := Vector2i(2494, 4950)                         # the engine's zero, in metres from the land's north-west corner
const KINDS := {fern = 4, sapling = 7, sedge = 3, sorrel = 4, grass = 4, toad = 3, twig = 3, leaf = 4, pebble = 4, stone = 7, roots = [0, 1, 2, 3, 6, 7, 8, 9, 10, 18, 19, 20], log = [35, 36], ivy = [6, 7, 8], shelf = 2, meadow = 3, turf = 2, hair = 2, reed = 2, flower = 4}      # as maker.h numbers them: how many of each, or how the floor's shapes are called that belong to a kind of tree
enum { INFO = 1, LAYERS, MORE, HIGH, MOSS, MOSS_AT, CROWDS, SUBS, ROWS, TREES, TREE_ROWS, O_HIGH, O_LAYERS, O_SPOT, O_RUN, O_INFO, STEMS, W_HIGH, W_ROOF }
var maker: RefCounted
var size := 0                                                # metres a side
var made := {near = [0, 0, 0], far = [0, 0, 0]}              # how many pieces, microseconds of one core for all of them, for the longest
var late := 0                                                # pieces that were not there yet when they ought to have been seen
var bridges: Array[ForestBridge] = []
var _bridge_at := {}                                         # squares of 16 m
var far := FarWood.new()
var _beyond := {}
var _names: PackedStringArray = []
var _ground_of := {}                                         # Vector2i: the heights of a piece, asked before it stood there
var _count := Mutex.new()


## the add-on lies beside the game's file, or, while one works on it, where build.sh puts it
static func found() -> RefCounted:
	if not ClassDB.class_exists("WoodMaker"):
		for p: String in ["res://great/wood/wood_maker.gdextension", ProjectSettings.globalize_path("res://great/wood").path_join("../../../tools/art/great/wood/build/wood_maker.gdextension"), OS.get_environment("WOOD_MAKER")]:
			if p != "" and FileAccess.file_exists(p) and GDExtensionManager.load_extension(p) == GDExtensionManager.LOAD_STATUS_OK:
				break
	return ClassDB.instantiate("WoodMaker")


func _land() -> void:
	for k: String in KINDS:
		for i: int in (KINDS[k] if KINDS[k] is Array else range(KINDS[k])):
			_names.append("%s_%d" % [k, i])
	maker = found()
	var f := FileAccess.open(LAND, FileAccess.READ)
	var hollows := PackedFloat32Array()
	var many := f.get_32()
	var parts := []
	for i in many:
		parts.append([f.get_32(), f.get_32(), f.get_32(), f.get_32(), f.get_32()])      # which, which square, bytes unpacked, bytes packed, from where
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[4] < b[4])
	told = {}
	for p: Array in parts:
		f.seek(p[4])
		var b := f.get_buffer(p[3]).decompress(p[2], FileAccess.COMPRESSION_ZSTD) if p[2] else PackedByteArray()
		if p[0] == 0:
			size = int(b.decode_double(0))
		match p[0]:
			16:
				told = JSON.parse_string(b.get_string_from_utf8())
			17:
				hollows = b.to_float32_array()
			18:
				_beyond.near = b
			19:
				_beyond.world = b
			_:
				maker.take({1: 21, 2: 22}.get(p[0], p[0]), b)
	maker.take(99, PackedByteArray([1]))
	told.merge({x0 = 0, z0 = 0, x = -MIDDLE.x, z = -MIDDLE.y, wide = size, hollows = hollows, stems = [], logs = [], fords = []})
	_layers(Image.FORMAT_RGF)


func _ready() -> void:
	super()
	var old: ShaderMaterial = _things.dead.duplicate()           # grey old wood
	old.set_shader_parameter("deep", 0.7)
	old.set_shader_parameter("ends", Vector2(150, 195))
	paints.bridge = old
	for b: Dictionary in told.bridges:
		var way := PackedVector3Array()
		for i in range(maxi(b.a - 2, 0), mini(b.b + 3, told.road.size())):      # two metres lie on the ground at each end: there the bank begins to fall
			way.append(Vector3(told.road[i][0], told.road[i][2], told.road[i][1]))
		var n := ForestBridge.new()
		n.make(way, old, high, b.a)
		add_child(n)
		bridges.append(n)
		for q in way:
			for o: Vector2 in [Vector2(-4, -4), Vector2(4, -4), Vector2(-4, 4), Vector2(4, 4)]:
				_bridge_at[Vector2i(((Vector2(q.x, q.z) + o) / 16.0).floor())] = n
	_ground_of.clear()
	late = 0
	if not _beyond.is_empty():
		add_child(far)
		far.make(self, _beyond)
		_beyond.clear()
		air.wall = 0.0


func see(cam: Camera3D, whole := false) -> void:
	budget = 2500 if _jobs.size() < 1200 else 5000              # a slow machine must not fall behind for ever
	super(cam, whole)
	if far.get_parent():
		far.see(cam.global_position, whole)


## what one stands on: the ground, or the planks of a bridge
func stand(p: Vector2) -> float:
	var b := bridge_at(p)
	var h := b.under(p).x if b else NAN
	return high(p) if is_nan(h) else h


## the bridge one is on or next to, or nothing
func bridge_at(p: Vector2) -> ForestBridge:
	return _bridge_at.get(Vector2i((p / 16.0).floor()))


## the trunks within r metres: where (x, z), and how thick
func trunks(p: Vector2, r: float) -> PackedVector3Array:
	var o := PackedVector3Array()
	var a := Vector2i(((p - Vector2(r, r)) / 32.0).floor())
	var b := Vector2i(((p + Vector2(r, r)) / 32.0).floor())
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var s: PackedFloat32Array = tiles.get(Vector2i(x, z), {}).get("stems", PackedFloat32Array())
			for i in range(0, s.size(), 3):
				if absf(s[i] - p.x) < r and absf(s[i + 1] - p.y) < r:
					o.append(Vector3(s[i], s[i + 1], s[i + 2]))
	return o


func _want(p: Vector3) -> void:
	var here := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0))
	var away := func(at: Vector2i) -> float: return Vector2(maxf(maxf(at.x * 32.0 - p.x, p.x - at.x * 32.0 - 32.0), 0.0), maxf(maxf(at.y * 32.0 - p.z, p.z - at.y * 32.0 - 32.0), 0.0)).length()
	for at: Vector2i in tiles.keys():
		var t: Dictionary = tiles[at]
		var d: float = away.call(at)
		for k: String in ["near", "far"]:
			if t[k] == 2 and d > (FAR_LOADS if k == "far" else NEAR_LOADS) + FORGET:
				_forget(at, k)
		if t.far == 0 and t.near == 0:
			tiles.erase(at)
	if _tasks.size() >= 4:
		return
	if here != _from:                                        # which places there are round it, the nearest first
		_from = here
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return away.call(here + a) < away.call(here + b))
	for o: Vector2i in _ring:
		var at := here + o
		var d: float = away.call(at)
		if d > FAR_LOADS + 32.0:
			break
		for k: String in ["far", "near"]:
			if d >= (FAR_LOADS if k == "far" else NEAR_LOADS) or (tiles.has(at) and tiles[at][k] != 0):
				continue
			if not tiles.has(at):
				tiles[at] = {walked = true, far = 0, near = 0, far_nodes = [], near_nodes = []}
			tiles[at][k] = 1
			var box := {at = at, kind = k}
			_tasks[WorkerThreadPool.add_task((_read_far if k == "far" else _read_near).bind(box), k == "near")] = box
			if _tasks.size() >= 4:
				return


var _from := Vector2i(1 << 30, 0)
var _ring: Array[Vector2i] = _round()


static func _round() -> Array[Vector2i]:
	var o: Array[Vector2i] = []
	for z in range(-8, 9):
		for x in range(-8, 9):
			o.append(Vector2i(x, z))
	return o


# ---------------------------------------------------------------- beside the picture

## the maker's answer: how many parts, for each its name, from where, how many bytes
func _asked(at: Vector2i, what: int, kind: String) -> Dictionary:
	var t := Time.get_ticks_usec()
	var b: PackedByteArray = maker.make(at.x * 32 + MIDDLE.x, at.y * 32 + MIDDLE.y, what)
	t = Time.get_ticks_usec() - t
	_count.lock()
	made[kind][0] += 1
	made[kind][1] += t
	made[kind][2] = maxi(made[kind][2], t)
	_count.unlock()
	return answer(b)


static func answer(b: PackedByteArray) -> Dictionary:
	var o := {}
	for i in b.decode_s32(0):
		var from := b.decode_s32(8 + i * 12)
		o[b.decode_s32(4 + i * 12)] = b.slice(from, from + b.decode_s32(12 + i * 12))
	return o


func _read_far(box: Dictionary) -> void:
	var o := _asked(box.at, 2, "far")
	box.high = Image.create_from_data(132, 132, false, Image.FORMAT_RGF, o[O_HIGH])
	box.layers = Image.create_from_data(66, 66, false, Image.FORMAT_RGBA8, o[O_LAYERS])
	box.spot = Image.create_from_data(66, 66, false, Image.FORMAT_RGBA8, o[O_SPOT])
	box.run = Image.create_from_data(66, 66, false, Image.FORMAT_RG8, o[O_RUN])
	box.ground = (o[O_HIGH] as PackedByteArray).to_float32_array()
	box.info = (o[O_INFO] as PackedByteArray).to_float32_array()
	box.stems = (o[STEMS] as PackedByteArray).to_float32_array() if o[STEMS] else PackedFloat32Array()
	var heads := (o[TREES] as PackedByteArray).to_int32_array() if o[TREES] else PackedInt32Array()
	var rows := (o[TREE_ROWS] as PackedByteArray).to_float32_array() if o[TREE_ROWS] else PackedFloat32Array()
	box.squares = {}
	for i in range(0, heads.size(), 5):
		var where: Vector2i = box.at * 2 + Vector2i(heads[i + 1], heads[i + 2])
		if not box.squares.has(where):
			box.squares[where] = {}
		box.squares[where][heads[i]] = rows.slice(heads[i + 3] * 20, (heads[i + 3] + heads[i + 4]) * 20)


func _read_near(box: Dictionary) -> void:
	var o := _asked(box.at, 1, "near")
	var info := (o[INFO] as PackedByteArray).to_float32_array()
	box.told = {n = 258, base = info[0], low = info[1], top = info[2], step = info[3], leaves = _all}
	box.layers = Image.create_from_data(258, 258, false, Image.FORMAT_RGBA8, o[LAYERS])
	box.more = Image.create_from_data(258, 258, false, Image.FORMAT_RGBA8, o[MORE])
	box.high = Image.create_from_data(258, 258, false, Image.FORMAT_RGH, o[HIGH])
	box.crowds = []
	if o[CROWDS]:
		var c := (o[CROWDS] as PackedByteArray).to_int32_array()
		var c_box := (o[CROWDS] as PackedByteArray).to_float32_array()
		var s := (o[SUBS] as PackedByteArray).to_int32_array()
		var s_box := (o[SUBS] as PackedByteArray).to_float32_array()
		var rows := (o[ROWS] as PackedByteArray).to_float32_array()
		for i in range(0, c.size(), 12):                       # kind, coats of moss, first, how many, its small squares from, how many of them, and their box
			var where: Array = [c[i + 2], c[i + 3]] if c[i + 1] else [0, 0, c[i + 3]]
			for q in range(i + 6, i + 12):
				where.append(c_box[q])
			if not c[i + 1]:
				var subs := []
				for q in range(c[i + 4] * 8, (c[i + 4] + c[i + 5]) * 8, 8):
					subs.append([s[q], s[q + 1], s_box[q + 2], s_box[q + 3], s_box[q + 4], s_box[q + 5], s_box[q + 6], s_box[q + 7]])
				where.append(subs)
			if not c[i + 1] and _names[c[i]].begins_with("log"):      # of a fallen trunk only the fur lies here, the wood is a tree's
				continue
			box.crowds.append([_names[c[i]] + ("_coat" if c[i + 1] else ""), where, rows.slice(c[i + 2] * 20, (c[i + 2] + c[i + 3]) * 20), c[i + 1]])
	var whole := {}                                            # the plainest shape of the meadow is one for all of a kind in a square of 16 m: fewer calls
	for c: Array in box.crowds:
		var kind := (c[0] as String).get_slice("_", 0)
		if kind in MERGED:
			var rows: PackedFloat32Array = c[2]
			var q := [kind, floori(rows[3] / 16.0), floori(rows[11] / 16.0)]
			if whole.has(q):
				whole[q][1].append_array(rows)
				whole[q][0] = (whole[q][0] as AABB).merge(_box(c[1], 3))
			else:
				whole[q] = [_box(c[1], 3), rows.duplicate()]
	for q: Array in whole:
		box.crowds.append([q[0] + "_0", whole[q][0], whole[q][1], -1])
	var index := (o[MOSS] as PackedByteArray).to_int32_array() if o[MOSS] else PackedInt32Array()
	var from := (o[MOSS_AT] as PackedByteArray).to_int32_array()
	box.moss = []
	for q in 16:
		box.moss.append(index.slice(from[q], from[q + 1]))
	box.baked = {}


const _all := [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]


# ---------------------------------------------------------------- and into the scene

func _arrived(box: Dictionary) -> void:
	if box.kind == "far":
		var t: Dictionary = tiles[box.at]
		t.info = box.info
		t.ground = box.ground
		t.stems = box.stems
		t.spot = box.spot
		_ground_of.erase(box.at)
		_jobs.append(func() -> void:
			var l := layer_of(box.at.x, box.at.y)
			for k: String in ["high", "spot", "layers", "run"]:
				(layers_[k] as Texture2DArray).update_layer(box[k], l))
	super(box)


# A piece has hundreds of small crowds. As nodes of the tree each took 40 microseconds to come and to go; the engine's bare instances do it in a third.

## one crowd, drawn without a node. Its instance and its rows go into the piece's list and are freed with it
func _bare(mesh: Mesh, rows: PackedFloat32Array, m: ShaderMaterial, t: Transform3D, box: AABB, from: float, to: float, shade: bool, into: Array) -> void:
	var g := RenderingServer
	var mm := g.multimesh_create()
	g.multimesh_allocate_data(mm, rows.size() / 20, RenderingServer.MULTIMESH_TRANSFORM_3D, true, true)
	g.multimesh_set_mesh(mm, mesh.get_rid())
	g.multimesh_set_custom_aabb(mm, box)
	g.multimesh_set_buffer(mm, rows)
	var n := g.instance_create2(mm, get_world_3d().scenario)
	g.instance_set_transform(n, t)
	g.instance_geometry_set_material_override(n, m.get_rid())
	g.instance_set_custom_aabb(n, box)
	g.instance_geometry_set_visibility_range(n, from, to, 0.0, 0.0, RenderingServer.VISIBILITY_RANGE_FADE_DISABLED)
	g.instance_geometry_set_cast_shadows_setting(n, RenderingServer.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else RenderingServer.SHADOW_CASTING_SETTING_OFF)
	into.append(n)
	into.append(mm)
	into.append(m)                                            # a bare instance doesn't keep its paint alive


func _shape(name: String, rows: PackedFloat32Array, box: AABB, m: ShaderMaterial, from: float, to: float, shade: bool, into: Array) -> void:
	var mesh: Mesh = meshes[name]
	var own := mesh.get_aabb().size * 1.4
	var r := maxf(own.x, own.z)
	var all := AABB(box.position - Vector3(r, 1.0, r), box.size + Vector3(r * 2.0, own.y + 1.5, r * 2.0))
	_bare(mesh, rows, m, Transform3D(), all, maxf(from - CHANGE - Vector2(all.size.x, all.size.z).length() * 0.5, 0.0), _farthest(to, all.size), shade, into)


func _strew(own: Dictionary, at: Vector3, luck: int, told_: Dictionary, into: Array) -> void:
	var h: Array = _handfuls[absi(luck) % 4]
	var turn := Basis(Vector3.UP, absi(luck) / 4 % 4 * PI * 0.5)
	var low: float = told_.base + told_.low
	var tall: float = told_.top - told_.low + 0.2
	for l in 3:                                                # as ForestFloor does it
		for sub: Array in (h[1][9] if l < 2 else [[0, h[1][2], -4, 0, -4, 4, 0, 4]]):
			var box := AABB(Vector3(sub[2], low, sub[4]), Vector3(sub[5] - sub[2], tall, sub[7] - sub[4]))
			_bare(meshes["leaf_%d%s" % [(int(sub[0]) / 7 + absi(luck)) % 4 if l < 2 else 0, ["", "~1", "~2"][l]]], (h[0] as PackedFloat32Array).slice(int(sub[0]) * 20, int(sub[0] + sub[1]) * 20), own.leaf[l], Transform3D(turn, at), box, 0.0, _farthest(REACH.leaf[l], box.size), false, into)


var _going := []                                             # what is on its way out


func _forget(at: Vector2i, k: String) -> void:
	var t: Dictionary = tiles[at]
	var all: Array = t[k + "_nodes"]
	t[k + "_nodes"] = []
	super(at, k)
	for i in range(0, all.size(), 60):
		_going.append(all.slice(i, i + 60))
		_jobs.append(func() -> void: _let_go(_going.pop_front()))


static func _let_go(all: Array) -> void:
	for n: Variant in all:
		if n is RID:
			RenderingServer.free_rid(n)
		elif n is Node:
			n.free()


func _exit_tree() -> void:
	for a: Array in _going:
		_let_go(a)
	_going.clear()
	for t: Dictionary in tiles.values():
		_let_go(t.near_nodes)
		_let_go(t.far_nodes)
		t.near_nodes = []
		t.far_nodes = []


func _lowest(x0: float, z0: float) -> Vector3:
	var i: PackedFloat32Array = tiles[Vector2i(roundi(x0 / 32.0), roundi(z0 / 32.0))].info
	return Vector3(i[0], i[1], i[2])


## the ground of a piece, every quarter of a metre: height, and how high over the water. A piece that doesn't stand there yet is made at once
func _of(at: Vector2i) -> PackedFloat32Array:
	if tiles.has(at) and tiles[at].has("ground"):
		return tiles[at].ground
	if not _ground_of.has(at):
		late += 1
		if _ground_of.size() > 40:
			_ground_of.clear()
		_ground_of[at] = (_asked(at, 2, "far")[O_HIGH] as PackedByteArray).to_float32_array()
	return _ground_of[at]


func _between(p: Vector2, part: int) -> float:
	var at := Vector2i((p / 32.0).floor())
	var g := _of(at)
	var q := (p - at * 32.0) * 4.0 + Vector2(1.5, 1.5)          # two dots of the neighbours lie before the first
	var i := int(q.x)
	var j := int(q.y)
	var k := (j * 132 + i) * 2 + part
	return lerpf(lerpf(g[k], g[k + 2], q.x - i), lerpf(g[k + 264], g[k + 266], q.x - i), q.y - j)


func high(p: Vector2) -> float:
	return _between(p, 0)


func over(p: Vector2) -> float:
	return _between(p, 1)


## how much of a meadow a place is, 0 to 1
func turf(p: Vector2) -> float:
	var at := Vector2i((p / 32.0).floor())
	if not tiles.has(at) or not tiles[at].has("spot") or over(p) < 0.05:      # in water the same number is its rush
		return 0.0
	var q := (p - at * 32.0) * 2.0 + Vector2.ONE
	return clampf((tiles[at].spot as Image).get_pixel(clampi(int(q.x), 0, 65), clampi(int(q.y), 0, 65)).a * 2.0 - 1.0, 0.0, 1.0)


func _open_at(p: Vector2) -> float:
	var at := Vector2i((p / 32.0).floor())
	if not tiles.has(at) or not tiles[at].has("spot"):
		return 0.5
	var q := (p - at * 32.0) * 2.0 + Vector2.ONE
	return (tiles[at].spot as Image).get_pixel(clampi(int(q.x), 0, 65), clampi(int(q.y), 0, 65)).r
