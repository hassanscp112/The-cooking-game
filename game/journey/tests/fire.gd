extends "res://evening/tests/save.gd"
## The first fire, built with the hands a player has:
##   godot --headless --fixed-fps 60 res://journey/tests/fire.tscn    (SHOTS=DIR in the environment, and a screen: pictures of every step)
var j: Journey
var h: Hearth
var _shots := ""


func tests() -> Array[Callable]:
	super()
	_shots = OS.get_environment("SHOTS")
	if _shots:
		RenderingServer.render_loop_enabled = false
	return [_cold, _stones, _push, _wood, _strike, _tripod, _a_friend, _rolls, _half_way, _over, _clean_up]


func shot(n: String) -> void:
	if _shots:                                               # drawn only here: needs --fixed-fps 60
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_shots + "/" + n + ".png")
		RenderingServer.render_loop_enabled = false


func at(p: Vector3, from: Vector2) -> void:
	c.place = from
	for i in 20:
		f.look_to(p)
		await get_tree().process_frame


func hold(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false


func drag(by: Vector2, secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.drag += by * get_process_delta_time() / secs


func calm() -> void:
	await until(func() -> bool: return f.state in [FlatHands.FREE, FlatHands.CARRY] and j.fire._flying.is_empty(), 4.0)
	await wait(0.2)


func job() -> String:
	return f._job.get_script().resource_path.get_file() if f._job else f.job


func heap(what: String) -> Vector3:
	return j.fire._heaps[what].global_position + Vector3.UP * 0.12


func _cold() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	await wait(1.0)
	check("nothing burns", not Journey.warm() and h.flame == 0.0 and Clearing.fire_power() == 0.0 and Clearing.fire_glow() == 0.0)
	check("no wood, no pot, no tripod", h.wood.is_empty() and not k.get_node("Tripod").visible and k.of("cauldron")[0].global_position.y < -20.0)
	check("the ladle lies on the cart", absf(thing("ladle").global_position.y - 1.08) < 0.12, thing("ladle").global_position)
	check("nobody lays wood without a ring", not h.takes(CampFire.timbers()[0]))
	await wait(6.0)
	check("nobody comes", g.who.is_empty())


func _stones() -> void:
	await at(heap("stones"), Vector2(2.2, -8.55))
	check("the stones can be taken", job() == "journey_load.gd", job())
	await hold(0.05)
	await wait(0.5)
	await shot("1_stones_fly")
	await wait(0.8)
	await calm()
	var l1 := f.hand().held as JourneyLoad
	check("both arms are full", l1 != null and f.other().held == l1 and l1.full() and l1.shown.all(func(m: MeshInstance3D) -> bool: return m.visible))
	await shot("2_stones")
	await at(j.fire.global_position, Vector2(0.4, -6.75))
	await wait(0.4)
	check("they can be laid", job() == "journey_lay.gd", job())
	await hold(0.05)
	await wait(0.75)
	await shot("3_ring_falls")
	await calm()
	check("a ring, and the hands are free", j.fire.stones == 1 and f.hand().held == null and f.other().held == null and k.of("stone_load").is_empty())
	await shot("4_ring")


func _push() -> void:
	var p := j.fire.to_global(j.fire.ring_place(CampFire.LAST).origin)
	var out := (p - j.fire.global_position).normalized()
	await at(p, Vector2(p.x + out.x * 0.8, p.z + out.z * 0.8))
	check("the last one can be pushed", job() == "journey_push.gd", job())
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0, -0.22), 0.3)
	f.grip = false
	await wait(0.1)
	await shot("5_push")
	await calm()
	check("half a push closes the ring", j.fire.stones == 2 and j.fire.closes == 1.0, j.fire.closes)
	j.fire.stones = 1
	j.fire.closes = 0.0
	await at(p, c.place)
	await hold(0.05)
	await calm()
	check("a click does it too", j.fire.stones == 2 and j.fire.closes == 1.0, j.fire.closes)


func _wood() -> void:
	await at(heap("kindling"), Vector2(-3.7, -6.7))
	check("leaves and wood can be taken", job() == "journey_load.gd", job())
	await hold(0.05)
	await wait(1.3)
	await calm()
	await shot("6_wood")
	await at(j.fire.global_position, Vector2(-0.5, -6.75))
	await wait(0.4)
	check("and laid", job() == "journey_lay.gd", job())
	await hold(0.05)
	await wait(0.7)
	await shot("7_wood_falls")
	await calm()
	check("they lie in the ring, and don't burn", j.fire.kindled and h.wood.size() >= 6 and h.wood.all(func(b: Hearth.Burning) -> bool: return not b.late and b.lit == 0.0) and h.flame == 0.0, h.wood.map(func(b: Hearth.Burning) -> Array: return [b.late, b.lit, b.slot, b.t.log, b.burnt]))
	await shot("8_laid")


