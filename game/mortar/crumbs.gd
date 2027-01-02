class_name Crumbs
extends Node3D
## Every single seed, clove, splinter and lump of the mortar and the cold food: their bodies and where they are drawn.
## How they roll about in a vessel is in mash.gd; in the air they fly on their own here.
## All of one shape are one picture for the graphics card, in all vessels together. Only those that moved are written anew.

const SHAPES := ["ball", "pea", "seed", "pod", "clove", "half", "shard", "lump", "flake", "shell", "leaf", "nut", "heap", "speck", "strand", "crust", "cluster", "tuft", "petal"]
const HEAP := 12                                             # this one is round, not long
const MANY := 260                                            # of one shape, everywhere together
const MANY_SPECKS := 1000
const NONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


class Crumb:
	var kind := ""
	var shape := 0
	var home: Mash                                           # the vessel it lies in, or null: it is in the air
	var p := Vector3.ZERO                                    # in the vessel's own space, or in the world
	var v := Vector3.ZERO
	var b := Basis()                                         # how it is turned
	var spin := Vector3.ZERO
	var size := Vector2(0.003, 0.003)                        # half its length, half its thickness
	var flat := 1.0                                          # squashed down to this
	var step := 0                                            # how often it has been broken
	var hurt := 0.0
	var grams := 0.1
	var mix := {}                                            # a lump of paste, a puff of powder: what is in it, grams. Empty: only its own kind
	var lumps := {}                                          # what lies whole in it
	var wets := {}                                           # and what liquid goes with it, millilitres
	var split := 0.0
	var mill := 1.0                                          # and how fine it is
	var colour := Color.WHITE
	var inside := Color.WHITE
	var skin := 0
	var wet := 0.0
	var still := 0                                           # frames without moving: from CALM on it sleeps
	var rest := Vector3.ZERO                                 # it hasn't got away from here for so many frames
	var tired := 0.0                                         # seconds since something moved it, while it lies on something
	var close: Array[Crumb] = []                             # its neighbours
	var rooms := PackedFloat32Array()                        # and how near each of them may come
	var looked := 0
	var row := -1
	var at := Vector3.INF                                    # where it is drawn, in the world
	var to: Object                                           # in the air: the vessel it is meant for
	var secs := 0.0
	var lasts := 2.5                                         # so many seconds after it left, it is gone, if nothing took it in
	var dust := false                                        # only for the eye, it weighs nothing
	var low := 0.0                                           # a speck in the air: so high is what it falls on, in the world. In a vessel: so high it lies among the food

	func leave() -> void:                                    # its neighbours needn't look after it any more
		for o in close:
			var k := o.close.find(self)
			if k >= 0:
				o.close.remove_at(k)
				o.rooms.remove_at(k)

	func r() -> float:
		return (size.x + size.y * 2.0) / 3.0 * (0.55 + 0.45 * flat)


var flying: Array[Crumb] = []
var _rows: Array = []                                        # shape -> who stands where in its picture
var _mm: Array[MultiMesh] = []
var _nodes: Array[MultiMeshInstance3D] = []
var _boxes: Array[AABB] = []                                 # all of one shape lie in here: outside of the picture they aren't drawn at all
var _loose: Array[bool] = []                                 # this box may be larger than it needs to be
var _next := 0.0
var lands: Callable                                          # (grain) called when one comes down, see mortars.gd


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := look()
	for s in SHAPES:
		_rows.append([])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = call("_" + s)
		mm.instance_count = MANY_SPECKS if s == "speck" else MANY
		mm.visible_instance_count = 0
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_boxes.append(AABB())
		_loose.append(false)
		add_child(n)
		_nodes.append(n)
		_mm.append(mm)


static func look() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://mortar/crumb.gdshader")
	m.set_shader_parameter("skins", preload("res://mortar/art/skins.png"))
	m.render_priority = 101                                  # just after the ink lines
	return m


# ---------------------------------------------------------------- coming and going

func make(kind: String, shape: String, size: Vector2, grams: float) -> Crumb:
	var c: Dictionary = Crush.KINDS[kind]
	var g := Crumb.new()
	g.kind = kind
	g.shape = SHAPES.find(shape)
	g.size = size
	g.grams = grams
	g.colour = c.colour
	g.inside = c.inside
	g.skin = c.skin
	_show(g)
	return g


