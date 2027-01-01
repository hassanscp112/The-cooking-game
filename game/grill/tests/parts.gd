extends Node3D
## The iron of the grill by itself, to judge its shape: xvfb-run ... res://grill/tests/parts.tscn -- OUT.png [Part x y z dist]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var own := SubViewport.new()
	own.size = Vector2i(1600, 1000)
	own.own_world_3d = true
	own.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(own)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.18, 0.16)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.62, 0.55)
	env.ambient_light_energy = 0.7
	var cam := Camera3D.new()
	cam.environment = env
	cam.fov = 40
	own.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	own.add_child(sun)
	sun.look_at_from_position(Vector3(-1.0, 2.2, -1.6), Vector3.ZERO)
	var put := func(part: String, at: Transform3D) -> void:
		var n := Paint.part("res://grill/grill.glb", part)
		n.material_override = Grill.stuff()
		own.add_child(n)
		n.transform = at
	put.call("Stand", Transform3D())
	put.call("Grate", Transform3D(Basis(), Vector3(0, 0.800, 0)))
	put.call("Turner", Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.60, 0.795, 0.02)))
	put.call("Board", Transform3D(Basis(Vector3.UP, 2.4), Vector3(-0.75, 0.79, -0.05)))
	put.call("Board", Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -1.1), Vector3(0.9, 0.5, -0.3)))
	put.call("Rub_Bowl", Transform3D(Basis(), Vector3(-0.42, 0.79, -0.10)))
	put.call("Rub_Heap", Transform3D(Basis(), Vector3(-0.42, 0.79, -0.10)))
	(own.get_child(-1) as MeshInstance3D).material_override = Grill.powder(Color(0.42, 0.135, 0.050))
	var from := Vector3(float(a[1]), float(a[2]), float(a[3])) if a.size() > 3 else Vector3(-0.5, 1.7, -1.9)
	var to := Vector3(float(a[4]), float(a[5]), float(a[6])) if a.size() > 6 else Vector3(-0.15, 0.55, 0)
	cam.look_at_from_position(from, to)
	cam.make_current()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	own.get_texture().get_image().save_png(a[0])
	get_tree().quit()
