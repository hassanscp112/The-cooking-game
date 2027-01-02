class_name ForestFloor
extends Node3D
## The great world's first forest, on a land that is loaded in tiles of 32 m while one walks or rides. Made by tools/art/great/floor/ (README there).
## It stands by itself and knows nothing of cooking. `hour` turns the light, `wet`, `rain`, `mist` the weather. `high(xz)` is the ground.
## Whoever moves the eye calls `see(camera)` every picture: it loads what comes near, lets go what stays behind, and sorts the trees.
## Files are read and unpacked beside the picture (WorkerThreadPool). What has to be handed to the engine waits in `_jobs`, a few thousandths of a second a picture.

const AT := "res://assets/great/floor/"
## up to how many metres each shape of a thing stands there: the full one, a plainer one, the plainest. They change dot by dot.
const REACH := {fern = [6.5, 24.0], sapling = [9.0, 30.0], sedge = [5.0, 9.0, 22.0], sorrel = [3.8, 8.0, 15.0], grass = [3.5, 7.5, 15.5], toad = [12.0], twig = [6.0, 15.0], leaf = [2.4, 5.0, 15.0], shelf = [25.0], spray = [40.0], bough = [18.0, 110.0], pebble = [16.0], roots = [7.0, 28.0], stone = [8.0, 60.0], ivy = [8.0, 48.0]}
const SHADES := {fern = 5.5, sapling = 12.0, stone = 30.0}      # these throw the shade of their plainer shape, up to here
const HEM := 0.2
const CHANGE := 1.5                                          # over so many metres one shape turns into the next
const NEAR_LOADS := 52.0                                     # a tile's own floor and plants are there before one is so near, and go at FORGET more
const FAR_LOADS := 210.0                                     # and its trees and plain ground
const FORGET := 14.0
const NORTH := 46.7                                          # degrees: where the land lies in world 8
const LEANS := 12.0                                          # how high the sun stands over the equator on 21 August: up at 5.1, down at 18.9 (weather-at-the-camp.json)
## one row an hour: the sky's light from above and from below, the sun, the air and its glow, how far one sees, mist near the ground and its height, beams
const HOURS := [
	{at = 0.0, up = [0.690, 0.897, 1.242], down = [0.414, 0.471, 0.575], sun = [0.62, 0.84, 1.20], air = [0.055, 0.100, 0.170], glow = [.02, .03, .05], far = 62., mist = .16, top = 1.1, beams = .10},
	{at = 3.0, up = [0.690, 0.897, 1.242], down = [0.414, 0.471, 0.575], sun = [0.45, 0.60, 0.85], air = [0.055, 0.100, 0.170], glow = [.01, .02, .03], far = 58., mist = .25, top = 1.3, beams = .08},
	{at = 3.9, up = [0.806, 0.941, 1.142], down = [0.470, 0.482, 0.526], sun = [0., 0., 0.], air = [0.110, 0.150, 0.210], glow = [0., 0., 0.], far = 54., mist = .36, top = 1.6, beams = 0.},
	{at = 4.9, up = [1.064, 1.142, 1.176], down = [0.582, 0.538, 0.493], sun = [0., 0., 0.], air = [.22, .25, .28], glow = [.22, .12, .06], far = 50., mist = .45, top = 2.0, beams = 0.},
	{at = 6.4, up = [0.98, 1.06, 1.05], down = [0.49, 0.44, 0.37], sun = [3.6, 2.2, 1.1], air = [.36, .40, .37], glow = [.40, .23, .10], far = 48., mist = .50, top = 2.8, beams = .34},
	{at = 9.0, up = [1.36, 1.47, 1.36], down = [0.68, 0.62, 0.47], sun = [3.9, 3.1, 2.0], air = [.31, .38, .30], glow = [.17, .14, .07], far = 74., mist = .10, top = 2.0, beams = .13},
	{at = 12.0, up = [1.52, 1.66, 1.46], down = [0.77, 0.71, 0.50], sun = [3.8, 3.35, 2.45], air = [.31, .39, .28], glow = [.06, .06, .03], far = 88., mist = .0, top = 2., beams = .05},
	{at = 15.5, up = [1.38, 1.46, 1.24], down = [0.74, 0.64, 0.43], sun = [4.0, 3.1, 1.85], air = [.32, .36, .24], glow = [.14, .11, .04], far = 80., mist = .0, top = 2., beams = .08},
	{at = 18.0, up = [1.03, 0.98, 0.84], down = [0.58, 0.46, 0.32], sun = [4.6, 2.4, .90], air = [.33, .27, .17], glow = [.42, .20, .05], far = 66., mist = .04, top = 2., beams = .24},
	{at = 18.8, up = [1.29, 1.20, 1.13], down = [0.80, 0.63, 0.46], sun = [1.5, .62, .24], air = [0.320, 0.270, 0.210], glow = [0.520, 0.230, 0.060], far = 64., mist = .06, top = 1.6, beams = .12},
	{at = 19.5, up = [1.34, 1.30, 1.37], down = [0.86, 0.70, 0.59], sun = [0., 0., 0.], air = [.26, .225, .215], glow = [0.500, 0.200, 0.060], far = 62., mist = .10, top = 1.4, beams = 0.},
	{at = 20.3, up = [1.03, 1.16, 1.43], down = [0.62, 0.61, 0.66], sun = [0., 0., 0.], air = [0.100, 0.130, 0.190], glow = [0.060, 0.030, 0.020], far = 62., mist = .13, top = 1.2, beams = 0.},
	{at = 21.3, up = [0.690, 0.897, 1.242], down = [0.414, 0.471, 0.575], sun = [0.58, 0.79, 1.13], air = [0.055, 0.100, 0.170], glow = [.02, .03, .05], far = 62., mist = .15, top = 1.1, beams = .10},
	{at = 24.0, up = [0.690, 0.897, 1.242], down = [0.414, 0.471, 0.575], sun = [0.62, 0.84, 1.20], air = [0.055, 0.100, 0.170], glow = [.02, .03, .05], far = 62., mist = .16, top = 1.1, beams = .10},
]
var hour := 9.5
var wet := 0.0
var rain := 0.0
var wind := 0.5
var open_ := 0.5                                             # how open the roof is, .5: a closed wood in September
var told := {}                                               # what all.bin says of the whole land
var sun := DirectionalLight3D.new()
var trees := ForestTrees.new()
var budget := 2500                                            # microseconds a picture for handing things to the engine
var paints := {}
var meshes := {}
var tiles := {}                                              # Vector2i: {state, near, far, nodes, ...}
var heights: PackedFloat32Array
var feet: Array[Vector4] = []
var longest := 0                                              # the longest single job, microseconds, for the check
var _shapes := {}
var _jobs: Array[Callable] = []
var _tasks := {}                                             # of the WorkerThreadPool: number: where its answer comes
var _overview := {}                                          # the pictures every paint gets
var _things := {}
var _green := {}
var _handfuls := []
var _mean := PackedVector3Array()
var _grids := {}
var _beams := ShaderMaterial.new()
var _time := 0.0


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


