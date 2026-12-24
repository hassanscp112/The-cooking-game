extends Node3D
## Figures alone in plain light, without the pixel filter: OUT.png KIND FACE [distance] [height of the middle] [camera above that] [angles, with commas]

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sk := Figure.build(a[1])
	add_child(sk)
	var face := Face.new()
	var h := BoneAttachment3D.new()
	sk.add_child(h)
	h.bone_name = "head"
	h.add_child(face)
	face.draw(Figure.of(a[1], "faces"))
	if sk.has_meta("face"):
		face.mesh = sk.get_meta("face")
	else:
		face.wide(Figure.of(a[1], "face_wide"))
		face.transform = (Figure.of(a[1], "face") as Transform3D) * Transform3D(Basis(Vector3.UP, PI))
	face.lights.connect(func(c: Color, much: float) -> void: Figure.shine(sk, c, much))
	face.say(a[2] if a[2] != "-" else "")
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.20, 0.25, 0.27)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.environment.ambient_light_energy = 0.7
	add_child(e)
	var cam := Camera3D.new()
	add_child(cam)
	var l := DirectionalLight3D.new()
	l.light_energy = 1.1
	l.light_color = Color(1.0, 0.93, 0.82)
	add_child(l)
	var far := float(a[3]) if a.size() > 3 else 4.2
	var high := float(a[4]) if a.size() > 4 else 0.98
	var up := float(a[5]) if a.size() > 5 else 0.35
	var angles := (a[6] if a.size() > 6 else "20,90,180,320").split(",")
	cam.fov = 32
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(560, 1000)
	for k in 40:
		await get_tree().process_frame
	cam.look_at_from_position(Vector3(0, high + up, -far), Vector3(0, high, 0))
	for k in 6:
		await RenderingServer.frame_post_draw
	var sheet_: Image
	for i in angles.size():
		var y := deg_to_rad(float(angles[i]))
		cam.look_at_from_position(Vector3(sin(y) * far, high + up, -cos(y) * far), Vector3(0, high, 0))
		l.look_at_from_position(Vector3(sin(y + 0.7), 1.3, -cos(y + 0.7)), Vector3.ZERO)
		for k in 3:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if sheet_ == null:
			sheet_ = Image.create(im.get_width() * angles.size(), im.get_height(), false, Image.FORMAT_RGB8)
		sheet_.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i * im.get_width(), 0))
	sheet_.save_png(a[0])
	get_tree().quit()
