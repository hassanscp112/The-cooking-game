extends Node
## Makes one picture of the hands in several poses. Run: godot res://tests/preview.tscn -- out.png

func _ready() -> void:
	var pv := PixelView.new()
	add_child(pv)
	var w := Node3D.new()
	pv.view.add_child(w)
	var cam := Camera3D.new()
	cam.fov = 38
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.62, 0.62), Vector3(0, 0, -0.07))
	pv.use_camera(cam)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("8f7a55")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("a9b4c8")
	e.environment.ambient_light_energy = 0.5
	w.add_child(e)
	var l := DirectionalLight3D.new()
	l.light_color = Color("ffe2b8")
	l.light_energy = 1.5
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 3.0
	l.look_at_from_position(Vector3(-0.5, 1.2, 0.5), Vector3.ZERO)
	w.add_child(l)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(4, 4)
	fl.position.y = -0.06
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("b98f5a")
	fl.material_override = fm
	w.add_child(fl)
	var i := 0
	for s in [["right", 1.0], ["left", -1.0]]:
		for k in 4:
			var h: Node3D = load("res://assets/hands/hand_%s.glb" % s[0]).instantiate()
			w.add_child(h)
			var m := Paint.mat("res://assets/hands/hand.png").duplicate()
			m.set_shader_parameter("band", [Color("c8942a"), Color("a3301f"), Color("2f6f86"), Color("5f7a34")][k])
			Paint.dress(h, m)
			h.position = Vector3(-0.34 + 0.225 * k, 0, -0.08 if i < 4 else 0.62)
			h.scale = Vector3.ONE * 0.82
			var f := Fingers.new(s[1])
			f.attach(h.find_children("*", "Skeleton3D", true, false)[0])
			match k:
				0: f.pose(0.1, 0.05, 0.05, 0.08, 0.12, 0.05)
				1: f.pose(0.35, 0.28, 0.32, 0.38, 0.45)
				2: f.pose(0.9, 0.95, 1.0, 1.0, 1.0)
				3:
					h.rotation = Vector3(0, 0, PI)
					f.pose(0.3, 0.15, 0.2, 0.25, 0.3, 0.03)
			f.update(10)
			i += 1
	for n in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
