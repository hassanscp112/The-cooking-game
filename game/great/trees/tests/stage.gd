extends Node
## One tree of the great world on a round of forest floor, in the game's own small picture.
##   godot res://great/trees/tests/stage.tscn -- OUT_DIR "hour day; tree new; cam X Y Z TX TY TZ FOV; shot NAME; ..."
## hour: day (a clear morning in September, 10:30), evening (17:20), dull. tree: new, new1, new2 (the three beeches), old (today's beech of the test map), both (the old one 24 m to the east).
## wood MANY APART REACH: a wood round the first tree, out of all three beeches in turn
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


func _mat(shader: String, pictures := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(shader)
	for k: String in pictures:
		m.set_shader_parameter(k, load(pictures[k]) if pictures[k] is String else pictures[k])
	mats.append(m)
	return m


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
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
	var bark := _mat("res://great/trees/wood.gdshader", {skin = DIR + "beech_bark.png", skin_way = DIR + "beech_bark_way.png", moss = DIR + "moss.png"})
	var green := _mat("res://great/trees/leaves.gdshader", {leaves = DIR + "beech_leaves.png"})
	for i in 3:
		_tree(["new", "new1", "new2"][i], DIR + "beech_%d.glb" % i, ["wood_fine"], ["leaves_fine"], bark, green)
		trees[["new", "new1", "new2"][i]].visible = i == 0
	if ResourceLoader.exists("res://assets/lands/meadow/kinds.glb"):
		_tree("old", "res://assets/lands/meadow/kinds.glb", ["beech_0"], ["beech_l0"], _mat("res://great/trees/tests/old_bark.gdshader", {tiles = "res://great/trees/tests/old_bark.png"}),
			_mat("res://great/trees/leaves.gdshader", {leaves = "res://assets/lands/meadow/plants.png", tint = Color(0.88, 0.93, 0.98), dots = 512.0}))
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


func _hour(w: String) -> void:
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


func _draw_one() -> void:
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
			var apart := float(w[2]) if w.size() > 2 else 9.0
			var wide := float(w[3]) if w.size() > 3 else 95.0
			for i in 6000:
				var q := Vector2(rng.randf_range(-wide, wide), rng.randf_range(-wide, wide))
				var ok := absf(q.x * 0.87 - q.y * 0.49) > (3.0 if q.y > 0.0 and q.x > 0.0 else 0.0)
				for o in at:
					ok = ok and o.distance_to(q) > apart
				if ok and at.size() < int(w[1]):
					at.append(q)
					var t: Node3D = trees[["new", "new1", "new2"][at.size() % 3]].duplicate()
					t.visible = true
					t.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.72, 1.06))
					t.position = Vector3(q.x, -0.1, q.y)
					world.add_child(t)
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
