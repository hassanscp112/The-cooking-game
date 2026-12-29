extends Node3D
## What only the caves have: the pictures of their light for all paints, flames, glow-worms, shafts of daylight, dust and drops,
## which rooms one can see from where, and the light on what moves in here (people, cart, horse).

const GRIDS := ["grid_a", "grid_b", "grid_c"]
const ALL := AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
var land: Land
var told := {}
var _mine: Array[ShaderMaterial] = []
var _rooms: Image                                            # which part of the cave each spot lies in, and how high its roof is
var _places := []                                            # for each of the nine parts (six rooms, before the east mouth, before the west one, up on the hill) what belongs to it
var _here := -1


func _init(l: Land) -> void:
	land = l


func hour(now: Dictionary) -> void:                          # which of the eight hours it is, for light_at
	var way: float = Hours.way(land._hour)
	var i := 0
	while i < 6 and Land.STEPS[i + 1] < way:
		i += 1
	var f := clampf(inverse_lerp(Land.STEPS[i], Land.STEPS[i + 1], way), 0.0, 1.0)
	var w := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	w[i] = 1.0 - f
	w[i + 1] = f
	now.hours_a = Vector4(w[0], w[1], w[2], w[3])
	now.hours_b = Vector4(w[4], w[5], w[6], w[7])


func _ready() -> void:
	told = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	for k: String in ["pool", "flame", "worms", "beam", "falls", "motes"]:
		land.mat(k)
	var g: Dictionary = told.grid
	var n := Vector3(g.n[0], g.n[1], g.n[2])
	for m in land._all:
		if not m.shader.resource_path.contains("/caves/"):
			continue
		_mine.append(m)
		for k: String in GRIDS:
			m.set_shader_parameter(k, load(land.path(k + ".png")))
		m.set_shader_parameter("grid_lo", Vector3(g.lo[0], g.lo[1], g.lo[2]) - Vector3.ONE * float(g.cell) * 0.5)
		m.set_shader_parameter("grid_wide", Vector3.ONE / (n * float(g.cell)))
		m.set_shader_parameter("holes", load(land.path("holes.png")))
		var h: Array = told.holes.at
		m.set_shader_parameter("holes_at", Vector4(h[0], h[1], 1.0 / h[2], 1.0 / h[3]))
		m.set_shader_parameter("holes_high", Vector2(told.holes.high[0], told.holes.high[1]))
		m.set_shader_parameter("gates", load(land.path("gates.png")))
		var e: Array = told.gates.at[0]
		var w: Array = told.gates.at[1]
		m.set_shader_parameter("gate_east", Vector4(e[0], e[1], e[2], e[3]))
		m.set_shader_parameter("gate_west", Vector4(w[0], w[1], w[2], w[3]))
	var water := land.mat("pool")
	if land.glass and not land.glass.waters.has(water):
		land.glass.waters.append(water)
	if told.has("flames"):
		_flames()
		_worms()
		_drops(water)
		_motes()
	_beam()
	_sort()


## many small pictures that a shader puts where they belong. each: [place, four numbers]
func _many(what: String, them: Array, wide := 1.0, mirrored := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(wide, 1.0)
	mm.mesh = q
	mm.instance_count = them.size()
	for i in them.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, them[i][0]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, them[i][1])
	mm.custom_aabb = ALL
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	_show(n, what, mirrored)


func _show(n: GeometryInstance3D, what: String, mirrored := false) -> void:
	n.material_override = land.mat(what)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2 | (Mirror.LAYER if mirrored else 0)
	n.name = what
	add_child(n)


func _flames() -> void:
	var them := []
	for i in told.flames.size():
		var f: Array = told.flames[i]
		them.append([Vector3(f[0], f[1], f[2]), Color(fposmod(i * 0.618, 1.0), 0, 0, 0)])
	_many("flame", them, 1.0, true)


## single dots: a mesh of tiny squares, the shader makes them whole dots of the picture
func _dots(what: String, places: PackedVector3Array, luck: PackedFloat32Array, mirrored: bool) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	for i in places.size():
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(places[i])
			uv.append(c)
			uv2.append(Vector2(luck[i], 0))
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = ALL
	var n := MeshInstance3D.new()
	n.mesh = m
	_show(n, what, mirrored)


func _worms() -> void:
	var r := FileAccess.get_file_as_bytes(land.path("worms.bin")).to_float32_array()
	var p := PackedVector3Array()
	var l := PackedFloat32Array()
	for i in r.size() / 4:
		p.append(Vector3(r[i * 4], r[i * 4 + 1], r[i * 4 + 2]))
		l.append(r[i * 4 + 3])
	_dots("worms", p, l, true)


