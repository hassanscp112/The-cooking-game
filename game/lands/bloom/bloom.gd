extends Node3D
## What only the green flower hills have: grass and wild flowers that stand near the eye, the wind that runs over all of it in waves, flowers that shut in the evening and others
## that open at night, petals off the trees in blossom, butterflies, moths and swifts, the swing under the old tree, and the sounds.
##   land.own.wind = 0.8      how hard it blows, 0 to 1.2
##   land.own.awake = 0.0     to have the flowers shut (or open) against the hour; -1: as the hour says

const PETALS := preload("res://lands/looks/bloom.gd").PETALS
var land: Land
var wind := 0.6
var awake := -1.0
var _gone := 0.0
var _blown: Array[ShaderMaterial] = []                       # everything that asks for the wind
var _flowers: Array[ShaderMaterial] = []                     # everything that shows flowers
var _birds := ShaderMaterial.new()
var _small := ShaderMaterial.new()
var _gusts: Image
var _dark := 0.0
var _swing: Node3D


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var gusts: Texture2D = load("res://assets/lands/drifting.png")
	_gusts = gusts.get_image()
	if _gusts.is_compressed():
		_gusts.decompress()
	for k: String in ["near", "far"]:
		var m := land.mat(k)
		m.set_shader_parameter("bloom", load(land.path("bloom_%s.png" % k)))
		_flowers.append(m)
		_blown.append(m)
	var side := int(sqrt(land._heights.size()))
	var high := Image.create_from_data(side, side, false, Image.FORMAT_RF, land._heights.to_byte_array())
	high.convert(Image.FORMAT_RH)
	var ground := ImageTexture.create_from_image(high)
	for k: String in ["carpet", "carpet_far"]:
		var m := land.mat(k)
		m.set_shader_parameter("ground", ground)
		m.set_shader_parameter("bloom", load(land.path("bloom_near.png")))
		# the pictures in stand.png, as stand_sheet() in tools/art/lands/bloom_things.py draws them: two kinds of each colour, two pictures of each
		m.set_shader_parameter("opened", PackedVector4Array([Vector4(8, 9, 10, 11), Vector4(12, 13, 14, 15), Vector4(16, 17, 18, 19), Vector4(20, 21, 22, 23)]))
		m.set_shader_parameter("closed", PackedVector4Array([Vector4(24, 25, 24, 25), Vector4(30, 30, 28, 29), Vector4(27, 18, 27, 19), Vector4(20, 31, 21, 31)]))
		m.set_shader_parameter("sizes", PackedVector4Array([Vector4(0.56, 0.58, 0.44, 0.52), Vector4(0.74, 0.60, 0.48, 0.56), Vector4(0.46, 0.56, 0.84, 0.66), Vector4(0.68, 0.56, 0.58, 0.56)]))
		m.render_priority = 110                                # after the ink: thousands of blades with a black line round each would be a black field
		var n := MeshInstance3D.new()
		n.mesh = _cards(int(land.look.paints[k].many), int(land.look.paints[k].get("sheets", 2)))
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		n.name = k
		add_child(n)
		_flowers.append(m)
		_blown.append(m)
	var petal := PackedVector3Array(PETALS)
	for m in _flowers:
		m.set_shader_parameter("petal", petal)
	for k: String in ["blossom", "leaves", "bush", "may", "herb", "pool"]:
		_blown.append(land.mat(k))
	for k: String in ["blossom", "herb", "may"]:
		land.mat(k).render_priority = 109
	land.mat("pool").set_shader_parameter("puffs", load(land.path("puffs.png")))
	var far := land.mat("far_trees")
	far.set_shader_parameter("dark", PackedVector3Array([Vector3(0.27, 0.225, 0.225), Vector3(0.110, 0.150, 0.075), Vector3(0.090, 0.120, 0.065), Vector3(0.100, 0.125, 0.075)]))
	far.set_shader_parameter("light", PackedVector3Array([Vector3(0.62, 0.55, 0.535), Vector3(0.290, 0.350, 0.150), Vector3(0.215, 0.270, 0.125), Vector3(0.400, 0.415, 0.330)]))
	_life(ground)
	for m in _blown:
		m.set_shader_parameter("gusts", gusts)
	_swing = land.get_node_or_null("swing")
	if _swing:
		_swing.position = land.spots.swing
	if Sfx._world == null:                                   # the land by itself, without the game
		Sfx.move_in(self)
	blow(0.0)


