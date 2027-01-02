extends Node
## A whole world of 300 km to look at, drawn as a round one, for the test of far land. Lies as tests/globe/ in a copy of game/ (beside what pictures.py makes).
##   godot res://tests/globe/globe_world.tscn -- OUT "round 300; hour 9; lonlat -72 -33; look 90 -4 30; shot a; fly 4 0 -400 0 0 0"
## Words: round KM (0: flat)   smooth 0|1 (0: as games did it until now, without the soft ways over)   hour H   fov F   haze PER_KM
##   lonlat LON LAT | map X Z (metres, x from 0 to 300000)   look TURN PITCH HIGH (degrees, metres over the ground or the sea)
##   fly SECONDS EAST SOUTH UP TURN PITCH (so much further by then)   shot NAME   frames N   say TEXT   tell TEXT (and where on the map)
##   pops METRES N NAME (the camera stays, what the land is drawn for goes on N times by METRES: every dot that changes is something popping: pops.py counts them)

signal grown                                                  # ready to be looked at (speed/speed.gd)

const DATA := "res://tests/globe/"
const LEAF := 32.0                                            # the smallest square
const TOP := 8192.0
const REACH := 5.0
const SIDE := 16
const FAR := 30000.0

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var mx := 0.0                                                 # where we are on the map, double precision
var mz := 0.0
var lift := 1.7                                               # over the ground or the sea
var turn := 0.0
var pitch := 0.0
var km := 300.0
var hour := 9.5
var haze := 0.055
var clock := 0.0
var even := true
var ahead := Vector2.ZERO                                     # the land is drawn for who stands so much further on
var base: PackedFloat32Array
var highs := []
var mats := {}
var ground_mesh: ArrayMesh
var pool := {ground = [], sea = [], tree = [], near = []}
var used := {ground = 0, sea = 0, tree = 0, near = 0}
var trees: MultiMesh
var models: MultiMesh
var out := ""
var by_hand := false                                          # somebody else says what to do
var tells := ""
var counts := ""
var counted := 0.0
var laid := Vector3.INF                                       # where the squares were last laid out from
var laid_new := false
var zero_was := Vector2.INF
var _whats := {}
var told := Label.new()


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Globe.noise()
	add_child(view)
	view.view.add_child(world)
	base = FileAccess.get_file_as_bytes(DATA + "base.bin").to_float32_array()
	var pics := {base_map = _pic("base.bin", 2048, 1024, Image.FORMAT_RGBAF, false), colour_map = _pic("colour.bin", 2048, 1024, Image.FORMAT_RGBA8, false)}
	for k in ["a", "b", "c"]:
		pics["high_" + k] = _pic("high_%s.bin" % k, 1024, 1024, Image.FORMAT_RGF, true)
		pics["steep_" + k] = _pic("steep_%s.bin" % k, 1024, 1024, Image.FORMAT_RGBAF, true)
		highs.append(FileAccess.get_file_as_bytes(DATA + "high_%s.bin" % k).to_float32_array())
	for k: String in ["ground", "water", "tree", "near"]:
		var m := ShaderMaterial.new()
		m.shader = load(DATA + ("tree" if k == "near" else k) + ".gdshader")
		for p: String in pics:
			m.set_shader_parameter(p, pics[p])
		mats[k] = m
	mats.near.set_shader_parameter("model", true)
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var sm := ShaderMaterial.new()
	sm.shader = load(DATA + "sky.gdshader")
	sm.set_shader_parameter("puffs", pics.high_b)
	env.sky.sky_material = sm
	mats.sky = sm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.80, 0.92)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	world.add_child(we)
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.25
	sun.shadow_normal_bias = 3.0
	world.add_child(sun)
	world.add_child(cam)
	cam.near = 0.3
	cam.far = 40000.0
	cam.fov = 60.0
	cam.make_current()
	view.use_camera(cam)
	ground_mesh = _square()
	await _plant()
	told.add_theme_font_size_override("font_size", 22)
	told.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	told.add_theme_constant_override("outline_size", 6)
	told.position = Vector2(16, 12)
	add_child(told)
	if by_hand:
		grown.emit()
		return
	var a := OS.get_cmdline_user_args()
	out = a[0]
	await _do(a[1])
	get_tree().quit()