func _motes() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 4
	var p := PackedVector3Array()
	var l := PackedFloat32Array()
	for i in 420:
		p.append(Vector3(g.randf(), g.randf(), g.randf()))
		l.append(g.randf())
	_dots("motes", p, l, false)


func _drops(water: ShaderMaterial) -> void:
	var rings := []
	var them := []
	for i in told.drops.size():
		var d: Array = told.drops[i]
		rings.append(Vector4(d[0], d[1], d[2], 1.0))
		them.append([Vector3(d[0], d[3], d[1]), Color(d[2] / 10.0, (d[3] - float(told.water)) / 30.0, fposmod(i * 0.37, 1.0), 0.0)])
	water.set_shader_parameter("drops", rings)
	_many("falls", them)


func _beam() -> void:
	var m := land.mat("beam")
	var lo := Vector3(-36, 0, -36)
	var hi := Vector3(34, 27, 14)
	m.set_shader_parameter("lo", lo)
	m.set_shader_parameter("hi", hi)
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = hi - lo
	n.mesh = b
	n.position = (lo + hi) * 0.5
	n.sorting_offset = -50.0
	_show(n, "beam")


# ------------------------------------------------------------ only what one can see from here
const ZONES := ["porch", "bend", "hall", "columns", "still", "exit"]


func _sort() -> void:
	_rooms = (load(land.path("rooms.png")) as Texture2D).get_image()
	for i in 9:
		_places.append([])
	for n in land.get_children():
		if n is MeshInstance3D:
			var w := String(n.name).split("_")
			match w[0]:
				"cave", "drape":
					_places[ZONES.find(w[1])].append(n)
				"crag":
					_places[{"east": 6, "west": 7, "holes": 8}[w[1]]].append(n)
				"water":
					_places[4 if w[1] == "still" else 2].append(n)
				"near":
					var at: Vector3 = (n as MeshInstance3D).get_aabb().get_center()
					_places[8 if absf(at.x + 10.0) < 80.0 and absf(at.z - 6.0) < 50.0 else 6 if at.x > -10.0 else 7].append(n)
				"far":
					_places[6].append(n)
					_places[7].append(n)
	for c in land.crowds:
		var w := String(c.name).split("_")
		var last := w[w.size() - 1]
		if last in ["east", "west", "top"]:
			_places[{"east": 6, "west": 7, "top": 8}[last]].append(c)
		elif String(c.name) == "far_trees":
			_places[6].append(c)
			_places[7].append(c)
	for n in get_children():
		if String(n.name) == "worms":
			_places[4].append(n)
		elif String(n.name) in ["beam", "motes"]:
			_places[2].append(n)


## 0 to 5 one of the rooms, 6 and 7 before a mouth, 8 up on the hill, 9 somewhere outside
func part_at(p: Vector3) -> int:
	var r: Dictionary = told.rooms
	var q := Vector2i(roundi((p.x - r.lo[0]) / r.cell), roundi((p.z - r.lo[1]) / r.cell))
	if q.x >= 0 and q.y >= 0 and q.x < _rooms.get_width() and q.y < _rooms.get_height():
		var c := _rooms.get_pixelv(q)
		if c.r8 > 0 and p.y < c.g8 / 6.0 - 3.0 + 3.2:
			return c.r8 - 1
	for i in 2:
		var g: Array = told.gates.at[i]
		var to := Vector2(p.x - g[0], p.z - g[1])
		if p.y < 22.0 and to.dot(Vector2(g[2], g[3])) > 0.0 and to.length() < 60.0:
			return 6 + i
	return 8 if Vector2(p.x + 4.0, p.z + 20.0).length() < 60.0 and p.y > 14.0 else 9


# ------------------------------------------------------------ the light on what moves in here
var _air := {}                                               # the three grids as lists of pictures
var _in := 0.0                                               # 0 out in the open, 1 inside
var _got := Vector3.ZERO
var _sunny := 0.0


## sky, lamps and sun by way of the walls at a place, as roots
func light_at(p: Vector3) -> Vector3:
	if _air.is_empty():
		for k: String in GRIDS:
			_air[k] = (load(land.path(k + ".png")) as Texture3D).get_data()
	var g: Dictionary = told.grid
	var q := (p - Vector3(g.lo[0], g.lo[1], g.lo[2])) / float(g.cell)
	var i := Vector3i(clampi(roundi(q.x), 0, int(g.n[0]) - 1), clampi(roundi(q.y), 0, int(g.n[1]) - 1), clampi(roundi(q.z), 0, int(g.n[2]) - 1))
	var c: Array = GRIDS.map(func(k: String) -> Color: return (_air[k][i.y] as Image).get_pixel(i.x, i.z))
	var a: Vector4 = land.now.hours_a
	var b: Vector4 = land.now.hours_b
	return Vector3(c[0].r, c[0].g, c[1].r * a.x + c[1].g * a.y + c[1].b * a.z + c[1].a * a.w + c[2].r * b.x + c[2].g * b.y + c[2].b * b.z + c[2].a * b.w)