func _show(g: Crumb) -> void:
	var rows: Array = _rows[g.shape]
	if rows.size() >= _mm[g.shape].instance_count:
		return
	g.row = rows.size()
	g.at = Vector3.INF
	rows.append(g)
	_mm[g.shape].set_instance_transform(g.row, NONE)
	_mm[g.shape].visible_instance_count = rows.size()
	_nodes[g.shape].visible = true
	paint(g)


func paint(g: Crumb) -> void:
	if g.row < 0:
		return
	var c := g.colour
	c.a = (g.skin + 0.5) / 8.0
	_mm[g.shape].set_instance_color(g.row, c)
	_mm[g.shape].set_instance_custom_data(g.row, Color(g.inside.r, g.inside.g, g.inside.b, g.wet))


func drop(g: Crumb) -> void:
	flying.erase(g)
	g.close.clear()
	if g.row < 0:
		return
	var rows: Array = _rows[g.shape]
	var last: Crumb = rows.pop_back()
	if last != g:                                            # the last one moves into its place
		var mm := _mm[g.shape]
		mm.set_instance_transform(g.row, mm.get_instance_transform(last.row))
		last.row = g.row
		rows[g.row] = last
		paint(last)
	_mm[g.shape].visible_instance_count = rows.size()
	_nodes[g.shape].visible = not rows.is_empty()
	_loose[g.shape] = true
	g.row = -1


func full(shape: String) -> bool:
	return _rows[SHAPES.find(shape)].size() >= MANY - 12


func place(g: Crumb, at: Transform3D) -> void:
	if g.row < 0:
		return
	_mm[g.shape].set_instance_transform(g.row, at * Transform3D(Basis(g.b.x * (g.size.x if g.shape == HEAP else g.size.y), g.b.y * g.size.y * g.flat, g.b.z * g.size.x), g.p))
	g.at = at * g.p
	if not _boxes[g.shape].encloses(_round(g)):
		_boxes[g.shape] = _boxes[g.shape].merge(_round(g).grow(0.05)) if _boxes[g.shape].has_volume() else _round(g)
		_nodes[g.shape].custom_aabb = _boxes[g.shape]
	_loose[g.shape] = true


static func _round(g: Crumb) -> AABB:
	var r := g.size.x + g.size.y * 2.0 + 0.005
	return AABB(g.at - Vector3.ONE * r, Vector3.ONE * r * 2.0)


## now and then the box of a shape is drawn tight again round what there is
func _tighten() -> void:
	for s in SHAPES.size():
		if not _loose[s]:
			continue
		_loose[s] = false
		var box := AABB()
		var long := 0.001
		for g: Crumb in _rows[s]:
			long = maxf(long, g.size.x)
			if g.at != Vector3.INF:
				box = box.merge(_round(g)) if box.has_volume() else _round(g)
		_boxes[s] = box
		_nodes[s].lod_bias = long                            # the bodies are 1 long, these are millimetres
		if box.has_volume():
			_nodes[s].custom_aabb = box


## out into the air, from a place in the world
func fly(g: Crumb, at: Vector3, v: Vector3, to: Object) -> void:
	g.home = null
	g.p = at
	g.v = v
	g.to = to
	g.secs = 0.0
	g.close.clear()
	flying.append(g)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_next -= dt
	if _next < 0.0:
		_next = 1.0
		_tighten()
	for g: Crumb in flying.duplicate():
		g.secs += dt
		g.v.y -= 9.8 * dt
		g.p += g.v * dt
		g.b = (Basis.from_euler(g.spin * dt) * g.b).orthonormalized()
		place(g, Transform3D())
		if lands.is_valid():
			lands.call(g)
		if g.secs > g.lasts and g in flying:
			drop(g)
		elif g.secs > g.lasts - 0.4 and g.lasts > 3.0:       # it doesn't go out like a lamp
			g.size *= 1.0 - minf(1.0, 6.0 * dt)


func clear() -> void:
	for rows: Array in _rows:
		for g: Crumb in rows:
			g.close.clear()
			g.home = null
			g.row = -1
		rows.clear()
	flying.clear()
	for m in _mm:
		m.visible_instance_count = 0


func _exit_tree() -> void:
	clear()


# ---------------------------------------------------------------- bodies: half as thick and half as long as 1, long way along Z
# uv: place on its tile of the picture. uv2.x 1: a broken face, painted in the colour of its inside

static func _blob(rings: int, spokes: int, f: Callable, inner := Callable()) -> ArrayMesh:
	return _with_far(_round_body(rings, spokes, f, inner), f, inner)


