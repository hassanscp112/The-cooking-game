class_name ForestFloor
extends Node3D
## The first 20 x 20 m of the great world's first forest, as near to final as we can make it. Made by tools/art/great/floor/ (README there).
## It stands by itself and knows nothing of cooking. `hour` turns the light, `wet`, `rain`, `mist` the weather. `high(xz)` is the ground.

const AT := "res://assets/great/floor/"
const SQUARE_REACH := {fern = 30.0, sapling = 30.0, sedge = 26.0, sorrel = 15.0, grass = 20.0, toad = 12.0, twig = 15.0, leaf = 17.0, shelf = 25.0, spray = 40.0, trunk = 140.0, bough = 110.0}
const NORTH := 46.7                                          # degrees: where the land lies in world 8
const LEANS := 5.0                                           # how high the sun stands over the equator on 10 September
## one row an hour: the sky's light from above and from below, the sun, the air and its glow, how far one sees, mist near the ground and its height, beams
const HOURS := [
	{at = 5.4, up = [0.47, 0.57, 0.67], down = [0.25, 0.25, 0.25], sun = [0., 0., 0.], air = [.20, .25, .28], glow = [.05, .03, .01], far = 42., mist = .70, top = 2.6, beams = 0.},
	{at = 6.9, up = [0.98, 1.06, 1.05], down = [0.49, 0.44, 0.37], sun = [3.6, 2.2, 1.1], air = [.36, .40, .37], glow = [.40, .23, .10], far = 48., mist = .50, top = 2.8, beams = .34},
	{at = 9.0, up = [1.36, 1.47, 1.36], down = [0.68, 0.62, 0.47], sun = [3.9, 3.1, 2.0], air = [.31, .38, .30], glow = [.17, .14, .07], far = 74., mist = .10, top = 2.0, beams = .13},
	{at = 12.0, up = [1.52, 1.66, 1.46], down = [0.77, 0.71, 0.50], sun = [3.8, 3.35, 2.45], air = [.31, .39, .28], glow = [.06, .06, .03], far = 88., mist = .0, top = 2., beams = .05},
	{at = 15.5, up = [1.38, 1.46, 1.24], down = [0.74, 0.64, 0.43], sun = [4.0, 3.1, 1.85], air = [.32, .36, .24], glow = [.14, .11, .04], far = 80., mist = .0, top = 2., beams = .08},
	{at = 17.6, up = [1.03, 0.98, 0.84], down = [0.58, 0.46, 0.32], sun = [4.6, 2.4, .90], air = [.33, .27, .17], glow = [.42, .20, .05], far = 66., mist = .04, top = 2., beams = .24},
	{at = 18.5, up = [0.64, 0.67, 0.73], down = [0.34, 0.29, 0.23], sun = [1.3, .52, .2], air = [.23, .22, .22], glow = [.26, .10, .03], far = 55., mist = .10, top = 2., beams = .1},
	{at = 19.6, up = [0.33, 0.44, 0.54], down = [0.19, 0.18, 0.18], sun = [0., 0., 0.], air = [.09, .13, .16], glow = [0., 0., 0.], far = 44., mist = .22, top = 2.2, beams = 0.},
]
var hour := 9.5
var wet := 0.0
var rain := 0.0
var wind := 0.5
var open_ := 0.5                                             # how open the roof is, .5: a closed wood in September
var told := {}
var bytes: PackedByteArray
var sun := DirectionalLight3D.new()
var heights: PackedFloat32Array
var paints := {}
var meshes := {}
var feet: Array[Vector4] = []
var _beams := ShaderMaterial.new()
var _time := 0.0
var plants: Array[ShaderMaterial] = []


static func picture(name: String) -> Texture2D:
	var p := AT + name + ".png"
	if ResourceLoader.exists(p):
		return load(p)
	var i := Image.load_from_file(ProjectSettings.globalize_path(p))
	i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


static func pile(names: Array) -> Texture2DArray:
	var all: Array[Image] = []
	for n: String in names:
		var i := picture(n).get_image()
		if i.is_compressed():
			i.decompress()
		i.convert(Image.FORMAT_RGBA8)
		i.generate_mipmaps()
		all.append(i)
	var t := Texture2DArray.new()
	t.create_from_images(all)
	return t


