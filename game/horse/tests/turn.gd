extends Node3D
## The horse alone in plain light, from several sides: OUT.png "TURN,HIGH,FAR,FOV,AT_Y,AT_Z ..." [a MESH to hide] ... [a picture in Horse.LOOKS]   (degrees, 0 is from the front)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var horse: Node3D = (load("res://assets/horse/horse.glb") as PackedScene).instantiate()
	add_child(horse)
	var m := ShaderMaterial.new()
	m.shader = preload("res://travelers/traveler.gdshader")
	m.set_shader_parameter("paint", load(Horse.LOOKS.get(a[-1], Horse.LOOKS.brown)))
	for n: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m
		n.visible = not (String(n.name) in a)
	if "Saddle" in a:                                        # with this word it is not hidden but put on
		Horse.also(horse.find_children("*", "Skeleton3D", true, false)[0], "res://assets/horse/saddle.glb", "res://assets/horse/saddle.png")
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.16, 0.17, 0.19)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.environment.ambient_light_energy = 0.55
	add_child(e)
	var cam := Camera3D.new()
	add_child(cam)
	var l := DirectionalLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.82)
	add_child(l)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var shots := a[1].split(" ", false)
	var wide := mini(shots.size(), 3)
	var sheet: Image
	for i in shots.size():
		var q := Array(shots[i].split(",")).map(func(x: String) -> float: return float(x))
		var y := deg_to_rad(q[0])
		var at := Vector3(0, q[4], q[5])
		cam.fov = q[3]
		cam.look_at_from_position(at + Vector3(sin(y) * q[2], q[1] - q[4], -cos(y) * q[2]), at)
		l.look_at_from_position(Vector3(sin(y + 0.7), 1.3, -cos(y + 0.7)), Vector3.ZERO)
		for k in 3:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if sheet == null:
			sheet = Image.create(im.get_width() * wide, im.get_height() * ceili(shots.size() / float(wide)), false, Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i % wide * im.get_width(), i / wide * im.get_height()))
	sheet.save_png(a[0])
	get_tree().quit()