## The same body twice more with fewer sides, for when it is only a pixel or two wide. The engine changes over by itself:
## FAR is how large, in halves of its length, a mistake is that nobody sees any more once it is smaller than a pixel.
const FAR := {0.7: [3, 4], 1.6: [2, 3]}

static func _with_far(a: Array, f: Callable, inner := Callable()) -> ArrayMesh:
	var lods := {}
	for e: float in FAR:
		var b := _round_body(FAR[e][0], FAR[e][1], f, inner)
		var o: int = a[Mesh.ARRAY_VERTEX].size()
		for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			a[k].append_array(b[k])
		var ix := PackedInt32Array()
		for i: int in b[Mesh.ARRAY_INDEX]:
			ix.append(i + o)
		lods[e] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	return m


static func _round_body(rings: int, spokes: int, f: Callable, inner := Callable()) -> Array:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in rings + 1:
		for j in spokes + 1:
			var a := PI * i / rings
			var q := TAU * (j % spokes + 0.5 * (i % 2)) / spokes
			var at: Vector3 = f.call(Vector3(sin(a) * cos(q), sin(a) * sin(q), -cos(a)))
			p.append(at)
			uv.append(Vector2(0.03 + 0.94 * j / spokes, 0.03 + 0.94 * i / rings))
			u2.append(Vector2(1.0 if inner.is_valid() and inner.call(at) else 0.0, 0.0))
	for i in rings:
		for j in spokes:
			var o := i * (spokes + 1) + j
			var n := o + spokes + 1
			if i < rings - 1:
				ix.append_array([o, n, n + 1] if i % 2 == 0 else [o, n, o + 1])
			if i > 0:
				ix.append_array([o, n + 1, o + 1] if i % 2 == 0 else [n, n + 1, o + 1])
	return _smooth(p, uv, u2, ix)


## one normal for every place, whatever the picture does there
static func _smooth(p: PackedVector3Array, uv: PackedVector2Array, u2: PackedVector2Array, ix: PackedInt32Array) -> Array:
	var sum := {}
	for t in range(0, ix.size(), 3):
		var n := (p[ix[t + 2]] - p[ix[t]]).cross(p[ix[t + 1]] - p[ix[t]])
		for k in 3:
			var key := p[ix[t + k]].snappedf(0.001)
			sum[key] = sum.get(key, Vector3.ZERO) + n
	var out := PackedVector3Array()
	for q in p:
		out.append((sum.get(q.snappedf(0.001), Vector3.UP) as Vector3).normalized())
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = out
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = u2
	a[Mesh.ARRAY_INDEX] = ix
	return a


static func _mesh(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## the top of a heap in a bowl: 1 wide, 1 high in the middle, its edge goes down into the bowl
static func _heap() -> ArrayMesh:
	var p := PackedVector3Array([Vector3.UP])
	var uv := PackedVector2Array([Vector2(0.5, 0.5)])
	var u2 := PackedVector2Array([Vector2.ZERO])
	var ix := PackedInt32Array()
	for i in 3:
		for j in 12:
			var r := (i + 1) / 3.0
			var a := TAU * (j + 0.5 * (i % 2)) / 12.0
			var at := Vector3(cos(a) * r, (1.0 - r * r) * (1.0 + 0.10 * sin(a * 3.0 + i)) - (0.25 if i == 2 else 0.0), sin(a) * r)
			p.append(at)
			uv.append(Vector2(0.5 + at.x * 0.47, 0.5 + at.z * 0.47))
			u2.append(Vector2.ZERO)
	for j in 12:
		ix.append_array([0, 1 + j, 1 + (j + 1) % 12])
		for i in 2:
			var a := 1 + i * 12 + j
			var b := 1 + i * 12 + (j + 1) % 12
			ix.append_array([a, a + 12, b, b, a + 12, b + 12] if i % 2 else [a, a + 12, b + 12, a, b + 12, b])
	return _mesh(_smooth(p, uv, u2, ix))


## a grain of powder, four sides are enough
static func _speck() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector3(0, 1, 0), Vector3(-0.9, -0.5, -0.6), Vector3(0.9, -0.5, -0.5), Vector3(0.1, -0.5, 1.0)]
	for f: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
		var p := [c[f[0]], c[f[1]], c[f[2]]]
		var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
		if n.dot(p[0] + p[1] + p[2]) < 0.0:
			n = -n
			p = [p[0], p[2], p[1]]
		for q: Vector3 in p:
			s.set_normal(n)
			s.set_uv(Vector2(q.x, q.z) * 0.4 + Vector2(0.5, 0.5))
			s.set_uv2(Vector2.ZERO)
			s.add_vertex(q)
	return s.commit()