func _ready() -> void:
	told = JSON.parse_string(FileAccess.get_file_as_string(AT + "floor.json"))
	bytes = FileAccess.get_file_as_bytes(AT + "floor.bin")
	heights = _take(told.height).to_float32_array()
	var gaps := _roof()
	var spot := picture("spot")
	var gr := _paint("ground", {tiles = pile(["ground_0", "ground_1", "ground_2", "ground_3", "ground_4", "ground_5"]), tile_n = pile(["ground_0_n", "ground_1_n", "ground_2_n", "ground_3_n", "ground_4_n", "ground_5_n"])})
	var coat := picture("ground_3")
	var things := {
		beech = _paint("thing", {skin = picture("beech"), skin_n = picture("beech_n"), coat = coat, repeats = Vector2(1.0, 0.5), deep = 0.5}),
		oak = _paint("thing", {skin = picture("oak"), skin_n = picture("oak_n"), coat = coat, repeats = Vector2(1.25, 0.7), deep = 1.2}),
		dead = _paint("thing", {skin = picture("dead"), skin_n = picture("dead_n"), coat = coat, repeats = Vector2(1.0, 0.5), deep = 1.0}),
		rock = _paint("thing", {skin = picture("rock"), coat = coat, repeats = Vector2(0.8, 0.8), all_round = 1.0}),
		trunk = _paint("thing", {skin = picture("beech"), skin_n = picture("beech_n"), other = picture("oak"), coat = coat, repeats = Vector2(1.0, 0.5), crowd = 1.0, deep = 0.5}),
	}
	_put("ground", gr)
	for k: String in ["beech", "oak", "dead", "rock"]:
		_put("solid_" + k, things[k])
	var moss := _paint("moss", {coat = coat})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh("moss")
	mm.instance_count = 9
	for i in 9:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Moss"
	mi.multimesh = mm
	mi.material_override = moss
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_grown_beech(coat)
	var leaf := picture("beech_leaf")
	var green := {
		fern = {paint = picture("fern"), through = 0.7, ends = Vector2(20, 30)},
		sorrel = {paint = picture("sorrel"), through = 0.8, sways = 0.5, ends = Vector2(9, 15)},
		grass = {plain = 1.0, tint = Color(.50, .60, .25), through = 0.8, ends = Vector2(13, 20)},
		sedge = {plain = 1.0, tint = Color(.42, .54, .22), through = 0.6, ends = Vector2(18, 26)},
		sapling = {paint = leaf, through = 0.9, ends = Vector2(20, 30)},
		spray = {paint = leaf, through = 0.9, gives = 0.0, ends = Vector2(30, 40), sways = 1.6},
		leaf = {paint = picture("leaf"), cells = 4.0, gives = 2.0, through = 0.35, sways = 0.0, ends = Vector2(10, 17)},
		twig = {paint = picture("dead"), cut = -1.0, tint = Color(1.25, 1.14, 1.0), through = 0.0, sways = 0.0, gives = 0.0, ends = Vector2(10, 15)},
		toad = {paint = picture("fungi"), cut = -1.0, through = 0.25, sways = 0.0, gives = 0.0, ends = Vector2(9, 12)},
		shelf = {paint = picture("fungi"), cut = -1.0, through = 0.0, sways = 0.0, gives = 0.0, ends = Vector2(20, 25)},
		bough = {paint = _bough(leaf), roof = 1.0, through = 1.1, gives = 0.0, sways = 0.0, cells = 2.0, ends = Vector2(85, 110), cut = 0.4},
	}
	for name: String in told.crowds:
		var k := name.get_slice("_", 0)
		var m: ShaderMaterial = things.trunk if k == "trunk" else null
		if m == null:
			if not paints.has(k):
				_paint("plant", green[k], k)
				if green[k].get("gives", 1.0) > 0.5:
					plants.append(paints[k])
			m = paints[k]
		for part: String in [name, name + "_wood"]:
			if not told.shapes.has(part):
				continue
			for where: Array in told.crowds[name]:
				_crowd(part, where, m, SQUARE_REACH[k], k)
	_put("ivy", _paint("plant", {paint = picture("ivy"), crowd = 0.0, gives = 0.0, sways = 0.4, through = 0.4, ends = Vector2(25, 32)}, "ivy"))
	_put("ivy_wood", paints.ivy)
	var w := _put("water", _paint("water", {waves = _waves()}))
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(w.material_override as ShaderMaterial).render_priority = 10
	for m: ShaderMaterial in paints.values():
		m.set_shader_parameter("gaps", gaps)
		m.set_shader_parameter("spot", spot)
	_sheet("sky", -100, gaps, spot)
	_rain()
	_beams = _sheet("beams", 110, gaps, spot)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 42.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.light_energy = 1.0 / PI * PI
	add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_energy = 0.0
	e.fog_enabled = true                                     # the shaders work it out themselves (FOG)
	e.fog_density = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)
	bytes = PackedByteArray()
	show_hour()