func _pic(file: String, w: int, h: int, f: Image.Format, mips: bool) -> ImageTexture:
	var i := Image.create_from_data(w, h, false, f, FileAccess.get_file_as_bytes(DATA + file))
	if mips:
		i.generate_mipmaps()
	return ImageTexture.create_from_image(i)


func _square() -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	for z in SIDE + 1:
		for x in SIDE + 1:
			v.append(Vector3(x, 0, z) / SIDE)
	for z in SIDE:
		for x in SIDE:
			var i := z * (SIDE + 1) + x
			# both ways across, turn about, so that two pieces fall together into one of the coarser grid
			if (x + z) % 2 == 0:
				ix.append_array([i, i + 1, i + SIDE + 2, i, i + SIDE + 2, i + SIDE + 1])
			else:
				ix.append_array([i, i + 1, i + SIDE + 1, i + 1, i + SIDE + 2, i + SIDE + 1])
	return _mesh(v, PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedVector2Array(), ix)


func _mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var s := []
	s.resize(Mesh.ARRAY_MAX)
	s[Mesh.ARRAY_VERTEX] = v
	if n: s[Mesh.ARRAY_NORMAL] = n
	if c: s[Mesh.ARRAY_COLOR] = c
	if uv: s[Mesh.ARRAY_TEX_UV] = uv
	if uv2: s[Mesh.ARRAY_TEX_UV2] = uv2
	s[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s)
	return m


## two trees one metre tall in one mesh (UV2 says which is which), and their pictures from four sides
func _plant() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var ix := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ring := func(y0: float, r0: float, y1: float, r1: float, sides: int, col: Color, kind: float, rag: float) -> void:
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var q := [Vector3(cos(a0) * r0 * (1.0 - rag * (i % 2)), y0 + rag * 0.05 * (i % 2), sin(a0) * r0 * (1.0 - rag * (i % 2))),
				Vector3(cos(a1) * r0 * (1.0 - rag * ((i + 1) % 2)), y0 + rag * 0.05 * ((i + 1) % 2), sin(a1) * r0 * (1.0 - rag * ((i + 1) % 2))),
				Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1)]
			var nn := ((q[2] - q[0]) as Vector3).cross(q[1] - q[0]).normalized()
			if nn.dot(Vector3(q[0].x + q[1].x, 0, q[0].z + q[1].z)) < 0.0:
				nn = -nn
			var b := v.size()
			for p: Vector3 in q:
				v.append(p)
				n.append((nn + Vector3(p.x, 0.1, p.z).normalized()).normalized())
				c.append(col * (0.9 + 0.2 * rng.randf()))
				u.append(Vector2(kind, 0))
			ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	ring.call(0.0, 0.022, 0.5, 0.014, 6, Color(0.24, 0.17, 0.12), 1.0, 0.0)
	for i in 6:
		var y := 0.14 + i * 0.145
		var r := 0.205 * (1.0 - i / 6.6)
		ring.call(y, r, y + 0.24, 0.012, 12, Color(0.16, 0.25, 0.15).lerp(Color(0.24, 0.33, 0.18), i / 6.0), 1.0, 0.28)
	ring.call(0.0, 0.032, 0.55, 0.018, 7, Color(0.28, 0.21, 0.15), 0.0, 0.0)
	for i in 9:
		var at := Vector3(0, 0.80, 0) if i == 0 else Vector3(cos(i * 2.4) * 0.17, 0.48 + 0.045 * i * 0.9, sin(i * 2.4) * 0.17)
		var r := 0.19 if i == 0 else 0.15 + 0.03 * rng.randf()
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 8
		s.rings = 4
		var arr := s.get_mesh_arrays()
		var b := v.size()
		var col := Color(0.24, 0.33, 0.12).lerp(Color(0.38, 0.46, 0.16), rng.randf())
		for j in arr[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = arr[Mesh.ARRAY_VERTEX][j]
			var bump := 1.0 + 0.16 * sin(p.x * 7.0 + i) * sin(p.y * 6.0 + 2.0 * i) * sin(p.z * 7.0)
			var q := at + p * r * bump
			q.y = minf(q.y, 1.0)
			v.append(q)
			n.append(p)
			c.append(col * (0.72 + 0.35 * (p.y * 0.5 + 0.5)))
			u.append(Vector2(0, 0))
		for j: int in arr[Mesh.ARRAY_INDEX]:
			ix.append(b + j)
	var whole := _mesh(v, n, c, PackedVector2Array(), u, ix)
	var sheets := []
	for pass_ in 2:
		var sv := SubViewport.new()
		sv.size = Vector2i(1024, 512)
		sv.transparent_bg = true
		sv.own_world_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(sv)
		var cm := Camera3D.new()
		cm.projection = Camera3D.PROJECTION_ORTHOGONAL
		cm.size = 2.0
		cm.position = Vector3(0, 0, 5)
		sv.add_child(cm)
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode unshaded, cull_disabled, fog_disabled;\n#include \"res://look/as_written.gdshaderinc\"\nuniform float kind; uniform float turn; varying vec3 n_;\nvoid vertex() { bool mine = abs(UV2.x - kind) < 0.5; VERTEX = mine ? VERTEX : vec3(0.0); n_ = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }\nvoid fragment() { vec3 n = normalize(n_); ALBEDO = as_written(%s); }" % ("n * 0.5 + 0.5" if pass_ else "COLOR.rgb")
		for i in 8:
			var mi := MeshInstance3D.new()
			mi.mesh = whole
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("kind", float(i >= 4))
			mi.material_override = m
			mi.position = Vector3(-1.5 + i % 4, 0.0 if i < 4 else -1.0, 0)
			mi.rotation.y = (i % 4 + 0.5) / 4.0 * TAU
			sv.add_child(mi)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		if pass_ == 0 and out:
			img.save_png(out + "/../trees.png")
		img.generate_mipmaps()
		sheets.append(ImageTexture.create_from_image(img))
		sv.queue_free()
	mats.tree.set_shader_parameter("sheet", sheets[0])
	mats.tree.set_shader_parameter("sheet_normal", sheets[1])
	var quad := _mesh(PackedVector3Array([Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0)]), PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]),
		PackedColorArray(), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedVector2Array(), PackedInt32Array([0, 1, 2, 0, 2, 3]))
	trees = _many(quad)
	models = _many(whole)


