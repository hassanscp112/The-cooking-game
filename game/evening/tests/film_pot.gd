extends "res://evening/tests/film_side.gd"
## The same as a short film, one piece each time: cart (seen by the cook), salt, family. What isn't between SCENE and CUT is black:
##   xvfb-run -a godot --rendering-driver opengl3 --write-movie OUT.avi --fixed-fps 30 res://evening/tests/film_pot.tscn -- . cart


func story() -> void:
	var arg := OS.get_cmdline_user_args()
	k.get_node("Day").set_to(18.6, 3)
	Kitchen.loose = false
	e.papers.hidden = true
	soup({}, 0.021 if "salt" in arg else 0.0075)
	g.next_kids = ["kid_spoon", "kid_bee"] if "family" in arg else []
	g.next_kind = "straw" if "family" in arg else "wanderer"
	var t: Traveler = g.who[g.call_one()]
	g.next_kids = []
	if "cart" in arg:
		g.next_kind = "lantern"
		g.call_one()
		look(Vector2(-0.36, -0.85), Clearing.FIRE + Vector3(-0.1, 0.95, 0.0))
		await until(func() -> bool: return t.state == "helping")
		await wait(0.6)
		scene("cart")
		await wait(15.0)
	elif "salt" in arg:
		look(Vector2(-1.25, 3.7), Clearing.FIRE + Vector3(-0.35, 1.12, 0.75))
		await until(func() -> bool: return is_instance_valid(t.cup))
		scene("salt")
		await wait(9.0)
	else:
		await until(func() -> bool: return is_instance_valid(t.cup) and t.sitting >= 0.7)
		var to: Vector3 = t.spot + Body.dir(t.yaw) * 1.7
		look(Vector2(to.x, to.z), t.spot + Vector3(0, 0.80, 0))
		await wait(0.2)
		scene("family")
		await wait(10.0)
	RenderingServer.render_loop_enabled = false
	print("CUT %d" % Engine.get_process_frames())


func scene(what: String) -> void:
	RenderingServer.render_loop_enabled = true
	print("SCENE %s %d" % [what, Engine.get_process_frames()])


func until(what: Callable) -> void:
	for i in 9000:
		if what.call():
			return
		await get_tree().process_frame


func look(from: Vector2, at: Vector3) -> void:
	var c := k.my_cook()
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(from)
	await wait(0.05)
	k.flat.look_to(at)
	await wait(0.5)
	k.flat.look_to(at)
