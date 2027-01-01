extends "res://tests/run.gd"
## Plates with food on them, looked at from close by:   xvfb-run -a godot --rendering-method gl_compatibility --fixed-fps 60 --resolution 1280x720 res://plates/tests/show.tscn -- OUT.png kinds=steak,kebab,-
## Six to a picture. "-": an empty one, "a+b": both on one plate, "pile": the pile on the counter as well

func _ready() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var kinds := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("kinds="):
			kinds = Array(a.substr(6).split(","))
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	await wait(0.5)
	var g: Guests = k.get_node("Guests")
	g.coming = false
	RenderingServer.render_loop_enabled = false
	for it: Item in k.items.duplicate():
		if absf(it.global_position.x) < 1.75 and absf(it.global_position.z) < 0.75 and it.global_position.y > 0.8 and it.global_position.y < 1.7 and not it.card.has("fixed") and not it.kind == "dinner_plate":
			it.set_boss(k.me())
			k.vanish(it, false)
	var cam := main.title_cam
	main.set_process(false)
	cam.fov = 40.0
	cam.make_current()
	main.view.use_camera(cam)
	for n in range(0, kinds.size(), 6):
		var made: Array[Item] = []
		for i in mini(6, kinds.size() - n):
			var at := Vector3(-0.95 + 0.33 * (i % 3), Kitchen.TOP + 0.003, -0.20 + 0.34 * (i / 3))
			var p := k.make("dinner_plate", k.new_id(), Transform3D(Basis(Vector3.UP, i * 1.3), at))
			made.append(p)
			var j := 0
			for kind: String in String(kinds[n + i]).split("+"):
				if kind == "-" or not Cards.all.has(kind):
					continue
				var it := k.make(kind, k.new_id(), Transform3D(Basis(), at + Vector3.UP * 0.6))
				if it is Food and Foods.has(kind):
					Morsels.at(k).tell(it, {done = 1.0, brown = 0.55, how = "pan", heat = 80.0})
				var lay: Vector3 = it.card.get("lay", Vector3.ZERO)
				it.global_transform = p.global_transform * Plates.place_on(p, it, Basis.from_euler(lay * PI / 180.0), at + Vector3(0.05 * j, 0, 0.03 * j))
				it.settle()
				made.append(it)
				j += 1
				await wait(0.05)
		await wait(1.0)
		for it in made:
			if is_instance_valid(it) and it.kind != "dinner_plate":
				var on: Item = null
				for p in made:
					if is_instance_valid(p) and p.kind == "dinner_plate" and it in k.riders(p):
						on = p
				print(it.kind, " lies " if on else " LIES NOT ", it.global_position - (on.global_position if on else Vector3.ZERO), " ", it.global_basis.get_euler() * 57.3, " origin to middle ", it.shapes_middle())
		cam.look_at_from_position(Vector3(-0.62, Kitchen.TOP + 0.85, -0.95), Vector3(-0.62, Kitchen.TOP + 0.02, -0.03))
		await shot(out.replace(".png", "_%d.png" % (n / 6)))
		for it in made:
			if is_instance_valid(it) and k.thing(it.id):
				k.vanish(it, false)
		await wait(0.1)
	get_tree().quit()


func shot(path: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
