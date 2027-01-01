class_name HeapView
extends Node3D
## What a heap in a vessel looks like: a net that stands as high as the heap, and pieces of golden crust
## where some of it lies.

const SPOKES := 36
const ROUNDS := 11
static var _net: ArrayMesh
static var _piece: ArrayMesh
static var _tiles := {}

var top := MeshInstance3D.new()
var gold: MultiMeshInstance3D            # the pieces of crust, once there are any
var gold_mat: ShaderMaterial
var mat := ShaderMaterial.new()
var _high := ImageTexture.new()
var _shares := ImageTexture.new()
var _tints := ImageTexture.new()
var _near := PackedInt32Array()          # for the places outside the vessel: the nearest one inside
var _set := {}
var _wait := 0.0
var _cake := 0.0
var _tall := 0.05


func _init(m: Mass) -> void:
	if _net == null:
		_net = _disc()
	top.mesh = _net
	mat.shader = preload("res://grains/heap.gdshader")
	top.material_override = mat
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := m.rim
	var hi := r.y + r.x * 1.4
	top.custom_aabb = AABB(Vector3(-r.x, 0, -r.x), Vector3(r.x * 2, hi, r.x * 2))
	add_child(top)
	var w := []
	for p: Array in m.wall:
		w.append(Vector2(p[0], p[1]))
	while w.size() < 8:
		w.append(w[-1])
	both("field", m.cell * Mass.N)
	mat.set_shader_parameter("wall", w)
	mat.set_shader_parameter("walls", mini(m.wall.size(), 8))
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
	if gold_mat:
		gold_mat.set_shader_parameter(what, v)


## `f`: the water's own movement, it says where it comes up. `hard` 0..1, `level`: metres, how high the water stands in there, -1: none
func boils(f: Flow, hard: float, level: float) -> void:
	hard = lerpf(float(_set.get("boil", 0.0)), hard, 0.12)
	if hard < 0.004:
		hard = 0.0
	both("boil", hard)
	both("level", snappedf(level, 0.0002))
	if hard > 0.0:
		_clock += get_process_delta_time()
		if f:
			both("wells", PackedVector4Array(f.wells.slice(0, 4)))
		elif _clock > 0.5:                                       # steam alone: now here, now there
			_clock = 0.0
			var w := PackedVector4Array()
			for i in 4:
				var a := randf() * TAU
				w.append(Vector4(cos(a), sin(a), 0.0, 0.0) * sqrt(randf()) * 0.8 + Vector4(0, 0, randf_range(0.5, 1.2), randf_range(0.15, 0.25)))
			both("wells", w)


var _clock := 0.0


static func picture(look: int) -> Texture2D:
	return load("res://grains/%s.png" % ["grains", "round", "grains", "chickpeas"][look])


## `dt`: seconds since the last time, `far`: metres to whoever looks
func show_lot(l: Lot, dt: float, far: float) -> void:
	_lot = l
	var m := l.heap
	visible = not m.empty()
	if not visible:
		return
	_wait -= dt
	var due := smoothstep(0.35, 0.60, l.stands) if m.skin else 0.0
	if l.whole > 0.0:
		_tall = m.low[Mass.N * Mass.N / 2 + Mass.N / 2] + m.ml * 1e-6 / (PI * l.round * l.round)
	if absf(_cake - due) > 0.001:                            # it stands like a cake, also with a piece out of it, until most of it is gone
		_cake = move_toward(_cake, due, dt * 5.0)
		both("cake", Vector3(l.round, _tall, _cake))
	var cut := move_toward(float(_set.get("cut", 0.0)), 1.0 - l.whole, dt * 6.0)
	both("cut", cut)
	if not m.changed or _wait > 0.0:
		return
	_wait = 0.028 if far < 1.6 else 0.07 if far < 3.0 else 0.2
	m.changed = false
	var n := Mass.N * Mass.N
	var d := PackedFloat32Array()
	d.resize(n * 2)
	var golden := 0.0
	for i in n:
		var j := _near[i]
		d[i * 2] = m.h[j]
		d[i * 2 + 1] = m.h[j] - m.low[j]
		if m.tint[j].a > golden and d[i * 2 + 1] > 0.003:
			golden = m.tint[j].a
	_pieces(golden > 0.03 and (_cake < 0.9 or l.whole < 0.5) and Grain.line(l.kind()).look != 3, m)      # chickpeas make no crust, each gets brown for itself
	_put(_high, "heights", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGF, d.to_byte_array()), Image.FORMAT_RGH)
	both("plain", m.plain)
	if m.plain:
		both("share_all", Vector4(m.share[0].r, m.share[0].g, m.share[0].b, m.share[0].a))
		both("tint_all", Vector4(m.tint[0].r, m.tint[0].g, m.tint[0].b, m.tint[0].a))
	else:
		_put(_shares, "shares", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGBAF, _over_edge(m.share)), Image.FORMAT_RGBA8)
		_put(_tints, "tints", Image.create_from_data(Mass.N, Mass.N, false, Image.FORMAT_RGBAF, _over_edge(m.tint)), Image.FORMAT_RGBA8)


