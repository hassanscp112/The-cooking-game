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
	return [_cold, _where, _run, _friend_first, _forest_wood, _strike, _tripod, _a_friend, _rolls, _half_way, _over, _clean_up]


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


## runs a lap round the fire and takes what lies there
func lap(secs := 12.0) -> void:
	var a := (c.place - Vector2(0, -5.5)).angle()
	var t := 0.0
	while t < secs and not (f.hand().held as JourneyLoad).full() and CampFire.KINDS.any(func(q: String) -> bool: return j.fire.wanted(q) > 0):
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		a += dt * 1.1
		var r := 4.0
		var best := j.fire.near(Vector3(c.place.x, 0, c.place.y), 2.4)
		if best >= 0:
			r = lerpf(4.0, Vector2(CampFire.scatter()[best].at.origin.x, CampFire.scatter()[best].at.origin.z + 5.5).length(), 0.8)
		var to := Vector2(0, -5.5) + Vector2.from_angle(a) * r
		c.place = c.place.move_toward(to, 5.0 * dt)
		var ahead := Vector2(0, -5.5) + Vector2.from_angle(a + 0.5) * r
		f.look_to(Vector3(ahead.x, 0.7, ahead.y))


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
	check("nobody lays wood without a ring", not h.takes(CampFire.timbers()[0]) and h.closed)
	await wait(6.0)
	check("nobody comes", g.who.is_empty())


func _where() -> void:
	var bad := []
	var spots := CampFire.scatter()
	for i in spots.size():
		var o: Vector3 = spots[i].at.origin
		var q := Vector2(o.x, o.z)
		for b in k.blocks:
			if Vector2(b.x, b.y).distance_to(q) < b.z + 0.05:
				bad.append([i, spots[i].kind, o, "in", b])
		if k.table_gap(q) < 0.2:
			bad.append([i, spots[i].kind, o, "under a table"])
		if q.distance_to(Vector2(0, -5.5)) > 7.0:
			bad.append([i, "far"])
	check("everything lies where one can get at it", bad.is_empty(), bad)
	c.place = Vector2(0.2, -1.5)
	await at(Vector3(0, 0.4, -5.5), c.place)
	await wait(0.3)
	await shot("1_outline")
	c.place = Vector2(-3.4, -9.6)
	await at(Vector3(0.8, 0.2, -5.0), c.place)
	await shot("1b_round_it")


func _run() -> void:
	var i := j.fire.near(Vector3(2.0, 0, -3.5), 9.0)
	var o: Vector3 = CampFire.scatter()[i].at.origin
	await at(o, Vector2(o.x, o.z) + (Vector2(o.x, o.z) - Vector2(0, -5.5)).normalized() * 0.9)
	await wait(0.2)
	check("one can take the first piece", job() == "journey_load.gd", job())
	await hold(0.05)
	await wait(0.7)
	await calm()
	var l := f.hand().held as JourneyLoad
	check("it is on both arms", l != null and f.other().held == l and l.has.size() >= 1, l)
	await shot("2_first")
	await lap()
	await wait(0.5)
	check("running fills the arms", l.full() and l.shown.all(func(m: MeshInstance3D) -> bool: return m.visible), l.has.size())
	check("and only what the fire needs", CampFire.KINDS.all(func(q: String) -> bool: return l.count(q) <= CampFire.NEED[q]), l.has)
	await shot("3_full")
	await _throw()                                           # between two tests the hands are emptied


func _throw() -> void:
	await at(j.fire.global_position, Vector2(0.4, -7.0))
	await wait(0.4)
	check("they can be thrown in", job() == "journey_lay.gd", [job(), f._hit, f.state, c.place, f.hand().held])
	await hold(0.05)
	await wait(0.75)
	await shot("4_flying")
	await calm()
	check("twelve pieces lie there, and the hands are free", Array(j.fire.filled).count(1) == 12 and f.hand().held == null and f.other().held == null and k.of("build_load").is_empty(), j.fire.filled)
	check("not yet a fire place", not j.fire.complete() and h.closed)
	await wait(0.4)
	await shot("5_half")


## somebody else was quicker with this piece: then it is in their arms and not in mine
func _friend_first() -> void:
	var i := j.fire.near(Vector3(0, 0, -5.5), 9.0)
	var a := k.new_id()
	var b := k.new_id()
	j.act("open", [a, Transform3D(Basis(), Vector3(1, 0.6, -8.5)), i])
	j._do_open(77, b, Transform3D(Basis(), Vector3(-1, 0.6, -8.5)), i)
	await wait(0.05)
	check("one piece is never in four arms", (k.thing(a) as JourneyLoad).has.size() == 1 and (k.thing(b) as JourneyLoad).has.is_empty())
	await wait(1.2)
	check("put down it stays together", k.thing(a).global_position.y > -0.1)
	j.throw_in("lay", b)
	j.throw_in("lay", a)
	await calm()
	check("and is one more piece in the fire", Array(j.fire.filled).count(1) == 13 and k.of("build_load").is_empty(), j.fire.filled)


