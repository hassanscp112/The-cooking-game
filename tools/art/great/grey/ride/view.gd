extends Node3D
## Draws the land: rings of ground and water round the eye, real trees near by, pictures of trees further out, houses and bridges. Everything is a function of the place.

const N := 96                                                 # half of a ring's squares
const B := 48
const RINGS := 9
const NEAR := 64.0                                            # a piece of real trees
const SETS := [[4.0, 520.0], [8.0, 1120.0], [16.0, 2300.0], [32.0, 4700.0]]      # trees of each rank: metres to a square, and how far they are seen

var land: RefCounted
var zero := Vector2.ZERO                                      # where the engine's zero lies on the land
var eye := Vector3.ZERO
var still := false                                            # for pictures: everything there at once
var _rings: Array[Dictionary] = []
var _cards: Array[Dictionary] = []
var _pieces := {}
var _meshes: Array[ArrayMesh] = []
var _mats: Array[ShaderMaterial] = []
var _fixed: Array = []                                        # [node, place on the land]


func begin(l: RefCounted) -> void:
	land = l
	var rs := RenderingServer
	for k: String in ["near", "wet", "steep", "roof", "far", "world"]:
		rs.global_shader_parameter_set("t_" + k, land.pictures[k])
	rs.global_shader_parameter_set("g_world", Vector4(land.info.world.x, land.info.world.z, land.info.world.cell, land.info.world.cols))
	rs.global_shader_parameter_set("world_bent", PI / 300000.0)
	_ground()
	_wood()
	_village()
	_decks()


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


func _ground() -> void:
	var square := _sheet(0, B, 0, B)
	var rim := _sheet(-B, B, -B, B, B - 5)
	for r in RINGS:
		var s := pow(2.0, r)
		for water: bool in ([false, true] if r < 3 else [false]):
			var m := ShaderMaterial.new()
			m.shader = preload("res://water.gdshader") if water else preload("res://ground.gdshader")
			m.set_shader_parameter("wide", s)
			var mr := m.duplicate() as ShaderMaterial
			var nodes := []
			for bz in 4:
				for bx in 4:
					if r == 0 or bx in [0, 3] or bz in [0, 3]:
						nodes.append([_mesh(square, m, s), Vector2(bx - 2, bz - 2) * B * s])
			if r > 0:
				nodes.append([_mesh(rim, mr, s), Vector2.ZERO])
			_rings.append({wide = s, nodes = nodes, hole = mr if r > 0 else null, at = Vector2.INF})


