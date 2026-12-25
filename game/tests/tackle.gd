extends Node
## Pictures of fish, hoods, rod and float for looking at them. Run: godot res://tests/tackle.tscn -- OUT_DIR
const TACKLE := "res://fishing/art/tackle.glb"
var w := Node3D.new()
var cam := Camera3D.new()


func _mat(picture: String, tint := Color.WHITE, along := 0.0, curl := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://fishing/fish.gdshader")
	m.set_shader_parameter("paint", load(picture))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("along", along)
	m.set_shader_parameter("curl", curl)
	m.set_shader_parameter("wet", 0.12 if "tackle" in picture else 1.0)
	return m


func _put(file: String, part: String, m: Material, at: Transform3D) -> MeshInstance3D:
	var n := Paint.part(file, part)
	n.material_override = m
	n.transform = at
	w.add_child(n)
	return n


func _fish(size: String, long: float, fit: Vector3, tint: Color, at: Transform3D, curl := 0.0, hood := "Hood_Shut") -> void:
	_put("res://seafood/art/fish.glb", "Fish_" + size, _mat("res://seafood/art/fish_%s.png" % size.to_lower(), Color.WHITE, 0.0, curl), at)
	if hood:
		_put(TACKLE, hood, _mat("res://fishing/art/tackle.png", tint, -long / 2 / fit.z, curl * fit.z), at * Transform3D(Basis.from_scale(fit), Vector3(0, 0, -long / 2)))


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var pv := PixelView.new()
	add_child(pv)
	pv.view.add_child(w)
	cam.fov = 38
	w.add_child(cam)
	pv.use_camera(cam)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color("2b3536")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("8fa3a0")
	e.environment.ambient_light_energy = 0.7
	w.add_child(e)
	var l := OmniLight3D.new()
	l.light_color = Color("ffb273")
	l.light_energy = 2.4
	l.omni_range = 5.0
	l.position = Vector3(-0.9, 1.1, 0.7)
	w.add_child(l)
	var fl := MeshInstance3D.new()
	fl.mesh = PlaneMesh.new()
	fl.mesh.size = Vector2(4, 4)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/scans/wood.png")
	fm.uv1_scale = Vector3(4, 4, 4)
	fm.albedo_color = Color(0.55, 0.5, 0.45)
	fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fl.material_override = fm
	w.add_child(fl)
	var side := Basis(Vector3.UP, PI / 2)
	var flat := side * Basis(Vector3.BACK, PI / 2)
	_fish("Big", 0.42, Vector3.ONE, Color("a0523c"), Transform3D(side, Vector3(0.05, 0.13, -0.16)))
	_fish("Middle", 0.28, Vector3(0.62, 0.52, 0.72), Color("8a8f4c"), Transform3D(flat, Vector3(-0.25, 0.04, 0.12)), 3.0)
	_fish("Small", 0.14, Vector3(0.32, 0.25, 0.42), Color("a98a4c"), Transform3D(side, Vector3(0.16, 0.03, 0.15)))
	_fish("Small", 0.14, Vector3(0.32, 0.25, 0.42), Color("a0523c"), Transform3D(side.rotated(Vector3.UP, 0.4), Vector3(0.30, 0.03, 0.22)), 6.0)
	cam.look_at_from_position(Vector3(0.0, 0.55, 0.95), Vector3(0.0, 0.05, 0))
	await _shot(out + "/fish.png")
	cam.look_at_from_position(Vector3(-0.55, 0.35, 0.25), Vector3(-0.12, 0.12, -0.12))
	await _shot(out + "/hood.png")
	for x in [-1.0, 1.0]:
		cam.look_at_from_position(Vector3(-0.15 + 0.35 * x, 0.30, 0.42 * x - 0.16), Vector3(-0.12, 0.13, -0.16))
		await _shot(out + "/hood%d.png" % x)
	cam.look_at_from_position(Vector3(0.62, 0.45, 0.35), Vector3(0.02, 0.10, -0.10))
	await _shot(out + "/back.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	var rm := ShaderMaterial.new()
	rm.shader = load("res://fishing/rod.gdshader")
	rm.set_shader_parameter("paint", load("res://fishing/art/tackle.png"))
	rm.set_shader_parameter("pull", Vector3(0, -0.5, 0))
	_put(TACKLE, "Rod", rm, Transform3D(Basis(Vector3.UP, -1.2) * Basis(Vector3.RIGHT, 0.45), Vector3(-0.75, 0.16, 0.25)))
	_put(TACKLE, "Hood_Open", _mat("res://fishing/art/tackle.png", Color("a0523c")), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.0), Vector3(-0.12, 0.09, 0.20)))
	_put(TACKLE, "Hood_Open", _mat("res://fishing/art/tackle.png", Color("8a8f4c")), Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, PI / 2), Vector3(0.22, 0.12, 0.15)))
	_put(TACKLE, "Float", _mat("res://fishing/art/tackle.png"), Transform3D(Basis(), Vector3(0.05, 0.12, 0.30)))
	cam.look_at_from_position(Vector3(0.0, 0.55, 1.05), Vector3(0.0, 0.16, 0))
	await _shot(out + "/tackle.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	var t := _mat("res://fishing/art/tackle.png")
	_put(TACKLE, "Stump", t, Transform3D(Basis(), Vector3(-0.35, 0, -0.2)))
	_put(TACKLE, "Bait_Bowl", t, Transform3D(Basis(), Vector3(-0.35, 0.40, -0.2)))
	_put(TACKLE, "Bait", _mat("res://fishing/art/tackle.png", Color("c98d4a")), Transform3D(Basis(), Vector3(-0.35, 0.40, -0.2)))
	_put(TACKLE, "Fork", t, Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.25, 0, -0.1)))
	cam.look_at_from_position(Vector3(0.0, 0.95, 1.05), Vector3(-0.05, 0.32, -0.1))
	await _shot(out + "/stump.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	var old := Basis(Vector3.UP, PI / 2) * Basis.from_scale(Vector3(2.1, 2.1, 2.5))
	_put("res://seafood/art/fish.glb", "Fish_Big", _mat("res://seafood/art/fish_big.png", Color(0.62, 0.60, 0.50)), Transform3D(old, Vector3(0.10, 0.34, 0)))
	_put(TACKLE, "Helmet", t, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.10 - 0.525, 0.34, 0)))
	cam.look_at_from_position(Vector3(-0.5, 0.75, 1.6), Vector3(0.0, 0.32, 0))
	await _shot(out + "/old.png")
	cam.look_at_from_position(Vector3(-0.35, 1.9, 0.02), Vector3(-0.35, 0.3, 0))
	await _shot(out + "/old_top.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	var up := Basis(Vector3.RIGHT, PI / 2)                    # as it hangs on the line, and from the end
	_put(TACKLE, "Helmet", t, Transform3D(Basis(Vector3.UP, 0.5) * up, Vector3(-0.35, 0.55, 0)))
	_put(TACKLE, "Helmet", t, Transform3D(Basis(Vector3.UP, 2.4) * up, Vector3(0.12, 0.55, 0)))
	_put(TACKLE, "Helmet", t, Transform3D(Basis(Vector3.UP, PI + 0.3) * Basis(Vector3.RIGHT, 0.2), Vector3(0.62, 0.40, 0)))
	cam.look_at_from_position(Vector3(0.12, 0.75, 1.9), Vector3(0.12, 0.48, 0))
	await _shot(out + "/helmet.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	_fish("Large", 0.62, Catch.FIT.catch_grand, Color("5d6f7a"), Transform3D(flat, Vector3(0.05, 0.05, 0.25)), 0.4)
	_fish("Large", 0.62, Catch.FIT.catch_grand, Color("8a8f4c"), Transform3D(side, Vector3(0.05, 0.12, -0.15)))
	cam.look_at_from_position(Vector3(0.0, 0.75, 1.25), Vector3(0.0, 0.05, 0))
	await _shot(out + "/shabbout.png")
	for n in w.get_children():
		if n is MeshInstance3D and n != fl:
			n.queue_free()
	var big := MeshInstance3D.new()                          # the giant, by itself and with its kettle, from every side
	big.mesh = Animal.one_piece("mangar")
	big.material_override = _mat("res://animals/mangar_whole.png")
	var turn := Node3D.new()
	w.add_child(turn)
	turn.add_child(big)
	var hat := Paint.part(TACKLE, "Cauldron")
	hat.material_override = t
	hat.position.z = -Giant.FRONT
	turn.add_child(hat)
	turn.transform = Transform3D(side, Vector3(0, 0.30, 0))
	for v: Array in [["side", Vector3(-0.2, 0.6, 2.6)], ["far", Vector3(0.2, 0.6, -2.6)], ["front", Vector3(-2.2, 0.55, 0.25)], ["front_low", Vector3(-1.9, 0.30, 0.02)], ["back", Vector3(2.4, 0.55, 0.15)], ["top", Vector3(0.0, 2.9, 0.02)], ["kettle", Vector3(-1.25, 0.85, 0.95)]]:
		cam.look_at_from_position(v[1], Vector3(-0.6 if v[0] == "kettle" else -0.05, 0.28, 0))
		await _shot(out + "/giant_%s.png" % v[0])
	turn.transform = Transform3D(flat, Vector3(0, 0.09, 0))
	cam.look_at_from_position(Vector3(-1.1, 1.15, 1.9), Vector3(-0.05, 0.05, 0))
	await _shot(out + "/giant_lying.png")
	hat.position = Vector3(-0.25, 0.0, -Giant.FRONT - 0.35)
	cam.look_at_from_position(Vector3(-2.0, 0.75, 0.9), Vector3(-0.6, 0.05, 0))
	await _shot(out + "/giant_open.png")
	get_tree().quit()


func _shot(file: String) -> void:
	for n in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
