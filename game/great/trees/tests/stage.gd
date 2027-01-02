extends Node
## One tree of the great world on a round of forest floor, in the game's own small picture.
##   godot res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; tree new; cam X Y Z TX TY TZ FOV; shot NAME; ..."
## hour: day (a clear morning in September, 10:30), evening (17:20), dull. tree: a name of Grove.KINDS, old (today's beech of the test map), both (the old one 24 m to the east).
## wood MANY APART REACH [mixed] [oak] [all]: a wood round the first tree. mixed: with old, young, dead ones and saplings. oak: every third an oak. all: with bushes, stumps and fallen trunks too
## first NAME FREE: what stands in the middle of the next wood, and how many metres round it stay free. with NAME X Z DEGREES [HEIGHT]: one more in the next wood, at a place of its own (its neighbours keep away 2 m)
## row APART NAMES..., steps FINE PLAIN FAR, bent 1 (the round world), bake [NAMES] (the far pictures, all or only these), ride DX DZ SECONDS NAME [still]
## film SECONDS NAME (still camera, wind), wind STRENGTH, autumn MUCH, full MUCH, plain (big and smooth, to look for faults), cost
const DIR := "res://assets/great/trees/"
const HOURS := {
	day = {sun = Vector3(0.42, 0.80, 0.50), light = Color(1.0, 0.91, 0.74), power = 2.7, up = Vector3(0.74, 0.86, 0.84), down = Vector3(0.36, 0.30, 0.20), deep = Vector3(0.36, 0.40, 0.21), air = Vector3(0.62, 0.68, 0.60), glow = Vector3(0.16, 0.13, 0.06), top = Vector3(0.40, 0.52, 0.56), far = 230.0},
	evening = {sun = Vector3(-0.90, 0.215, 0.30), light = Color(1.0, 0.69, 0.42), power = 3.5, up = Vector3(0.42, 0.45, 0.52), down = Vector3(0.30, 0.20, 0.13), deep = Vector3(0.25, 0.23, 0.14), air = Vector3(0.42, 0.33, 0.27), glow = Vector3(0.60, 0.30, 0.08), top = Vector3(0.25, 0.30, 0.38), far = 190.0},
	dull = {sun = Vector3(0.3, 0.9, 0.3), light = Color(1, 1, 1), power = 0.0, up = Vector3(0.85, 0.94, 0.94), down = Vector3(0.28, 0.24, 0.18), deep = Vector3(0.20, 0.22, 0.12), air = Vector3(0.38, 0.41, 0.40), glow = Vector3.ZERO, top = Vector3(0.34, 0.37, 0.38), far = 120.0}}
var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var out := ""
var mats: Array[ShaderMaterial] = []
var trees := {}
var sky := ShaderMaterial.new()
var clock := 3.0
var grove: Grove