func _mesh(mesh: Mesh, m: Material, s: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.scale = Vector3(s, 1, s)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb = AABB(Vector3(-B - 3, -60.0 - pow(96.0 * s * 1.5, 2) * PI / 300000.0, -B - 3) if mesh.get_aabb().position.x < 0 else Vector3(-3, -60.0 - pow(96.0 * s * 1.5, 2) * PI / 300000.0, -3), Vector3(0, 0, 0))
	n.custom_aabb.size = Vector3(mesh.get_aabb().size.x + 6, 1300.0 - n.custom_aabb.position.y, mesh.get_aabb().size.z + 6)
	add_child(n)
	return n


# ------------------------------------------------------------------ trees

func _wood() -> void:
	for k in 3:
		var f := FileAccess.open("res://data/tree%d.bin" % k, FileAccess.READ)
		var nv := f.get_32()
		var ni := f.get_32()
		var d := f.get_buffer(nv * 28).to_float32_array()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedVector2Array()
		for i in nv:
			v.append(Vector3(d[i * 7], d[i * 7 + 1], d[i * 7 + 2]))
			n.append(Vector3(d[i * 7 + 3], d[i * 7 + 4], d[i * 7 + 5]))
			c.append(Vector2(d[i * 7 + 6], 0))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = c
		arr[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_meshes.append(m)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tree.gdshader")
		mat.set_shader_parameter("kind", float(k))
		_mats.append(mat)
	var q := QuadMesh.new()
	for r in SETS.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = q
		mm.instance_count = 1024
		for i in 1024:
			mm.set_instance_transform(i, Transform3D())
		var m := ShaderMaterial.new()
		m.shader = preload("res://card.gdshader")
		m.set_shader_parameter("trees", land.pictures["trees%d" % r])
		m.set_shader_parameter("sheet", land.pictures["sheet"])
		m.set_shader_parameter("rank", r)
		m.set_shader_parameter("cell", SETS[r][0])
		m.set_shader_parameter("ends", SETS[r][1])
		var wide: float = SETS[r][0] * 32.0
		var half := ceili(SETS[r][1] / wide)
		var nodes := []
		for bz in range(-half, half + 1):
			for bx in range(-half, half + 1):
				if Vector2(maxi(absi(bx) - 1, 0), maxi(absi(bz) - 1, 0)).length() * wide > SETS[r][1]:
					continue
				var n := MultiMeshInstance3D.new()
				n.multimesh = mm
				n.material_override = m
				n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var low := pow(SETS[r][1] + wide * 1.5, 2) * PI / 300000.0
				n.custom_aabb = AABB(Vector3(-12, -60 - low, -12), Vector3(wide + 24, 1400 + low, wide + 24))
				add_child(n)
				nodes.append([n, Vector2(bx, bz) * wide])
		_cards.append({wide = wide, nodes = nodes, at = Vector2.INF})


func _piece(c: Vector2i) -> Array:
	var bufs: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var o := Vector2(c) * NEAR
	var low := INF
	var top := -INF
	for z in 16:
		for x in 16:
			var t: Array = land.tree(c.x * 16 + x, c.y * 16 + z)
			if t.is_empty():
				continue
			var h: float = land.height(t[0], t[1]) - 0.15
			low = minf(low, h)
			top = maxf(top, h + t[2])
			var a: float = t[4] * TAU
			var w: float = t[2] * (0.88 + 0.24 * fposmod(t[4] * 9.888, 1.0))
			bufs[t[3]].append_array([cos(a) * w, 0.0, sin(a) * w, t[0] - o.x, 0.0, t[2], 0.0, h, -sin(a) * w, 0.0, cos(a) * w, t[1] - o.y, t[4], _closed(t[0], t[1]), 0.0, 0.0])
	var out := []
	for k in 3:
		var n := bufs[k].size() / 16
		if n == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _meshes[k]
		mm.instance_count = n
		mm.buffer = bufs[k]
		var m := MultiMeshInstance3D.new()
		m.multimesh = mm
		m.material_override = _mats[k]
		m.custom_aabb = AABB(Vector3(-9, low - 2, -9), Vector3(NEAR + 18, top - low + 4, NEAR + 18))
		m.position = Vector3(o.x - zero.x, 0, o.y - zero.y)
		add_child(m)
		out.append(m)
	return out


var _roof: Image


## how closed the wood is round a tree
func _closed(x: float, z: float) -> float:
	if _roof == null:
		_roof = (land.pictures.roof as ImageTexture).get_image()
	if x < 0.0 or z < 0.0 or x >= 6656.0 or z >= 6656.0:
		return 0.8
	return _roof.get_pixel(int(x / 4.0), int(z / 4.0)).g


func _near(all: bool) -> void:
	var p := Vector2(eye.x, eye.z) + zero
	var c := Vector2i((p / NEAR).floor())
	var todo := []
	for z in range(-3, 4):
		for x in range(-3, 4):
			var q := c + Vector2i(x, z)
			var far := Vector2(maxf(maxf(q.x * NEAR - p.x, p.x - q.x * NEAR - NEAR), 0.0), maxf(maxf(q.y * NEAR - p.y, p.y - q.y * NEAR - NEAR), 0.0)).length()
			if far < 125.0 and not _pieces.has(q):
				todo.append([far, q])
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for t: Array in todo.slice(0, todo.size() if all else 1):
		_pieces[t[1]] = _piece(t[1])
	for q: Vector2i in _pieces.keys():
		if maxi(absi(q.x - c.x), absi(q.y - c.y)) > 4:
			for n: Node in _pieces[q]:
				n.queue_free()
			_pieces.erase(q)


# ------------------------------------------------------------------ every frame

func shifted(by: Vector2) -> void:
	zero += by
	for l: Array in _pieces.values():
		for n: Node3D in l:
			n.position -= Vector3(by.x, 0, by.y)
	_put_fixed()
	for r in _rings + _cards:
		r.at = Vector2.INF


func show_from(e: Vector3) -> void:
	eye = e
	var rs := RenderingServer
	rs.global_shader_parameter_set("g_zero", zero)
	rs.global_shader_parameter_set("g_eye", e)
	var p := Vector2(e.x, e.z) + zero
	var mid := {}
	for r in _rings:
		var s: float = r.wide
		mid[s] = (p / (2.0 * s)).round() * 2.0 * s
	for r in _rings:
		var s: float = r.wide
		var moved: bool = r.at != mid[s]
		if moved:
			r.at = mid[s]
			for n: Array in r.nodes:
				var q: Vector2 = mid[s] + n[1] - zero
				n[0].position = Vector3(q.x, 0, q.y)
		if r.hole:
			var f: Vector2 = mid[s * 0.5]
			r.hole.set_shader_parameter("hole", Vector3(f.x, f.y, 92.0 * s * 0.5))
	for r in _cards:
		var c: Vector2 = (p / r.wide).floor() * r.wide
		if r.at != c:
			r.at = c
			for n: Array in r.nodes:
				var q: Vector2 = c + n[1] - zero
				n[0].position = Vector3(q.x, 0, q.y)
	_near(still or _pieces.is_empty())


# ------------------------------------------------------------------ what was built

class Shape:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		var m := (d - a).cross(b - a).normalized()
		for p: Vector3 in [a, b, d, a, d, e]:
			v.append(p)
			n.append(m)
			c.append(col)

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
		var m := (d - a).cross(b - a).normalized()
		for p: Vector3 in [a, b, d]:
			v.append(p)
			n.append(m)
			c.append(col)

	## lo, hi in the space of t
	func box(t: Transform3D, lo: Vector3, hi: Vector3, col: Color) -> void:
		var p := func(x: int, y: int, z: int) -> Vector3: return t * Vector3(hi.x if x else lo.x, hi.y if y else lo.y, hi.z if z else lo.z)
		quad(p.call(0, 1, 0), p.call(1, 1, 0), p.call(1, 1, 1), p.call(0, 1, 1), col)
		quad(p.call(0, 0, 1), p.call(1, 0, 1), p.call(1, 0, 0), p.call(0, 0, 0), col)
		quad(p.call(0, 1, 1), p.call(1, 1, 1), p.call(1, 0, 1), p.call(0, 0, 1), col)
		quad(p.call(1, 1, 0), p.call(0, 1, 0), p.call(0, 0, 0), p.call(1, 0, 0), col)
		quad(p.call(1, 1, 1), p.call(1, 1, 0), p.call(1, 0, 0), p.call(1, 0, 1), col)
		quad(p.call(0, 1, 0), p.call(0, 1, 1), p.call(0, 0, 1), p.call(0, 0, 0), col)

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


func add_shape(s: Shape, at: Vector2) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = s.mesh()
	n.material_override = ShaderMaterial.new()
	n.material_override.shader = preload("res://box.gdshader")
	n.extra_cull_margin = 60.0
	add_child(n)
	_fixed.append([n, at])
	_put_fixed()
	return n


func _put_fixed() -> void:
	for f: Array in _fixed:
		f[0].position.x = f[1].x - zero.x
		f[0].position.z = f[1].y - zero.y


func _village() -> void:
	for h: Dictionary in land.houses:
		var d: Dictionary = h.data
		var s := Shape.new()
		var t := Transform3D(Basis(Vector3.UP, h.turn), Vector3.ZERO)
		var foot: float = d.foot
		var fl: float = d.floor
		var eaves: float = fl + d.eaves
		var top: float = fl + d.top
		var w: Array = d.walls
		var r: Array = d.roof
		s.box(t, Vector3(w[0] - 0.25, foot - 1.2, w[1] - 0.25), Vector3(w[2] + 0.25, fl, w[3] + 0.25), Color(0.36, 0.36, 0.36))
		s.box(t, Vector3(w[0], fl, w[1]), Vector3(w[2], eaves, w[3]), Color(0.56, 0.56, 0.56))
		var along_x: bool = r[2] - r[0] > r[3] - r[1]              # the ridge runs the long way
		var p := func(u: float, y: float, a: float) -> Vector3: return t * (Vector3(a, y, u) if along_x else Vector3(u, y, a))
		var u0: float = r[1] if along_x else r[0]
		var u1: float = r[3] if along_x else r[2]
		var a0: float = r[0] if along_x else r[1]
		var a1: float = r[2] if along_x else r[3]
		var um := (u0 + u1) * 0.5
		var dark := Color(0.44, 0.44, 0.44)
		var low := eaves - 0.35
		for both in 2:                                             # seen from above and from under the eaves
			var q := [[p.call(u0, low, a0), p.call(u0, low, a1), p.call(um, top, a1), p.call(um, top, a0)], [p.call(um, top, a0), p.call(um, top, a1), p.call(u1, low, a1), p.call(u1, low, a0)], [p.call(u0, low, a0), p.call(um, top, a0), p.call(u1, low, a0)], [p.call(u0, low, a1), p.call(um, top, a1), p.call(u1, low, a1)]]
			for f: Array in q:
				if both:
					f.reverse()
				if f.size() == 4:
					s.quad(f[0], f[1], f[2], f[3], dark)
				else:
					s.tri(f[0], f[1], f[2], dark)
		add_shape(s, h.at)


## Plain planks: a deck board by board, and a rail lying on its posts at each side
func _decks() -> void:
	for b: PackedVector3Array in land.bridges:
		var s := Shape.new()
		var o := Vector2(b[0].x, b[0].z)
		var at := func(far: float) -> Transform3D:
			var i := clampi(int(far), 0, b.size() - 2)
			var p := b[i].lerp(b[i + 1], far - i) - Vector3(o.x, 0, o.y)
			return Transform3D(Basis.looking_at(b[i + 1] - b[i], Vector3.UP), p)
		var long := float(b.size() - 1)
		var far := 0.15
		var n := 0
		while far < long:
			var g := 0.46 + 0.10 * fposmod(n * 0.618, 1.0)
			s.box(at.call(far), Vector3(-1.72, -0.10, -0.135), Vector3(1.72, 0.0, 0.135), Color(g, g, g))
			far += 0.29
			n += 1
		var post := Color(0.38, 0.38, 0.38)
		for side: float in [-1.0, 1.0]:
			for i in b.size() - 1:
				var t: Transform3D = at.call(i + 0.5)
				var l := b[i].distance_to(b[i + 1]) * 0.5 + 0.04
				s.box(t, Vector3(side * 1.55 - 0.10, -0.38, -l), Vector3(side * 1.55 + 0.10, -0.10, l), post)
				s.box(t, Vector3(side * 1.68 - 0.07, 0.93, -l), Vector3(side * 1.68 + 0.07, 1.05, l), post)
				if i % 3 == 0 or i == b.size() - 2:
					var q := t.origin + t.basis.x * side * 1.68
					var up := Transform3D(Basis.looking_at(Vector3(t.basis.z.x, 0, t.basis.z.z)), q)
					s.box(up, Vector3(-0.08, -0.10, -0.08), Vector3(0.08, 0.96, 0.08), post)
				if i % 3 == 1:                                   # the legs stand between the posts and end under the beam, so that nowhere one piece of wood runs across another
					var q := t.origin + t.basis.x * side * 1.55
					var deep: float = land.height(q.x + o.x, q.z + o.y) - q.y - 0.6
					if deep < -0.5:
						s.box(Transform3D(Basis.looking_at(Vector3(t.basis.z.x, 0, t.basis.z.z)), q), Vector3(-0.09, deep, -0.09), Vector3(0.09, -0.36, 0.09), post)
		add_shape(s, o)