func _many(m: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = 256
	for i in 256:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color((i % 16) / 15.0, (i / 16) / 15.0, 0, 0))
	return mm


## the same sum as in world.gdshaderinc, for feet
func height(x: float, z: float) -> float:
	var u := x / 146.484375 - 0.5
	var w := z / 146.484375 - 0.5
	var cx := floori(u)
	var cz := floori(w)
	var f := [u - cx, w - cz]
	var k := []
	for t: float in f:
		k.append([(1 - t) * (1 - t) * (1 - t) / 6.0, (3 * t * t * t - 6 * t * t + 4) / 6.0, (-3 * t * t * t + 3 * t * t + 3 * t + 1) / 6.0, t * t * t / 6.0])
	var h := 0.0
	var wild := 0.0
	for j in 4:
		for i in 4:
			var q := (clampi(cz + j - 1, 0, 1023) * 2048 + posmod(cx + i - 1, 2048)) * 4
			h += base[q] * k[0][i] * k[1][j]
			wild += base[q + 1] * k[0][i] * k[1][j]
	var amp := (0.05 + wild) * lerpf(0.10, 1.0, smoothstep(4.0, 40.0, absf(h)))
	var rag := clampf(wild * 1.8, 0.0, 1.0)
	var o := h
	for n in 3:
		var wide: float = [7500.0, 1500.0, 300.0][n]
		var a := fposmod(x, wide) / wide * 1024.0 - 0.5
		var b := fposmod(z, wide) / wide * 1024.0 - 0.5
		var s := [0.0, 0.0]
		for j in 2:
			for i in 2:
				var q := (posmod(floori(b) + j, 1024) * 1024 + posmod(floori(a) + i, 1024)) * 2
				var much := (a - floorf(a) if i else 1.0 - a + floorf(a)) * (b - floorf(b) if j else 1.0 - b + floorf(b))
				s[0] += highs[n][q] * much
				s[1] += highs[n][q + 1] * much
		o += [150.0, 34.0, 5.0][n] * amp * (lerpf(s[1], s[0], rag) if n < 2 else s[1])
	return o


