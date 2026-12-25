class_name HeapView
extends Node3D
## What a heap in a vessel looks like: a net that stands as high as the heap, and some single grains on top of it.

const SPOKES := 36
const ROUNDS := 11
static var _net: ArrayMesh
static var _one: ArrayMesh
static var _tiles := {}

var top := MeshInstance3D.new()
var some := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var grain_mat := ShaderMaterial.new()
var _high := ImageTexture.new()
var _shares := ImageTexture.new()
var _tints := ImageTexture.new()
var _near := PackedInt32Array()          # for the places outside the vessel: the nearest one inside
var _set := {}
var _wait := 0.0
var _cake := 0.0


func _init(m: Mass) -> void:
	if _net == null:
		_net = _disc()
		_one = grain(6)
	top.mesh = _net
	mat.shader = preload("res://grains/heap.gdshader")
	grain_mat.shader = preload("res://grains/grain.gdshader")
	top.material_override = mat
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := m.rim
	var hi := r.y + r.x * 1.4
	top.custom_aabb = AABB(Vector3(-r.x, 0, -r.x), Vector3(r.x * 2, hi, r.x * 2))
	add_child(top)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _one
	mm.instance_count = clampi(int(r.x * r.x * PI * 5200.0), 26, 330)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in mm.instance_count:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 0.485
		mm.set_instance_custom_data(i, Color(0.5 + cos(a) * d, 0.5 + sin(a) * d, rng.randf(), rng.randf()))
	some.multimesh = mm
	some.material_override = grain_mat
	some.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	some.custom_aabb = top.custom_aabb
	some.visibility_range_end = 2.1
	add_child(some)
	var w := []
	for p: Array in m.wall:
		w.append(Vector2(p[0], p[1]))
	while w.size() < 8:
		w.append(w[-1])
	both("field", m.cell * Mass.N)
	mat.set_shader_parameter("wall", w)
	mat.set_shader_parameter("walls", mini(m.wall.size(), 8))
	grain_mat.set_shader_parameter("wide", r.x)
	_near.resize(Mass.N * Mass.N)
	for i in _near.size():
		_near[i] = i
		if m._inside[i] == 0:
			var p := Vector2(m._px[i % Mass.N], m._px[i / Mass.N])
			var q := p.limit_length(r.x - m.cell * 0.71)
			var x := clampi(roundi(q.x / m.cell + (Mass.N - 1) * 0.5), 0, Mass.N - 1)
			var z := clampi(roundi(q.y / m.cell + (Mass.N - 1) * 0.5), 0, Mass.N - 1)
			_near[i] = z * Mass.N + x


func both(what: String, v: Variant) -> void:
	if _set.get(what) == v and what in _set:
		return
	_set[what] = v
	mat.set_shader_parameter(what, v)
	grain_mat.set_shader_parameter(what, v)


static func picture(look: int) -> Texture2D:
	return load("res://grains/%s.png" % ["grains", "round", "grains"][look])


## `dt`: seconds since the last time, `far`: metres to whoever looks
func show_lot(l: Lot, dt: float, far: float) -> void:
	var m := l.heap
	visible = not m.empty()
	if not visible:
		return
	_wait -= dt
	var due := l.whole
	if absf(_cake - due) > 0.001:                            # touched: it is a heap like any other from there on
		_cake = move_toward(_cake, due, dt * 5.0) if _cake >= 0.0 else due
		both("cake", Vector3(l.round, m.low[Mass.N * Mass.N / 2 + Mass.N / 2] + m.ml * 1e-6 / (PI * l.round * l.round), _cake))
		some.multimesh.visible_instance_count = -1 if _cake < 0.5 else some.multimesh.instance_count / 6
	if not m.changed or _wait > 0.0:
		return
	_wait = 0.028 if far < 1.6 else 0.07 if far < 3.0 else 0.2
	m.changed = false
	var n := Mass.N * Mass.N
	var d := PackedFloat32Array()
	d.resize(n * 2)
	for i in n:
		var j := _near[i]
		d[i * 2] = m.h[j]
		d[i * 2 + 1] = m.h[j] - m.low[j]
	_put(_high, "heights", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGF, d.to_byte_array()), Image.FORMAT_RGH)
	both("plain", m.plain)
	if m.plain:
		both("share_all", Vector4(m.share[0].r, m.share[0].g, m.share[0].b, m.share[0].a))
		both("tint_all", Vector4(m.tint[0].r, m.tint[0].g, m.tint[0].b, m.tint[0].a))
	else:
		_put(_shares, "shares", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGBAF, _over_edge(m.share)), Image.FORMAT_RGBA8)
		_put(_tints, "tints", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGBAF, _over_edge(m.tint)), Image.FORMAT_RGBA8)


