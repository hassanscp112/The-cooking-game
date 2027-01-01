extends "res://tests/camp.gd"
## The camp, the horses and the road with a controller alone. Journeys only:
##   godot --headless --fixed-fps 60 res://tests/pad_ride.tscn -- packs rides sits fire journey       (each word can run alone, KITCHEN=1: with both carts)

var h := Thumb.new()


func _enter_tree() -> void:
	if h.get_parent() == null:
		add_child(h)


## aims at it and holds the trigger until it is done. -1: it never was
func holds_(job: String, p: Callable, done_: Callable, most := 9.0) -> float:
	h.c = c
	var there := func() -> bool: return job_() == job
	if await h.human(p, there, 5.0) < 0.0:
		print("       can't find it: ", how())
		return -1.0
	h.pull(0, true)
	await frames(3)
	check("the trigger works on it", f.working() and job_() == job, f._job.ring() if f._job is EasyJob else {})
	var n := 0
	while not done_.call() and n < most * fps():
		n += 1
		await get_tree().process_frame
	h.pull(0, false)
	await frames(4)
	return n / fps() if done_.call() else -1.0


## the sign on the cart to ROAD, tripod and pot onto it, the horse before it, and up onto the bench
func packs() -> void:
	c.stride = Stride.new()
	var before := t.cart.global_transform * (CampSign.AT + Vector3(-0.2, 0, -1.2))
	c.place = Vector2(before.x, before.z)
	c.stride.feet = Clearing.high(c.place)
	await secs(0.3)
	var turned := await holds_("a_sign.gd", func() -> Vector3: return t.board.global_position, func() -> bool: return t.packing)
	check("the sign says ROAD", turned >= 0.0, [snappedf(turned, 0.1), how()])
	await secs(0.3)
	c.place = Vector2(0.9, -2.6)
	c.stride.feet = Clearing.high(c.place)
	await secs(0.3)
	h.c = c
	var s := await holds_("a_travel_pack.gd", leg_, func() -> bool: return t.loaded())
	check("tripod and pot are packed", s > 0.0, [snappedf(s, 0.1), how()])
	await secs(0.5)
	var n := 0
	while not t.ready_for_it() and n < 30 * fps():
		n += 1
		await get_tree().process_frame
	s = await holds_("a_travel_harness.gd", func() -> Vector3: return (t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * signf(from_cart(c.head).z)), func() -> bool: return t.hitched and t.reins)
	check("the horse is harnessed", s > 0.0, [snappedf(s, 0.1), how()])
	await secs(0.5)
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.45, t.seat_at(0).origin)
	await sits()


## a short press on the bench, and off it goes
func sits() -> void:
	if not t.hitched:
		_packed(Travel.START)
		c.place = Vector2(t._pose.origin.x, t._pose.origin.z) + Vector2(2.62, 1.45)
		await secs(0.4)
		await go_to(2.62, 1.45, t.seat_at(0).origin)
	h.c = c
	await h.human(func() -> Vector3: return t.seat_at(0).origin, func() -> bool: return f.job != "" and f._job != null or f.over != null or f._touched != null, 4.0)
	await h.squeeze(0)
	await secs(1.2)
	check("on the bench", t.seats.get(1, -1) == 0, [t.seats, how(), f.job])
	await secs(0.6)
	h.left(Vector2(0, -1))
	await secs(1.5)
	h.left(Vector2.ZERO)
	check("and away", t.v > 1.0, what())
	await secs(2.5)


## all that one does with the reins
func rides() -> void:
	await ready_cart()
	h.c = c
	await secs(1.0)
	check("it stands with the sticks at rest", t.v == 0.0, what())
	h.left(Vector2(0, -1))
	await secs(3.0)
	check("the stick forwards: it trots", t.v > 3.0 and t.gait == 1, what())
	check("the picture shows a stick", PadInput.on, main.hud._way)
	var yaw := c.yaw
	h.right(Vector2(0.6, 0))
	await secs(0.5)
	h.right(Vector2.ZERO)
	check("one looks around while it goes", absf(wrapf(c.yaw - yaw, -PI, PI)) > 0.2 and t.v > 3.0, [yaw, c.yaw])
	await h.tap(JOY_BUTTON_LEFT_STICK)
	await secs(2.0)
	check("pressed in: a gallop", t.gait == 2 and t.v > Travel.TROT, what())
	h.left(Vector2.ZERO)
	await secs(5.0)
	check("let go: it comes to a stand", t.v == 0.0 and t.gait == 0, what())
	h.left(Vector2(0, -0.6))
	await secs(2.5)
	check("half the way out is slower", t.v > 0.5 and t.v < Travel.TROT * 0.75, what())
	var way_ := t.way.dir(t.s + Travel.HORSE).angle()
	h.left(Vector2(-0.6, -0.8))
	await secs(2.5)
	check("to the left it goes to the left", wrapf(t.way.dir(t.s + Travel.HORSE).angle() - way_, -PI, PI) < -0.15, [way_, t.way.dir(t.s + Travel.HORSE).angle(), what()])
	h.left(Vector2.ZERO)
	await secs(3.0)
	var was := t.s
	h.left(Vector2(0, 1))
	await secs(2.0)
	check("back", t.s < was - 1.0 and t.v < 0.0, [was, what()])
	h.left(Vector2.ZERO)
	await secs(1.6)
	await h.tap(JOY_BUTTON_A)
	await secs(2.0)
	check("a jump gets one down", not t.seats.has(1) and t.v == 0.0, what())
	h.left(Vector2(0, -1))
	await secs(0.5)
	check("and one walks", c.stride.v.length() > 1.0, c.stride.v.length())
	h.left(Vector2.ZERO)


## pictures of the ring and of the reins, into the folder OUT. Needs a screen (xvfb-run, see tests/pad_shots.gd)
func shots() -> void:
	RenderingServer.render_loop_enabled = true
	main.hud.visible = true
	c.place = Vector2(0.9, -2.6)
	await secs(0.3)
	h.c = c
	await h.human(leg_, func() -> bool: return job_() == "a_travel_pack.gd")
	await secs(0.5)
	await _snap_("ring")
	await ready_cart()
	h.left(Vector2(0, -1))
	await secs(0.4)
	h.left(Vector2.ZERO)
	for i in 12:
		await secs(0.15)
		if main.hud._way == "drive":
			await secs(0.5)
			break
	await _snap_("reins")


func _snap_(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("OUT").path_join(title + ".png"))