func _mat(shader: String, pictures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	for k: String in pictures:
		m.set_shader_parameter(k, load(pictures[k]) if pictures[k] is String else pictures[k])
	mats.append(m)
	return m


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	Grove.globals()
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	out = a[0]
	add_child(view)
	view.view.add_child(world)
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 900.0
	cam.make_current()
	view.use_camera(cam)
	view.view.positional_shadow_atlas_size = 0
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_split_1 = 0.07
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_SKY
	env.environment.sky = Sky.new()
	sky.shader = load("res://great/trees/tests/sky.gdshader")
	env.environment.sky.sky_material = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	world.add_child(env)
	var bark := Grove.bark()
	var green := Grove.leaves(true)
	var shade := Grove.leaves(false)
	mats.append_array([bark, green, shade])
	for k: String in Grove.KINDS:
		if ResourceLoader.exists(DIR + k + ".glb"):
			var all: Node = (load(DIR + k + ".glb") as PackedScene).instantiate()
			var n := Node3D.new()
			for part: Array in [["wood_0", bark, 1], ["leaves_0", green, 0], ["leaves_1", shade, 3]]:
				var q: MeshInstance3D = all.find_child(part[0], true, false)
				if q:
					var o := MeshInstance3D.new()
					o.mesh = q.mesh
					o.material_override = part[1]
					o.cast_shadow = part[2]
					o.extra_cull_margin = 2.0
					n.add_child(o)
			all.free()
			n.visible = k == "beech_0"
			world.add_child(n)
			trees[k] = n
	trees.new = trees.beech_0
	if ResourceLoader.exists("res://assets/lands/meadow/kinds.glb"):
		_tree("old", "res://assets/lands/meadow/kinds.glb", ["beech_0"], ["beech_l0"], _mat("res://great/trees/tests/old_bark.gdshader", {tiles = "res://great/trees/tests/old_bark.png"}),
			_mat("res://great/trees/leaves.gdshader", {leaves = "res://assets/lands/meadow/plants.png", tint = Color(0.88, 0.93, 0.98)}))
		trees.old.visible = false
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(400, 400)
	p.subdivide_width = 399
	p.subdivide_depth = 399
	g.mesh = p
	g.material_override = _mat("res://great/trees/tests/floor.gdshader", {litter = "res://great/trees/tests/litter.jpg", earth = "res://great/trees/tests/earth.jpg", moss = DIR + "moss.png"})
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(g)
	_hour("day")
	await get_tree().process_frame
	for c in " ".join(a.slice(1)).split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.size():
			await _act(w)
	get_tree().quit()


func _tree(name_: String, file: String, wood: Array, leaves: Array, m1: ShaderMaterial, m2: ShaderMaterial) -> void:
	var all: Node = (load(file) as PackedScene).instantiate()
	var n := Node3D.new()
	for i in 2:
		for part: String in [wood, leaves][i]:
			var s: MeshInstance3D = all.find_child(part, true, false)
			var q := MeshInstance3D.new()
			q.mesh = s.mesh
			q.material_override = [m1, m2][i]
			q.extra_cull_margin = 2.0
			n.add_child(q)
	all.free()
	world.add_child(n)
	trees[name_] = n


var hour := "day"
var first := ["", 0.0]
var extra := []


func _hour(w: String) -> void:
	hour = w
	var h: Dictionary = HOURS[w]
	var to: Vector3 = h.sun.normalized()
	sun.basis = Basis.looking_at(-to)
	sun.light_color = h.light
	sun.light_energy = h.power
	sun.visible = h.power > 0.0
	for m: ShaderMaterial in mats + [sky]:
		for k in [["sky_up", h.up], ["sky_down", h.down], ["through_leaves", h.deep], ["air", h.air], ["air_glow", h.glow], ["sun_to", to], ["far", h.far], ["top", h.top], ["sun_in", Vector3(h.light.r, h.light.g, h.light.b) * h.power]]:
			m.set_shader_parameter(k[0], k[1])


func _all(k: String, v: Variant) -> void:
	for m in mats:
		m.set_shader_parameter(k, v)


func _grove(list: Array, steps := []) -> void:
	for k: String in trees:
		trees[k].visible = false
	if grove:
		for m in grove.paints:
			mats.erase(m)
		grove.free()
	grove = Grove.new()
	if steps.size():
		grove.steps = steps
	world.add_child(grove)
	grove.plant(list)
	mats.append_array(grove.paints)
	_hour(hour)


## the far pictures: PICTURED from four sides, and from 0, 25 and 50 degrees up
## only: no more than these, the others stay as they are on the sheet
func _bake(only: PackedStringArray) -> void:
	const DOTS := 128                                        # one is 25 cm of a grown tree; where pictures begin, a dot of the screen is 35 cm
	var cells := Vector2i(16, 18)
	var forms := []
	var size := Vector2i(cells.x, cells.y) * DOTS
	var sheets := [Image.create(size.x, size.y, false, Image.FORMAT_RGBA8), Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)]
	if only.size():
		forms = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pictures.json"))
		for way in 2:
			var old := Image.load_from_file(ProjectSettings.globalize_path(DIR + ["pictures.png", "pictures_way.png"][way]))
			old.convert(Image.FORMAT_RGBA8)
			assert(old.get_size() == size)
			sheets[way] = old
	forms.resize(Grove.PICTURED.size())
	var sv := SubViewport.new()
	sv.size = Vector2i(DOTS, DOTS) * 2
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.far = 300.0
	sv.add_child(eye)
	for k in Grove.PICTURED.size():
		if only.size() and not Grove.PICTURED[k] in only:
			continue
		var all: Node = (load(DIR + Grove.PICTURED[k] + ".glb") as PackedScene).instantiate()
		var n := Node3D.new()
		sv.add_child(n)
		var high := 0.0
		var wide := 0.0
		var paints := []
		for part: String in ["wood_0", "leaves_0"]:
			var q: MeshInstance3D = all.find_child(part, true, false)
			if q == null:
				continue
			var o := MeshInstance3D.new()
			o.mesh = q.mesh
			var m := ShaderMaterial.new()
			m.shader = load("res://great/trees/shot.gdshader")
			m.set_shader_parameter("leaf", part == "leaves_0")
			m.set_shader_parameter("tint", Vector3(0.62, 0.66, 0.78))
			var kind: String = Grove.PICTURED[k].get_slice("_", 0)
			var worn: Array = Grove.SKINS.get(kind, [kind, Color.WHITE])      # some wear another kind's bark
			m.set_shader_parameter("picture", load(DIR + (kind + "_leaves.png" if part == "leaves_0" else worn[0] + "_bark.png")))
			if part != "leaves_0":
				m.set_shader_parameter("worn", worn[1])
			o.material_override = m
			paints.append(m)
			n.add_child(o)
			var b := q.mesh.get_aabb()
			high = maxf(high, b.end.y)
			wide = maxf(wide, maxf(maxf(absf(b.position.x), b.end.x), maxf(absf(b.position.z), b.end.z)) * 2.0)
		all.free()
		var form := [maxf(high * 1.03, wide * 1.15), high * 0.5]
		forms[k] = form
		eye.size = form[0]
		for side in 4:
			for row in 3:
				eye.basis = Basis(Vector3.UP, side * PI / 2.0) * Basis(Vector3.RIGHT, -deg_to_rad(row * 25.0))
				eye.position = Vector3(0, form[1], 0) + eye.basis.z * 120.0
				for way in 2:
					for m: ShaderMaterial in paints:
						m.set_shader_parameter("way", way)
					for i in 2:
						RenderingServer.force_draw(true, 0.03)
						await get_tree().process_frame
					var img := sv.get_texture().get_image()
					img.convert(Image.FORMAT_RGBA8)
					img.resize(DOTS, DOTS, Image.INTERPOLATE_BILINEAR if way == 0 else Image.INTERPOLATE_NEAREST)
					var number := k * 4 + side
					sheets[way].blit_rect(img, Rect2i(0, 0, DOTS, DOTS), Vector2i(number % cells.x, number / cells.x * 3 + row) * DOTS)
		n.free()
	sv.queue_free()
	for way in 2:
		sheets[way].fix_alpha_edges()
		sheets[way].save_png(DIR + ["pictures.png", "pictures_way.png"][way])
	var f := FileAccess.open(DIR + "pictures.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(forms))
	print("shot pictures ", forms)


func _draw_one() -> void:
	if grove:
		var to := -cam.global_basis.z
		grove.look(cam.position, to, atan(tan(deg_to_rad(cam.fov * 0.5)) * 16.0 / 9.0), sun.global_basis.z)
	_all("clock", clock)
	_all("parts", float(PixelView.parts))
	_all("rim", Vector2(0.28, 0.72) if PixelView.parts > 1 else Vector2(0.35, 0.49))
	RenderingServer.force_draw(true, 1.0 / 30.0)
	await get_tree().process_frame


func _act(w: PackedStringArray) -> void:
	match w[0]:
		"hour": _hour(w[1])
		"tree":
			for k: String in trees:
				trees[k].visible = w[1] in [k, "both"]
				trees[k].position.x = 24.0 if w[1] == "both" and k == "old" else 0.0
		"cam":
			cam.position = Vector3(float(w[1]), float(w[2]), float(w[3]))
			var to := Vector3(float(w[4]), float(w[5]), float(w[6]))
			cam.look_at(to, Vector3.UP if absf((to - cam.position).normalized().y) < 0.99 else Vector3.FORWARD)
			cam.fov = float(w[7])
		"wood":                                                # the same tree many times round the first one, to see it where it belongs
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var at: Array[Vector2] = [Vector2.ZERO]
			var mixed := w.size() > 4
			var oaks := "oak" in w
			var all := "all" in w
			var list := [[Transform3D(), first[0] if first[0] else "oak_0" if oaks else "beech_0"]]
			for e: Array in extra:
				list.append(e)
				var along: Vector3 = e[0].basis.x * (7.0 if "fallen" in e[1] else 1.5)
				for s: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					at.append(Vector2(e[0].origin.x + along.x * s, e[0].origin.z + along.z * s))
			var apart := float(w[2]) if w.size() > 2 else 9.0
			var wide := float(w[3]) if w.size() > 3 else 95.0
			for i in 6000:
				var q := Vector2(rng.randf_range(-wide, wide), rng.randf_range(-wide, wide))
				var ok := absf(q.x * 0.87 - q.y * 0.49) > (3.0 if q.y > 0.0 and q.x > 0.0 else 0.0)
				for i_ in at.size():
					ok = ok and at[i_].distance_to(q) > (maxf(apart, first[1]) if i_ == 0 else 2.6 if i_ <= extra.size() * 5 else apart)
				if ok and at.size() < int(w[1]) + extra.size() * 5:
					at.append(q)
					var k := "oak_%d" % (at.size() / 3 % 3) if oaks and at.size() % 3 == 0 else "beech_%d" % (at.size() % 3)
					var big := rng.randf_range(0.82, 1.08)
					if mixed:
						var z := rng.randf()
						k = ("oak_old" if all and at.size() % 2 else "beech_old") if z > 0.93 else ("oak_dead" if all and at.size() % 2 else "beech_dead") if z > 0.90 else ("oak_young" if oaks and at.size() % 4 == 0 else "beech_young") if z > 0.74 else k
					list.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * big), Vector3(q.x, -0.1, q.y)), k])
			if mixed:
				for i in at.size() * 2:                         # the young ones between them
					var q := Vector2(rng.randf_range(-wide, wide), rng.randf_range(-wide, wide))
					list.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(q.x, 0.0, q.y)), "beech_sapling" if i % 4 else "beech_pole"])
			if all:
				const LOW := ["hazel_0", "hazel_1", "beech_bush", "oak_small", "beech_bush", "hazel_0", "oak_stump_old", "beech_stump_old", "beech_stump_torn", "oak_fallen", "beech_fallen", "oak_limb", "oak_stump_old", "beech_stump_old", "oak_limb"]
				for i in int(at.size() * 0.6):
					for o in 40:
						var q := Vector2(rng.randf_range(-wide, wide), rng.randf_range(-wide, wide))
						if at.all(func(a: Vector2) -> bool: return a.distance_to(q) > (2.0 if i % 15 < 9 else 3.5)) and q.distance_to(Vector2(5, 7)) > 4.0:
							list.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(q.x, -0.03, q.y)), LOW[i % 15]])
							break
			_grove(list)
		"row":                                                 # row APART NAMES...: beside each other
			var list := []
			for i in range(2, w.size()):
				list.append([Transform3D(Basis(), Vector3((i - 1 - w.size() * 0.5) * float(w[1]), 0, 0)), w[i]])
			_grove(list)
		"steps":                                               # steps FINE PLAIN FAR: metres
			for i in 3:
				grove.steps[i] = [float(w[i + 1]) * 0.8, float(w[i + 1])]
			var l := grove._trees.map(func(t: Array) -> Array: return [t[0], t[1]])
			_grove(l, grove.steps)
		"first": first = [w[1], float(w[2])]
		"with": extra.append([Transform3D(Basis(Vector3.UP, deg_to_rad(float(w[4]))), Vector3(float(w[2]), float(w[5]) if w.size() > 5 else -0.03, float(w[3]))), w[1]])
		"bent": RenderingServer.global_shader_parameter_set("world_bent", float(w[1]) * PI / 300000.0)
		"bake": await _bake(w.slice(1))
		"ride":                                                # ride DX DZ SECONDS NAME: the camera goes so far
			DirAccess.make_dir_recursive_absolute(out.path_join(w[4]))
			var from := cam.position
			var all := int(float(w[3]) * 30.0)
			for i in all:
				clock += 1.0 / 30.0 if w.size() < 6 else 0.0
				cam.position = from + Vector3(float(w[1]), 0, float(w[2])) * i / all
				await _draw_one()
				get_window().get_texture().get_image().save_png(out.path_join("%s/%04d.png" % [w[4], i]))
		"wind": _all("wind", Vector3(0.77, -0.64, float(w[1])))
		"autumn": _all("turning", float(w[1]))
		"full": _all("full", float(w[1]))
		"set": _all(w[1], float(w[2]))
		"plain":                                               # big and smooth, without ink
			view.ink.visible = w[1] == "0"
			view.view.size = Vector2i(1280, 720) if w[1] == "1" else view.view.size
		"look": view.choose(int(w[1]), false)
		"cost":
			for i in 3:
				await _draw_one()
			var v := view.view.get_viewport_rid()
			for t in 2:
				print("cost ", ["seen ", "shade "][t], RenderingServer.viewport_get_render_info(v, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), " triangles, ", RenderingServer.viewport_get_render_info(v, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " draws")
			if grove:
				print("cost ", grove.counted, " triangles of trees ", grove.triangles)
		"shot":
			for i in 3:
				await _draw_one()
			get_window().get_texture().get_image().save_png(out.path_join(w[1] + ".png"))
			print("shot ", w[1])
		"film":
			DirAccess.make_dir_recursive_absolute(out.path_join(w[2]))
			for i in int(float(w[1]) * 30.0):
				clock += 1.0 / 30.0
				await _draw_one()
				get_window().get_texture().get_image().save_png(out.path_join("%s/%04d.png" % [w[2], i]))
