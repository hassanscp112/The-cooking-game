extends Node3D
## What only the cliffs have: the shared sea, the tufts round the eye, the wind from the sea.
##   land.own.gale = 0.9      a storm: 0 to 1

const SHEETS := [["turf", 7600, 25.0, 0.0, 1.0], ["turf_far", 5200, 78.0, 25.0, 2.1]]      # paint, tufts, metres across, the finer one inside it, how big
const FLEET := 9                                              # clouds in a row of their field, and how wide that is
const FIELD := 11000.0
var land: Land
var sea: Sea
var gale := 0.4
var _gone := 0.0
var _deck: ShaderMaterial
var _rain: ShaderMaterial
var _ships: MultiMesh
var _fleet := []                                              # each cloud: where, how big, which picture (r), which way round (g), luck (b)
var _wait := 0.0
var _awake: Array[ShaderMaterial] = []                        # birds: at night and in a storm they are gone
var _calm := 1.7                                             # how high the swell is when it does not blow hard
var _blown: Array[ShaderMaterial] = []


func _init(of: Land) -> void:
	land = of
	name = "own"
	sea = Sea.new(land)


func _ready() -> void:
	add_child(sea)
	var m := land.mat("cliff")
	m.set_shader_parameter("beds", load(land.path("beds.png")))
	sea.feed(m)
	var side := int(sqrt(land._heights.size()))
	var high := Image.create_from_data(side, side, false, Image.FORMAT_RF, land._heights.to_byte_array())
	high.convert(Image.FORMAT_RH)
	var ground := ImageTexture.create_from_image(high)
	for s: Array in SHEETS:
		m = land.mat(s[0])
		m.set_shader_parameter("ground", ground)
		m.set_shader_parameter("grows_map", load(land.path("grows.png")))
		m.set_shader_parameter("faces", load(land.path("near_faces.png")))
		m.set_shader_parameter("box", s[2])
		m.set_shader_parameter("inner", s[3])
		m.set_shader_parameter("big", s[4])
		m.render_priority = 110                                # after the ink: a black line round each blade would make a black field
		var n := MeshInstance3D.new()
		n.mesh = _tufts(s[1], 7 + s[1])
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		n.name = s[0]
		add_child(n)
		_blown.append(m)
	_blown.append(land.mat("fall"))
	for w: String in ["fall", "brook", "cliff"]:
		land.mat(w).set_shader_parameter("foam_map", load("res://lands/sea/foam.png"))
	var birds: GDScript = load("res://lands/savanna/savanna.gd")
	for f: Array in [["wings", 9, Vector3(-96, 47, 30), Vector3(58, 16, 52)], ["wings_", 7, Vector3(-46, 64, -78), Vector3(44, 14, 40)]]:
		_flock(birds._wings(f[1]), f[0], f[2], f[3])
	_spray()
	_calm = sea.high
	_clouds()


## birds that hang in the wind over the edge: two bent wings and nothing between them
func _flock(mesh: ArrayMesh, paint: String, middle: Vector3, wide: Vector3) -> void:
	var m := land.mat(paint)
	m.render_priority = -60
	m.set_shader_parameter("middle", middle)
	m.set_shader_parameter("wide", wide)
	m.set_shader_parameter("quick", 0.17)
	mesh.custom_aabb = AABB(Vector3(-3000, -400, -3000), Vector3(6000, 3600, 6000))
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.name = paint
	add_child(n)
	_awake.append(m)


## the clouds sail in from the sea, each by itself; the painted sky of the shared files is only for neighbours who look over here
func _clouds() -> void:
	var none := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	land.sky.set_shader_parameter("puffs", ImageTexture.create_from_image(none))
	_deck = land.mat("deck")
	_deck.set_shader_parameter("fleet", load(land.path("fleet.png")))
	_deck.set_shader_parameter("box", FIELD)
	_deck.render_priority = -98
	_rain = land.mat("rain")
	_rain.render_priority = -97
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for i in FLEET * FLEET:                                   # one somewhere in each square of their field, and never two of the same beside each other
		var p := (Vector2(i % FLEET, i / FLEET) + Vector2(g.randf_range(0.05, 0.95), g.randf_range(0.05, 0.95))) * FIELD / FLEET
		_fleet.append([Vector3(p.x, g.randf_range(780, 960), p.y), 300.0 + 480.0 * pow(g.randf(), 1.6), Color(((i % FLEET) * 3 + (i / FLEET) * 5 + 0.5) / 8.0 - floorf(((i % FLEET) * 3 + (i / FLEET) * 5) / 8.0), g.randf(), g.randf(), 0.0)])
	_ships = MultiMesh.new()
	_ships.transform_format = MultiMesh.TRANSFORM_3D
	_ships.use_colors = true
	_ships.use_custom_data = true
	_ships.mesh = QuadMesh.new()
	(_ships.mesh as QuadMesh).size = Vector2(2, 2)
	_ships.instance_count = _fleet.size()
	_ships.custom_aabb = AABB(Vector3(-9000, -500, -9000), Vector3(18000, 3000, 18000))
	var n := MultiMeshInstance3D.new()
	n.multimesh = _ships
	n.material_override = _deck
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.name = "clouds"
	add_child(n)
	var v := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	for i in 3:
		for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(Vector3(q.x, q.y, 0))
			uv2.append(Vector2(i, 0))
		t.append_array([i * 4, i * 4 + 2, i * 4 + 1, i * 4, i * 4 + 3, i * 4 + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = _ships.custom_aabb
	var r := MeshInstance3D.new()
	r.mesh = m
	r.material_override = _rain
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.layers = 2
	r.name = "rain"
	add_child(r)


## the furthest cloud first, or a far one would be drawn over a near one. They sail slowly: now and then is enough
func _line_up() -> void:
	var c := get_viewport().get_camera_3d()
	if not c or not _ships:
		return
	var w: Vector4 = _deck.get_shader_parameter("clouds")
	var gone := -Vector2(w.z, w.w) / maxf(w.y, 1e-6) - Vector2(c.global_position.x, c.global_position.z)
	var far := []
	for s: Array in _fleet:
		var p := Vector2(s[0].x, s[0].z) + gone
		p = (p / FIELD + Vector2(0.5, 0.5)).posmod(1.0) - Vector2(0.5, 0.5)
		far.append([p.length_squared(), s])
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in far.size():
		var s: Array = far[i][1]
		_ships.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s[1]), s[0]))
		_ships.set_instance_color(i, Color.WHITE)
		_ships.set_instance_custom_data(i, s[2])