func _process(d: float) -> void:
	_time += d
	RenderingServer.global_shader_parameter_set("wood_wet", Vector4(wet, rain, wind, _time))
	var f := PackedVector4Array()
	for i in 4:
		f.append(feet[i] if i < feet.size() else Vector4.ZERO)
	for m in plants:
		m.set_shader_parameter("feet", f)


## towards the sun at an hour of 10 September, sun time: at 12 it stands highest, in the south (+z)
static func to_sun(h: float) -> Vector3:
	var a := (h - 12.0) * PI / 12.0
	var n := deg_to_rad(NORTH)
	var s := deg_to_rad(LEANS)
	return Vector3(-cos(s) * sin(a), sin(n) * sin(s) + cos(n) * cos(s) * cos(a), sin(n) * cos(s) * cos(a) - cos(n) * sin(s)).normalized()


func show_hour() -> void:
	var i := 0
	while i < HOURS.size() - 2 and HOURS[i + 1].at <= hour:
		i += 1
	var a: Dictionary = HOURS[i]
	var b: Dictionary = HOURS[i + 1]
	var t := clampf(inverse_lerp(a.at, b.at, hour), 0.0, 1.0)
	var v := func(k: String) -> Vector3: return Vector3(a[k][0], a[k][1], a[k][2]).lerp(Vector3(b[k][0], b[k][1], b[k][2]), t)
	var f := func(k: String) -> float: return lerpf(a[k], b[k], t)
	var to := to_sun(hour)
	var dull := 1.0 - 0.94 * smoothstep(0.0, 0.25, rain)      # no sun while it rains
	var g := RenderingServer
	g.global_shader_parameter_set("wood_sun_to", to)
	g.global_shader_parameter_set("wood_sun", v.call("sun") * smoothstep(0.0, 0.08, to.y) * dull)
	g.global_shader_parameter_set("wood_up", v.call("up") * lerpf(0.78, 1.0, dull))
	g.global_shader_parameter_set("wood_down", v.call("down") * lerpf(0.8, 1.0, dull))
	g.global_shader_parameter_set("wood_air", v.call("air") * lerpf(0.9, 1.0, dull))
	g.global_shader_parameter_set("wood_glow", v.call("glow") * dull)
	g.global_shader_parameter_set("wood_haze", Vector4(f.call("far") * lerpf(0.75, 1.0, dull), f.call("mist"), f.call("top"), open_))
	_beams.set_shader_parameter("strong", f.call("beams") * dull)
	sun.visible = to.y > 0.02
	if to.y > 0.02:
		sun.look_at_from_position(Vector3.ZERO, -to, Vector3.FORWARD if absf(to.y) > 0.95 else Vector3.UP)


