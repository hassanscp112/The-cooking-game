extends Node3D
## One cat alone, close up: OUT.png "clip second face; clip second face; ..." [distance] [how far above, metres] [body] [fur] [how high the middle]. Four sides beside each other, or six with the word round at the end
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var k := Kitten.new(a[4] if a.size() > 4 else "kitten", a[5] if a.size() > 5 else "kitten")
	var mid := float(a[6]) if a.size() > 6 else 0.09
	add_child(k)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.30, 0.25, 0.21)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.environment.ambient_light_energy = 0.55
	add_child(e)
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	(floor_.mesh as PlaneMesh).size = Vector2(3, 3)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.42, 0.33, 0.25)
	floor_.material_override = fm
	add_child(floor_)
	var cam := Camera3D.new()
	cam.near = 0.02
	add_child(cam)
	var l := DirectionalLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.82)
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 3.0
	add_child(l)
	var far := float(a[2]) if a.size() > 2 else 0.62
	var up := float(a[3]) if a.size() > 3 else 0.22
	cam.fov = 28
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(440, 400)
	var poses := a[1].split(";")
	var sides := [20.0, 90.0, 180.0, 290.0] if not "round" in a else [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]
	var sheet := Image.create(440 * sides.size(), 400 * poses.size(), false, Image.FORMAT_RGB8)
	k.set_process(false)                                      # it stays as it is told
	for j in poses.size():
		var w := poses[j].strip_edges().split(" ")
		k.player.stop()
		k.player.play(w[0], 0.0)
		k.player.seek(float(w[1]), true)
		k.player.pause()
		k.face.say(w[2])
		k.face._blink = 100.0
		for i in sides.size():
			var y := deg_to_rad(sides[i])
			cam.look_at_from_position(Vector3(sin(y) * far, mid + up, -cos(y) * far), Vector3(0, mid, 0))
			l.look_at_from_position(Vector3(sin(y - 0.7), 1.3, -cos(y - 0.7)), Vector3.ZERO)
			for n in 3:
				await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, 440, 400), Vector2i(i * 440, j * 400))
	sheet.save_png(a[0])
	get_tree().quit()
