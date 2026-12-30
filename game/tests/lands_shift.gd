extends Node
## Does a land look the same wherever it lies on a big map? The same views at (0, 0, 0) and moved away: how many dots differ.
##   godot res://tests/lands_shift.tscn -- LAND OUT_DIR X Y Z [HOW_MANY_VIEWS]

var view := PixelView.new()
var world := Node3D.new()
var cam := Camera3D.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var a := OS.get_cmdline_user_args()
	add_child(view)
	view.view.add_child(world)
	world.add_child(cam)
	cam.near = 0.05
	cam.far = 5000.0
	cam.fov = 64.0
	cam.make_current()
	view.use_camera(cam)
	Engine.time_scale = 0.0
	var many := int(a[5]) if a.size() > 5 else 4
	var first := await _views(a[0], Vector3.ZERO, many)
	var at := Vector3(float(a[2]), float(a[3]), float(a[4]))
	var then := await _views(a[0], at, many) if at else []
	for i in first.size():
		first[i].save_png(a[1].path_join("%s_%d_a.png" % [a[0], i]))
		if at:
			then[i].save_png(a[1].path_join("%s_%d_b.png" % [a[0], i]))
			var d := 0
			var most := 0
			var x: PackedByteArray = first[i].get_data()
			var y: PackedByteArray = then[i].get_data()
			var step := x.size() / (first[i].get_width() * first[i].get_height())
			for k in range(0, x.size(), step):
				var e := maxi(absi(x[k] - y[k]), maxi(absi(x[k + 1] - y[k + 1]), absi(x[k + 2] - y[k + 2])))
				if e > 4:
					d += 1
				most = maxi(most, e)
			print("SHIFT %s %d: %d of %d dots differ, most %d" % [a[0], i, d, x.size() / step, most])
	get_tree().quit()


func _views(which: String, at: Vector3, many: int) -> Array[Image]:
	seed(5)
	var land := Land.new(which)
	if at:
		land.place = at
	land.ink = view.ink.material_override
	world.add_child(land)
	land.show_hour(15.0)
	var c := Curve3D.new()
	for p in land.line:
		c.add_point(p)
	var out: Array[Image] = []
	for i in many:
		var on := (i + 0.5) / many * c.get_baked_length()
		var p := c.sample_baked(on).clamp(Vector3(-240, -999, -240), Vector3(240, 999, 240))
		var way := (c.sample_baked(on + 10.0) - c.sample_baked(on)) * Vector3(1, 0, 1)
		p.y = land.floor_at(p.x, p.z) + 1.65
		cam.look_at_from_position(p + at, p + at + way.normalized() * 20.0 + Vector3(0, 1.5, 0))
		for k in 3:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for k in 3:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		out.append(get_viewport().get_texture().get_image())
	world.remove_child(land)
	land.queue_free()
	await get_tree().process_frame
	return out
