class_name HandShots
extends RefCounted
## Pictures of a thing in the hand: as the cook sees it, from both sides and from the front, each as large as a finger can point at.
## Used by hands_sheet.gd (every tool there is) and by `hands NAME` in play.gd (one moment of a motion).

const SIZE := Vector2i(480, 360)
## degrees round you and up, metres
const FROM := {left = Vector3(-78, 12, 0.62), right = Vector3(72, 14, 0.62), front = Vector3(168, 8, 0.62)}


static func take(main: Main, file: String, ways := ["eyes", "left", "right"], n := 0) -> void:
	var c := main.kitchen.my_cook()
	var strip := Image.create(SIZE.x * ways.size(), SIZE.y, false, Image.FORMAT_RGB8)
	var ran := main.is_processing()
	main.hud.visible = false
	for i in ways.size():
		var cam := c.camera
		if ways[i] != "eyes":
			cam = main.title_cam
			var way: Vector3 = FROM[ways[i]]
			var h := c.hands[n]
			var at: Vector3 = h.shown * Vector3(0, -0.02, -0.01)
			var dir := c.facing() * Basis(Vector3.UP, deg_to_rad(way.x)) * Basis(Vector3.RIGHT, -deg_to_rad(way.y)) * Vector3.BACK
			main.set_process(false)
			cam.fov = 40
			cam.near = 0.05
			cam.look_at_from_position(at + dir * way.z, at)
			cam.reset_physics_interpolation()
		cam.make_current()
		main.view.use_camera(cam)
		RenderingServer.render_loop_enabled = true
		for k in 2:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var all := main.get_viewport().get_texture().get_image()
		all.convert(Image.FORMAT_RGB8)
		var mid := Vector2(all.get_size()) * 0.5
		if ways[i] == "eyes":                                    # round the hand, but never past the edge of the picture
			var p := cam.unproject_position(c.hands[n].shown.origin) / Vector2(main.view.view.size) * Vector2(all.get_size())
			mid = (p * 0.7 + mid * 0.3).clamp(Vector2(SIZE) * 0.75, Vector2(all.get_size()) - Vector2(SIZE) * 0.75)
			var cut := all.get_region(Rect2i(Vector2i(mid) - SIZE * 3 / 4, SIZE * 3 / 2))
			cut.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(cut, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x * i, 0))
		else:
			var cut := all.get_region(Rect2i(Vector2i(mid) - Vector2i(480, 360), Vector2i(960, 720)))
			cut.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(cut, Rect2i(Vector2i.ZERO, SIZE), Vector2i(SIZE.x * i, 0))
	c.camera.make_current()
	main.view.use_camera(c.camera)
	main.set_process(ran)
	strip.save_png(file)


## how deep an arm is in a table at its worst place, metres; 0: nowhere
static func sunk(h: Hand, kitchen: Kitchen) -> float:
	var sk: Skeleton3D = h._sk
	var wrist: Vector3 = h.shown * Vector3(0, 0, 0.054)
	var elbow: Vector3 = sk.global_transform * sk.get_bone_global_pose(h._elbow).origin
	var worst := 0.0
	var c := h.cook
	for i in 24:
		var t := i / 12.0
		var p := wrist.lerp(elbow, t) if t < 1.0 else elbow.lerp(c.shoulder(h.side), (t - 1.0) * 0.8)
		var table := kitchen.table_at(Vector2(p.x, p.z))
		if table.gap(Vector2(p.x, p.z)) < 0.0 and p.y > table.top - 0.5:
			worst = maxf(worst, table.top + 0.040 - p.y)
	return worst
