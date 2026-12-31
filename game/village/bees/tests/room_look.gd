extends Node
## The beekeeper's room alone, in the game's own picture (360 lines, ink), with the house round it if one gives it. Metres in the frame of the house, eye heights from the floor.
##   godot res://village/bees/tests/room_look.tscn -- OUT_DIR "hour 15; house HOUSE.glb; cam X Y Z TX TY TZ FOV; shot a"      HOUSE.glb: tools/art/village/one.py OUT.glb bees


func _ready() -> void:
	RenderingServer.render_loop_enabled = false               # a picture is only drawn when it is kept
	var a := OS.get_cmdline_user_args()
	var see := PixelView.new()
	var night := Night.new()
	var cam := Camera3D.new()
	add_child(see)
	see.view.add_child(see.ink)
	night.lanterns = [Vector3(200, 1, 200)]
	night.fire_at = Vector3(200, 0, 200)
	night.ink = see.ink.material_override
	Night.open = 1.0
	see.view.add_child(night)
	see.view.add_child(cam)
	cam.near = 0.05
	cam.make_current()
	var own: Node3D = load("res://village/bees/bees.gd").new()
	see.view.add_child(own)
	own.lit(night)
	own.stand_in()
	for c in a[1].split(";"):
		var w := c.strip_edges().split(" ", false)
		if w.is_empty():
			continue
		match w[0]:
			"hour":
				Day.hour = float(w[1])
				night.show_hour()
				night.clear_air()
			"house":
				_house(see.view, night, w[1])
				night.show_hour()
				night.clear_air()
			"hide":                                              # Room, Combs, Loose, Flames ...: to find out whose fault something is
				for n: Node in own.find_children(w[1], "", true, false):
					n.hide()
			"cam":
				cam.fov = float(w[7])
				cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
			"shot":
				for i in 2:
					await get_tree().process_frame
				RenderingServer.render_loop_enabled = true
				for i in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(a[0].path_join(w[1] + ".png"))
				RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _house(to: Node, night: Night, file: String) -> void:
	var sky := Image.create(2, 2, false, Image.FORMAT_RGB8)
	sky.fill(Color.WHITE)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://village/village.gdshader")
	night.lit(paint)
	paint.set_shader_parameter("crowns", ImageTexture.create_from_image(sky))
	paint.set_shader_parameter("tiles", load("res://assets/village/tiles.png"))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(file, state, 64)
	var house := doc.generate_scene(state)
	to.add_child(house)
	for n: Node in house.find_children("*", "MeshInstance3D", true, false):
		n.material_override = paint
		n.visible = not (String(n.name).contains("_L") or String(n.name).begins_with("Plants"))