## the first real tree, from great/trees. Its crown throws no shade of its own: that is the picture of the roof's gaps
func _grown_beech(coat: Texture2D) -> void:
	const TREE := "res://assets/great/trees/"
	var all: Node = (load(TREE + "beech.glb") as PackedScene).instantiate()
	for part: String in ["wood_fine", "leaves_fine"]:
		var n := MeshInstance3D.new()
		n.mesh = (all.find_child(part, true, false) as MeshInstance3D).mesh
		n.position = Vector3(told.beech[0], told.beech[1], told.beech[2])
		if part == "wood_fine":
			n.material_override = _paint("tree_wood", {skin = load(TREE + "beech_bark.png"), skin_way = load(TREE + "beech_bark_way.png"), coat = coat})
		else:
			n.material_override = _paint("tree_leaves", {leaves = load(TREE + "beech_leaves.png")})
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
	all.free()


## Rain in streaks, and long after it the drops that the leaves let go, one here, one there. The box of them goes along with the eye.
func _rain() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = 1400
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 1400:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), float(i) / 1400.0))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://great/floor/rain.gdshader")
	m.render_priority = 105
	m.set_shader_parameter("spot", picture("spot"))
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## how high the ground is at a place
func high(p: Vector2) -> float:
	var n: int = told.n
	var q := (p + Vector2.ONE * float(told.wide)) * (n / (2.0 * float(told.wide))) - Vector2(0.5, 0.5)
	var i := clampi(int(floor(q.x)), 0, n - 2)
	var j := clampi(int(floor(q.y)), 0, n - 2)
	var u := clampf(q.x - i, 0.0, 1.0)
	var w := clampf(q.y - j, 0.0, 1.0)
	return lerpf(lerpf(heights[j * n + i], heights[j * n + i + 1], u), lerpf(heights[j * n + n + i], heights[j * n + n + i + 1], u), w)


func _take(a: Array) -> PackedByteArray:
	return bytes.slice(int(a[0]), int(a[0]) + int(a[1]))


func mesh(name: String) -> ArrayMesh:
	if meshes.has(name):
		return meshes[name]
	var s: Dictionary = told.shapes[name]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _take(s.v).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = _take(s.n).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = _take(s.uv).to_vector2_array()
	a[Mesh.ARRAY_COLOR] = _take(s.c).to_color_array()
	if s.has("uv2"):
		a[Mesh.ARRAY_TEX_UV2] = _take(s.uv2).to_vector2_array()
	a[Mesh.ARRAY_INDEX] = _take(s.i).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	meshes[name] = m
	return m


func _paint(shader: String, set_: Dictionary, name := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://great/floor/%s.gdshader" % shader)
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	paints[name if name else shader + str(paints.size())] = m
	return m


func _put(name: String, m: ShaderMaterial) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = name.capitalize()
	n.mesh = mesh(name)
	n.material_override = m
	add_child(n)
	return n


func _crowd(name: String, where: Array, m: ShaderMaterial, reach: float, kind: String) -> void:
	var rows := _take(where).to_float32_array()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                                     # without them this renderer hands rubbish to COLOR
	mm.use_custom_data = true
	mm.mesh = mesh(name)
	var n := rows.size() / 16
	mm.instance_count = n
	var b := PackedFloat32Array()
	b.resize(n * 20)
	for i in n:
		for k in 12:
			b[i * 20 + k] = rows[i * 16 + k]
			if k < 4:
				b[i * 20 + 12 + k] = 1.0
				b[i * 20 + 16 + k] = rows[i * 16 + 12 + k]
	mm.buffer = b
	var q := MultiMeshInstance3D.new()
	q.multimesh = mm
	q.material_override = m
	q.visibility_range_end = reach + (34.0 if kind in ["trunk", "bough"] else 8.0)
	if kind in ["bough", "leaf", "sorrel", "toad", "twig", "grass", "sedge"]:      # the roof's shade is a picture, and nobody sees that of something flat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)


func _sheet(shader: String, when: int, gaps: Texture2D, spot: Texture2D) -> ShaderMaterial:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://great/floor/%s.gdshader" % shader)
	m.render_priority = when
	m.set_shader_parameter("gaps", gaps)
	m.set_shader_parameter("spot", spot)
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return m


func _roof() -> Texture2D:
	return picture("gaps")


func _waves() -> Texture2D:
	return picture("waves")


func _bough(_leaf: Texture2D) -> Texture2D:
	return picture("bough")
