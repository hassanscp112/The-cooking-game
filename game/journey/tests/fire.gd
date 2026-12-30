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
	return [_cold, _where, _touch, _build, _friend_first, _rest, _strike, _tripod, _a_friend, _rolls, _half_way, _over, _clean_up]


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


## a short click, and what it starts comes to its end
func press() -> void:
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.1)
	await calm()


func calm() -> void:
	await until(func() -> bool: return f.state in [FlatHands.FREE, FlatHands.CARRY], 4.0)
	await wait(0.2)


func job() -> String:
	return f._job.get_script().resource_path.get_file() if f._job else f.job


## walks to the nearest load on the ground and takes it with a click
func fetch(wood := false) -> FireLoad:
	var it := j.fire.near(Vector3(c.place.x, 0, c.place.y), 20.0, wood)
	if it == null:
		return null
	var o := it.global_transform * it.shapes_middle()
	var away := (c.place - Vector2(o.x, o.z)).normalized()
	await at(o, Vector2(o.x, o.z) + away * 0.95)
	await wait(0.15)
	await hold(0.05)
	await wait(0.6)
	await calm()
	return it


## holds the button until this is so, or so many seconds. `at_`: pictures then, from your eyes and from beside
func held(done: Callable, most: float, name_: String, at_: Array, eye := Vector3.INF, to := Vector3.ZERO) -> float:
	var secs := 0.0
	_hands_were = []
	f.grip = true
	while not done.call() and secs < most:
		await get_tree().process_frame
		secs += get_process_delta_time()
		_watch()
		for n in at_.size():
			if secs >= at_[n] and secs - get_process_delta_time() < at_[n]:
				await shot("%s_%d" % [name_, n])
				if eye != Vector3.INF:
					await look(eye, to, "%s_from_%d" % [name_, n])
	for i in 24:
		await get_tree().process_frame
		_watch()
	check("nobody is held fast when it is done", not f.working(), [name_, f.state])
	f.grip = false
	await wait(0.1)
	return secs


## what the hands do all the time: the longest arm, and how fast a hand or what it has jumps
var arm := 0.0
var leap := 0.0
var _hands_were := []
var _when := ""


func _watch() -> void:
	var now := []
	for n: Hand in c.hands:
		now.append(n.global_transform.origin - c.head)
		var a := n.global_position.distance_to(c.shoulder(n.side))
		if a > arm:
			arm = a
			_when = "%s %s %s" % [n.number, job(), n.global_position]
	if _hands_were:
		for i in 2:
			leap = maxf(leap, (now[i] as Vector3).distance_to(_hands_were[i]))
	_hands_were = now


func look(eye: Vector3, to: Vector3, name_: String, wide := 60.0) -> void:
	if _shots == "":
		return
	main.set_process(false)
	main.title_cam.fov = wide
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.title_cam.look_at_from_position(eye, to)
	await shot(name_)
	main.set_process(true)
	c.camera.make_current()
	main.view.use_camera(c.camera)


func filled() -> int:
	return CampFire.slots() - Array(j.fire.filled).count(0)


func _cold() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	await wait(1.0)
	check("nothing burns", not Journey.warm() and h.flame == 0.0 and Clearing.fire_power() == 0.0 and Clearing.fire_glow() == 0.0)
	var t := k.get_node("Travel") as Travel
	check("no wood, no tripod, the poles and the pot lie beside it", h.wood.is_empty() and not t.stands() and t.poles.where == "" and t.pot.where == "" and t.pot.global_position.distance_to(j.fire.global_position) < 2.0 and t.poles.global_position.distance_to(j.fire.global_position) < 2.6, [t.poles.global_position, t.pot.global_position])
	check("the ladle lies on the cart", absf(thing("ladle").global_position.y - 1.08) < 0.12, thing("ladle").global_position)
	check("nobody lays wood without a ring", not h.takes(CampFire.timbers()[0]) and h.closed)
	await wait(6.0)
	check("nobody comes", g.who.is_empty())


