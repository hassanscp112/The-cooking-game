extends "res://tests/moving.gd"
## Films the outline and the turning out of a cook's own eyes, one part at a time: board, jug, tray, fire, oven or stove. The first pictures are black, it prints
## which one is the first and which the last:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/film_laying.tscn -- board

var m: Moves


func _ready() -> void:
	RenderingServer.render_loop_enabled = false              # needs --fixed-fps, which --write-movie comes with
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	m = Moves.at(k)
	await wait(0.8)
	await call("_" + OS.get_cmdline_user_args()[0])
	print("FILM to picture ", Engine.get_process_frames())
	get_tree().quit()


func begin() -> void:
	await wait(0.3)
	RenderingServer.render_loop_enabled = true
	print("FILM from picture ", Engine.get_process_frames())
	await wait(0.5)


func glide(p: Vector3, secs: float) -> void:
	var from := c.camera.project_ray_origin(f.at) + c.camera.project_ray_normal(f.at) * 0.9
	for i in int(secs * 30.0):
		f.look_to(from.lerp(p, smoothstep(0.0, 1.0, (i + 1.0) / (secs * 30.0))))
		await get_tree().process_frame


func wheel(n: int) -> void:
	for i in absi(n):
		f.turn += Laying.NOTCH * signf(n)
		await wait(0.16)
	await wait(0.4)


func press() -> void:
	f.grip = true
	await wait(0.1)
	f.grip = false
	await wait(1.0)


func hold() -> void:
	f.grip = true
	await wait(0.75)
	f.grip = false
	await wait(0.6)


## looks at the station's side, where it can be lifted
func side(s: String) -> Vector3:
	var p := m._cook_at(s)
	var at := m.stands(s).origin
	for h: float in [0.85, 0.75, 0.6, 0.45, 0.3]:
		for aside: float in [0.0, 0.2, -0.2, 0.4, -0.4]:
			var edge := Vector2(at.x, at.z).move_toward(p, 0.36) + (p - Vector2(at.x, at.z)).normalized().orthogonal() * aside
			f.look_to(Vector3(edge.x, h, edge.y))
			await wait(0.1)
			if f.job == "lift" and m.cart.of(f._hit.get("collider")) == "" and m.which(Vector2(f._hit.position.x, f._hit.position.z)) == s:
				return f._hit.position
	return Vector3(at.x, 0.6, at.z)


func back(far: float, secs: float) -> void:
	f.walk = Vector2(0, 1)
	var from := c.place
	var t := 0.0
	while c.place.distance_to(from) < far and t < secs:
		t += 1.0 / 30.0
		f.walk = Vector2(0, 1)
		await get_tree().process_frame
	f.walk = Vector2.ZERO
	await wait(0.5)


func _board() -> void:
	var b := thing("board")
	for it in k.riders(b):                                     # with food on it, it would get ready to tip that into every bowl one looks at
		it.global_position = Vector3(8.5, 0.5, 4)
	await wait(0.2)
	await stand(0.75, -1.25, b.global_position)
	await begin()
	await glide(b.global_position + Vector3(0, 0.03, -0.20), 0.5)
	await press()
	await wait(0.3)
	await glide(Vector3(0.66, 1.0, 0.16), 0.8)
	await wait(0.3)
	await wheel(3)
	await wheel(3)
	await wait(0.3)
	await press()
	await wait(0.5)


## over the cream jug at the table behind it
func _jug() -> void:
	var b := thing("board")
	for it in k.riders(b):
		it.global_position = Vector3(8.5, 0.5, 4)
	var foot := thing("jug").global_position
	await stand(0.75, -1.25, b.global_position)
	f.look_to(b.global_position + Vector3(0, 0.03, -0.20))
	await wait(0.4)
	await press()
	await stand(foot.x + 0.1, -1.25, foot)
	await begin()
	for high: float in [0.05, 0.12, 0.19, 0.24]:             # up along the jug
		await glide(foot + Vector3(0, high, 0), 0.5)
		await wait(0.5)
	await press()
	await wait(0.6)


func _tray() -> void:
	var t: Item = k.get_node("Trays").near(Places.on_counter("tray_2").origin)
	await stand(4.35, t.global_position.z + 0.25, t.global_position)
	await begin()
	await glide(t.global_transform * Vector3(0.05, 0.01, 0), 0.5)
	await press()
	var on := Places.on_table("cutting", 0.05, -0.12, 1.0)
	await wait(0.3)
	await glide(on, 0.6)
	await wait(0.3)
	await glide(Vector3(3.6, 0.0, -2.2), 0.9)
	await wait(0.4)
	await wheel(3)
	await wheel(3)
	await press()
	await wait(0.4)


## as in Hassan's picture: an empty fire, and the look on its middle
func _fire() -> void:
	var at: Vector3 = m.cart.line("pot").at.origin
	for it in k.items:
		if not it is Haul and not it.shelved and it.holders.is_empty() and it.global_position.distance_to(at) < 0.30 and it.mass > 0.3:
			it.global_position = Vector3(8.5, 0.5, 4)
	await stand(at.x + 0.05, -1.2, at)
	await begin()
	await glide(at + Vector3(0.02, 0.03, -0.02), 0.5)
	await wait(0.4)
	await hold()
	await glide(at + Vector3(0.1, 0.0, 0.35), 0.9)
	await wheel(4)
	await press()
	await wait(0.6)


func _oven() -> void:
	await _station("oven", 1.7, 6)


func _stove() -> void:
	await _station("stoves", 1.5, 6)


func _station(s: String, far: float, turns: int) -> void:
	var p := m._cook_at(s)
	await stand(p.x, p.y, Vector3(m.stands(s).origin.x, 0.6, m.stands(s).origin.z))
	var at := await side(s)
	await begin()
	await hold()
	await back(far, 4.0)
	var low := c.pitch
	for i in 20:
		c.pitch = lerpf(low, -0.42, smoothstep(0.0, 1.0, (i + 1) / 20.0))
		await get_tree().process_frame
	print(c.place, " ")
	await wheel(turns)
	await wait(0.5)
	print("fits: ", m.haul(s).fits, " ", at)
	await press()
	await back(0.9, 2.0)
	await wait(0.4)
