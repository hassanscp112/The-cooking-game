extends Node3D
## What only the steppe has: grass that goes along with the eye, the wind in it, and clouds that wander.
##   land.own.wind = 0.9; land.show_hour(17.0)        how hard it blows, 0 to 1
##   land.own.storm = 1.0; land.show_hour(17.0)       a thunderstorm far away over the plain: 0 is none, 1 all of it. In the late afternoon there is a bow in its rain

const SHEETS := [                                            # how wide, how many tufts, half as wide as one is, how tall
	{box = 22.0, many = 6400, card = Vector2(0.17, 0.23)},
	{box = 62.0, many = 8100, card = Vector2(0.36, 0.27)},
	{box = 150.0, many = 6400, card = Vector2(0.95, 0.32)},
]
var land: Land
var wind := 0.75
var storm := 0.0
var _t := 0.0
var _far := MeshInstance3D.new()
var _next := 4.0                                             # when it lightens again
var _since := 9.0
var _luck := RandomNumberGenerator.new()


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	for k: String in ["near", "far"]:
		land.mat(k).set_shader_parameter("more", load(land.path(k + "_more.png")))
	var bytes := FileAccess.get_file_as_bytes(land.path("heights.bin"))
	var n := int(sqrt(bytes.size() / 4.0))
	var ground := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, bytes))
	for i in SHEETS.size():
		var s: Dictionary = SHEETS[i]
		var m := land.mat("grass").duplicate() as ShaderMaterial
		land._all.append(m)
		m.set_shader_parameter("ground", ground)
		m.set_shader_parameter("more", load(land.path("near_more.png")))
		m.set_shader_parameter("box", s.box)
		m.set_shader_parameter("inner", SHEETS[i - 1].box if i else 0.0)
		m.set_shader_parameter("card", s.card)
		m.render_priority = 5 - i
		var one := MeshInstance3D.new()
		one.mesh = _tufts(s.many, 3 + i)
		one.material_override = m
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = 2
		add_child(one)
	_far.mesh = _band()
	_far.material_override = land.mat("storm")
	_far.material_override.render_priority = -90
	_far.material_override.set_shader_parameter("sheet", load(land.path("storm.png")))
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.layers = 2 | Mirror.LAYER
	_far.extra_cull_margin = 16384.0
	add_child(_far)


## a bent sheet round the eye, where the storm stands
func _band() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var mid := atan2(-0.423, 0.906)
	for i in 25:
		var a := mid + deg_to_rad(lerpf(-56.0, 56.0, i / 24.0))
		for y: float in [-0.06, 1.0]:
			st.add_vertex(Vector3(cos(a), y, sin(a)) * 4300.0)
	return st.commit()


## many cards in a square of 1, one in each field of a loose grid so that no bald spots are left
func _tufts(many: int, luck: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var side := int(sqrt(many))
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var t := PackedInt32Array()
	for i in side * side:
		var p := Vector3((i % side + g.randf()) / side, 0.0, (i / side + g.randf()) / side)
		var l := Vector2(g.randf(), g.randf())
		var c := Color(g.randf(), g.randf(), g.randf())
		for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(e)
			uv2.append(l)
			col.append(c)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2600, 4200))
	return m


func hour(now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("wind_much", wind)
	_far.visible = storm > 0.01
	var m := land.mat("storm")
	m.set_shader_parameter("storm", storm)
	m.set_shader_parameter("cloud", now.cloud)
	m.set_shader_parameter("under", now.under)
	m.set_shader_parameter("day", 1.0 - now.stars)


func _process(dt: float) -> void:
	_t += dt
	land.sky.set_shader_parameter("drift", _t * 0.00006)
	if _far.visible:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_far.global_position = cam.global_position
		_since += dt
		if _since > _next:                                   # one soft glow, seldom: never a flicker
			_since = 0.0
			_next = _luck.randf_range(5.0, 11.0)
			land.mat("storm").set_shader_parameter("flash_at", Vector2(_luck.randf_range(-0.45, 0.45), _luck.randf_range(0.2, 0.42)))
		land.mat("storm").set_shader_parameter("flash", smoothstep(0.0, 0.10, _since) * smoothstep(0.75, 0.16, _since))
	if land.ink:                                             # no black line along the edge of the plain
		land.ink.set_shader_parameter("fade_start", 14.0)
		land.ink.set_shader_parameter("fade_end", 34.0)