func _where() -> void:
	var bad := []
	for it in j.fire.loads():
		var o := it.global_position
		var q := Vector2(o.x, o.z)
		for b in k.blocks:
			if Vector2(b.x, b.y).distance_to(q) < b.z + 0.15:
				bad.append([it.id, it.kind, o, "in", b])
		if k.table_gap(q) < 0.2:
			bad.append([it.id, it.kind, o, "under a table"])
		if o.distance_to(j.fire.lies(it.number()).origin) > 0.05 or it.global_basis.y.y < 0.99:
			bad.append([it.kind, it.number(), "has moved", o, j.fire.lies(it.number()).origin])
	check("everything lies where one can get at it", bad.is_empty() and j.fire.loads().size() == 4, bad)
	c.place = Vector2(0.2, -1.5)
	await at(Vector3(0, 0.4, -5.5), c.place)
	await wait(0.3)
	await shot("1_outline")
	c.place = Vector2(-3.4, -9.6)
	await at(Vector3(0.8, 0.2, -5.0), c.place)
	await shot("1b_round_it")
	for i in 4:
		var o := j.fire.lies(i).origin
		var to := (o - j.fire.global_position).normalized()
		await at(o + Vector3.UP * 0.3, Vector2(o.x + to.x * 1.2, o.z + to.z * 1.2))
		await shot("1c_load_%d" % i)