## firewood from the forest does it too
func _forest_wood() -> void:
	var need := j.fire.missing("log")
	var w := k.get_node("Woods") as Woods
	var id := k.new_id()
	w.act("open", [id, Transform3D(Basis(), Vector3(0.5, 0.8, -7.4))])
	var a := k.thing(id) as Armful
	for i in need:
		a.add(CampFire.timbers()[i % 4])
	j.throw_in("wood", id)
	await wait(1.0)
	check("an armful from the forest fills the logs", need > 0 and j.fire.missing("log") == 0, need)
	if k.thing(id):
		k.remove_item(id)
	var o: Vector3 = CampFire.scatter()[j.fire.near(Vector3(0, 0, -5.5), 9.0)].at.origin
	await at(o, Vector2(o.x, o.z) + (Vector2(o.x, o.z) - Vector2(0, -5.5)).normalized() * 0.9)
	await wait(0.2)
	await hold(0.05)
	await wait(0.6)
	await lap()
	check("the rest is on the arms, and no number is left", CampFire.KINDS.all(func(q: String) -> bool: return j.fire.wanted(q) == 0), [CampFire.KINDS.map(func(q: String) -> int: return j.fire.wanted(q)), f.hand().held, c.place])
	await at(j.fire.global_position, Vector2(-0.4, -7.0))
	await wait(0.4)
	await shot("6_last_ones")
	await hold(0.05)
	await wait(0.6)
	await calm()
	await wait(0.6)
	check("all of it is there, and doesn't burn", j.fire.complete() and h.wood.size() == 8 and h.wood.all(func(b: Hearth.Burning) -> bool: return not b.late and b.lit == 0.0) and h.flame == 0.0 and not h.closed, [j.fire.filled, h.wood.size()])
	await shot("8_laid")


func _strike() -> void:
	await at(j.fire.global_position + Vector3.UP * 0.1, Vector2(0.1, -6.45))
	await wait(0.4)
	check("one can strike a spark", job() == "journey_strike.gd", job())
	await hold(0.05)
	await calm()
	check("a click is one strike", j.fire.glow > 0.2 and j.fire.glow < 0.5, j.fire.glow)
	f.grip = true
	await wait(0.4)
	var n := 0
	while j.fire.glow < 1.0 and n < 40:
		await drag(Vector2(0.17 if n % 2 == 0 else -0.17, 0), 0.12)
		n += 1
		if n == 2:
			await shot("9_strike")
	check("three or four strikes, and it glows", j.fire.glow >= 1.0 and n >= 2 and n < 10, n)
	check("not yet a fire", not j.fire.burns)
	f.grip = false
	await wait(0.9)
	await shot("10_catches")
	await until(func() -> bool: return j.fire.burns, 2.0)
	await wait(0.12)
	await shot("11_whoosh")
	check("it burns by itself", j.fire.burns and Journey.warm() and h.flame > 0.5 and not h.cold, [j.fire.blown, h.flame])
	await wait(1.0)
	await shot("11b_burns")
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
	var id := k.new_id()
	j.act("open", [id, Transform3D(Basis(), Vector3(1, 0.6, -8.2)), 0])
	for i in range(1, 6):
		j.act("scoop", [id, i])
	await wait(1.0)
	var kinds := CampFire.KINDS.map(func(q: String) -> int: return (k.thing(id) as JourneyLoad).count(q))
	main.to_front()
	await wait(0.3)
	await start_again()
	await wait(0.6)
	var left := j.fire.loads()
	check("an armful on the ground is still there tomorrow", left.size() == 1 and CampFire.KINDS.map(func(q: String) -> int: return left[0].count(q)) == kinds and left[0].shown.size() == 6, left)
	j.throw_in("lay", left[0].id)
	await wait(0.4)
	main.to_front()
	await wait(0.3)
	await start_again()
	await wait(0.6)
	check("half way it goes on half way", Array(j.fire.filled).count(1) == 6 and not Journey.warm() and h.wood.is_empty() and Array(j.fire.gone).count(1) == 6, [j.fire.filled, j.fire.gone])
	j.fire.gone.fill(1)
	j.fire.mend()
	check("what got lost lies there again", CampFire.KINDS.all(func(q: String) -> bool: return range(j.fire.gone.size()).filter(func(i: int) -> bool: return j.fire.gone[i] == 0 and CampFire.scatter()[i].kind == q).size() == j.fire.missing(q)))


func _over() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.6)
	check("the endless game has its fire", not Journey.on and Journey.warm() and h.flame > 0.3 and not h.closed and k.get_node("Tripod").visible and k.of("cauldron")[0].global_position.y > 0.4, [Journey.on, Journey.warm(), h.flame, h.closed, k.get_node("Tripod").visible, k.of("cauldron")[0].global_position])
	check("and its ring", j.land().get_node("Logs").mesh != null)
