extends Node
## Lays carps out in the real camp, from closed to burnt, and takes pictures. godot res://tests/fish_look.tscn -- OUT_DIR

var main: Main


func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.4).timeout
	main.start()
	await get_tree().create_timer(0.3).timeout
	for it in main.kitchen.items.duplicate():
		main.kitchen.remove_item(it.id)
	main.kitchen.get_node("Pantry").process_mode = Node.PROCESS_MODE_DISABLED
	var id := 500
	var at := func(x: float, z: float, turn := 90.0) -> Transform3D: return Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(x, 1.004, z))
	var add := func(x: float, z: float, slit: float, flat: float, done: float, brown: float, turn := 90.0) -> OpenCarp:
		id += 1
		var c: OpenCarp = main.kitchen.make("carp_open", id, at.call(x, z, turn))
		c.shelve(true)
		c.slit = slit
		c.pressed = flat
		for i in OpenCarp.N:
			var u := (i % OpenCarp.ALONG + 0.5) / OpenCarp.ALONG
			c.done[i] = done * (0.85 + 0.3 * c._thin[i] - 0.3) if done > 0.0 else 0.0
			c.brown[0][i] = brown * (0.75 + 0.5 * u)
			c.brown[1][i] = brown * 0.8
		c.changed = true
		return c
	add.call(-1.35, -0.30, 0.0, 0.0, 0.0, 0.0)
	add.call(-0.85, -0.30, 0.55, 0.0, 0.0, 0.0)
	add.call(-0.35, -0.30, 1.25, 0.0, 0.0, 0.0)
	add.call(0.15, -0.30, 1.25, 1.0, 0.0, 0.0)
	var c: OpenCarp = add.call(0.65, -0.30, 1.25, 1.0, 0.0, 0.0)
	for k in 40:
		c.strew("turmeric", c.global_transform * c.spot(randf(), randf()), 0.18, 0.05)
		c.strew("salt", c.global_transform * c.spot(randf(), randf()), 0.18, 0.05)
	for k in 14:
		c.strew("tamarind", c.global_transform * c.spot(0.1 + k * 0.03, 0.3), 0.5, 0.03)
	add.call(-1.35, 0.25, 1.25, 1.0, 0.6, 0.0)
	c = add.call(-0.85, 0.25, 1.25, 1.0, 1.0, 0.2)
	c.hot = 0.5
	c = add.call(-0.35, 0.25, 1.25, 1.0, 1.1, 0.42)
	c.tamarind.fill(0.6)
	c.turmeric.fill(0.5)
	c.salt.fill(0.7)
	c.herbs.fill(0.6)
	c.wet[0].fill(0.7)
	c.hot = 0.8
	c = add.call(0.15, 0.25, 1.25, 1.0, 1.2, 0.62)
	c.hot = 0.8
	add.call(0.65, 0.25, 1.25, 1.0, 1.9, 1.0)
	var skin: OpenCarp = add.call(1.15, 0.25, 1.25, 1.0, 1.0, 0.45)
	skin.global_transform = Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI), Vector3(1.15, 1.05, 0.25))
	skin = add.call(1.15, -0.30, 1.25, 1.0, 0.0, 0.0)
	skin.global_transform = Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI), Vector3(1.15, 1.05, -0.30))
	var cam := main.title_cam
	main.set_process(false)
	cam.make_current()
	main.view.use_camera(cam)
	var shots := {
		row_a = [Vector3(-0.85, 1.62, -1.05), Vector3(-0.85, 1.0, -0.28), 50.0], row_b = [Vector3(0.65, 1.62, -1.05), Vector3(0.65, 1.0, -0.28), 50.0],
		row_c = [Vector3(-0.85, 1.75, -0.45), Vector3(-0.85, 1.0, 0.27), 50.0], row_d = [Vector3(0.65, 1.75, -0.45), Vector3(0.65, 1.0, 0.27), 50.0],
	}
	for n: String in shots:
		cam.fov = shots[n][2]
		cam.look_at_from_position(shots[n][0], shots[n][1])
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	get_tree().quit()