func _draw_world() -> void:
	Globe.settle(mx, mz)
	var bent := PI / km / 1000.0 if km > 0.0 else 0.0
	RenderingServer.global_shader_parameter_set("world_bent", bent)
	var at := Globe.here(mx, mz)
	at.y = maxf(height(mx, mz), 0.0)
	if lift > 6.0:                                             # a bird doesn't follow every bump
		var mean_ := 0.0
		for i in 16:
			mean_ += maxf(height(mx + 60.0 * cos(i * 2.4) * sqrt(i / 16.0), mz + 60.0 * sin(i * 2.4) * sqrt(i / 16.0)), 0.0) / 16.0
		at.y = maxf(at.y - lift * 0.5, mean_)
	at.y += lift
	cam.position = at
	cam.rotation = Vector3(deg_to_rad(pitch), deg_to_rad(-turn), 0)        # turn: 0 north, 90 east
	var eye := at + Vector3(ahead.x, 0, ahead.y)
	var day := (hour - 6.0) / 12.0 * PI
	var way := Vector3(cos(day), sin(day) * 0.86, 0.5).normalized()
	sun.basis = Basis.looking_at(-way)
	var low := clampf(way.y * 2.2, 0.0, 1.0)
	sun.light_energy = 0.86 * smoothstep(0.0, 0.25, way.y)
	sun.light_color = Color(1.0, 0.72, 0.45).lerp(Color(1.0, 0.95, 0.85), low)
	env.ambient_light_energy = lerpf(0.30, 0.42, low)
	var sky_near := Vector3(0.80, 0.66, 0.54).lerp(Vector3(0.70, 0.76, 0.78), low)
	var sky_top := Vector3(0.30, 0.36, 0.52).lerp(Vector3(0.28, 0.45, 0.64), low)
	var sky_sun := Vector3(1.0, 0.72, 0.42).lerp(Vector3(0.98, 0.90, 0.74), low)
	var cell := [Globe.x / 146.484375, Globe.z / 146.484375]
	for k: String in mats:
		var m: ShaderMaterial = mats[k]
		m.set_shader_parameter("sun_way", way)
		m.set_shader_parameter("near_sky", sky_near)
		m.set_shader_parameter("top_sky", sky_top)
		m.set_shader_parameter("by_sun", sky_sun)
		if k == "sky":
			continue
		m.set_shader_parameter("zero_cell", Vector2i(floori(cell[0]), floori(cell[1])))
		m.set_shader_parameter("zero_rest", Vector2(cell[0] - floorf(cell[0]), cell[1] - floorf(cell[1])))
		m.set_shader_parameter("zero_eight", Vector2i(roundi(Globe.x / 8.0), roundi(Globe.z / 8.0)))
		m.set_shader_parameter("zero_in_a", Vector3(fposmod(Globe.x, 7500.0) / 7500.0, fposmod(Globe.z, 7500.0) / 7500.0, 0))
		m.set_shader_parameter("zero_in_b", Vector2(fposmod(Globe.x, 1500.0), fposmod(Globe.z, 1500.0)) / 1500.0)
		m.set_shader_parameter("zero_in_c", Vector2(fposmod(Globe.x, 300.0), fposmod(Globe.z, 300.0)) / 300.0)
		m.set_shader_parameter("eye", eye)
		m.set_shader_parameter("high", lift)
		m.set_shader_parameter("smooth_", 1.0 if even else 0.0)
		m.set_shader_parameter("air", Vector3(haze / 1000.0, 900.0, 0))
	mats.water.set_shader_parameter("clock", clock)
	# the squares are laid out anew after every 2 m: they give way early enough for that (0.98 in ground.gdshader)
	var here_ := Vector3(Globe.x + eye.x, lift, Globe.z + eye.z)
	laid_new = laid.distance_to(here_) > 2.0 or zero_was != Vector2(Globe.x, Globe.z)
	if not laid_new:
		return
	laid = here_
	zero_was = Vector2(Globe.x, Globe.z)
	for k: String in used:
		used[k] = 0
	var ex := eye.x
	var ez := eye.z
	var far := minf(FAR, TOP * REACH)
	var gx := floori((ex - far) / TOP)
	while gx * TOP < ex + far:
		var gz := floori((ez - far) / TOP)
		while gz * TOP < ez + far:
			_split(gx * TOP, gz * TOP, TOP, ex, ez, far)
			gz += 1
		gx += 1
	var tx := floori((ex - 3000.0) / 512.0)
	while tx * 512.0 < ex + 3000.0:
		var tz := floori((ez - 3000.0) / 512.0)
		while tz * 512.0 < ez + 3000.0:
			_wood(tx * 512.0, tz * 512.0, 512.0, ex, ez)
			tz += 1
		tx += 1
	for k: String in pool:
		for i in range(used[k], pool[k].size()):
			pool[k][i].visible = false


