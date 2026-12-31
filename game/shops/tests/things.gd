extends Node
## Things of the household set from close by. tools/shops/gallery.py makes them and calls this:   godot res://shops/tests/things.tscn -- DIR
## DIR/things.glb and DIR/cams.json ([[x, y, z, looks at x, y, z, how wide], ...]) in, DIR/thing_0.png ... out
var see := PixelView.new()


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var dir := OS.get_cmdline_user_args()[0]
	Day.hour = 15.0
	add_child(see)
	var night := Night.new()
	night.lanterns = [Vector3(0, -40, 0), Vector3(0, -40, 1)]
	night.fire_at = Vector3(0, -50, 0)
	see.view.add_child(night)
	night.ink = see.ink.material_override
	see.view.add_child(see.ink)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(dir.path_join("things.glb"), state, 64)     # 64: numbers stay whole (UV2 says which tile)
	var all := doc.generate_scene(state)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", preload("res://shops/tiles.png"))
	paint.set_shader_parameter("gleam", 1.0)
	for m: MeshInstance3D in all.find_children("*", "MeshInstance3D", true, false):
		m.material_override = paint
		m.layers = 2
	see.view.add_child(all)
	night.lit(paint)
	night.show_hour()
	var cam := Camera3D.new()
	cam.near = 0.04
	see.view.add_child(cam)
	cam.make_current()
	var cams: Array = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("cams.json")))
	for i in cams.size():
		var c: Array = cams[i]
		cam.fov = c[6]
		cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
		await get_tree().process_frame
		for k in 3:
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image().save_png(dir.path_join("thing_%d.png" % i))
	Paint.forget()
	get_tree().quit()
