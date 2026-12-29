extends Node3D
## What only the farm meadow has: a table of all that grows on its fields, the plants near the eye, the wind that goes over them in waves, swifts, butterflies,
## seeds on the wind, glow-worms at night, and its sounds.
##   land.own.wind = 0.8      how hard it blows, 0 to 1.2

## the numbers in the maps of fields, as tools/art/lands/meadow_fields.py writes them
enum {PASTURE, WHEAT, BARLEY, HAY, MOWN, EARTH, FLAX, BEANS, POPPIES, STUBBLE, WOOD, ROUGH, MARSH, VERGE, PATH, SHORE}
## the tiles of this land, in the order meadow.py puts them down
enum {T_PASTURE, T_DRY, T_SOIL, T_LANE, T_HONEY, T_MOSSY, T_PEBBLES, T_LITTER, T_BARK, T_STRAW, T_HAY, T_LEAVES, T_EARED, T_WOOD, T_SWARD}

## tile, tint, the tint where the ground is poor, rows (metres apart, how clear, flowers, waves of the wind), colour of the flowers,
## plants near the eye: [height, width, cover, how many flower], [two plain pictures, two flowering], hue
const CROPS := {
	PASTURE: [T_SWARD, Vector3(1.30, 1.40, 1.55), Vector3(1.65, 1.55, 1.60), Vector4(7.6, 0.08, 0.0, 0.15), Vector3.ZERO, [0.23, 0.36, 0.95, 0.05], [16, 17, 14, 12], Vector3(1.32, 1.28, 1.25)],
	WHEAT: [T_EARED, Vector3(0.98, 1.03, 1.12), Vector3(0.90, 0.96, 1.02), Vector4(1.0, 0.0, 0.004, 1.0), Vector3(0.42, 0.13, 0.08), [1.02, 0.72, 1.0, 0.035], [0, 1, 6, 7], Vector3(1.0, 0.98, 0.95)],
	BARLEY: [T_EARED, Vector3(0.88, 1.02, 1.05), Vector3(0.80, 0.98, 0.92), Vector4(1.0, 0.0, 0.0, 1.0), Vector3.ZERO, [0.90, 0.72, 1.0, 0.02], [2, 3, 6, 7], Vector3(0.84, 0.88, 0.86)],
	HAY: [T_SWARD, Vector3(1.10, 1.12, 1.05), Vector3(1.38, 1.20, 1.10), Vector4(1.0, 0.0, 0.035, 0.6), Vector3(0.56, 0.54, 0.44), [0.60, 0.62, 0.97, 0.26], [8, 9, 11, 13], Vector3(1.0, 1.05, 0.95)],
	MOWN: [T_SWARD, Vector3(1.18, 1.28, 1.42), Vector3(1.50, 1.38, 1.60), Vector4(3.2, 0.24, 0.0, 0.0), Vector3.ZERO, [0.13, 0.36, 0.70, 0.0], [16, 17, 16, 17], Vector3(1.60, 1.60, 1.35)],
	EARTH: [T_SOIL, Vector3(1.50, 1.72, 1.80), Vector3(1.95, 2.15, 2.20), Vector4(0.9, 0.30, 0.0, 0.0), Vector3.ZERO, [0.16, 0.4, 0.05, 0.0], [16, 17, 16, 17], Vector3(0.9, 0.95, 0.8)],
	FLAX: [T_SWARD, Vector3(0.95, 1.05, 1.20), Vector3(1.05, 1.10, 1.15), Vector4(1.0, 0.0, 0.10, 0.8), Vector3(0.20, 0.24, 0.36), [0.58, 0.58, 1.0, 0.0], [4, 4, 4, 4], Vector3(1.0, 1.0, 1.0)],
	BEANS: [T_LEAVES, Vector3(1.25, 1.30, 1.15), Vector3(1.35, 1.30, 1.10), Vector4(0.8, 0.22, 0.012, 0.3), Vector3(0.45, 0.44, 0.38), [0.86, 0.60, 0.95, 0.0], [5, 5, 5, 5], Vector3(1.1, 1.1, 1.0)],
	POPPIES: [T_SWARD, Vector3(1.15, 1.08, 0.95), Vector3(1.35, 1.12, 1.0), Vector4(1.0, 0.0, 0.08, 0.5), Vector3(0.40, 0.11, 0.07), [0.56, 0.60, 0.9, 0.42], [9, 23, 6, 6], Vector3(1.0, 1.0, 0.95)],
	STUBBLE: [T_HAY, Vector3(0.95, 1.10, 1.35), Vector3(0.88, 1.02, 1.25), Vector4(1.1, 0.22, 0.0, 0.0), Vector3.ZERO, [0.24, 0.56, 0.9, 0.02], [18, 18, 16, 6], Vector3(1.0, 1.0, 0.95)],
	WOOD: [T_WOOD, Vector3(1.0, 1.0, 1.0), Vector3(1.10, 1.05, 0.95), Vector4(1.0, 0.0, 0.0, 0.1), Vector3.ZERO, [0.3, 0.6, 0.2, 0.0], [25, 17, 25, 17], Vector3(1.0, 1.0, 0.9)],
	ROUGH: [T_SWARD, Vector3(1.05, 1.02, 0.95), Vector3(1.45, 1.20, 1.05), Vector4(1.0, 0.0, 0.015, 0.4), Vector3(0.45, 0.38, 0.18), [0.48, 0.64, 0.88, 0.16], [23, 17, 15, 24], Vector3(1.0, 1.0, 0.95)],
	MARSH: [T_SWARD, Vector3(0.70, 0.88, 0.85), Vector3(0.85, 0.96, 0.85), Vector4(1.0, 0.0, 0.010, 0.4), Vector3(0.50, 0.47, 0.36), [0.78, 0.60, 0.94, 0.20], [21, 10, 20, 22], Vector3(1.1, 1.15, 1.0)],
	VERGE: [T_SWARD, Vector3(1.05, 1.20, 1.10), Vector3(1.35, 1.28, 1.15), Vector4(1.0, 0.0, 0.0, 0.2), Vector3.ZERO, [0.36, 0.56, 0.90, 0.12], [10, 17, 19, 12], Vector3(1.15, 1.15, 1.05)],
	PATH: [T_LANE, Vector3(0.86, 0.82, 0.78), Vector3(0.95, 0.90, 0.82), Vector4(1.0, 0.0, 0.0, 0.0), Vector3.ZERO, [0.1, 0.4, 0.0, 0.0], [16, 16, 16, 16], Vector3.ONE],
	SHORE: [T_PEBBLES, Vector3(1.0, 1.0, 1.0), Vector3(1.0, 1.0, 1.0), Vector4(1.0, 0.0, 0.0, 0.0), Vector3.ZERO, [0.1, 0.4, 0.0, 0.0], [16, 16, 16, 16], Vector3.ONE],
}
var land: Land
var wind := 0.6
var _gone := 0.0
var _blown: Array[ShaderMaterial] = []
var _gusts: Image                                            # the same waves for the ear: the wheat is loud when one goes over it
var _birds := ShaderMaterial.new()
var _small := ShaderMaterial.new()
var _dark := 0.0


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var tile := PackedFloat32Array()
	var tint := PackedVector3Array()
	var other := PackedVector3Array()
	var rows := PackedVector4Array()
	var fleck := PackedVector3Array()
	var stand := PackedVector4Array()
	var looks := PackedVector4Array()
	var hue := PackedVector3Array()
	for i in 16:
		var c: Array = CROPS[i]
		tile.append(c[0])
		tint.append(c[1])
		other.append(c[2])
		rows.append(c[3])
		fleck.append(c[4])
		stand.append(Vector4(c[5][0], c[5][1], c[5][2], c[5][3]))
		looks.append(Vector4(c[6][0], c[6][1], c[6][2], c[6][3]))
		hue.append(c[7])
	for k: String in ["near", "far", "crop"]:
		var m := land.mat(k)
		for p: Array in [["crop_tile", tile], ["crop_tint", tint], ["crop_other", other], ["crop_rows", rows], ["crop_fleck", fleck]]:
			m.set_shader_parameter(p[0], p[1])
		m.set_shader_parameter("fields", load(land.path("fields_far.png" if k == "far" else "fields_near.png")))
		_blown.append(m)
	var side := int(sqrt(land._heights.size()))
	var high := Image.create_from_data(side, side, false, Image.FORMAT_RF, land._heights.to_byte_array())
	high.convert(Image.FORMAT_RH)
	var ground := ImageTexture.create_from_image(high)
	for k: String in ["carpet", "carpet_far"]:
		var m := land.mat(k)
		m.set_shader_parameter("fields", load(land.path("fields_near.png")))
		m.set_shader_parameter("high", ground)
		m.set_shader_parameter("stand", stand)
		m.set_shader_parameter("looks", looks)
		m.set_shader_parameter("hue", hue)
		m.render_priority = 110                                # after the ink: thousands of blades with a black line round each would be a black field
		var n := MeshInstance3D.new()
		n.mesh = _cards(int(land.look.paints[k].many), int(land.look.paints[k].get("sheets", 2)))
		n.material_override = m
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		n.name = k
		add_child(n)
		_blown.append(m)
	for m in _blown + [_small]:
		m.set_shader_parameter("gusts", load("res://assets/lands/drifting.png"))
	land.mat("withy").render_priority = 109
	_life(ground)
	_sounds()
	_blown.append(land.mat("brook"))
	land.mat("brook").set_shader_parameter("puffs", load(land.path("puffs.png")))
	blow(0.0)


