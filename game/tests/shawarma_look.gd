extends Node
## Pictures of the meat roll alone over coals: raw, browning, cut, burnt.   godot res://tests/shawarma_look.tscn -- OUT_DIR

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var pv := PixelView.new()
	add_child(pv)
	var w := Node3D.new()
	pv.view.add_child(w)
	var cam := Camera3D.new()
	cam.fov = 50
	w.add_child(cam)
	pv.use_camera(cam)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("1d2422")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8fa3a0")
	e.environment.ambient_light_energy = 0.6
	w.add_child(e)
	var fire := OmniLight3D.new()
	fire.light_color = Color("ff9348")
	fire.omni_range = 8.0
	fire.omni_attenuation = 1.3
	fire.light_energy = 2.0
	fire.position = Vector3(3.0, 0.8, -1.0)
	w.add_child(fire)
	var coals: Array[Coals] = []
	for x in [-1.0, 1.0]:
		var c := Coals.new()
		w.add_child(c)
		c.position = Vector3(x * Coals.HALF.x, 0, 0)
		c.settled()
		coals.append(c)
	var hang := Node3D.new()
	w.add_child(hang)
	hang.position.y = 0.42
	var roll := Roll.new()
	hang.add_child(roll)
	for k: Array in [[0, 14], [2, 2], [1, 16], [2, 1], [0, 18], [2, 2], [1, 12], [0, 14], [2, 2], [1, 15]]:
		roll.press(k[0], k[1])
	var rises := PackedFloat32Array()
	rises.resize(Roll.RINGS)
	rises.fill(0.85)
	roll.paint.set_shader_parameter("hot", 1.0)
	var spin := [0.0]
	var cook := func(seconds: float, speed: float) -> void:
		var dt := 0.5
		for n in int(seconds / dt):
			spin[0] += speed * dt
			var to := Vector2.DOWN.rotated(-spin[0])                # down is -Y
			to = Vector2(-sin(spin[0]), -cos(spin[0]))
			for c in Roll.SECTORS:
				roll.cook(dt, rises, to)
		hang.basis = Basis(Vector3.UP, PI / 2) * Basis(Vector3.BACK, spin[0])
	var shot := func(name_: String, from: Vector3, to: Vector3) -> void:
		cam.look_at_from_position(from, to)
		for n in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	cook.call(0.5, 0.0)
	await shot.call("roll_raw", Vector3(0.25, 0.95, 0.75), Vector3(0, 0.36, 0))
	var t0 := Time.get_ticks_usec()
	cook.call(30.0, 0.5)
	print("cooking 30 s: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await shot.call("roll_30", Vector3(0.25, 0.95, 0.75), Vector3(0, 0.36, 0))
	cook.call(45.0, 0.5)
	await shot.call("roll_75", Vector3(0.25, 0.95, 0.75), Vector3(0, 0.36, 0))
	var a: float = PI * 0.5 - spin[0]
	t0 = Time.get_ticks_usec()
	for n in 3:
		var side: float = a - 0.75 + n * 0.55                       # three strokes one beside the other
		var s := 0.0
		var d := roll.touch(0.05, side)
		var sum := Roll.Shaved.new()
		while s < 0.5:
			d = lerpf(d, roll.touch(s + 0.02, side) - 0.007, 0.4)
			sum.add(roll.cut(s, s + 0.012, side, d, d))
			s += 0.012
		print("stroke %d: %.0f g, %.1f cm wide, %.1f mm thick, brown %.2f, raw %.2f, chicken %.2f, fat %.2f" % [n, sum.grams(), sum.wide * 100, sum.thick * 1000, sum.brown, sum.raw, sum.chicken, sum.fat])
	print("three strokes: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await shot.call("roll_cut", Vector3(0.10, 1.05, 0.62), Vector3(-0.02, 0.38, 0))
	cook.call(40.0, 0.0)
	await shot.call("roll_burnt", Vector3(0.35, 0.40, 0.75), Vector3(0, 0.36, 0))
	print("pack %d bytes, %.1f kg" % [roll.pack().size(), roll.grams() / 1000.0])
	get_tree().quit()