func _off(x: float, z: float, size: float, ex: float, ez: float) -> float:
	var dx := maxf(maxf(x - ex, ex - x - size), 0.0)
	var dz := maxf(maxf(z - ez, ez - z - size), 0.0)
	return sqrt(dx * dx + dz * dz + lift * lift)


func _split(x: float, z: float, size: float, ex: float, ez: float, far: float) -> void:
	var d := _off(x, z, size, ex, ez)
	if d > far:
		return
	if size > LEAF and d < size * 0.5 * REACH:
		var h := size * 0.5
		_split(x, z, h, ex, ez, far)
		_split(x + h, z, h, ex, ez, far)
		_split(x, z + h, h, ex, ez, far)
		_split(x + h, z + h, h, ex, ez, far)
		return
	var kinds := _what(x, z, size)
	var room := _room(x, z, size, 3.0) if d < 450.0 else AABB(Vector3(0, -2200, 0), Vector3(1, 3400, 1))
	if kinds & 1:
		_one("ground", x, z, size, ground_mesh, mats.ground, room, d < 450.0)
	if kinds & 2:
		_one("sea", x, z, size, ground_mesh, mats.water, AABB(Vector3(0, -8, 0), Vector3(1, 12, 1)) if d < 450.0 else AABB(Vector3(0, -2200, 0), Vector3(1, 2210, 1)), false)


## is there land in this square, is there sea: from the map's cells
func _what(x: float, z: float, size: float) -> int:
	var k := Vector3(Globe.map_x(Vector3(x, 0, 0)), Globe.z + z, size)
	if not _whats.has(k):
		_whats[k] = _what_(x, z, size)
	return _whats[k]


func _what_(x: float, z: float, size: float) -> int:
	var x0 := floori((Globe.x + x) / 146.484375) - 2
	var z0 := floori((Globe.z + z) / 146.484375) - 2
	var n := ceili(size / 146.484375) + 4
	var step_ := maxi(1, n / 8)
	var k := 0
	for j in range(0, n + 1, step_):
		for i in range(0, n + 1, step_):
			var q := (clampi(z0 + j, 0, 1023) * 2048 + posmod(x0 + i, 2048)) * 4
			var deep := 4.0 + 160.0 * base[q + 1]
			if base[q] > -deep - 3.0:
				k |= 1
			if base[q] < deep:
				k |= 2
			if k == 3:
				return 3
	return k


func _wood(x: float, z: float, size: float, ex: float, ez: float) -> void:
	var d := _off(x, z, size, ex, ez)
	if d > (3000.0 if even else 1400.0):
		return
	if size > 128.0 and d < ((1450.0 if size > 256.0 else 700.0) if even else 1400.0):
		var h := size * 0.5
		_wood(x, z, h, ex, ez)
		_wood(x + h, z, h, ex, ez)
		_wood(x, z + h, h, ex, ez)
		_wood(x + h, z + h, h, ex, ez)
		return
	if not (_what(x, z, size) & 1) or not _wooded(x, z, size):
		return
	var room := _room(x, z, size, 18.0) if d < 450.0 else AABB(Vector3(-0.1, -400, -0.1), Vector3(1.2, 1500, 1.2))
	_one("tree", x, z, size, trees, mats.tree, room, d < 450.0)
	if size < 200.0 and d < 135.0:
		_one("near", x, z, size, models, mats.near, room, true)


## A true box for what throws shade: the sun's shadow picture is stretched over all of them
var _rooms := {}


func _room(x: float, z: float, size: float, up: float) -> AABB:
	var k := Vector3(Globe.map_x(Vector3(x, 0, 0)), Globe.z + z, size)
	if not _rooms.has(k):
		var low := INF
		var top := -INF
		for j in 5:
			for i in 5:
				var h := height(k.x + size * i / 4.0, k.y + size * j / 4.0)
				low = minf(low, h)
				top = maxf(top, h)
		_rooms[k] = Vector2(low - size * 0.06 - 4.0, top + size * 0.06)
	var r: Vector2 = _rooms[k]
	return AABB(Vector3(-0.06, r.x, -0.06), Vector3(1.12, r.y + up - r.x, 1.12))