static func _ball() -> ArrayMesh:
	return _blob(5, 6, func(q: Vector3) -> Vector3: return q * (1.06 + 0.05 * sin(q.x * 3.0 + q.y * 4.0)))


## a chickpea has a beak, and a furrow that runs up to it
static func _pea() -> ArrayMesh:
	return _blob(7, 8, func(q: Vector3) -> Vector3:
		var beak := exp(-pow(q.angle_to(Vector3(0, 0.35, 0.94)) / 0.42, 2.0))
		var furrow := exp(-pow(q.x / 0.20, 2.0)) * smoothstep(-0.3, 0.6, q.z)
		return q * (1.04 + 0.30 * beak - 0.13 * furrow))


static func _seed() -> ArrayMesh:
	return _blob(4, 5, func(q: Vector3) -> Vector3: return Vector3(q.x, q.y + 0.35 * (q.z * q.z - 0.4), q.z) * Vector3(1.1, 1.1, 1.0))


## a dried pepper: long, bent, its stalk end wide and its tip thin
static func _pod() -> ArrayMesh:
	return _blob(7, 6, func(q: Vector3) -> Vector3:
		var fat := lerpf(1.15, 0.42, smoothstep(-0.7, 1.0, q.z)) * (0.35 if q.z < -0.93 else 1.0)
		return Vector3(q.x * fat + 0.9 * q.z * q.z, q.y * fat * (0.75 + 0.2 * sin(q.z * 9.0)), q.z))


static func _clove() -> ArrayMesh:
	return _blob(6, 7, func(q: Vector3) -> Vector3:
		var fat := 1.0 - 0.45 * smoothstep(0.1, 1.0, q.z)
		return Vector3(q.x * fat, q.y * fat * (1.0 if q.y > 0.0 else 0.75) - 0.45 * q.z * q.z + 0.15, q.z))


static func _nut() -> ArrayMesh:
	return _blob(6, 8, func(q: Vector3) -> Vector3:
		return Vector3(q.x, q.y * 0.8, q.z) * (0.92 + 0.13 * sin(q.x * 7.0 + 1.0) * cos(q.z * 6.0) + 0.09 * sin(q.y * 9.0 + q.z * 4.0) - 0.16 * exp(-pow(q.x / 0.14, 2.0))))


## a soft piece: one side still has its skin
static func _lump() -> ArrayMesh:
	return _blob(4, 6, func(q: Vector3) -> Vector3:
		return q * (0.96 + 0.16 * sin(q.x * 3.7 + 1.1) + 0.14 * cos(q.y * 3.1 + q.z * 2.6)), func(at: Vector3) -> bool: return at.y > -0.35)


static func _half() -> ArrayMesh:
	return _blob(6, 8, func(q: Vector3) -> Vector3: return Vector3(q.x, minf(q.y, 0.04 + 0.05 * sin(q.x * 4.0 + q.z * 3.0)), q.z) * 1.05, func(at: Vector3) -> bool: return at.y > -0.06)


## a splinter with sharp edges
static func _shard() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector3(-0.9, -0.7, -0.8), Vector3(0.8, -0.9, -0.6), Vector3(0.95, -0.6, 0.7), Vector3(-0.7, -0.8, 0.95), Vector3(-0.5, 0.75, -0.55), Vector3(0.65, 0.6, -0.8), Vector3(0.45, 0.95, 0.5), Vector3(-0.8, 0.5, 0.6)]
	for f: Array in [[0, 1, 2, 3, 0.0], [4, 5, 6, 7, 1.0], [0, 1, 5, 4, 1.0], [1, 2, 6, 5, 1.0], [2, 3, 7, 6, 0.0], [3, 0, 4, 7, 1.0]]:
		var mid: Vector3 = (c[f[0]] + c[f[1]] + c[f[2]] + c[f[3]]) / 4.0
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			var p := [c[f[t[0]]], c[f[t[1]]], c[f[t[2]]]]
			var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
			if n.dot(mid) < 0.0:
				n = -n
				p = [p[0], p[2], p[1]]
			for q: Vector3 in p:
				s.set_normal(n)
				s.set_uv(Vector2(q.x + q.y * 0.4, q.z + q.y * 0.5) * 0.4 + Vector2(0.5, 0.5))
				s.set_uv2(Vector2(f[4], 0))
				s.add_vertex(q)
	return s.commit()


