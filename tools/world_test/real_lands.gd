extends Node
## The real test map, drawn as if the world were round. Lies as tests/planet.gd in a copy of game/ that bend_lands.py has been over.
##   godot res://tests/planet.tscn -- OUT "round 300; hour 9; at desert 0 860 0; shot a; ..."
## round KM: how far it is round the world, 0: flat.  at LAND X Z TURN [PITCH] [HIGH], HIGH over the ground.  fly SECONDS LAND X Z TURN PITCH HIGH: from here to there (--write-movie).
## all 1: nothing is left out of the picture, to find what is missing by mistake.  hours SECONDS FROM TO.

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()
var realm := Realm.new("world")
var to := ""
var r := 0.0                                                 # the planet's radius in metres


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().node_added.connect(func(n: Node) -> void:       # things are drawn lower than they lie, so they are looked for there, too
		if n is GeometryInstance3D and n != view.ink:
			n.extra_cull_margin = maxf(n.extra_cull_margin, 200.0))      # the sky has more, and without it it is left out from some places
	var a := OS.get_cmdline_user_args()
	to = a[0]
	add_child(view)
	view.view.add_child(world)
	realm.ink = view.ink.material_override
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 12000.0
	cam.fov = 64.0
	cam.make_current()
	view.use_camera(cam)
	world.add_child(realm)
	for c in " ".join(a.slice(1)).split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.size():
			await act(w)
	get_tree().quit()


func _process(_dt: float) -> void:
	RenderingServer.global_shader_parameter_set("world_dips", acos(r / (r + maxf(cam.global_position.y + 1.0, 0.0))) if r > 0.0 else 0.0)


func _place(w: PackedStringArray, i: int) -> Transform3D:
	var o: Vector3 = realm.each[w[i]].at
	var p := Vector3(o.x + float(w[i + 1]), 0, o.z + float(w[i + 2]))
	if get_tree().get_frame() < 3 or Vector2(cam.global_position.x - p.x, cam.global_position.z - p.z).length() > 900.0:
		realm.arrive(p)
	p.y = realm.floor_at(p.x, p.z) + (float(w[i + 5]) if w.size() > i + 5 else 1.65)
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(float(w[i + 4])) if w.size() > i + 4 else 0.0, -deg_to_rad(float(w[i + 3])), 0.0)), p)


func act(w: PackedStringArray) -> void:
	match w[0]:
		"round":
			r = float(w[1]) * 1000.0 / TAU
			Throng.bent = 0.5 / r if r > 0.0 else 0.0
			RenderingServer.global_shader_parameter_set("world_bent", Throng.bent)
			realm._seen = Vector3.INF
		"hour":
			realm.show_hour(float(w[1]))
		"fov":
			cam.fov = float(w[1])
		"all":
			Throng.whole = w[1] == "1"
		"at":
			cam.global_transform = _place(w, 1)
		"shot":
			for k in 4:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			for k in 3:
				await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			get_viewport().get_texture().get_image().save_png(to.path_join(w[1] + ".png"))
			var v := view.view.get_viewport_rid()
			print("SHOT %s at %s: %d draws, %d triangles" % [w[1], cam.global_position.round(), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		"pops":                                              # pops METRES N NAME: the camera stays, what the lands are sorted and fetched for goes on N times by METRES; see pops.py
			DirAccess.make_dir_recursive_absolute(to.path_join(w[3]))
			Throng.whole = true                                 # the picture's edge has nothing to do with it
			for i in int(w[2]) + 1:
				LandEye.ahead = -Vector3(cam.global_basis.z.x, 0, cam.global_basis.z.z).normalized() * float(w[1]) * i
				for k in 40:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for k in 2:
					await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				view.view.get_texture().get_image().save_png(to.path_join("%s/%03d.png" % [w[3], i]))
				if i == int(w[2]) / 2:
					get_viewport().get_texture().get_image().save_png(to.path_join("%s.png" % w[3]))
			LandEye.ahead = Vector3.ZERO
			Throng.whole = false
		"fly":
			RenderingServer.render_loop_enabled = true
			var from := cam.global_transform
			var till := _place(w, 2)
			var many := int(float(w[1]) * 30.0)
			for i in many:
				cam.global_transform = from.interpolate_with(till, smoothstep(0.0, 1.0, float(i) / many))
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
