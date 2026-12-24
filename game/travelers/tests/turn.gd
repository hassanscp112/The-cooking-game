extends Node3D
## The model alone, from all sides, in plain light: OUT.png [pose: rest | sit] [distance] [height]
var sub: Array[SubViewport] = []

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var sk := (load("res://assets/travelers/traveler.glb") as PackedScene).instantiate()
	var m := ShaderMaterial.new()
	m.shader = load("res://travelers/traveler.gdshader")
	m.set_shader_parameter("paint", load("res://assets/travelers/traveler.png"))
	for n in sk.find_children("*", "MeshInstance3D", true, false):
		n.material_override = m
	add_child(sk)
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
	l.light_energy = 1.0
	l.light_color = Color(1.0, 0.93, 0.82)
	add_child(l)
	var far := float(a[1]) if a.size() > 1 else 3.4
	var high := float(a[2]) if a.size() > 2 else 0.9
	var up := float(a[3]) if a.size() > 3 else 0.35
	cam.fov = 32
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet: Image
	for i in 4:
		var y := deg_to_rad([25.0, 90.0, 180.0, 300.0][i])
		cam.look_at_from_position(Vector3(sin(y) * far, high + up, -cos(y) * far), Vector3(0, high, 0))
		l.look_at_from_position(Vector3(sin(y + 0.7), 1.3, -cos(y + 0.7)), Vector3.ZERO)
		for k in 3:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		if sheet == null:
			sheet = Image.create(im.get_width() * 4, im.get_height(), false, Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(i * im.get_width(), 0))
	sheet.save_png(a[0])
	get_tree().quit()