## a bent sheet with two sides: outside its skin, below its inside
static func _sheet(nx: int, nz: int, f: Callable, back_inside: bool, thick: float) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for back in 2:
		for i in nx:
			for j in nz:
				var p := []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u := (i + c.x) * 2.0 / nx - 1.0
					var v := (j + c.y) * 2.0 / nz - 1.0
					var at: Vector3 = f.call(u, v)
					var n := ((f.call(u, v + 0.05) as Vector3) - at).cross((f.call(u + 0.05, v) as Vector3) - at).normalized()
					p.append([at - n * thick * back, n * (1.0 - 2.0 * back), Vector2(0.5 + u * 0.46, 0.5 + v * 0.46)])
				for c: int in ([0, 1, 2, 0, 2, 3] if back == 0 else [0, 2, 1, 0, 3, 2]):
					s.set_normal(p[c][1])
					s.set_uv(p[c][2])
					s.set_uv2(Vector2(1.0 if back and back_inside else 0.0, 0))
					s.add_vertex(p[c][0])
	return s.commit()


static func _leaf() -> ArrayMesh:
	return _sheet(2, 4, func(u: float, v: float) -> Vector3:
		return Vector3(u * (1.0 - 0.88 * pow(absf(v), 2.4)) * (1.0 + 0.14 * sin(v * 8.0)), 0.25 * absf(u) - 0.30 * v * v + 0.12, v), false, 0.06)


static func _flake() -> ArrayMesh:
	return _sheet(2, 2, func(u: float, v: float) -> Vector3:
		return Vector3(u * (0.95 - 0.3 * v * v) + 0.2 * v, 0.35 * (1.0 - u * u) + 0.12 * v, v * (0.9 + 0.2 * u)), true, 0.16)


static func _shell() -> ArrayMesh:
	return _sheet(3, 3, func(u: float, v: float) -> Vector3:
		return Vector3(u * (0.85 - 0.25 * v), 0.62 * (1.0 - 0.6 * u * u - 0.6 * v * v), v * (0.9 + 0.12 * u)), true, 0.14)


## Five soaked grains that stick together: single ones would be too many
static func _cluster() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()
	for k in 14:                                             # a pinch of single grains that lie on each other, flat below
		var up := k / 13.0
		var a := k * 2.39996
		var one := _round_body(2, 4, func(q: Vector3) -> Vector3: return q * Vector3(0.21, 0.30, 0.34) * (1.0 + 0.18 * sin(k * 2.7)))
		var b := Basis(Vector3.UP, k * 1.9) * Basis(Vector3.RIGHT, 0.6 * sin(k * 1.3))
		var at := Vector3(cos(a), 0, sin(a)) * lerpf(0.92, 0.10, up * up) + Vector3.UP * lerpf(-0.62, 0.50, up)
		var o := p.size()
		for q: Vector3 in one[Mesh.ARRAY_VERTEX]:
			p.append(b * q + at)
		uv.append_array(one[Mesh.ARRAY_TEX_UV])
		u2.append_array(one[Mesh.ARRAY_TEX_UV2])
		for i: int in one[Mesh.ARRAY_INDEX]:
			ix.append(o + i)
	return _with_far(_smooth(p, uv, u2, ix), func(q: Vector3) -> Vector3: return q * 0.85)