## does the sun fall through a hole in the roof or through a mouth onto this place? 0 or 1
func sun_at(p: Vector3) -> float:
	var to: Vector3 = land.now.to
	var h: Array = told.holes.at
	if to.y > 0.06:
		var q := p + to * ((float(told.holes.high[0]) - p.y) / to.y)
		for t: Array in told.holes.them:
			var d := Vector2(q.x - t[0], q.z - t[1]).rotated(-t[4])
			if Vector2(d.x / t[2], d.y / t[3]).length() < 1.0:
				return 1.0
	for g: Array in told.gates.at:
		var out := Vector2(g[2], g[3])
		var along := Vector2(p.x - g[0], p.z - g[1]).dot(out)
		var ds := Vector2(to.x, to.z).dot(out)
		if along < 0.0 and ds > 0.03 and to.y > 0.0:
			var q := p - to * (along / ds)
			if absf(Vector2(q.x - g[0], q.z - g[1]).dot(Vector2(-out.y, out.x))) < 6.5 and q.y < 7.5 and along > -26.0:
				return 1.0
	return 0.0


func _light_movers(eye: Vector3, ahead: Vector3, inside: bool, dt: float) -> void:
	var p := eye + ahead * 3.5
	var f := minf(dt * 3.0, 1.0) if _in >= 0.0 else 1.0
	_in = lerpf(_in, 1.0 if inside else 0.0, f)
	if inside:
		_got = _got.lerp(light_at(p), f)
		_sunny = lerpf(_sunny, sun_at(p + Vector3(0, -0.6, 0)), f)
	var now := land.now
	var g := Vector3(pow(_got.x, 0.76) * 2.1, pow(_got.y, 0.86) * 1.15, pow(_got.z, 0.72) * 1.5)      # the same as lit() in cave_light.gdshaderinc
	g = Vector3(g.x / (1.0 + g.x * 0.48), g.y / (1.0 + g.y * 0.25), g.z / (1.0 + g.z * 0.30))
	var here: Vector3 = Vector3(0.105, 0.100, 0.104) + (now.up * 0.65 + now.down * 0.35) * g.x + now.sun * Vector3(1.04, 0.98, 0.86) * g.z * 0.62 + Vector3(1.12, 0.84, 0.54) * g.y
	var open: Vector3 = now.up * 0.65 + now.down * 0.35
	var amb: Vector3 = open.lerp(here, _in)
	var most := maxf(amb.x, maxf(amb.y, amb.z))
	land.air.ambient_light_color = Color(amb.x / most, amb.y / most, amb.z / most)
	land.air.ambient_light_energy = most * now.near
	var s: Vector3 = now.sun
	land.high.light_energy = maxf(maxf(s.x, s.y), maxf(s.z, 0.001)) * now.near_sun * lerpf(1.0, _sunny, _in)


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_light_movers(cam.global_position, -cam.global_basis.z, _here >= 0 and _here < 6, dt)
	var here := part_at(cam.global_position)
	if here == _here:
		return
	if _here < 0:
		_in = 1.0 if here < 6 else 0.0
	_here = here
	for m in _mine:                                          # the glow-worms' own light in the still hall
		m.set_shader_parameter("mine_glow", Vector3(0.010, 0.060, 0.056) if here == 4 else Vector3.ZERO)
	var sees: Array = told.sees[here].map(func(v: float) -> int: return int(v)) if here < 9 else [6, 7, 8]
	if here > 5:                                             # who stands outside sees round the hill, too
		for i: int in [6, 7, 8]:
			if not sees.has(i):
				sees.append(i)
	var on := {}
	for i in 9:
		for n: Node3D in _places[i]:
			on[n] = on.get(n, false) or sees.has(i)
	for n: Node3D in on:
		n.visible = on[n]
	if land.glass:                                           # no water in sight, no mirror
		var wet := here in [2, 3, 4] or here == 8
		land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if wet else SubViewport.UPDATE_DISABLED


var count := 0.0:
	set(_v):
		var out := []
		for t in land.crowds:
			if t.visible:
				for n in t.get_children():
					if n.visible:
						var k: int = n.multimesh.instance_count
						var tri := 0
						for s in n.multimesh.mesh.get_surface_count():
							tri += n.multimesh.mesh.surface_get_array_index_len(s) / 3
						out.append([k * tri, String(t.name), k, tri])
		out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("COUNT ", out.slice(0, 22))
