class_name FarWood
extends Node3D
## What lies further away than the pieces round the eye, out to the horizon: the ground in rings (far.gdshader), and the very same trees as near by, as pictures, ever fewer
## of them (tree_picture, handed over at EDGE[0] in one step: the picture doesn't change). The ground rises into the crowns where trees are left out. Tables and trees come
## from the maker (distance.cpp); beyond the land's edge lies the map of the whole world.
const EDGE := [190.0, 560.0, 1200.0, 2400.0, 4800.0]         # metres: squares of 128, 256, 512 and 1024 m draw the trees from one to the next. Also in distance.cpp
const HALF := 96                                             # half of a ring, in squares
const RINGS := 6
const AHEAD := 90.0                                          # so much sooner a square is asked for
var air: ForestAir
var maker: RefCounted
var middle := Vector2i.ZERO                                  # the engine's zero on the land
var size := 0
var blocks := {}                                             # Vector3i(x, z, level): its node, null: on its way or empty
var counted := 0
var _tasks := {}
var _rings := []
var _paints := []                                            # of the trees, one a level
var _ground: ShaderMaterial
var _wet: Array[ShaderMaterial] = []                         # all in which the sky is mirrored
var _quad := QuadMesh.new()
var _at := Vector2.INF


## wood: whose paints and pictures; parts: the file's 18 and 19, what is beyond the land
func make(wood: GreatWood, parts: Dictionary) -> void:
	air = wood.air
	maker = wood.maker
	middle = GreatWood.MIDDLE
	size = wood.size
	RenderingServer.global_shader_parameter_set("world_bent", PI / 300000.0)
	var o := wood.answer(maker.make(0, 0, 4))
	var m := size / 4
	var cover := Image.create_from_data(m, m, false, Image.FORMAT_RGBA8, o[GreatWood.W_ROOF])
	cover.generate_mipmaps()
	var set_ := {tiles = wood._ground.tiles, land = Vector4(-middle.x, -middle.y, size, 0), land_c = ImageTexture.create_from_image(cover),
			land_h = ImageTexture.create_from_image(Image.create_from_data(m, m, false, Image.FORMAT_RF, o[GreatWood.W_HIGH]))}
	for k: String in parts:
		var t: Dictionary = wood.told[{near = "far", world = "world"}[k]]
		var n := int(t.n)
		set_[k + "_"] = Vector4(t.x, t.z, t.cell, n)
		set_[k + "_h"] = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RG8, (parts[k] as PackedByteArray).slice(0, n * n * 2)))
		set_[k + "_c"] = ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RG8, (parts[k] as PackedByteArray).slice(n * n * 2)))
	_ground = ShaderMaterial.new()
	_ground.shader = load("res://great/wood/far.gdshader")
	for k: String in set_:
		_ground.set_shader_parameter(k, set_[k])
	wood.tell(_ground)
	_wet.append(wood.paints.water)
	_lay()
	var near: ShaderMaterial = wood.trees._pictures.material_override
	for l in EDGE.size() - 1:
		var p: ShaderMaterial = near.duplicate()
		p.set_shader_parameter("span", Vector2(EDGE[l], EDGE[l + 1]))
		p.set_shader_parameter("reach", Vector4(-2, -1, 1e6, 2e6))
		_paints.append(p)
	near.set_shader_parameter("span", Vector2(0, EDGE[0]))
	wood.trees.ends = EDGE[0]
	for k: String in ["ground_far", "ground_out"]:
		wood.paints[k].set_shader_parameter("ends", Vector2(190, 198))


# ---------------------------------------------------------------- the ground

static func _sheet(x0: int, x1: int, z0: int, z1: int, skip := -1) -> ArrayMesh:
	var v := PackedVector3Array()
	var i := PackedInt32Array()
	var w := x1 - x0 + 1
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			v.append(Vector3(x, 0, z))
	for z in range(z0, z1):
		for x in range(x0, x1):
			if skip > 0 and x >= -skip and x < skip and z >= -skip and z < skip:
				continue
			var a := (z - z0) * w + x - x0
			if (x + z) % 2 == 0:
				i.append_array([a, a + 1, a + w + 1, a, a + w + 1, a + w])
			else:
				i.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _lay() -> void:
	var b := HALF / 2
	var square := _sheet(0, b, 0, b)
	var rim := _sheet(-b, b, -b, b, b - 5)
	for r in RINGS:
		var s := 4.0 * pow(2.0, r)
		var m: ShaderMaterial = _ground.duplicate()
		m.set_shader_parameter("wide", s)
		var mr: ShaderMaterial = m.duplicate()
		_wet.append_array([m, mr])
		var nodes := []
		for bz in 4:
			for bx in 4:
				if r == 0 or bx in [0, 3] or bz in [0, 3]:
					nodes.append([_piece(square, m, s), Vector2(bx - 2, bz - 2) * b * s])
		if r > 0:
			nodes.append([_piece(rim, mr, s), Vector2.ZERO])
		_rings.append({wide = s, nodes = nodes, hole = mr if r > 0 else null, at = Vector2.INF})