## weather changes the hour's numbers before anything is told about them
func before(now: Dictionary) -> void:
	var g := smoothstep(0.45, 0.95, gale)
	if g <= 0.0:
		return
	var grey: Vector3 = Vector3.ONE * (now.air as Vector3).dot(Vector3(0.3, 0.59, 0.11))
	now.air = now.air.lerp(grey * Vector3(0.80, 0.84, 0.88), 0.7 * g)
	now.top = now.top.lerp(grey * Vector3(0.62, 0.67, 0.73), 0.8 * g)
	now.glow *= 1.0 - 0.7 * g
	now.sun *= 1.0 - 0.72 * g
	now.up = now.up.lerp(now.up * Vector3(1.10, 1.12, 1.14), g)
	now.stars *= 1.0 - g
	now.cloud = now.cloud.lerp(grey * 0.92, 0.75 * g)
	now.under = now.under.lerp(grey * Vector3(0.52, 0.56, 0.61), 0.85 * g)
	now.far *= 1.0 - 0.45 * g
	now.mist = lerpf(now.mist, 0.30, g)


func hour(now: Dictionary) -> void:
	if not _deck:
		return
	_deck.set_shader_parameter("cloud", now.cloud)
	_deck.set_shader_parameter("under", now.under)
	_deck.set_shader_parameter("disc", land.sky.get_shader_parameter("disc"))
	_rain.set_shader_parameter("under", now.under)
	for m in _awake:
		m.set_shader_parameter("awake", (1.0 - smoothstep(0.1, 0.4, now.stars)) * (1.0 - smoothstep(0.6, 0.8, gale)))
	var g := smoothstep(0.45, 0.95, gale)
	for m: ShaderMaterial in [_deck, _rain]:
		m.set_shader_parameter("there", 1.0 - smoothstep(0.2, 0.7, land.leans_much))
	_deck.set_shader_parameter("cover", lerpf(0.74, 1.1, g))
	_deck.set_shader_parameter("swell", lerpf(1.0, 1.7, g))


## everything that is water in the air is one crowd of cards: they stand at the foot of the rocks and wait for their wave
func _spray() -> void:
	var rows := FileAccess.get_file_as_bytes(land.path("surf.bin")).to_float32_array()
	var m := land.mat("spray")
	m.render_priority = 111
	m.set_shader_parameter("sheet", load(land.path("spray.png")))
	sea.feed(m)
	_blown.append(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                                     # without it this renderer reads rubbish
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	(mm.mesh as QuadMesh).size = Vector2(2, 2)
	mm.instance_count = rows.size() / 8
	mm.custom_aabb = AABB(Vector3(-256, -10, -256), Vector3(512, 120, 512))
	for i in mm.instance_count:
		var r := rows.slice(i * 8, i * 8 + 8)
		var out := Vector3(r[3], 0.0, r[4])
		mm.set_instance_transform(i, Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), Vector3(r[0], r[1], r[2])))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(r[7], r[5] / 4.0, r[6], 0.0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.name = "spray"
	add_child(n)


## `many` cards spread evenly over a square of 1. Where they stand works out the shader
func _tufts(many: int, luck: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var t := PackedInt32Array()
	for k in many:
		var p := Vector3(fposmod(0.5 + k * 0.7548776662, 1.0), 0.0, fposmod(0.5 + k * 0.5698402910, 1.0))
		var turn := Vector2(g.randf(), g.randf())
		var l := Color(g.randf(), g.randf(), g.randf())
		var i := v.size()
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(q)
			uv2.append(turn)
			c.append(l)
		t.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-300, -100, -300), Vector3(600, 400, 600))
	return m


func _process(dt: float) -> void:
	_gone += dt * lerpf(4.0, 15.0, gale)
	var g := smoothstep(0.45, 1.0, gale)
	if absf(sea.high - lerpf(_calm, 3.3, g)) > 0.01:
		sea.high = lerpf(_calm, 3.3, g)
	var rain: Array[Vector4] = []
	for i in 3:                                               # they wander along the edge of the sea and come and go
		var a: float = PI + [-0.75, 0.15, 0.95][i] + 0.25 * sin(_gone * 0.0011 + i * 2.0)
		rain.append(Vector4(cos(a), sin(a), [0.16, 0.24, 0.13][i], clampf(0.35 + 0.45 * sin(_gone * 0.003 + i * 2.4) + 0.4 * g, 0.0, 1.0)))
	_rain.set_shader_parameter("showers", rain)
	_wait -= dt
	if _wait < 0.0:
		_wait = 1.5
		_line_up()
	for m in _blown:
		m.set_shader_parameter("gale", Vector4(0.97, -0.24, gale, _gone))