## swifts high up, and a crowd of petals, butterflies and moths: each moves in its shader
func _life(ground: Texture2D) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var bow := SurfaceTool.new()
	bow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:                              # a long thin wing swept back on each side, and between them the body behind the bow
		for v: Vector3 in [Vector3(0, 0, 0), Vector3(0.45 * s, 0, 0.16), Vector3(0, 0, 0.30), Vector3(0.45 * s, 0, 0.16), Vector3(1.0 * s, 0, 0.72), Vector3(0.40 * s, 0, 0.34), Vector3(0, 0, 0.30), Vector3(0.45 * s, 0, 0.16), Vector3(0.40 * s, 0, 0.34),
				Vector3(0, 0.03, 0.05), Vector3(0.09 * s, 0, 0.30), Vector3(0.05 * s, 0, 0.78)]:
			bow.add_vertex(v)
	var birds := []
	for i in 13:
		birds.append([Transform3D(Basis.IDENTITY, Vector3(g.randf_range(-40, 70), 46.0 + 7.0 * (i % 4), g.randf_range(-40, 90))), Color(g.randf(), g.randf(), g.randf(), g.randf())])
	_crowd(bow.commit(), _birds, "bird", birds)
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	card.subdivide_width = 1                                 # a fold for the butterflies' wings
	var small := []
	for i in 26:
		small.append([Transform3D.IDENTITY, Color(g.randf(), g.randf(), g.randf(), 0.0)])
	for i in 16:
		small.append([Transform3D.IDENTITY, Color(g.randf(), g.randf(), g.randf(), 0.5)])
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	for t: Array in told.get("blossom", []):
		for i in (130 if t[3] > 4.5 else 9):
			small.append([Transform3D(Basis.from_scale(Vector3.ONE * t[3]), Vector3(t[0], t[1], t[2])), Color(g.randf(), g.randf(), g.randf(), 1.0)])
	_crowd(card, _small, "small", small)
	_small.set_shader_parameter("ground", ground)
	_small.set_shader_parameter("bloom", load(land.path("bloom_near.png")))
	_blown.append(_small)


func _crowd(mesh: Mesh, m: ShaderMaterial, shader: String, them: Array) -> void:
	m.shader = load("res://lands/bloom/%s.gdshader" % shader)
	m.render_priority = 111
	for k: String in ["shade_near_a", "shade_near_b", "shade_far_a", "shade_far_b"]:
		m.set_shader_parameter(k, load(land.path(k + ".png")))
	m.set_shader_parameter("drifting", load("res://assets/lands/drifting.png"))
	land._all.append(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = them.size()
	mm.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2200, 4200))
	for i in them.size():
		mm.set_instance_transform(i, them[i][0])
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, them[i][1])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.name = shader
	add_child(n)


## how hard it blows at a place just now, as breeze.gdshaderinc has it
func gust_at(p: Vector2) -> float:
	var way := Vector2(0.86, 0.50)
	var q := Vector2(p.dot(way) - _gone, p.dot(Vector2(-way.y, way.x)) * 0.42)
	var n := _gusts.get_width()
	var read := func(u: Vector2) -> float: return _gusts.get_pixel(posmod(int(floorf(u.x * n)), n), posmod(int(floorf(u.y * n)), n)).r
	return smoothstep(0.38, 0.66, read.call(q * 0.0046) * 0.60 + read.call(q * 0.024 + Vector2(0.3, 0.3)) * 0.40)


func hour(now: Dictionary) -> void:
	_dark = now.stars
	# they shut as the light goes and open again when the sun has been on them for a while
	var h := land._hour
	var open := smoothstep(6.3, 8.6, h) * (1.0 - smoothstep(18.2, 19.8, h))
	if awake >= 0.0:
		open = awake
	var night := 1.0 - smoothstep(5.4, 7.2, h) if h < 12.0 else smoothstep(19.0, 20.6, h)
	for m in _flowers + [_small]:
		m.set_shader_parameter("awake", open)
		m.set_shader_parameter("night", night)
	_birds.set_shader_parameter("awake", 1.0 - smoothstep(0.02, 0.1, _dark))
	for k: String in ["cloud", "under"]:
		land.mat("pool").set_shader_parameter(k, now[k])


## `many` x `many` plants of a few cards each. Where they stand works out the shader
static func _cards(many: int, sheets: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	for j in many:
		for i in many:
			for s in sheets:
				var k := v.size()
				for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
					v.append(Vector3(c.x, c.y, s))
					uv.append(Vector2(c.x * 0.5 + 0.5, c.y))
					uv2.append(Vector2(i, j))
				for o: int in [0, 1, 2, 0, 2, 3]:
					t.append(k + o)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2200, 4200))
	return m


func blow(dt: float) -> void:
	_gone += dt * (3.0 + 7.0 * wind)
	for m in _blown:
		m.set_shader_parameter("breeze", Vector4(0.86, 0.50, wind, _gone))
	if _swing:
		var t := _gone * 0.16
		_swing.rotation = Vector3((0.05 * sin(t * 1.9) + 0.03 * sin(t * 1.27 + 1.0)) * (0.3 + wind), 0.6 + 0.04 * sin(t * 0.61), 0.0)


func _hear() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or not Sfx.on:
		return
	var ears := cam.global_position
	Sfx.hold("hill wind", "wind", ears + Vector3(-1.0, 0.6, -1.0), (0.10 + 0.34 * gust_at(Vector2(ears.x, ears.z))) * clampf(wind * 1.6, 0.0, 1.4))
	if _dark < 0.6:
		Sfx.hold("birds", "birds", ears + Vector3(-2.0, 2.5, -1.0), 1.4 * (1.0 - smoothstep(0.1, 0.6, _dark)))
	if _dark > 0.2:
		Sfx.hold("crickets", "crickets", ears + Vector3(1.5, -0.8, 2.0), smoothstep(0.2, 0.9, _dark))


func _process(dt: float) -> void:
	blow(dt)
	_hear()