func _over_edge(c: PackedColorArray) -> PackedByteArray:
	var o := c.duplicate()
	for i in o.size():
		if _near[i] != i:
			o[i] = c[_near[i]]
	return o.to_byte_array()


func _put(t: ImageTexture, what: String, i: Image, format: Image.Format) -> void:
	i.convert(format)
	if t.get_width() == 0:
		t.set_image(i)
	else:
		t.update(i)
	if _set.get(what) != t:
		both(what, t)


## colours and size follow from what it is and how it was cooked
func dress(l: Lot) -> void:
	var sums := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	var size := 0.0
	var fine := 0.0
	var all := 0.0
	var look := 0
	var most := 0.0
	var cooked := clampf(l.done, 0.0, 1.0)
	for k: String in l.parts:
		if k.begins_with("~"):
			continue
		var g := Grain.line(k)
		if g.has("dye"):
			continue
		var w: float = l.parts[k]
		var c: Color = (g.raw as Color).lerp(g.done, cooked)
		sums[g.what] += Vector4(c.r, c.g, c.b, 1.0) * w
		if g.what == 0:
			all += w
			size += g.size * w
			fine += w * float(g.look == 2)
			if w > most:
				most = w
				look = g.look
	for i in 4:
		if sums[i].w > 0.0:
			var c: Vector4 = sums[i] / sums[i].w
			both("col%d" % i, Color(snappedf(c.x, 0.005), snappedf(c.y, 0.005), snappedf(c.z, 0.005)))
	var s := size / all if all > 0.0 else 1.0
	var grown := 1.0 + 0.20 * cooked
	mat.set_shader_parameter("grains", picture(look))
	both("tile", snappedf((0.175 if look == 0 else 0.16) * s * grown, 0.001))
	both("fine", fine / all if all > 0.0 else 0.0)
	both("crust", snappedf(l.crust, 0.02))
	both("mush", snappedf(maxf(smoothstep(1.2, 1.9, l.done), l.broken * 0.7), 0.02))
	both("shine", snappedf(clampf(l.oil / maxf(l.grams() * 0.06, 1.0), 0.0, 0.7) + 0.35 * l.wet(), 0.02))
	both("size", snappedf(s * grown, 0.01))
	both("loose", snappedf((0.35 + 0.65 * maxf(l.loose, 1.0 - cooked)) * (1.0 - smoothstep(1.2, 1.7, l.done)), 0.02))
	some.visible = fine < all * 0.5 or all == 0.0


static func _disc() -> ArrayMesh:
	var v := PackedVector3Array([Vector3.ZERO])
	var t := PackedInt32Array()
	for r in ROUNDS:
		var d := 1.0 if r == ROUNDS - 1 else pow((r + 1.0) / ROUNDS, 0.92)
		for s in SPOKES:
			var a := TAU * (s + 0.5 * (r % 2)) / SPOKES
			v.append(Vector3(cos(a) * d, 0, sin(a) * d))
	for s in SPOKES:
		t.append_array([0, 1 + s, 1 + (s + 1) % SPOKES])
	for r in ROUNDS - 1:
		for s in SPOKES:
			var a := 1 + r * SPOKES + s
			var b := 1 + r * SPOKES + (s + 1) % SPOKES
			if r % 2 == 0:
				t.append_array([a, a + SPOKES, b, b, a + SPOKES, b + SPOKES])
			else:
				t.append_array([a, a + SPOKES, b + SPOKES, a, b + SPOKES, b])
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = v
	m[Mesh.ARRAY_NORMAL] = n
	m[Mesh.ARRAY_INDEX] = t
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m)
	return out


## one grain of rice, half as big again as life, along x; `more`: a small bunch of them
static func grain(sides: int, more := 1, seed_ := 3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	sides = mini(sides, 4)
	for n in more:
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)) if more > 1 else Basis()
		var at := Vector3(rng.randfn(0, 0.0042), rng.randfn(0, 0.0042), rng.randfn(0, 0.0042)) if more > 1 else Vector3.ZERO
		var line := [[-0.0050, 0.0], [-0.0034, 0.0013], [0.0034, 0.0013], [0.0050, 0.0]]
		for i in 3:
			for s in sides:
				var q := []
				for c: Array in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
					var a: float = TAU * c[1] / sides + 0.5
					var r: float = line[c[0]][1]
					q.append([at + b * Vector3(line[c[0]][0], cos(a) * r, sin(a) * r), b * Vector3(signf(line[c[0]][0]) * 0.35, cos(a), sin(a)).normalized()])
				for k: int in [0, 1, 2, 0, 2, 3]:
					if i == 0 and k == 1 and false:
						continue
					st.set_normal(q[k][1])
					st.add_vertex(q[k][0])
	st.index()
	return st.commit()