## in the ring every stone lies against both its neighbours, whichever goes where: measured on the shapes one sees
func _touch() -> void:
	var worst := 0.0
	for order in 3:
		var pts := []
		for i in CampFire.STONES:
			var n: int = (i * [1, 3, 7][order] + order) % CampFire.STONES
			var t := CampFire.ring_place(i) * Transform3D(Basis.from_scale(Vector3(CampFire.widen(i), 1, 1)))
			var all := PackedVector3Array()
			var v: PackedVector3Array = (FireLoad.look(n).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for a in range(0, v.size(), 3):                  # the middles of the edges too
				for q in 3:
					all.append(t * v[a + q])
					all.append(t * ((v[a + q] + v[a + (q + 1) % 3]) * 0.5))
			pts.append(all)
		for i in CampFire.STONES:
			var a := CampFire._turn(i + 1) + 0.3
			var line := Vector3(cos(a), 0, sin(a))
			var side := line.cross(Vector3.UP)
			var reach := [INF, INF]                          # how far from the line between them each of the two stays
			for e in 2:
				for p: Vector3 in pts[(i + e) % CampFire.STONES]:
					if p.dot(line) > 0.0:
						reach[e] = minf(reach[e], absf(p.dot(side)))
			worst = maxf(worst, reach[0] + reach[1])
	check("every stone touches the next one", worst < 0.004, "%.1f mm" % (worst * 1000.0))


func _build() -> void:
	c.place = Vector2(0.4, -2.4)
	var t0 := Engine.get_process_frames()
	var s := await fetch()
	check("a stack of stones is in both arms", f.hand().held == s and f.other().held == s and s.pieces().size() == 4, [f.hand().held, f.other().held, job()])
	await shot("2_stack")
	await look(c.head + c.facing() * Vector3(1.5, -0.2, -1.2), c.head + Vector3.DOWN * 0.6, "2_stack_from")
	var way := j.fire.global_position - Vector3(c.place.x, 0, c.place.y)
	await at(j.fire.global_position, c.place)
	check("the ring says what to do", job() == "journey_ring.gd", [job(), f.job, way.length()])
	await shot("2b_ring")
	var fire := j.fire.global_position
	var eye := fire + Vector3(-1.9, 1.2, 1.6)
	var secs := await held(func() -> bool: return filled() == 4, 6.0, "3_stones", [0.35, 0.55, 0.68, 0.80, 1.0], eye, fire + Vector3.UP * 0.35)
	check("one hold, and four stones lie there", filled() == 4 and secs < 3.2, [filled(), secs])
	check("side by side", _run_of(4), j.fire.filled)
	check("the hands are free", f.hand().held == null and f.other().held == null, [f.hand().held, f.other().held])
	await wait(0.3)
	await shot("4_four")
	s = await fetch()
	await at(j.fire.global_position, c.place)
	f.grip = true
	await until(func() -> bool: return j.fire.missing("stone") <= 5, 4.0)
	f.grip = false
	await wait(0.6)
	check("let go: two lie there, and you still have the rest", filled() == 6 and f.hand().held == s and f.other().held == s and s.pieces().size() in [1, 2], [filled(), s.pieces(), f.hand().held, f.other().held, f.state])
	await shot("4b_rest_of_it")
	await _put_down()


## a half stack can be put down, and taken up again
func _put_down() -> void:
	var s := f.hand().held as FireLoad
	await at(Vector3(-2.4, 0.0, -9.3), Vector2(-1.9, -8.6))
	await press()
	await wait(0.8)
	check("a half stack stands on the ground", s.holders.is_empty() and s.global_basis.y.y > 0.98 and absf((s.global_transform * FireLoad.rest(s.pieces()[0])).origin.y - Clearing.high(Vector2(s.global_position.x, s.global_position.z))) < 0.06, [s.holders, s.global_transform, s.pieces()])
	await shot("4c_put_down")


## do these many lie side by side?
func _run_of(n: int) -> bool:
	var breaks := 0
	for i in CampFire.STONES:
		breaks += int((j.fire.filled[i] > 0) != (j.fire.filled[(i + 1) % CampFire.STONES] > 0))
	return breaks == 2 and range(CampFire.STONES).filter(func(i: int) -> bool: return j.fire.filled[i] > 0).size() == n


## somebody else was quicker with this gap: then the piece stays in the load
func _friend_first() -> void:
	var i := j.fire.gap("leaf", c.place)
	j.lay(11, i)
	j.lay(12, i)
	await wait(0.1)
	var w := k.thing(FireLoad.FIRST + 3) as FireLoad
	check("two never lie in one gap", j.fire.filled[i] == 12 and 12 in w.pieces() and 11 not in w.pieces(), [j.fire.filled, w.pieces()])
	j.fire.set_down(j.fire.gap("leaf", c.place), 12)
	check("what I have laid is no longer in my arm", 12 not in w.pieces())
	await wait(2.8)
	check("unless the host never says so", 12 in w.pieces(), w.pieces())
	var s := j.fire.near(j.fire.global_position, 20.0)
	s.shelve(false)
	s.global_position = Vector3(0.6, 0.5, -8.3)
	s.settle()
	await wait(3.5)
	check("a stack that falls stands there again", s.global_position.y > -0.1 and s.stays() == INF and s.global_basis.y.y > 0.95, s.global_transform)
	await at(s.global_position, Vector2(0.6, -9.4))
	await shot("5_fallen")


func _rest() -> void:
	var w := await fetch(true)
	check("the wood is in one arm", f.hand().held == w and f.other().held == null, [f.hand().held, f.other().held])
	await shot("6_wood_in_arm")
	await look(c.head + c.facing() * Vector3(1.0, -0.1, -1.3), c.head + Vector3.DOWN * 0.5, "6_wood_from")
	await at(j.fire.global_position, c.place)
	check("the ring says what to do", job() == "journey_wood.gd", job())
	arm = 0.0
	leap = 0.0
	var fire := j.fire.global_position
	var me := Vector3(c.place.x - fire.x, 0, c.place.y - fire.z).normalized()
	var secs := await held(func() -> bool: return j.fire.missing("log") == 0, 8.0, "7_wood", [0.55, 0.75, 1.05, 1.35, 1.65, 1.95, 2.35, 2.75], fire + me.rotated(Vector3.UP, 1.2) * 1.9 + Vector3.UP * 1.1, fire + Vector3.UP * 0.35 + me * 0.4)
	check("leaves, sticks and logs in one hold", j.fire.missing("leaf") == 0 and j.fire.missing("stick") == 0 and j.fire.missing("log") == 0 and secs < 4.6, [secs, j.fire.filled])
	print("       wood: %.2f s, longest arm %.2f (%s), fastest hand %.2f m a picture" % [secs, arm, _when, leap])
	check("nothing is left in the arm", f.hand().held == null and k.thing(FireLoad.FIRST + 3) == null)
	arm = 0.0
	leap = 0.0
	while j.fire.near(Vector3(c.place.x, 0, c.place.y), 20.0):
		var was := filled()
		await fetch()
		await at(j.fire.global_position, c.place)
		secs = await held(func() -> bool: return f.hand().held == null, 6.0, "8_stones_%d" % was, [0.5, 0.8] if was > 15 else [])
		if filled() == was or f.hand().held:
			break
	print("       stones: longest arm %.2f (%s), fastest hand %.2f m a picture" % [arm, _when, leap])
	check("the ring is closed", j.fire.missing("stone") == 0, [j.fire.filled, f.hand().held])
	await wait(0.2)
	check("all of it is there, and doesn't burn", j.fire.complete() and h.wood.size() == 7 and h.wood.all(func(b: Hearth.Burning) -> bool: return not b.late and b.lit == 0.0) and h.flame == 0.0 and not h.closed, [j.fire.filled, h.wood.size()])
	check("nothing lies about any more", j.fire.loads().is_empty())
	await at(j.fire.global_position, Vector2(0.4, -7.2))
	await shot("8_laid")
	await at(j.fire.global_position, Vector2(0.9, -4.0))
	await shot("8c_laid_front")


func _strike() -> void:
	await at(j.fire.global_position + Vector3.UP * 0.1, Vector2(-0.6, -4.1))
	await wait(0.4)
	check("one can strike a spark", job() == "journey_spark.gd", job())
	await shot("9_before")
	var fire := j.fire.global_position
	var w := j.fire.pack()
	arm = 0.0
	leap = 0.0
	await hold(0.05)
	await calm()
	check("a click is one stroke", j.fire.glow > 0.2 and j.fire.glow < 0.5 and j.fire.striker == 0, [j.fire.glow, j.fire.striker])
	var secs := await held(func() -> bool: return j.fire.glow >= 1.0, 6.0, "9_strike", [0.30, 0.52, 0.80, 1.05, 1.22], fire + Vector3(1.6, 0.8, 0.9), fire + Vector3(0.0, 0.25, 0.3))
	check("two more, and it glows", j.fire.glow >= 1.0 and secs < 3.4, secs)
	print("       spark: longest arm %.2f (%s), fastest hand %.2f m a picture" % [arm, _when, leap])
	check("the flints lie beside the ring again", j.fire.striker == 0, j.fire.striker)
	j.fire.unpack(w)
	await wait(0.4)
	await at(fire + Vector3.UP * 0.1, c.place)
	f.grip = true
	await until(func() -> bool: return f._job != null and f._job.also().get("beat", 1.0) < 0.12, 3.0)
	f.grip = false
	await wait(0.25)
	check("let go in the right moment, and one stroke is enough", j.fire.glow >= 1.0, j.fire.glow)
	await shot("10_big_spark")
	check("not yet a fire", not j.fire.burns)
	await until(func() -> bool: return j.fire.burns, 4.0)
	await wait(0.7)
	await shot("11_small_flames")
	check("it burns by itself, small at first", j.fire.burns and Journey.warm() and h.flame < 0.5 and h.flame > 0.05 and not h.cold, [j.fire.blown, h.flame])
	await wait(4.5)
	await shot("11b_burns")
	await calm()
	check("and then it is a good fire", h.flame > 0.7, h.flame)
	check("the hands are free", f.hand().held == null and f.other().held == null, f.state)
	check("the wood carries it", h.wood.all(func(b: Hearth.Burning) -> bool: return b.lit > 0.0) and Clearing.fire_power() > 0.3)


## poles and pot lie beside the fire: over it they go by hand, one after the other
func _tripod() -> void:
	var t := k.get_node("Travel") as Travel
	var lies := t.poles.global_transform * Vector3(0, 1.1, 0)
	await at(lies, Vector2(lies.x + 0.75, lies.z + 0.2))
	await press()
	check("the poles are in both hands", f.hand().held == t.poles and f.other().held == t.poles, [job(), f.state])
	await shot("12_poles")
	await at(j.fire.global_position + Vector3.UP * 1.0, Vector2(0.0, -4.1))
	await wait(0.4)
	await shot("12b_over_the_fire")
	await press()
	check("the poles stand", t.stands(), [t.poles.where, t.poles.spread])
	lies = t.pot.global_transform * Vector3(0, 0.45, 0)
	await at(lies, Vector2(lies.x - 0.45, lies.z + 0.75))
	await press()
	check("the pot is in the hand", f.hand().held == t.pot, [job(), f.state])
	await shot("13_pot_in_hand")
	await at(j.fire.global_position + Vector3.UP * 0.75, Vector2(0.3, -4.3))
	await wait(0.4)
	await press()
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
	for i in 6:
		j.lay(i, j.fire.gap("stone", c.place, i - 1))
	var moved := k.thing(FireLoad.FIRST + 3) as FireLoad
	moved.shelve(false)
	moved.global_position = Vector3(1.0, 0.3, -8.0)
	moved.settle()
	var n := moved.id
	await wait(1.0)
	main.to_front()
	await wait(0.3)
	check("the menu has no loose stones", k.items.all(func(it: Item) -> bool: return not it is FireLoad))
	await start_again()
	await wait(0.6)
	check("half way it goes on half way", filled() == 6 and not Journey.warm() and h.wood.is_empty() and j.fire.loads().size() == 3 and (k.thing(FireLoad.FIRST + 1) as FireLoad).pieces() == [6, 7], [j.fire.filled, j.fire.loads().size()])
	check("and what somebody has moved lies where it was moved to", k.thing(n) != null and k.thing(n).global_position.distance_to(Vector3(1.0, 0.05, -8.0)) < 0.35, k.thing(n).global_position if k.thing(n) else null)


func _over() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.6)
	check("the endless game has its fire", not Journey.on and Journey.warm() and h.flame > 0.3 and not h.closed and k.get_node("Tripod").visible and k.of("cauldron")[0].global_position.y > 0.4, [Journey.on, Journey.warm(), h.flame, h.closed, k.get_node("Tripod").visible, k.of("cauldron")[0].global_position])
	check("and its ring", j.land().get_node("Logs").mesh != null)
