extends Node
## Things of tools/shops/household/ alone on a table, as close as a player gets, in the game's own picture (360 lines, ink). Called by tools/shops/household/look.py
##   godot res://shops/tests/set_look.tscn -- FILE.glb OUT_DIR "NAME X Y Z TX TY TZ;..." "X,Y,Z;..." (the flames)


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	var see := PixelView.new()
	var night := Night.new()
	var cam := Camera3D.new()
	add_child(see)
	see.view.add_child(see.ink)
	night.lanterns = [Vector3(200, 1, 200)]
	night.fire_at = Vector3(200, 0, 200)
	night.ink = see.ink.material_override
	see.view.add_child(night)
	see.view.add_child(cam)
	cam.fov = 60.0
	cam.near = 0.02
	cam.make_current()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shops/room.gdshader")
	paint.set_shader_parameter("tiles", load("res://shops/tiles.png"))
	paint.set_shader_parameter("gleam", 0.6)
	night.lit(paint)
	Day.hour = 16.0
	night.show_hour()
	night.clear_air()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(a[0], state, 64)                      # 64: nothing pressed together, or the numbers of the tiles come out wrong
	var all := doc.generate_scene(state)
	see.view.add_child(all)
	for n: Node in all.find_children("*", "MeshInstance3D", true, false):
		n.material_override = paint
	if a.size() > 3 and a[3] != "":
		_flames(see.view, a[3].split(";"))
	for c in a[2].split(";"):
		var w := c.split(" ")
		cam.look_at_from_position(Vector3(float(w[1]), float(w[2]), float(w[3])), Vector3(float(w[4]), float(w[5]), float(w[6])))
		for i in 2:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(a[1].path_join(w[0] + ".png"))
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _flames(to: Node, all: PackedStringArray) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = q
	m.instance_count = all.size()
	for i in all.size():
		var v := all[i].split_floats(",")
		m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.026, 0.052, 0.026)), Vector3(v[0], v[1], v[2])))
	var f := ShaderMaterial.new()
	f.shader = preload("res://look/flame.gdshader")
	f.set_shader_parameter("grit", load("res://assets/scans/stone.png"))
	var o := MultiMeshInstance3D.new()
	o.multimesh = m
	o.material_override = f
	to.add_child(o)