func _piece(mesh: Mesh, m: Material, s: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.scale = Vector3(s, 1, s)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var low := -400.0 - pow(HALF * s * 1.5, 2) * PI / 300000.0
	var box := mesh.get_aabb()
	n.custom_aabb = AABB(box.position + Vector3(-2, low, -2), box.size + Vector3(4, 2400.0 - low, 4))
	add_child(n)
	return n


# ---------------------------------------------------------------- every picture

## the eye is here now. whole: waits for everything
func see(eye: Vector3, whole := false) -> void:
	var p := Vector2(eye.x, eye.z)
	var sky: ShaderMaterial = air.sheets.sky
	for m: ShaderMaterial in _wet:
		for k: String in ["top", "rim"]:
			m.set_shader_parameter("sky_" + k, sky.get_shader_parameter(k))
	for r: Dictionary in _rings:
		var s: float = r.wide
		var mid := (p / (2.0 * s)).round() * 2.0 * s
		if mid != r.at:
			r.at = mid
			for n: Array in r.nodes:
				(n[0] as Node3D).position = Vector3(mid.x + n[1].x, 0, mid.y + n[1].y)
		if r.hole:
			var f := (p / s).round() * s
			(r.hole as ShaderMaterial).set_shader_parameter("hole", Vector3(f.x, f.y, 92.0 * s * 0.5))
	if whole or p.distance_to(_at) > 12.0:
		_at = p
		_want(p)
	while true:
		for id: int in _tasks.keys():
			if whole or WorkerThreadPool.is_task_completed(id):
				WorkerThreadPool.wait_for_task_completion(id)
				_arrived(_tasks[id])
				_tasks.erase(id)
				if not whole:
					break
		if _wants.is_empty():
			break
		while _tasks.size() < (8 if whole else 2) and not _wants.is_empty():
			var at: Vector3i = _wants.pop_front()
			blocks[at] = null
			var box := {at = at}
			_tasks[WorkerThreadPool.add_task(_read.bind(box))] = box
		if not whole:
			break
	while whole and not _tasks.is_empty():
		for id: int in _tasks.keys():
			WorkerThreadPool.wait_for_task_completion(id)
			_arrived(_tasks[id])
			_tasks.erase(id)


var _wants: Array[Vector3i] = []


static func _away(p: Vector2, x: float, z: float, w: float) -> Vector2:      # how near its nearest point is, how far its farthest
	return Vector2(Vector2(maxf(maxf(x - p.x, p.x - x - w), 0.0), maxf(maxf(z - p.y, p.y - z - w), 0.0)).length(), Vector2(maxf(absf(x - p.x), absf(x + w - p.x)), maxf(absf(z - p.y), absf(z + w - p.y))).length())


func _want(p: Vector2) -> void:
	_wants.clear()
	var q := p + Vector2(middle)
	for at: Vector3i in blocks.keys():
		var w: float = 128.0 * (1 << at.z)
		var d := _away(q, at.x * w, at.y * w, w)
		if d.x > EDGE[at.z + 1] + AHEAD * 2.0 or d.y < EDGE[at.z] - AHEAD * 2.0:
			if blocks[at] is Node:
				(blocks[at] as Node).free()
			blocks.erase(at)
	for l in EDGE.size() - 1:
		var w := 128.0 * (1 << l)
		var reach: float = EDGE[l + 1] + AHEAD
		for z in range(maxi(floori((q.y - reach) / w), 0), mini(ceili((q.y + reach) / w), ceili(size / w))):
			for x in range(maxi(floori((q.x - reach) / w), 0), mini(ceili((q.x + reach) / w), ceili(size / w))):
				var d := _away(q, x * w, z * w, w)
				if d.x < reach and d.y > EDGE[l] - AHEAD and not blocks.has(Vector3i(x, z, l)):
					_wants.append(Vector3i(x, z, l))
	_wants.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z < b.z)


func _read(box: Dictionary) -> void:
	var w: int = 128 << box.at.z
	var o := GreatWood.answer(maker.make(box.at.x * w, box.at.y * w, 8 + 16 * box.at.z))
	box.info = (o[GreatWood.O_INFO] as PackedByteArray).to_float32_array()
	box.rows = (o[GreatWood.TREE_ROWS] as PackedByteArray).to_float32_array() if o[GreatWood.TREE_ROWS] else PackedFloat32Array()


func _arrived(box: Dictionary) -> void:
	if not blocks.has(box.at) or box.rows.is_empty():         # empty ones stay as null, so nobody asks again
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = box.rows.size() / 20
	mm.buffer = box.rows
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = _paints[box.at.z]
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w: float = 128.0 * (1 << box.at.z)
	var low := pow(EDGE[box.at.z + 1] + w * 1.5 + AHEAD * 2.0, 2) * PI / 300000.0
	n.custom_aabb = AABB(Vector3(box.at.x * w - middle.x - 16.0, box.info[0] - low - 5.0, box.at.y * w - middle.y - 16.0), Vector3(w + 32.0, box.info[1] - box.info[0] + low + 20.0, w + 32.0))
	add_child(n)
	blocks[box.at] = n


func _exit_tree() -> void:
	for id: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