func _wooded(x: float, z: float, size: float) -> bool:
	for j in range(0, 5):
		for i in range(0, 5):
			var q := (clampi(floori((Globe.z + z + size * j / 4.0) / 146.484375), 0, 1023) * 2048 + posmod(floori((Globe.x + x + size * i / 4.0) / 146.484375), 2048)) * 4
			if base[q + 3] > 0.01:
				return true
	return false


func _one(kind: String, x: float, z: float, size: float, what: Resource, m: Material, room: AABB, shade: bool) -> void:
	var i: int = used[kind]
	used[kind] += 1
	var n: GeometryInstance3D
	if i >= pool[kind].size():
		if what is MultiMesh:
			n = MultiMeshInstance3D.new()
			n.multimesh = what
		else:
			n = MeshInstance3D.new()
			n.mesh = what
		n.material_override = m
		world.add_child(n)
		pool[kind].append(n)
	n = pool[kind][i]
	n.visible = true
	n.custom_aabb = room
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.transform = Transform3D(Basis.from_scale(Vector3(size, 1, size)), Vector3(x, 0, z))


func _frame() -> void:
	clock += 1.0 / 30.0
	if tells:
		told.text = "%s%.1f km east of the map's edge, %.1f km from the north pole" % [tells, mx / 1000.0, mz / 1000.0]
	_draw_world()
	await RenderingServer.frame_post_draw


func _small() -> Image:
	return view.view.get_texture().get_image()


func _do(words: String) -> void:
	for line in words.split(";", false):
		var w := line.strip_edges().split(" ", false)
		match w[0]:
			"round": km = float(w[1])
			"smooth": even = w[1] == "1"
			"hour": hour = float(w[1])
			"shadow": sun.shadow_enabled = w[1] == "1"
			"fov": cam.fov = float(w[1])
			"haze": haze = float(w[1])
			"say": told.text = line.strip_edges().substr(4)
			"count":                                             # count KM TEXT: says how far one has gone since, beginning with KM
				counted = float(w[1])
				counts = " ".join(w.slice(2))
			"tell": tells = line.strip_edges().substr(5) + "  "
			"lonlat":
				mx = (float(w[1]) + 180.0) / 360.0 * 300000.0
				mz = (90.0 - float(w[2])) / 180.0 * 150000.0
			"map":
				mx = float(w[1])
				mz = float(w[2])
			"look":
				turn = float(w[1])
				pitch = float(w[2])
				lift = float(w[3])
			"frames":
				for i in int(w[1]):
					await _frame()
			"fly":
				var n := int(float(w[1]) * 30.0)
				var from := [mx, mz, lift, turn, pitch, maxf(height(mx, mz), 0.0)]
				for i in n + 1:
					var t := float(i) / n
					mx = fposmod(from[0] + float(w[2]) * t, 300000.0)
					mz = from[1] + float(w[3]) * t
					if counts:
						told.text = counts % (counted + Vector2(float(w[2]), float(w[3])).length() * t / 1000.0)
					var hi := float(w[4]) if w.size() > 4 else 0.0
					lift = from[2] + hi * (t * t * (3.0 - 2.0 * t) if absf(hi) > 50.0 else t)
					turn = from[3] + (float(w[5]) if w.size() > 5 else 0.0) * t
					pitch = from[4] + (float(w[6]) if w.size() > 6 else 0.0) * t
					await _frame()
			"shot":
				for i in 2:
					await _frame()
				get_viewport().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
				var p := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				print("SHOT %s  map %.1f %.1f, ground %.1f m, %s squares, %d k triangles, %d draws" % [w[1], mx, mz, height(mx, mz), used, p / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			"pops":
				var dir := Vector2(sin(deg_to_rad(turn)), -cos(deg_to_rad(turn)))
				DirAccess.make_dir_recursive_absolute(out.path_join(w[3]))
				var stop := clock
				for i in int(w[2]) + 1:
					ahead = dir * float(w[1]) * i
					for k in 2:
						clock = stop
						await _frame()
					_small().save_png(out.path_join("%s/%03d.png" % [w[3], i]))
				ahead = Vector2.ZERO
