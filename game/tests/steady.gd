extends "res://tests/film_wade.gd"
## How steady is the picture? Stands somewhere and keeps the small picture (before the grain) of every frame, for tests/steady.py to compare.
##   godot --rendering-method gl_compatibility --fixed-fps 60 --resolution 1720x720 res://tests/steady.tscn -- OUT_DIR LOOK "name hour x z to_x to_z pitch MODE [n]" ...
## MODE  still: nothing moves but the world. creep: the head turns a quarter of a dot of the 360 lines each frame. step: walks on a centimetre each frame

var _at := Transform3D()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	var a := OS.get_cmdline_user_args()
	main.view.choose(int(a[1]), false)
	if OS.has_environment("LINES"):
		var h := int(OS.get_environment("LINES"))
		main.view.view.size = Vector2i(roundi(h * 860.0 / 360.0), h)
	if OS.has_environment("REACH"):
		Fineness.reach = float(OS.get_environment("REACH"))
	if OS.has_environment("MSAA"):
		main.view.view.msaa_3d = int(OS.get_environment("MSAA")) as Viewport.MSAA
	for pair in OS.get_environment("SWAP").split(",", false):                # tries another shader: SWAP=res://village/carpet.gdshader=/tmp/other.gdshader
		(load(pair.get_slice("=", 0)) as Shader).code = FileAccess.get_file_as_string(pair.get_slice("=", 1))
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(30)
	for s: String in a.slice(2):
		await one(a[0], s.split(" ", false))
	get_tree().quit()


func one(dir: String, w: PackedStringArray) -> void:
	hour(float(w[1]))
	await put(float(w[2]), float(w[3]), Vector2(float(w[4]), float(w[5])), float(w[6]))
	await frames(30)
	var view := main.view.view
	var n := int(w[8]) if w.size() > 8 else 16
	var bytes := PackedByteArray()
	var dot := deg_to_rad(c.camera.fov) / 360.0
	var on := -c.facing().z
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	var was := c.camera.global_transform
	var most := 0.0
	for i in n:
		if w[7] == "creep":
			c.yaw += dot * 0.25
		elif w[7] == "step":
			c.place += Vector2(on.x, on.z) * 0.01
		await RenderingServer.frame_post_draw
		var now := c.camera.global_transform
		most = maxf(most, now.origin.distance_to(was.origin) + now.basis.z.distance_to(was.basis.z))
		was = now
		var im := view.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		bytes.append_array(im.get_data())
		if i == 0:
			im.save_png(dir.path_join(w[0] + "_%d.png" % main.view.look))
	RenderingServer.render_loop_enabled = false
	var out := FileAccess.open(dir.path_join("%s_%d_%s_%d_%d_%d.raw" % [w[0], main.view.look, w[7], view.size.x, view.size.y, n]), FileAccess.WRITE)
	out.store_buffer(bytes)
	print("KEPT %s, the eye moved %.6f at most, %d draws, %d triangles" % [w[0], most, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
