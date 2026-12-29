extends Node3D
## What only the cliffs have: the shared sea, the tufts round the eye, the wind from the sea.
##   land.own.gale = 0.9      a storm: 0 to 1

const SHEETS := [["turf", 7600, 25.0, 0.0, 1.0], ["turf_far", 5200, 78.0, 25.0, 2.1]]      # paint, tufts, metres across, the finer one inside it, how big
var land: Land
var sea: Sea
var gale := 0.4
var _gone := 0.0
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
	land.mat("fall").set_shader_parameter("foam_map", load("res://lands/sea/foam.png"))
	_spray()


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
	for m in _blown:
		m.set_shader_parameter("gale", Vector4(0.97, -0.24, gale, _gone))
