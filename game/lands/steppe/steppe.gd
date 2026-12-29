extends Node3D
## What only the steppe has: grass that goes along with the eye, the wind in it, and clouds that wander.
##   land.own.wind = 0.9; land.show_hour(17.0)        how hard it blows, 0 to 1

const SHEETS := [                                            # how wide, how many tufts, half as wide as one is, how tall
	{box = 26.0, many = 4600, card = Vector2(0.42, 0.30)},
	{box = 66.0, many = 6400, card = Vector2(0.78, 0.33)},
	{box = 150.0, many = 5600, card = Vector2(1.55, 0.37)},
]
var land: Land
var wind := 0.75
var _t := 0.0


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
		m.set_shader_parameter("card", s.card)
		m.render_priority = 5 - i
		var one := MeshInstance3D.new()
		one.mesh = _tufts(s.many, 3 + i)
		one.material_override = m
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = 2
		add_child(one)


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


func hour(_now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("wind_much", wind)


func _process(dt: float) -> void:
	_t += dt
	land.sky.set_shader_parameter("drift", _t * 0.00006)
