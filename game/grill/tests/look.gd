extends Node3D
## Pieces of meat as they are eaten, large and side by side, to judge how a bite looks:
## xvfb-run -a -s "-screen 0 1600x1000x24" godot --rendering-method gl_compatibility --resolution 1600x1000 res://grill/tests/look.tscn -- OUT.png kind,kind,kind [done] [brown]

var cam := Camera3D.new()


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	var k := main.kitchen
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.13, 0.115, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.5, 0.4)
	env.ambient_light_energy = 0.5
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var own := SubViewport.new()                                # a room of its own, the game is drawn over everything else
	own.size = Vector2i(1600, 1000)
	own.own_world_3d = true
	own.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(own)
	own.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 1.1
	own.add_child(sun)
	sun.look_at_from_position(Vector3(-0.8, 101.2, 1.6), Vector3(0, 100, 0))
	var kinds := a[1].split(",")
	var done := float(a[2]) if a.size() > 2 else 1.0
	var brown := float(a[3]) if a.size() > 3 else 0.45
	cam.size = kinds.size() * 0.34
	cam.look_at_from_position(Vector3(0, 100, 3), Vector3(0, 100, 0))
	var wide := cam.size * 1.6 / 4.0
	for r in kinds.size():
		for i in 4:
			var o := k.make(kinds[r], k.new_id(), Transform3D()) as Food
			o.freeze = true
			o.reparent(own)
			var sides := PackedFloat32Array()
			sides.resize(6)
			sides.fill(brown)
			if o is Limb:
				var l := o as Limb
				l.crust.brown.fill(brown)
				l.crust.deep.fill(0.05 * done)
				l.crust.touched = true
				l.crust.show()
			o.set_cooked(done)
			o.set_brown(sides)
			var s := Ware.shape(o)
			var to: Vector3 = ((s.from as Vector3) - s.to).normalized()
			o.bitten_to([0.0, 0.2, 0.5, 0.75][i])
			var b := Basis(to.cross(s.up), s.up, -to).inverse()
			o.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, PI + 0.6) * b, Vector3(0, 100, 0))
			var at := Vector3((i - 1.5) * wide, 100.0 + ((kinds.size() - 1) * 0.5 - r) * 0.34, 0)
			o.global_position = at - o.global_basis * ((s.from as Vector3) + s.to) * 0.5
			o.set_physics_process(false)
	for i in 6:
		await get_tree().process_frame
	cam.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	own.get_texture().get_image().save_png(a[0])
	get_tree().quit()
