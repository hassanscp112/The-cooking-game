extends Node
## The fist on its own, round sticks of several thicknesses and slants, seen from four sides.
##   godot res://tests/fist.tscn -- out.png [left] [thickness ...]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var side := -1.0 if "left" in a else 1.0
	var pv := PixelView.new()
	add_child(pv)
	var w := Node3D.new()
	pv.view.add_child(w)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.0
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3, 0), Vector3.ZERO, Vector3.FORWARD)
	pv.use_camera(cam)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("6f6a60")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("b9c0cc")
	e.environment.ambient_light_energy = 0.9
	w.add_child(e)
	var l := DirectionalLight3D.new()
	l.light_color = Color("ffe2b8")
	l.light_energy = 1.3
	l.look_at_from_position(Vector3(-0.8, 1.6, -0.6), Vector3.ZERO)
	w.add_child(l)
	var thick: Array = Array(a.slice(1)).filter(func(x: String) -> bool: return x != "left").map(func(x: String) -> float: return float(x))
	if thick.is_empty():
		thick = [0.008, 0.0125, 0.02, 0.0285]
	var views := [Basis(), Basis(Vector3.BACK, -PI / 2 * side), Basis(Vector3.BACK, PI), Basis(Vector3.BACK, PI / 2 * side)]      # back, thumb side, palm, little finger's side
	var slants := [0.0, 0.33]
	for i in thick.size():
		for s in 2:
			for v in 4:
				var h: Node3D = load("res://assets/hands/hand_%s.glb" % ("right" if side > 0 else "left")).instantiate()
				w.add_child(h)
				var m: ShaderMaterial = Paint.mat("res://assets/hands/hand.png").duplicate()
				m.set_shader_parameter("band", Color("c8942a"))
				Paint.dress(h, m)
				var f := Fingers.new(side)
				f.attach(h.find_children("*", "Skeleton3D", true, false)[0])
				f.fist(thick[i], slants[s])
				f.update(10)
				var at := Vector3(-0.80 + 0.229 * (v + 4 * s), 0.16 * i - 0.3, -0.38 + 0.245 * i)
				h.transform = Transform3D(views[v], at)
				var c := MeshInstance3D.new()
				c.mesh = CylinderMesh.new()
				c.mesh.top_radius = thick[i]
				c.mesh.bottom_radius = thick[i]
				c.mesh.height = 0.19
				var p := StandardMaterial3D.new()
				p.albedo_color = Color("8a5a2c")
				c.material_override = p
				h.add_child(c)
				var u := Vector3(-side * cos(slants[s]), 0, -sin(slants[s]))
				c.transform = Transform3D(Basis(Quaternion(Vector3.UP, u)), Fingers.hollow(thick[i]) + u * 0.02)
	for n in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0])
	get_tree().quit()