## a file of wood.py: what it says, and behind it its numbers
static func opened(name: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(AT + "wood/" + name + ".bin")
	var raw := b.slice(8).decompress(b.decode_s32(4), FileAccess.COMPRESSION_DEFLATE)
	var head := b.decode_s32(0)
	return {told = JSON.parse_string(raw.slice(0, head).get_string_from_utf8()), raw = raw, head = head}


static func taken(f: Dictionary, a: Array) -> PackedByteArray:
	var from: int = f.head + int(a[0])
	return (f.raw as PackedByteArray).slice(from, from + int(a[1]))


static func arrays(f: Dictionary, s: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = taken(f, s.v).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = taken(f, s.n).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = taken(f, s.uv).to_vector2_array()
	a[Mesh.ARRAY_COLOR] = taken(f, s.c).to_color_array()
	a[Mesh.ARRAY_INDEX] = taken(f, s.i).to_int32_array()
	return a


static func meshed(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # or every crowd is held twice
	_land()
	_overview = {high_map = layers_.high, spot = layers_.spot, gaps = picture("gaps")}
	var tiles_ := pile(["ground_0", "ground_1", "ground_2", "ground_3", "ground_4", "ground_5", "ground_6"])
	for i in 7:
		var c := tiles_.get_layer_data(i)
		c.clear_mipmaps()
		c.convert(Image.FORMAT_RGBA8)
		c.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		var p := c.get_pixel(0, 0).srgb_to_linear()
		_mean.append(Vector3(p.r, p.g, p.b))
	_ground = {tiles = tiles_, tile_n = pile(["ground_0_n", "ground_1_n", "ground_2_n", "ground_3_n", "ground_4_n", "ground_5_n", "ground_6_n"]), mean = _mean}
	_paint("ground_far", _ground.merged({layers = layers_.layers, starts = GROUND}), "ground_far")
	_paint("ground_far", _ground.merged({layers = layers_.layers}), "ground_out")      # where nobody walks there is no fine floor to begin after
	var w := _paint("water", {waves = picture("waves"), run_map = layers_.run}, "water")
	w.render_priority = 10
	_coat = picture("ground_3")
	_things = {
		beech = _paint("thing", {skin = picture("beech"), skin_n = picture("beech_n"), coat = _coat, repeats = Vector2(1.0, 0.5), deep = 0.5}, "beech"),
		oak = _paint("thing", {skin = picture("oak"), skin_n = picture("oak_n"), coat = _coat, repeats = Vector2(1.25, 0.7), deep = 1.2}, "oak"),
		dead = _paint("thing", {skin = picture("dead"), skin_n = picture("dead_n"), coat = _coat, repeats = Vector2(1.0, 0.5), deep = 1.0}, "dead"),
		rock = _paint("thing", {skin = picture("rock"), coat = _coat, repeats = Vector2(0.8, 0.8), all_round = 1.0}, "rock"),
		pebble = _paint("thing", {skin = picture("rock"), coat = _coat, repeats = Vector2(0.8, 0.8), all_round = 1.0, crowd = 1.0}),
		stone = _paint("thing", {skin = picture("rock"), coat = _coat, repeats = Vector2(0.8, 0.8), all_round = 1.0, crowd = 1.0}),
		roots = _paint("thing", {skin = picture("beech"), skin_n = picture("beech_n"), coat = _coat, repeats = Vector2(1.0, 0.5), crowd = 1.0, deep = 0.5, follows = 1.0}),
	}
	var leaf := picture("beech_leaf")
	_green = {
		fern = {paint = picture("fern"), through = 0.7},
		sorrel = {paint = picture("sorrel"), through = 0.8, sways = 0.5},
		grass = {plain = 1.0, tint = Color(.50, .60, .25), through = 0.8},
		sedge = {plain = 1.0, tint = Color(.42, .54, .22), through = 0.6},
		sapling = {paint = leaf, through = 0.9},
		ivy = {paint = picture("ivy"), gives = 0.0, sways = 0.4, through = 0.4},
		spray = {paint = leaf, through = 0.9, gives = 0.0, sways = 1.6},
		leaf = {paint = picture("leaf"), cells = 4.0, gives = 2.0, through = 0.35, sways = 0.0},
		twig = {paint = picture("dead"), cut = -1.0, tint = Color(.80, .74, .70), through = 0.0, sways = 0.0, gives = 0.0},
		toad = {paint = picture("fungi"), cut = -1.0, through = 0.25, sways = 0.0, gives = 0.0},
		shelf = {paint = picture("fungi"), cut = -1.0, through = 0.0, sways = 0.0, gives = 0.0},
		bough = {paint = picture("bough"), roof = 1.0, through = 1.1, gives = 0.0, sways = 0.0, cells = 2.0, cut = 0.4},
	}
	_paint("plant", {paint = picture("ivy"), crowd = 0.0, gives = 0.0, sways = 0.4, through = 0.4, ends = Vector2(25, 32)}, "ivy")
	for far in 2:
		for what: String in ["baked", "stone", "roots", "log"]:
			_paint("moss", _moss(far, {crowd = float(what != "baked"), follows = float(what == "roots")}), "moss_%s_%d" % [what, far])
	var s := opened("shapes")
	for name: String in s.told.shapes:
		_shapes[name] = true
		meshes[name] = meshed(arrays(s, s.told.shapes[name]))
	for h: Array in s.told.handfuls:
		_handfuls.append([taken(s, h).to_float32_array(), h])
	for g: Array in [[8.0, 0.25], [8.0, 0.125], [16.0, 0.25], [16.0, 0.125], [32.0, 1.0]]:
		_grids[Vector2(g[0], g[1])] = _grid(g[0], g[1])
	add_child(trees)
	trees.make(_paint, _coat, told.kinds)
	_sheet("sky", -100)
	_rain()
	_beams = _sheet("beams", 120)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 46.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.light_energy = 1.0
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
	show_hour()


const ROUND := 16                                            # so many tiles of 32 m along each side have a layer of their own in the overview, then it begins again
var layers_ := {}                                            # high, spot, layers, run: Texture2DArray


static func layer_of(x: int, z: int) -> int:
	return posmod(z, ROUND) * ROUND + posmod(x, ROUND)


## empty pictures of the overview. high to 1/4 m, the others to 1/2 m, each layer with half a metre of its neighbours all round
func _layers(high_: Image.Format) -> void:
	for k: String in ["high", "spot", "layers", "run"]:
		var n := 132 if k == "high" else 66
		var i := Image.create_empty(n, n, false, high_ if k == "high" else Image.FORMAT_RG8 if k == "run" else Image.FORMAT_RGBA8)
		if k == "spot":
			i.fill(Color.WHITE)
		var all: Array[Image] = []
		for l in ROUND * ROUND:
			all.append(i)
		var t := Texture2DArray.new()
		t.create_from_images(all)
		layers_[k] = t


## what the whole land says of itself: `told`, the heights, the overview, the tiles there are. A land that is made while one rides has its own (great/wood)
func _land() -> void:
	var all := opened("all")
	told = all.told
	heights = taken(all, told.heights).to_float32_array()
	_layers(Image.FORMAT_RGH)
	_over = Image.create_from_data(int(told.high_n), int(told.high_n), false, Image.FORMAT_RGH, taken(all, told.high))
	var wide: Array[Image] = [_over]
	for k: String in ["spot", "layers", "run"]:
		wide.append(Image.create_from_data(int(told.n), int(told.n), false, Image.FORMAT_RG8 if k == "run" else Image.FORMAT_RGBA8, taken(all, told[k])))
	for z in int(told.wide) / 32:
		for x in int(told.wide) / 32:
			for k in 4:
				var fine := 4 if k == 0 else 2
				var n := 132 if k == 0 else 66
				var i := Image.create_empty(n, n, false, wide[k].get_format())
				var from := Vector2i(x, z) * 32 * fine - Vector2i(fine / 2, fine / 2)
				var there := Rect2i(from, Vector2i(n, n)).intersection(Rect2i(Vector2i.ZERO, wide[k].get_size()))
				i.blit_rect(wide[k], there, there.position - from)
				(layers_[["high", "spot", "layers", "run"][k]] as Texture2DArray).update_layer(i, layer_of(int(told.x) / 32 + x, int(told.z) / 32 + z))
	for t: Array in told.tiles:
		tiles[Vector2i(int(t[0]), int(t[1]))] = {walked = t[2] > 0, far = 0, near = 0, far_nodes = [], near_nodes = []}      # 0 not there, 1 on its way, 2 there


const GROUND := Vector2(17.0, 21.0)                          # here the fine floor turns into the plain one
var _over: Image
var _ground := {}
var _coat: Texture2D


func _process(d: float) -> void:
	_time += d
	var g := RenderingServer
	g.global_shader_parameter_set("wood_wet", Vector4(wet, rain, wind, _time))
	for i in 4:
		g.global_shader_parameter_set("wood_foot_%d" % i, feet[i] if i < feet.size() else Vector4.ZERO)


var took := [0, 0, 0, 0]                                      # microseconds of the last picture: which tiles, what has been read, putting it up, sorting the trees


## the eye is here now. whole: waits until all that belongs to this place is there (the first picture, a leap to somewhere else)
func see(cam: Camera3D, whole := false) -> void:
	var p := cam.global_position
	var t0 := Time.get_ticks_usec()
	var size := cam.get_viewport().get_visible_rect().size
	trees.look(p, -cam.global_basis.z, atan(tan(deg_to_rad(cam.fov) * 0.5) * size.x / size.y))
	var t2 := Time.get_ticks_usec()
	_want(p)
	var t1 := Time.get_ticks_usec()
	if whole:
		while not _tasks.is_empty() or not _jobs.is_empty():
			for id: int in _tasks.keys():
				WorkerThreadPool.wait_for_task_completion(id)
				_arrived(_tasks[id])
				_tasks.erase(id)
			while not _jobs.is_empty():
				_jobs.pop_front().call()
			_want(p)
		trees.changed = true
		trees.look(p, -cam.global_basis.z, atan(tan(deg_to_rad(cam.fov) * 0.5) * size.x / size.y))
	else:
		for id: int in _tasks.keys():
			if WorkerThreadPool.is_task_completed(id):
				WorkerThreadPool.wait_for_task_completion(id)
				_arrived(_tasks[id])
				_tasks.erase(id)
		var from := Time.get_ticks_usec()
		var now := from
		took = [t1 - t2, from - t1, 0, t2 - t0]
		while not _jobs.is_empty() and now - t0 < budget:       # the trees have just been sorted: then little or nothing else in this picture
			_jobs.pop_front().call()
			var then := Time.get_ticks_usec()
			longest = maxi(longest, then - now)
			now = then
		took[2] = now - from


func _want(p: Vector3) -> void:
	for at: Vector2i in tiles:
		var t: Dictionary = tiles[at]
		var x0 := float(told.x0) + at.x * 32.0
		var z0 := float(told.z0) + at.y * 32.0
		var d := Vector2(maxf(maxf(x0 - p.x, p.x - x0 - 32.0), 0.0), maxf(maxf(z0 - p.z, p.z - z0 - 32.0), 0.0)).length()
		for k: String in (["far", "near"] if t.walked else ["far"]):
			var reach := FAR_LOADS if k == "far" else NEAR_LOADS
			if t[k] == 0 and d < reach and _tasks.size() < 4:
				t[k] = 1
				var box := {at = at, kind = k}
				_tasks[WorkerThreadPool.add_task((_read_far if k == "far" else _read_near).bind(box), k == "near")] = box
			elif t[k] == 2 and d > reach + FORGET:
				_forget(at, k)


func _forget(at: Vector2i, k: String) -> void:
	var t: Dictionary = tiles[at]
	t[k] = 0
	if k == "far":
		for q in 4:
			trees.drop(_square(at, q))
	for n: Node in t[k + "_nodes"]:
		_jobs.append(n.free)                                   # not queue_free: a hundred at once at the end of a picture is a jump
	t[k + "_nodes"] = []


func _square(at: Vector2i, q: int) -> Vector2i:
	return Vector2i(int(told.x0) / 16 + at.x * 2 + q % 2, int(told.z0) / 16 + at.y * 2 + q / 2)


# ---------------------------------------------------------------- beside the picture: only reads and counts, touches nothing of the scene

func _read_far(box: Dictionary) -> void:
	var f := opened("far_%d_%d" % [box.at.x, box.at.y])
	var squares := {}
	for t: Array in f.told.trees:
		var rows := taken(f, t.slice(1)).to_float32_array()
		var where := Vector2i(floori(rows[3] / 16.0), floori(rows[11] / 16.0))
		if not squares.has(where):
			squares[where] = {}
		squares[where][int(t[0])] = rows
	box.squares = squares


func _read_near(box: Dictionary) -> void:
	var f := opened("near_%d_%d" % [box.at.x, box.at.y])
	var n := int(f.told.n)
	box.told = f.told
	box.layers = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, taken(f, f.told.layers))
	box.more = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, taken(f, f.told.more))
	box.high = Image.create_from_data(n, n, false, Image.FORMAT_RGH, taken(f, f.told.high))
	box.crowds = []
	for name: String in f.told.crowds:
		for where: Array in f.told.crowds[name]:
			var rows := taken(f, where).to_float32_array()
			if not name.begins_with("log"):                         # of a fallen trunk only the fur lies here, the wood is a tree's
				box.crowds.append([name, where, rows, 0])
			if name.begins_with("stone") or name.begins_with("roots") or name.begins_with("log"):      # their moss is drawn in so many coats
				for coats: int in [5, 3]:
					for sub: Array in where[9]:
						var many := PackedFloat32Array()
						for i in range(int(sub[0]), int(sub[0] + sub[1])):
							var one := rows.slice(i * 20, i * 20 + 20)
							for c in coats:
								many.append_array(one)
						box.crowds.append([name + "_coat", sub, many, coats])
	box.moss = []
	var step: float = f.told.step
	var side := int(8.0 / step)
	for m: Array in f.told.moss:
		var cells := taken(f, m).to_int32_array()
		var i := PackedInt32Array()
		i.resize(cells.size() * 6)
		var k := 0
		for c in cells:
			var a := c / side * (side + 1) + c % side
			i[k] = a; i[k + 1] = a + 1; i[k + 2] = a + side + 2
			i[k + 3] = a; i[k + 4] = a + side + 2; i[k + 5] = a + side + 1
			k += 6
		box.moss.append(i)
	box.baked = {}
	for name: String in f.told.baked:
		box.baked[name] = arrays(f, f.told.baked[name])


# ---------------------------------------------------------------- and in small steps into the scene

func _arrived(box: Dictionary) -> void:
	var t: Dictionary = tiles[box.at]
	var x0: float = float(told.x0) + box.at.x * 32.0
	var z0: float = float(told.z0) + box.at.y * 32.0
	var into: Array = t[box.kind + "_nodes"]
	if box.kind == "far":
		for where: Vector2i in box.squares:
			trees.put(where, box.squares[where])
		_jobs.append(func() -> void:
			var low := _lowest(x0, z0)
			for k: String in (["ground_far", "water"] if low.z < 0.1 else ["ground_far"]):
				var n := _node(_grids[Vector2(32, 1)], paints["ground_out" if k == "ground_far" and not t.walked else k], into)
				n.position = Vector3(x0, 0, z0)
				n.custom_aabb = AABB(Vector3(0, low.x - 1.0, 0), Vector3(32, low.y - low.x + 2.0, 32))
				if k == "ground_far":
					n.visibility_range_begin = 0.0
			t.far = 2)
		return
	var own := {}
	_jobs.append(func() -> void:
		own.lay = ImageTexture.create_from_image(box.layers)
		own.more_ = ImageTexture.create_from_image(box.more))
	_jobs.append(func() -> void:
		own.high_ = ImageTexture.create_from_image(box.high)
		own.tile = Vector4(x0, z0, box.told.base, box.told.n)
		var g := _paint("ground", _ground.merged({layers = own.lay, more_ = own.more_, high = own.high_, tile = own.tile, ends = GROUND}), "-")
		for q in 4:
			var n := _node(_grids[Vector2(16, box.told.step)], g, into)
			n.position = Vector3(x0 + q % 2 * 16.0, 0, z0 + q / 2 * 16.0)
			n.custom_aabb = AABB(Vector3(0, box.told.base + box.told.low - 0.1, 0), Vector3(16, box.told.top - box.told.low + 0.2, 16))
			n.visibility_range_end = _farthest(GROUND.y, n.custom_aabb.size)
		own.moss = [_paint("moss", _moss(0, {floor_ = 1.0}).merged(own), "-"), _paint("moss", _moss(1, {floor_ = 1.0}).merged(own), "-")]
		own.leaf = []
		for l in 3:
			var m := _paint("plant", _green.leaf.merged(own).merged({strewn = 1.0}), "-")
			_limits(m, "leaf", l)
			own.leaf.append(m))
	for q in 16:
		var i: PackedInt32Array = box.moss[q]
		var at := Vector3(x0 + q % 4 * 8.0, 0, z0 + q / 4 * 8.0)
		if not i.is_empty():
			_jobs.append(func() -> void:
				var a: Array = (_grids[Vector2(8, box.told.step)] as ArrayMesh).surface_get_arrays(0) if not _plain.has(box.told.step) else _plain[box.told.step].duplicate()
				_plain[box.told.step] = a.duplicate()
				a[Mesh.ARRAY_INDEX] = i
				var what := meshed(a)
				for far in 2:
					_coats(what, own.moss[far], far, at, AABB(Vector3(0, box.told.base + box.told.low, 0), Vector3(8, box.told.top - box.told.low + 0.1, 8)), into))
		if box.told.leaves[q]:
			_jobs.append(func() -> void: _strew(own, at + Vector3(4, 0, 4), hash(Vector2i(at.x, at.z)), box.told, into))
	for c: Array in box.crowds:
		_jobs.append(func() -> void: _crowd(c, into))
	for name: String in box.baked:
		_jobs.append(func() -> void:
			var m := meshed(box.baked[name])
			if name == "moss":
				for far in 2:
					_coats(m, paints["moss_baked_%d" % far], far, Vector3.ZERO, m.get_aabb(), into)
			else:
				var n := _node(m, paints.ivy if name.begins_with("ivy") else _things[name.trim_prefix("solid_")], into)
				n.visibility_range_end = 75.0 + m.get_aabb().size.length() * 0.5 if name != "solid_rock" else 60.0
				if not name.begins_with("ivy"):
					n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_jobs.append(func() -> void: t.near = 2)


var _plain := {}


func _moss(far: int, more: Dictionary) -> Dictionary:
	return {coat = _coat, layers = [5.0 if more.get("crowd", 0.0) > 0.5 else 9.0, 3.0][far], starts = [Vector2(-2, -1), Vector2(5.0, 6.5)][far], ends = [Vector2(5.0, 6.5), Vector2(9.0, 16.0)][far]}.merged(more)


func _coats(what: ArrayMesh, m: ShaderMaterial, far: int, at: Vector3, box: AABB, into: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = what
	mm.instance_count = [9, 3][far]
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var n := _many(mm, m, into)
	n.position = at
	n.custom_aabb = box
	n.visibility_range_end = _farthest([6.5, 16.0][far], box.size)
	if far:
		n.visibility_range_begin = maxf(5.0 - Vector2(box.size.x, box.size.z).length() * 0.5, 0.0)


func _strew(own: Dictionary, at: Vector3, luck: int, told_: Dictionary, into: Array) -> void:
	var h: Array = _handfuls[absi(luck) % 4]
	var turn := Basis(Vector3.UP, absi(luck) / 4 % 4 * PI * 0.5)
	var low: float = told_.base + told_.low
	var tall: float = told_.top - told_.low + 0.2
	for l in 3:                                                # the full ones and the half fine ones only from the quarters close by
		for sub: Array in (h[1][9] if l < 2 else [[0, h[1][2], -4, 0, -4, 4, 0, 4]]):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = meshes["leaf_%d%s" % [(int(sub[0]) / 7 + absi(luck)) % 4 if l < 2 else 0, ["", "~1", "~2"][l]]]
			mm.instance_count = int(sub[1])
			mm.buffer = (h[0] as PackedFloat32Array).slice(int(sub[0]) * 20, int(sub[0] + sub[1]) * 20)
			var n := _many(mm, own.leaf[l], into)
			n.transform = Transform3D(turn, at)
			n.custom_aabb = AABB(Vector3(sub[2], low, sub[4]), Vector3(sub[5] - sub[2], tall, sub[7] - sub[4]))
			n.visibility_range_end = _farthest(REACH.leaf[l], n.custom_aabb.size)


## all things of one kind in one square, in each of their shapes, between two distances
func _crowd(c: Array, into: Array) -> void:
	var name: String = c[0]
	var kind := name.get_slice("_", 0)
	if c[3] > 0:                                               # coats of moss
		var far := int(c[3] == 3)
		_shape(name, c[2], _box(c[1], 2), paints["moss_%s_%d" % [kind, far]], 5.0 if far else 0.0, [6.5, 16.0][far], false, into)
		return
	var box := _box(c[1], 3)
	var to: Array = REACH[kind]
	for l in to.size():
		if l < to.size() - 1:                              # the full shape only from the small squares close by
			for sub: Array in c[1][9]:
				_shape(name + ("" if l == 0 else "~%d" % l), (c[2] as PackedFloat32Array).slice(int(sub[0]) * 20, int(sub[0] + sub[1]) * 20), _box(sub, 2), _level(kind, l), to[l - 1] if l else 0.0, to[l], false, into)
		else:
			_shape(name + ("" if l == 0 else "~%d" % l), c[2], box, _level(kind, l), to[l - 1] if l else 0.0, to[l], false, into)
	if _shapes.has(name + "_wood"):
		_shape(name + "_wood", c[2], box, _level(kind, to.size() - 1, true), 0.0, 14.0, false, into)
	if SHADES.has(kind):
		_shape(name + "~1", c[2], box, _level(kind, 9), 0.0, SHADES[kind], true, into)


static func _box(a: Array, i: int) -> AABB:
	return AABB(Vector3(a[i], a[i + 1], a[i + 2]), Vector3(a[i + 3] - a[i], a[i + 4] - a[i + 1], a[i + 5] - a[i + 2]))


func _shape(name: String, rows: PackedFloat32Array, box: AABB, m: ShaderMaterial, from: float, to: float, shade: bool, into: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true                                         # without them this renderer hands rubbish to COLOR
	mm.use_custom_data = true
	mm.mesh = meshes[name]
	mm.instance_count = rows.size() / 20
	mm.buffer = rows
	var n := _many(mm, m, into)
	var own := mm.mesh.get_aabb().size * 1.4
	var r := maxf(own.x, own.z)
	n.custom_aabb = AABB(box.position - Vector3(r, 1.0, r), box.size + Vector3(r * 2.0, own.y + 1.5, r * 2.0))
	n.visibility_range_end = _farthest(to, n.custom_aabb.size)
	n.visibility_range_begin = maxf(from - CHANGE - Vector2(n.custom_aabb.size.x, n.custom_aabb.size.z).length() * 0.5, 0.0)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## the engine counts to the middle of a box, and it may hang high up or reach far
static func _farthest(to: float, size: Vector3) -> float:
	var half := Vector2(size.x, size.z).length() * 0.5
	return sqrt((to + half) * (to + half) + size.y * size.y * 0.25 + 4.0)


func _node(mesh: Mesh, m: ShaderMaterial, into: Array) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	into.append(n)
	return n


func _many(mm: MultiMesh, m: ShaderMaterial, into: Array) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = m
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	into.append(n)
	return n


## a level sheet of squares. The paint lifts it to the ground. Wide ones get a hem that hangs down all round: beside a finer neighbour there were cracks one saw the sky through
static func _grid(wide: float, step: float) -> ArrayMesh:
	var k := int(wide / step)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	for z in k + 1:
		for x in k + 1:
			v.append(Vector3(x * step, 0, z * step))
			n.append(Vector3.UP)
			c.append(Color.WHITE)
			if x < k and z < k:
				var a := z * (k + 1) + x
				i.append_array([a, a + 1, a + k + 2, a, a + k + 2, a + k + 1])
	for e in (4 if wide > 8.0 else 0):
		for q in k + 1:
			v.append([Vector3(q * step, -HEM, 0), Vector3(q * step, -HEM, wide), Vector3(0, -HEM, q * step), Vector3(wide, -HEM, q * step)][e])
			n.append(Vector3.UP)
			c.append(Color.WHITE)
			if q < k:
				var a: int = [q, k * (k + 1) + q, q * (k + 1), q * (k + 1) + k][e]
				var b: int = a + (1 if e < 2 else k + 1)
				var d := v.size() - 1
				i.append_array([a, b, d, b, d + 1, d, a, d, b, b, d, d + 1])      # seen from both sides
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = i
	return meshed(a)


## the lowest and the highest ground of a tile, and how high at least it lies over the water
func _lowest(x0: float, z0: float) -> Vector3:
	var o := Vector3(1e9, -1e9, 1e9)
	for z in range(0, 33, 2):
		for x in range(0, 33, 2):
			var c := _look_up(Vector2(x0 + x, z0 + z))
			o = Vector3(minf(o.x, c.r), maxf(o.y, c.r), minf(o.z, c.g))
	return o


func _look_up(p: Vector2) -> Color:
	var n := int(told.high_n)
	var q := (p - Vector2(told.x, told.z)) / float(told.wide) * n
	return _over.get_pixel(clampi(int(q.x), 0, n - 1), clampi(int(q.y), 0, n - 1))


## towards the sun at an hour of 21 August, sun time: at 12 it stands highest, in the south (+z). leans: the moon has its own
static func to_sun(h: float, leans := LEANS) -> Vector3:
	var a := (h - 12.0) * PI / 12.0
	var n := deg_to_rad(NORTH)
	var s := deg_to_rad(leans)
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
	var night := hour > 20.3 or hour < 3.9                     # then the moon throws the shade: three days before it is full, highest at half past ten
	var to := to_sun(hour - 10.5, 2.0) if night else to_sun(hour)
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
	for k: String in _overview:
		m.set_shader_parameter(k, _overview[k])
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## how high the ground is at a place
func high(p: Vector2) -> float:
	var n := int(told.nt) * 128
	var q := (p - Vector2(told.x0, told.z0)) * 4.0 - Vector2(0.5, 0.5)
	var i := clampi(int(floor(q.x)), 0, n - 2)
	var j := clampi(int(floor(q.y)), 0, n - 2)
	var u := clampf(q.x - i, 0.0, 1.0)
	var w := clampf(q.y - j, 0.0, 1.0)
	return lerpf(lerpf(heights[j * n + i], heights[j * n + i + 1], u), lerpf(heights[j * n + n + i], heights[j * n + n + i + 1], u), w)


## how high the ground lies over the water there; under 0 one stands in it
func over(p: Vector2) -> float:
	return _look_up(p).g


## the same pictures for a paint of somebody else, like the ink
func tell(m: ShaderMaterial) -> void:
	for k: String in _overview:
		m.set_shader_parameter(k, _overview[k])


## name "-": a tile's own, which goes when the tile goes
func _paint(shader: String, set_: Dictionary, name := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://great/floor/%s.gdshader" % shader)
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	tell(m)
	if name != "-":
		paints[name if name else shader + str(paints.size())] = m
	return m


func _limits(m: ShaderMaterial, kind: String, level: int, whole := false) -> void:
	var to: Array = REACH[kind]
	var first := level == 0 or level == 9 or whole
	m.set_shader_parameter("starts", Vector2(-2, -1) if first else Vector2(to[level - 1] - CHANGE, to[level - 1]))
	var ends := Vector2(1e6, 2e6)
	if whole:
		ends = Vector2(to[0] - CHANGE, to[0])                     # the round stalks of a little tree, further off its plainer shape has its own
	elif level < 9:
		ends = Vector2(to[level] * 0.66 if level == to.size() - 1 else to[level] - CHANGE, to[level])      # where it ends for good it thins out slowly
	m.set_shader_parameter("ends", ends)


## the paint of one shape of a kind: the same, but it comes and goes at other distances. level 9: for the shade, where no distance counts
func _level(kind: String, level: int, whole := false) -> ShaderMaterial:
	var name := "%s_%d%s" % [kind, level, "w" if whole else ""]
	if not paints.has(name):
		var m: ShaderMaterial
		if _things.has(kind):
			m = (_things[kind] as ShaderMaterial).duplicate()
			paints[name] = m
		else:
			var little := kind == "sapling"
			m = _paint("plant_after" if little and level < 9 else "plant", _green[kind], name)
			if little:
				m.set_shader_parameter("ribbon", 0.0 if level == 0 or whole else 2.0 if level == 9 else 1.0)
				if level < 9:
					m.render_priority = 105
		_limits(m, kind, level, whole)
	return paints[name]


func _sheet(shader: String, when: int) -> ShaderMaterial:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := _paint(shader, {}, shader)
	m.render_priority = when
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return m


## everything that is drawn now, sorted by what paints it: to find out what costs how much
func by_paint() -> Dictionary:
	var kinds := {}
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if n.layers == 2 or not n.visible:
			continue
		var m := n.material_override as ShaderMaterial
		var k := str(n.name) if m == null else m.shader.resource_path.get_file().get_basename()
		if k == "moss":
			k += " of %d layers" % int(m.get_shader_parameter("layers"))
		kinds.get_or_add("shade" if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else k, []).append(n)
	return kinds
