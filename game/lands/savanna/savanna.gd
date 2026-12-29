extends Node3D
## What only the savanna has and what moves in it: the long grass, a far storm, birds, dust in the evening light.
##   land.own.storm = 1.0; land.show_hour(16.0)      0: none, 0.4: a shower far away, 1: half of the sky is dark, and here the sun still shines
##   land.own.blows = 1.0                            how hard the wind goes through the grass

const STORM_AT := Vector2(0.24, -0.97)                      # where it hangs, seen from the middle of the land
var land: Land
var straw: Straw
var storm := 0.3
var blows := 1.0
var snowing: float:                                          # the test's word for bad weather (tests/lands.gd, "weather STORM WIND")
	set(v): storm = v
	get: return storm
var _storm: MeshInstance3D
var _awake: Array[Node3D] = []


func _init(of: Land) -> void:
	land = of
	name = "own"
	straw = Straw.new(of)
	add_child(straw)
	if of.ink:                                               # a line belongs to its thing: where grass stands before that, no line is seen either
		var s := Shader.new()
		s.code = of.ink.shader.code.replace("depth_test_disabled, ", "").replace("	ALBEDO = ink_color;", "	ALBEDO = ink_color;\n	DEPTH = textureLod(scene_depth, uv, 0.0).r * 1.01;")
		of.ink.shader = s
	for what: String in ["bushes", "low", "reeds", "twigs", "leaves"]:         # thin things full of holes, drawn after the ink's picture of the depth is taken: no line round every leaf
		var m := of.mat(what)
		var s := Shader.new()
		s.code = m.shader.code.replace("#include \"light", "#include \"res://lands/light").replace("render_mode unshaded, ", "render_mode unshaded, blend_mix, depth_draw_always, ").replace("	ALBEDO = through_air", "	ALPHA = 1.0;\n	ALBEDO = through_air")
		m.shader = s
		m.render_priority = -90


func _ready() -> void:
	_storm = _put(_wall(), "storm", -95)
	_storm.layers |= Mirror.LAYER
	var flock: Dictionary = {quick = 0.115, middle = land.spots.pool + Vector3(34, 13, 26), wide = Vector3(74, 8, 62)}
	_awake = [_put(_dots(260, 3), "flock", -70, flock), _put(_wings(9), "wings", -70, {quick = 0.16, middle = land.spots.kopje + Vector3(-10, 62, 6), wide = Vector3(46, 26, 40)})]
	_put(_dots(260, 7), "motes", -60)


func _put(mesh: Mesh, paint: String, when: int, numbers := {}) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	mesh.custom_aabb = AABB(Vector3(-3000, -400, -3000), Vector3(6000, 3600, 6000))
	n.mesh = mesh
	n.material_override = land.mat(paint)
	n.material_override.render_priority = when                # after the sky (-100); the grass is -90
	for k: String in numbers:
		n.material_override.set_shader_parameter(k, numbers[k])
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	add_child(n)
	return n


## little squares, each at a place of its own between -1 and 1 (motes: only luck counts)
static func _dots(many: int, luck: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var l := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var p := Vector3(g.randf_range(-1, 1), g.randf_range(-1, 1), g.randf_range(-1, 1))
		var q := Vector2(g.randf(), float(i) / many)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(p)
			uv.append(c)
			l.append(q)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	return _mesh(v, uv, l, t)


## big birds with their wings held out: a shallow V, no body, no tail
static func _wings(many: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var l := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var q := Vector2((i + g.randf() * 0.7) / many, g.randf())
		for s: float in [-1.0, 1.0]:
			var k := v.size()
			for p: Vector3 in [Vector3(0, 0, 0.26), Vector3(0, 0, -0.26), Vector3(0.75 * s, 0.17, 0.34), Vector3(0.75 * s, 0.17, -0.14), Vector3(1.5 * s, 0.24, -0.10)]:
				v.append(p)
				uv.append(Vector2.ZERO)
				l.append(q)
			for j: int in [0, 1, 2, 2, 1, 3, 2, 3, 4]:
				t.append(k + j)
	return _mesh(v, uv, l, t)


## a bent wall at the edge of the world, a good third of the way round
static func _wall() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	var mid := STORM_AT.angle()
	for i in 25:
		var a := mid + (i / 24.0 - 0.5) * 2.7
		for j in 2:
			v.append(Vector3(cos(a) * 2700.0, j * 2900.0 - 40.0, sin(a) * 2700.0))
			uv.append(Vector2(i / 24.0, j))
		if i < 24:
			for k: int in [0, 1, 2, 2, 1, 3]:
				t.append(i * 2 + k)
	return _mesh(v, uv, uv, t)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, l: PackedVector2Array, t: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = l
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## the mirror in the waterhole is only taken while one can see the water, and what stands nowhere in view is not drawn at all
func _process(_dt: float) -> void:
	for c in land.crowds:
		for n: MultiMeshInstance3D in c.get_children():
			n.visible = n.multimesh.instance_count > 0
	var cam := get_viewport().get_camera_3d()
	if cam and land.glass:
		var at: Vector3 = land.spots.pool
		var d := cam.global_position.distance_to(at)
		var seen := d < 34.0 or d < 120.0 and (-cam.global_basis.z).angle_to(at - cam.global_position) < deg_to_rad(cam.fov) * 0.9 + asin(minf(34.0 / d, 1.0))
		land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED


## a storm takes a little of the light away, never the sun here
func before(now: Dictionary) -> void:
	var s := smoothstep(0.4, 1.0, storm)
	now.up *= 1.0 - 0.14 * s
	now.top *= 1.0 - 0.16 * s


func hour(now: Dictionary) -> void:
	_storm.visible = storm > 0.02
	_storm.material_override.set_shader_parameter("much", storm)
	for m in land._all:
		m.set_shader_parameter("wind", blows * (1.0 + 0.5 * smoothstep(0.4, 1.0, storm)))
	for n in _awake:
		n.visible = now.stars < 0.03
	if land.ink:                                             # over a wide plain every small rise would draw a line to the edge of the world
		(func() -> void:
			land.ink.set_shader_parameter("fade_start", 14.0)
			land.ink.set_shader_parameter("fade_end", 44.0)).call_deferred()