## crust that broke lies on it in sheets
func _pieces(any: bool, m: Mass) -> void:
	if gold:
		gold.visible = any
	if not any or gold:
		return
	if _piece == null:
		_piece = _sheet()
	gold = MultiMeshInstance3D.new()
	gold_mat = ShaderMaterial.new()
	gold_mat.shader = preload("res://grains/crust.gdshader")
	for k: String in _set:
		gold_mat.set_shader_parameter(k, _set[k])
	gold_mat.set_shader_parameter("grains", preload("res://grains/grains.png"))
	gold_mat.set_shader_parameter("wide", m.rim.x)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _piece
	mm.instance_count = clampi(int(m.rim.x * m.rim.x * PI * 1500.0), 10, 90)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in mm.instance_count:                              # evenly, not in clumps
		var a := i * 2.39996 + rng.randf() * 0.7
		var r := sqrt((i + 0.4) / mm.instance_count) * 0.46
		mm.set_instance_transform(i, Transform3D())          # unset, a graphics card reads zeros here and draws nothing
		mm.set_instance_custom_data(i, Color(0.5 + cos(a) * r, 0.5 + sin(a) * r, rng.randf(), rng.randf()))
	gold.multimesh = mm
	gold.material_override = gold_mat
	gold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gold.custom_aabb = top.custom_aabb
	gold.visibility_range_end = 5.0
	add_child(gold)


## an uneven piece of crust, about three centimetres, bent like the pot it comes from. UV.x: how near its rim, UV.y: 1 its golden side,
## 0 its white underside. The shader bites the rim off along the grains
static func _sheet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := [0.0185, 0.0165, 0.0125, 0.0140, 0.0175, 0.0170, 0.0120, 0.0130, 0.0165, 0.0150]
	var up := []
	var low := []
	for i in long.size():
		var a := TAU * i / long.size() + 0.2
		var p := Vector3(cos(a) * long[i], 0, sin(a) * long[i])
		up.append(p + Vector3.UP * (0.0032 - 8.0 * long[i] * long[i]))
		low.append(p * 0.90 + Vector3.UP * (-0.0003 - 8.0 * long[i] * long[i]))
	for i in long.size():
		var k := (i + 1) % long.size()
		for v: Array in [[Vector3(0, 0.0032, 0), 0.0, 1.0], [up[i], 1.0, 1.0], [up[k], 1.0, 1.0], [low[i], 0.80, 0.0], [low[k], 0.80, 0.0], [up[i], 0.84, 0.45],
				[up[i], 0.84, 0.45], [low[k], 0.80, 0.0], [up[k], 0.84, 0.45]]:
			st.set_uv(Vector2(v[1], v[2]))
			var out: Vector3 = (v[0] as Vector3) * Vector3(26, 0, 26)
			st.set_normal((out + Vector3.UP).normalized() if v[2] == 1.0 else out.normalized())
			st.add_vertex(v[0])
	return st.commit()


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
	both("tile", snappedf((0.175 if look == 0 else 0.20 if look == 3 else 0.16) * s * grown, 0.001))
	both("fine", fine / all if all > 0.0 else 0.0)
	both("crust", snappedf(l.crust, 0.02))
	both("toast", snappedf(l.toast, 0.02))
	both("mush", snappedf(maxf(maxf(smoothstep(1.2, 1.9, l.done), l.broken * 0.7), 0.55 * cooked * (1.0 - smoothstep(0.30, 0.85, l.loose))), 0.02))
	both("shine", snappedf(clampf(l.oil / maxf(l.grams() * 0.06, 1.0), 0.0, 0.7) + 0.35 * l.wet(), 0.02))
	both("size", snappedf(s * grown, 0.01))
	both("soft", snappedf(cooked, 0.05))
	both("loose", snappedf((0.35 + 0.65 * maxf(l.loose, 1.0 - cooked)) * (1.0 - smoothstep(1.2, 1.7, l.done)), 0.02))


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


