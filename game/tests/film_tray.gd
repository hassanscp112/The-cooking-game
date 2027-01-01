extends "res://tests/tray.gd"
## Films a cook, out of its own eyes: it cuts a carrot into slices, pushes them onto the tray, carries that to the big pot in its left hand, adds two slices
## one by one, tastes, and adds three more. The first pictures are black, it prints which one is the first:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_tray.tscn


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # needs --fixed-fps, which --write-movie comes with
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.big_soup(main.kitchen)
	f = k.flat
	heap = k.get_node("Cuts").heap
	await wait(0.8)
	var board: Transform3D = Places.on_counter("board")
	var table := board.origin
	for it: Item in k.items:
		if it.kind == "carry_tray" and (tray == null or it.global_position.distance_to(table) < tray.global_position.distance_to(table)):
			tray = it
	pot = k.of("cauldron")[0]
	var c := k.my_cook()
	var out := Basis(Vector3.UP, Places.line("cutting")[1]) * Vector3.FORWARD      # from the table to whoever cuts there
	c.place = Vector2(table.x, table.z) + Vector2(out.x, out.z) * 0.62
	var carrot := thing("carrot")
	var knife: Item = k.of("knife").reduce(func(a: Item, b: Item) -> Item: return a if a.global_position.distance_to(table) < b.global_position.distance_to(table) else b)
	var spoon: Item = k.of("tasting_spoon")[0] if k.of("tasting_spoon") else k.make("tasting_spoon", k.new_id(), Transform3D(Basis(), table))
	put(spoon, tray.global_transform * Vector3(-0.14, 0.035, 0.0), tray.global_rotation.y)
	c.yaw = atan2(out.x, out.z)
	await wait(1.0)
	say("cook %v tray %v carrot %v knife %v spoon %s" % [c.place, tray.global_position, carrot.global_position, knife.global_position, spoon.inside])
	await glide(knife.global_position, 0.3)
	RenderingServer.render_loop_enabled = true
	print("FILM from picture ", Engine.get_process_frames())
	await press()
	await wait(0.6)
	say("knife")
	await glide(carrot.global_transform * Vector3(0, 0.02, -0.09), 0.5)
	f.grip = true
	await wait(0.3)
	await swipe(-0.45, 1.8)
	f.grip = false
	await wait(0.4)
	say("cut %d" % slices(carrot.id).size())
	await glide(tray.global_transform * Vector3(0.06, 0.02, 0.0), 0.5)
	await press()
	await wait(2.0)
	say("on the tray %d" % on_it(slices(carrot.id)))
	await glide(knife.home.origin, 0.4)
	await press()
	await wait(0.8)
	say("knife down")
	await glide(tray.global_transform * Vector3(0.236, 0.05, 0), 0.5)
	await press()
	await wait(0.9)
	say("tray up")
	var at := pot.global_position
	await walk([Vector2(3.4, -3.6), Vector2(1.6, -4.3), Vector2(at.x + 0.15, at.z + 0.80)])
	await glide(over_pot(), 0.7)
	await wait(0.4)
	for i in 2:
		await press()
		await wait(1.3)
		say("one more in, %d" % inside(slices(carrot.id), pot))
	await glide(func() -> Vector3: return spoon.global_position, 0.6)
	await press()
	await wait(0.8)
	say("spoon")
	await glide(over_pot(), 0.6)
	await press()
	await wait(3.6)
	say("tasted")
	await glide(func() -> Vector3: return tray.global_transform * Vector3(-0.13, 0.02, 0.0), 0.6)
	await press()
	await wait(0.9)
	say("spoon down, on the tray: %s" % (spoon.inside == tray))
	await glide(over_pot(), 0.6)
	await wait(0.2)
	f.grip = true
	await wait(2.1)
	f.grip = false
	await wait(1.6)
	say("all in, %d" % inside(slices(carrot.id), pot))
	get_tree().quit()


func say(w: String) -> void:
	print("%5d %s: %s over %s, right %s left %s, %.2f m from the tray" % [Engine.get_process_frames(), w, f.job, f.over, right().held, k.my_cook().hands[1].held, right().shown.origin.distance_to(tray.global_position)])


func press() -> void:
	say("press")
	f.grip = true
	await wait(0.1)
	f.grip = false


## turns the head to there, not at once. `to`: a place, or what says where it is now
func glide(to: Variant, secs: float) -> void:
	var p: Vector3 = to if to is Vector3 else to.call()
	var from := k.my_cook().camera.project_ray_origin(f.at) + k.my_cook().camera.project_ray_normal(f.at) * 0.9
	for i in int(secs * 30.0):
		p = to if to is Vector3 else to.call()
		f.look_to(from.lerp(p, smoothstep(0.0, 1.0, (i + 1.0) / (secs * 30.0))))
		if OS.has_environment("SAY") and i % 3 == 0:
			print("      yaw %.2f tray yaw %.2f past %s way %s head %.2v tray %.2v" % [k.my_cook().yaw, f.tray.yaw, f.tray._past, f.tray._makes_way, k.my_cook().head, tray.global_position])
		await get_tree().process_frame
	f.look_to(p)
	await get_tree().process_frame


func walk(points: Array) -> void:
	var c := k.my_cook()
	for i in points.size():
		var p: Vector2 = points[i]
		var t := 0
		while c.place.distance_to(p) > (0.5 if i < points.size() - 1 else 0.12) and t < 200:
			t += 1
			var d := p - c.place
			c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.y), 0.12)
			c.pitch = lerpf(c.pitch, -0.45, 0.08)
			f.walk = Vector2(0, -1)
			await get_tree().process_frame
	f.walk = Vector2.ZERO
