extends Node3D
## Pictures of one model file from several sides, in plain light and without the pixel look, to judge its shape.
##   godot res://travelers/tests/look.tscn -- OUT.png MODEL.glb PICTURE.png "x y z  tx ty tz  fov" "..." 
## Each view is one tile. A word like pose=NAME turns to a pose if the model is the witch.

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var world := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.30, 0.31, 0.33)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.ambient_light_energy = 0.55
	world.environment = e
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.5
	sun.light_color = Color(1, 0.94, 0.85)
	add_child(sun)
	sun.look_at_from_position(Vector3(-1.2, 2.2, 0.6), Vector3.ZERO)
	var m: Node3D = (load(a[1]) as PackedScene).instantiate()
	add_child(m)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(a[2]) if a[2] != "clay" else null
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color.WHITE if a[2] != "clay" else Color(0.62, 0.6, 0.57)
	mat.roughness = 1.0
	mat.metallic_specular = 0.1
	_dress(m, mat)
	var views := a.slice(3)
	if views[0].begins_with("apart"):                                  # apart 0.6: all parts in a row
		var gap := float(views[0].split(" ")[1])
		views = views.slice(1)
		var i := 0
		for c in m.get_children():
			c.position.x += gap * i
			i += 1
	var tile := Vector2i(900, 700)
	var cols := mini(views.size(), 2)
	var sheet := Image.create(tile.x * cols, tile.y * ceili(views.size() / float(cols)), false, Image.FORMAT_RGB8)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	get_window().size = tile
	for i in views.size():
		var v := views[i].split_floats(" ", false)
		cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3.UP if absf(v[0] - v[3]) + absf(v[2] - v[5]) > 0.01 else Vector3.FORWARD)
		cam.fov = v[6]
		for k in 3:
			await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, tile), Vector2i(i % cols, i / cols) * tile)
	sheet.save_png(a[0])
	get_tree().quit()


func _dress(n: Node, m: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = m
	for c in n.get_children():
		_dress(c, m)
