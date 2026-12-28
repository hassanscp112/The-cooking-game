extends "res://tests/tray.gd"
## Films a cook who fills the tray and carries it to the big pot, out of its own eyes. The first pictures are black, it prints which one is the first:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_tray.tscn


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # needs --fixed-fps, which --write-movie comes with
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	heap = k.get_node("Cuts").heap
	await wait(0.8)
	await lay()
	k.make("onion", 9001, Transform3D(Basis(Vector3.UP, 0.7), Vector3(-0.30, 1.036, -0.30)))
	k.get_node("Trays").stand(Vector2(0.95, 3.70), PI / 2)
	var c := k.my_cook()
	c.place = Vector2(0.0, -1.10)
	await wait(0.5)
	RenderingServer.render_loop_enabled = true
	print("FILM from picture ", Engine.get_process_frames())
	await chop()
	await wait(0.2)
	await glide(tray.global_transform * Vector3(-0.05, 0.02, -0.03), 0.4)
	await press()
	await wait(2.6)
	await glide(Vector3(-0.10, 1.0, -0.66), 0.4)             # the knife goes down
	k.release(f.hand())
	await wait(0.4)
	await glide(tray.global_transform * Vector3(-0.236, 0.05, 0), 0.6)
	await press()
	await wait(0.9)
	await walk([Vector2(1.2, -1.45), Vector2(2.45, -0.9), Vector2(2.45, 1.2), Vector2(0.9, 2.5), Vector2(0.0, 3.30)])
	var pot_: Vector3 = k.of("cauldron")[0].global_position
	await glide(pot_ + Vector3.UP * 0.30, 0.6)
	await wait(0.3)
	await press()
	await wait(3.6)
	await press()
	await wait(1.6)
	await glide(pot_ + Vector3.UP * 0.25, 0.5)
	await wait(1.6)
	get_tree().quit()


func press() -> void:
	f.grip = true
	await wait(0.1)
	f.grip = false


## turns the head to there, not at once
func glide(p: Vector3, secs: float) -> void:
	var from := k.my_cook().camera.project_ray_origin(f.at) + k.my_cook().camera.project_ray_normal(f.at) * 0.9
	for i in int(secs * 30.0):
		f.look_to(from.lerp(p, smoothstep(0.0, 1.0, (i + 1.0) / (secs * 30.0))))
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
			c.pitch = lerpf(c.pitch, -0.55, 0.08)
			f.walk = Vector2(0, -1)
			await get_tree().process_frame
	f.walk = Vector2.ZERO
