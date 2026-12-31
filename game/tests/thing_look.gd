extends Node3D
## Household things alone, from tools/shops/household/see.py. Reads a list: GLB, camera, what it looks at, angle, picture
##   godot res://tests/thing_look.tscn -- LIST sharp|small


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	var see := PixelView.new()
	add_child(see)
	var night := Night.new()
	var world := Node3D.new()
	see.view.add_child(world)
	see.view.add_child(see.ink)
	night.lanterns = [Vector3(200, 1, 200)]
	night.fire_at = Vector3(200, 0, 200)
	night.ink = see.ink.material_override
	world.add_child(night)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.near = 0.05
	cam.make_current()
	Day.hour = 15.0
	night.show_hour()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://village/sleeper/room.gdshader")
	night.lit(paint)
	paint.set_shader_parameter("tiles", load("res://shops/tiles.png"))
	night.show_hour()
	var s := Vector2i(1280, 720) if a[1] == "sharp" else Vector2i(640, 360)
	see.material.set_shader_parameter("grain", 1.0 if a[1] == "small" else 0.0)
	see.ink.visible = a[1] == "small"
	see.view.size = s
	see.material.set_shader_parameter("small_size", Vector2(s))
	var was := ""
	var thing: Node = null
	for line in FileAccess.get_file_as_string(a[0]).split("\n", false):
		var w := line.split(" ", false)
		if w[0] != was:
			was = w[0]
			if thing:
				thing.free()
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			doc.append_from_file(was, state, 64)                 # 64: no packing of corners, the numbers of the tiles must arrive as they are
			thing = doc.generate_scene(state)
			world.add_child(thing)
			for n: Node in thing.find_children("*", "", true, false):
				if n is MeshInstance3D:
					n.material_override = paint
		cam.fov = float(w[7])
		cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		for i in 2:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(w[8])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()