## one of them by itself, see KINDS in balls.gd
static func single(look: String) -> ArrayMesh:
	match look:
		"lentil":
			return pip(0.0036, 0.0015, 0.0036, 8, 2)
		"rice":
			return pip(0.0052, 0.0015, 0.0017, 6, 3)
	return ball(0.30 if look == "chickpea" else 0.0)


## something small and round all over, along x: so long, so high, so wide
static func pip(long: float, high: float, wide: float, round_: int, rings: int) -> ArrayMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = round_
	s.rings = rings
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var half := Vector3(long, high, wide)
	for i in v.size():
		if long > wide * 1.5:                                # its points are its ends
			v[i] = Vector3(v[i].y, v[i].x, v[i].z)
		n[i] = (v[i] / half).normalized()
		v[i] *= half
	if long > wide * 1.5:                                    # turned over, so are its faces
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		t.reverse()
		a[Mesh.ARRAY_INDEX] = t
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = null
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## so many of them in one, all at the same place: rain.gdshader lets each fly its own way. UV.x tells which one it is
static func bunch(one: ArrayMesh, many: int) -> ArrayMesh:
	var a := one.surface_get_arrays(0)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for k in many:
		for i: int in a[Mesh.ARRAY_INDEX]:
			t.append(i + v.size())
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		for i in a[Mesh.ARRAY_VERTEX].size():
			uv.append(Vector2((k + 0.5) / many, 0))
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return m


## one chickpea, half as big again as life: round, with its beak along x. Without a beak it is a pea
static func ball(beak := 0.30) -> ArrayMesh:
	var s := SphereMesh.new()
	s.radius = 0.0055
	s.height = 0.0106
	s.radial_segments = 8
	s.rings = 5
	var a := s.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] *= 1.0 + beak * smoothstep(0.75, 1.0, v[i].normalized().x)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = null
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## one grain of rice, half as big again as life, along x; `more`: a small bunch of them
static func grain(sides: int, more := 1, seed_ := 3, wide := 0.0042) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	sides = mini(sides, 4)
	for n in more:
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)) if more > 1 else Basis()
		var at := Vector3(rng.randfn(0, wide), rng.randfn(0, wide), rng.randfn(0, wide)) if more > 1 else Vector3.ZERO
		var line := [[-0.0050, 0.0], [-0.0034, 0.0013], [0.0034, 0.0013], [0.0050, 0.0]]
		for i in 3:
			for s in sides:
				var q := []
				for c: Array in [[i, s], [i, s + 1], [i + 1, s + 1], [i + 1, s]]:
					var a: float = TAU * c[1] / sides + 0.5
					var r: float = line[c[0]][1]
					q.append([at + b * Vector3(line[c[0]][0], cos(a) * r, sin(a) * r), b * Vector3(signf(line[c[0]][0]) * 0.35, cos(a), sin(a)).normalized()])
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_normal(q[k][1])
					st.add_vertex(q[k][0])
	st.index()
	return st.commit()


# ---------------------------------------------------------------- several eat from it, see travelers/feast.gd

var _lot: Lot
var _most := 1.0


func left() -> float:
	if _lot == null:
		return 0.0
	_most = maxf(_most, _lot.heap.ml)
	return _lot.heap.ml / _most


## the foot of the heap on that side, where one hasn't eaten down to the tray yet
func next_bite(from: Vector3) -> Vector2:
	var m := _lot.heap
	var q := to_local(from)
	var way := Vector2(q.x, q.z).normalized()
	for turn: float in [0.0, 0.35, -0.35, 0.8, -0.8, 1.6, -1.6, 2.6]:
		for k in 9:
			var p := way.rotated(turn) * m.rim.x * (0.86 - 0.10 * k)
			if m.deep_at(p.x, p.y) > 0.014:
				return p
	return Vector2(-1, -1)


func flat_spot(p: Vector2) -> Vector3:
	return Vector3(p.x, _lot.heap.high_at(p.x, p.y), p.y)


func flake_colour(_p: Vector2) -> Color:
	var look := _lot.mean()
	return Grains.colours({parts = _lot.parts, share = look[0], tint = look[1], done = _lot.done})[4].linear_to_srgb()