## Eight leaves of a finely chopped herb that lie on each other: a heap of them is a real heap. The lower ones are darker
static func _tuft() -> ArrayMesh:
	var one := _sheet(2, 2, func(u: float, v: float) -> Vector3:
		return Vector3(u * (1.0 - 0.62 * absf(v)), 0.30 * absf(u) - 0.34 * v * v + 0.12, v * (1.0 + 0.10 * u)), false, 0.07).surface_get_arrays(0)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 8:
		var a := k * 2.39996
		var up := k / 7.0
		var b := Basis(Vector3.UP, a * 1.7) * Basis(Vector3.BACK, 0.75 * sin(k * 2.1)) * Basis(Vector3.RIGHT, 0.5 * cos(k * 1.3))
		var at := Vector3(cos(a), 0, sin(a)) * lerpf(0.66, 0.12, up * up) + Vector3.UP * lerpf(-0.45, 0.50, up)
		for i in (one[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			s.set_normal(b * one[Mesh.ARRAY_NORMAL][i])
			s.set_uv(one[Mesh.ARRAY_TEX_UV][i])
			s.set_uv2(Vector2(0, 0.42 * (1.0 - up) * float(k % 3 != 0)))
			s.add_vertex(at + b * (one[Mesh.ARRAY_VERTEX][i] * Vector3(0.36, 0.42, 0.50)))
	return s.commit()


## A piece out of one coat of an onion: a bent strip, outside its skin, inside white, thinner towards its ends, a dark line along its edges
static func _petal() -> ArrayMesh:
	var at := func(u: float, v: float, back: float) -> Vector3:
		var w := 1.0 - 0.42 * v * v
		var n := Vector2(5.4 * v / 5.2, 1.0).normalized()    # where it looks: along its bend, and up
		return Vector3(u * 1.30 * w, 2.7 * (1.0 - v * v) - 1.5 - 0.30 * u * u - n.y * 0.55 * w * back, v - n.x * 0.10 * back)
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var us := [-1.0, -0.84, 0.84, 1.0]
	for back: float in [0.0, 1.0]:
		for i in 3:
			for j in 6:
				var q: Array[Vector2] = []
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					q.append(Vector2(us[i + c.x], (j + c.y) / 3.0 - 1.0))
				for c: int in ([0, 1, 2, 0, 2, 3] if back == 0.0 else [0, 2, 1, 0, 3, 2]):
					var v := q[c].y
					s.set_normal((Vector3(q[c].x * 0.45, 1.0, 1.05 * v)).normalized() * (1.0 - 2.0 * back))
					s.set_uv(Vector2(0.5 + q[c].x * 0.46, 0.5 + v * 0.46))
					s.set_uv2(Vector2(back, 1.0 if i != 1 else -1.0))
					s.add_vertex(at.call(q[c].x, v, back))
	return s.commit()


## A torn piece of flat bread: seven uneven corners, a little bent. Brown above and below, light where it was torn
static func _crust() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(-0.90, -0.62), Vector2(-0.18, -1.0), Vector2(0.28, -0.72), Vector2(0.98, -0.40), Vector2(0.80, 0.30), Vector2(0.42, 0.98), Vector2(-0.62, 0.55)]
	var at := func(q: Vector2, y: float) -> Vector3:
		return Vector3(q.x * 3.1, y + 1.5 * q.x * q.x - 0.9 * q.y * q.y - 0.3, q.y)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, out: Vector3, inner: float, ink := 0.0) -> void:
		var n := (c - a).cross(b - a).normalized()
		var all := [a, b, c]
		if n.dot(out) < 0.0:
			n = -n
			all = [a, c, b]
		for q: Vector3 in all:
			s.set_normal(n)
			s.set_uv(Vector2(q.x / 3.1, q.z) * 0.42 + Vector2(0.5, 0.5))
			s.set_uv2(Vector2(inner, ink))
			s.add_vertex(q)
	for k in 7:
		var a: Vector2 = rim[k]
		var b: Vector2 = rim[(k + 1) % 7]
		for y: float in [1.0, -1.0]:                         # its two sides, each with a dark line all round
			var o_ := Vector3.UP * y
			tri.call(at.call(Vector2.ZERO, 0.85 * y), at.call(a * 0.89, 0.60 * y), at.call(b * 0.89, 0.60 * y), o_, 0.0)
			tri.call(at.call(a * 0.89, 0.60 * y), at.call(a, 0.55 * y), at.call(b, 0.55 * y), o_, 0.0, 1.0)
			tri.call(at.call(a * 0.89, 0.60 * y), at.call(b, 0.55 * y), at.call(b * 0.89, 0.60 * y), o_, 0.0, 1.0)
		var o := Vector3((a.x + b.x) * 3.1, 0, a.y + b.y)
		tri.call(at.call(a, 0.55), at.call(b, 0.55), at.call(b, -0.55), o, 1.0)
		tri.call(at.call(a, 0.55), at.call(b, -0.55), at.call(a, -0.55), o, 1.0)
	return s.commit()


## a string of soft food, or a sprig: long, thin, bent like an S
static func _strand() -> ArrayMesh:
	return _blob(8, 5, func(q: Vector3) -> Vector3:
		var r := maxf(Vector2(q.x, q.y).length(), 0.001)
		var w := (0.95 - 0.55 * pow(absf(q.z), 3.0)) * minf(1.0, r * 2.2)
		return Vector3(q.x / r * w * 1.3 + 2.6 * sin(q.z * 2.9 + 0.4), q.y / r * w * 0.75 + 1.2 * cos(q.z * 2.4) - 0.7, q.z))