func _strike() -> void:
	await at(j.fire.global_position + Vector3.UP * 0.1, Vector2(0.1, -6.45))
	await wait(0.4)
	check("one can strike a spark", job() == "journey_strike.gd", job())
	await hold(0.05)
	await calm()
	check("a click is one strike", j.fire.glow > 0.05 and j.fire.glow < 0.4, j.fire.glow)
	f.grip = true
	await wait(0.4)
	var n := 0
	while j.fire.glow < 1.0 and n < 40:
		await drag(Vector2(0.17 if n % 2 == 0 else -0.17, 0), 0.12)
		n += 1
		if n == 4:
			await shot("9_strike")
	check("some strikes later it glows", j.fire.glow >= 1.0 and n > 4 and n < 30, n)
	await wait(1.0)
	await shot("10_blow")
	check("not yet a fire", not j.fire.burns)
	await wait(1.6)
	f.grip = false
	check("it burns", j.fire.burns and Journey.warm() and h.flame > 0.2 and not h.cold, [j.fire.blown, h.flame])
	await wait(1.0)
	await shot("11_burns")
	await calm()
	check("and the hands are free again", not j.fire.flints.visible and f.state == FlatHands.FREE, f.state)
	check("the wood carries it", h.wood.all(func(b: Hearth.Burning) -> bool: return b.lit > 0.0) and Clearing.fire_power() > 0.3)


func _tripod() -> void:
	var b := j.fire._bundle.global_position
	await at(b, Vector2(b.x + 0.2, b.z - 1.1))
	await wait(0.3)
	check("the poles can be opened", job() == "journey_poles.gd", job())
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0.35, 0), 0.4)
	await wait(0.2)
	await shot("12_poles")
	await drag(Vector2(0.7, 0), 0.6)
	f.grip = false
	await wait(0.45)
	await shot("13_pot_goes_up")
	await wait(1.5)
	await calm()
	var pot: Item = k.of("cauldron")[0]
	check("the tripod stands, and the pot hangs", j.fire.up and k.get_node("Tripod").visible and pot.global_position.y > 0.4 and pot.global_position.distance_to(j.fire.global_position) < 1.6, pot.global_position)
	check("the ladle belongs in it", thing("ladle").home.origin.distance_to(pot.global_position) < 1.0)
	c.place = Vector2(1.6, -8.2)
	await at(j.fire.global_position + Vector3.UP * 0.7, c.place)
	await wait(0.6)
	await shot("14_done")


## somebody who comes later, or a saved game
func _a_friend() -> void:
	var w := j.pack()
	j.fire.burns = false
	j.fire.poles = 0.0
	j.unpack(w)
	check("it is the same for a friend", j.fire.burns and j.fire.up and not h.cold)
	main.to_front()
	await wait(0.3)
	check("the menu has its own fire", not Journey.on and h.flame > 0.0 and k.get_node("Tripod").visible)
	await start_again()
	await wait(0.6)
	check("saved, it still burns and hangs", Journey.warm() and j.fire.up and k.of("cauldron")[0].global_position.y > 0.4)


## the travel part moves the cart with all that lies on it
func _rolls() -> void:
	var was := {}
	for it in k.items:
		if it.holders.is_empty():
			was[it.id] = it.global_transform
	var board := thing("board")
	var crate: Node3D = (k.get_node("Pantry") as Pantry).crates[0]
	var there := crate.global_position
	var pose := Transform3D(Basis(Vector3.UP, 0.5), Vector3(3, 0.2, 6))
	for i in 30:
		j.carry(Transform3D.IDENTITY.interpolate_with(pose, (i + 1) / 30.0))
		await get_tree().process_frame
	check("board, crate and cart ride along", board.global_position.distance_to(pose * (was[board.id] as Transform3D).origin) < 0.01 and crate.global_position.distance_to(pose * there) < 0.01 and j.cart.global_position.distance_to(pose * OpenCart.PARKED.origin) < 0.01 and j.rolls(), [board.global_position, pose * (was[board.id] as Transform3D).origin, crate.global_position, pose * there, j.cart.global_position, pose * OpenCart.PARKED.origin])
	check("the pot over the fire doesn't", k.of("cauldron")[0].global_position.distance_to((was[k.of("cauldron")[0].id] as Transform3D).origin) < 0.1)
	j.carry(Transform3D.IDENTITY)
	await wait(0.6)
	var off := []
	for id: int in was:
		if k.thing(id) and k.thing(id).global_position.distance_to((was[id] as Transform3D).origin) > 0.03 and k.thing(id).kind != "ladle":
			off.append([k.thing(id).kind, k.thing(id).global_position, was[id].origin])
	check("parked again everything is in its place", off.is_empty() and not j.rolls() and crate.global_position.distance_to(there) < 0.001, off)


func _half_way() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	await wait(0.4)
	j.act("load", ["stones", k.new_id(), Transform3D(Basis(), Vector3(1, 0.6, -7.5))])
	await wait(1.5)
	check("put down it stays a bundle", k.of("stone_load").size() == 1 and k.of("stone_load")[0].global_position.y > -0.1)
	j.act("lay", [k.of("stone_load")[0].id])
	j.act("push", [1.0])
	main.to_front()
	await wait(0.3)
	await start_again()
	await wait(0.6)
	check("half way it goes on half way", j.fire.stones == 2 and not j.fire.kindled and not Journey.warm() and h.wood.is_empty())


func _over() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.6)
	check("the endless game has its fire", not Journey.on and Journey.warm() and h.flame > 0.3 and not h.closed and k.get_node("Tripod").visible and k.of("cauldron")[0].global_position.y > 0.4, [Journey.on, Journey.warm(), h.flame, h.closed, k.get_node("Tripod").visible, k.of("cauldron")[0].global_position])
	check("and its ring", j.land().get_node("Logs").mesh != null)