## swifts, butterflies, seeds and glow-worms: two crowds that move in their shaders
func _life(ground: Texture2D) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var bow := SurfaceTool.new()
	bow.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:                              # a long thin wing swept back on each side, and between them the body behind the bow
		for v: Vector3 in [Vector3(0, 0, 0), Vector3(0.45 * s, 0, 0.16), Vector3(0, 0, 0.30), Vector3(0.45 * s, 0, 0.16), Vector3(1.0 * s, 0, 0.72), Vector3(0.40 * s, 0, 0.34), Vector3(0, 0, 0.30), Vector3(0.45 * s, 0, 0.16), Vector3(0.40 * s, 0, 0.34),
				Vector3(0, 0.03, 0.05), Vector3(0.09 * s, 0, 0.30), Vector3(0.05 * s, 0, 0.78)]:
			bow.add_vertex(v)
	_crowd(bow.commit(), _birds, "bird", 13, func(i: int) -> Array: return [Vector3(g.randf_range(-20, 90), 0, g.randf_range(-20, 130)) + Vector3(0, 30.0 + 7.0 * (i % 4), 0), Color(g.randf(), g.randf(), g.randf(), g.randf())])
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	card.subdivide_width = 1                                 # a fold for the butterflies' wings
	_crowd(card, _small, "small", 110, func(i: int) -> Array: return [Vector3.ZERO, Color(g.randf(), g.randf(), g.randf(), 0.0 if i < 22 else (0.5 if i < 74 else 1.0))])
	_small.set_shader_parameter("high", ground)
	_small.set_shader_parameter("fields", load(land.path("fields_near.png")))
	_blown.append(_small)


