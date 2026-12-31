extends Node
## Single things of the household (tools/shops/household/look.py calls this): from the front at a slant, and from behind or above.
##   res://shops/tests/things_near.tscn -- THINGS.glb OUT_DIR TILES name:x,y,z,size ...

var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	Day.hour = 13.0
	add_child(see)
	var night := Night.new()
	night.lanterns = [Vector3(0, -40, 0), Vector3(0, -40, 1)]
	night.fire_at = Vector3(0, -50, 0)
	see.view.add_child(night)
	night.ink = see.ink.material_override
	see.view.add_child(see.ink)
	var cam := Camera3D.new()
	cam.near = 0.03
	cam.fov = 60
	see.view.add_child(cam)
	cam.make_current()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", load(a[2]))
	night.lit(paint, {})
	night.show_hour()
	paint.set_shader_parameter("lamps", 0.22)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(a[0], state, 64)           # 64: as exact as it was written, else the numbers of the tiles slip
	var all := doc.generate_scene(state)
	for s: String in a.slice(3):
		var called := s.get_slice(":", 0)
		var c := s.get_slice(":", 1).split_floats(",")
		var n: Node = all.find_child(called, true, false)
		var one := MeshInstance3D.new()
		one.mesh = n.mesh.get_mesh() if n is ImporterMeshInstance3D else n.mesh
		one.material_override = paint
		one.layers = 2
		see.view.add_child(one)
		var mid := Vector3(c[0], c[1], c[2])
		var away := maxf(c[3] * 1.05, 0.34)
		var both := Image.create(2560, 720, false, Image.FORMAT_RGB8)
		for k in 2:
			var from := Vector3([0.45, -0.85][k], [0.35, 0.75][k], [1.0, 0.65][k]).normalized() * away
			cam.look_at_from_position(mid + from, mid)
			await get_tree().process_frame
			for i in 2:
				RenderingServer.force_draw(false)
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			both.blit_rect(shot, Rect2i(0, 0, 1280, 720), Vector2i(1280 * k, 0))
		both.save_png(a[1].path_join(called + ".png"))
		one.free()
	all.free()
	Paint.forget()
	get_tree().quit()