func _crowd(mesh: Mesh, m: ShaderMaterial, shader: String, many: int, each: Callable) -> void:
	m.shader = load("res://lands/meadow/%s.gdshader" % shader)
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
	mm.instance_count = many
	mm.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2200, 4200))
	for i in many:
		var e: Array = each.call(i)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, e[0]))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, e[1])
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.name = shader
	add_child(n)


## real recordings only, nothing that hums: where each comes from stands in assets/sound/SOURCES.md and lands/meadow/sound/SOURCES.md
func _sounds() -> void:
	_gusts = (load("res://assets/lands/drifting.png") as Texture2D).get_image()
	if _gusts.is_compressed():
		_gusts.decompress()
	Sfx.learn("res://lands/meadow/sound/")
	if Sfx._world == null:                                   # the land by itself, without the game
		Sfx.move_in(self)


## how hard it blows at a place just now, as breeze.gdshaderinc has it
func gust_at(p: Vector2) -> float:
	var way := Vector2(0.86, 0.51)
	var q := Vector2(p.dot(way) - _gone, p.dot(Vector2(-way.y, way.x)) * 0.55)
	var n := _gusts.get_width()
	var read := func(u: Vector2) -> float: return _gusts.get_pixel(posmod(int(floorf(u.x * n)), n), posmod(int(floorf(u.y * n)), n)).r
	return smoothstep(0.36, 0.66, read.call(q * 0.0052) * 0.62 + read.call(q * 0.021 + Vector2(0.3, 0.3)) * 0.38)


func _hear() -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam or not Sfx.on:
		return
	var ears := cam.global_position
	Sfx.hold("meadow wind", "wheat", ears + Vector3(-1.0, -0.6, -1.0), (0.05 + 0.24 * gust_at(Vector2(ears.x, ears.z))) * clampf(wind * 1.6, 0.0, 1.4))
	if _dark < 0.6:
		Sfx.hold("birds", "birds", ears + Vector3(-2.0, 2.5, -1.0), 1.4 * (1.0 - smoothstep(0.1, 0.6, _dark)))
	if _dark > 0.2:
		Sfx.hold("crickets", "crickets", ears + Vector3(1.5, -0.8, 2.0), smoothstep(0.2, 0.9, _dark))
	for x: String in ["ford", "slabs"]:
		if ears.distance_to(land.spots[x]) < 42.0:
			Sfx.hold("brook " + x, "brook", land.spots[x], 0.5, 3.0)


func hour(now: Dictionary) -> void:
	var dark: float = now.stars
	_birds.set_shader_parameter("awake", 1.0 - smoothstep(0.02, 0.1, dark))
	_small.set_shader_parameter("day", 1.0 - smoothstep(0.0, 0.2, dark))
	_small.set_shader_parameter("night", smoothstep(0.3, 0.9, dark))
	_dark = dark
	for k: String in ["cloud", "under"]:
		land.mat("brook").set_shader_parameter(k, now[k])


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
		m.set_shader_parameter("breeze", Vector4(0.86, 0.51, wind, _gone))


func _process(dt: float) -> void:
	blow(dt)
	_hear()
