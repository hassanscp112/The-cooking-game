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


func drag(by: Vector2, secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.drag += by * get_process_delta_time() / secs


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


## walks to one of these on the ground and takes it with a click
func fetch(kind: String) -> FirePiece:
	var it: FirePiece = null
	var far := 99.0
	for o in j.fire.pieces(kind):
		var d := Vector2(o.global_position.x, o.global_position.z).distance_to(c.place)
		if o.holders.is_empty() and d < far:
			far = d
			it = o
	if it == null:
		return null
	var o := it.global_transform * it.shapes_middle()
	var away := (c.place - Vector2(o.x, o.z)).normalized()
	await at(o, Vector2(o.x, o.z) + away * 0.85)
	await wait(0.15)
	await hold(0.05)
	await wait(0.6)
	await calm()
	return it


## and lays what the leading hand has
func lay(slot: int, shot_ := "") -> void:
	var o := j.fire.to_global(j.fire.slot_place(slot).origin)
	var out := Vector2(o.x, o.z + 5.5).normalized()
	await at(o, Vector2(0, -5.5) + out * 1.45)
	await wait(0.15)
	if job() != "journey_lay.gd":
		print("  no lay: ", [slot, job(), f.hand().held, f._hit.get("position"), o, c.place])
	await hold(0.05)
	if shot_:
		await wait(0.55)
		await shot(shot_)
	await wait(0.8)
	await calm()


func filled() -> int:
	return CampFire.slots() - Array(j.fire.filled).count(0)


func open_gap(kind: String) -> int:
	for i in CampFire.slots():
		if CampFire.slot_kind(i) == kind and j.fire.filled[i] == 0:
			return i
	return -1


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
	for it in j.fire.pieces():
		var o := it.global_position
		var q := Vector2(o.x, o.z)
		for b in k.blocks:
			if Vector2(b.x, b.y).distance_to(q) < b.z + 0.05:
				bad.append([it.id, it.kind, o, "in", b])
		if k.table_gap(q) < 0.2:
			bad.append([it.id, it.kind, o, "under a table"])
		if o.distance_to(CampFire.scatter()[it.number()].at.origin) > 0.08:
			bad.append([it.kind, it.number(), "has moved", o, CampFire.scatter()[it.number()].at.origin])
	check("everything lies where one can get at it", bad.is_empty() and j.fire.pieces().size() == CampFire.slots() + 2, bad)
	c.place = Vector2(0.2, -1.5)
	await at(Vector3(0, 0.4, -5.5), c.place)
	await wait(0.3)
	await shot("1_outline")
	c.place = Vector2(-3.4, -9.6)
	await at(Vector3(0.8, 0.2, -5.0), c.place)
	await shot("1b_round_it")
	await at(Vector3(2.4, 0.0, -4.7), Vector2(1.5, -5.6))
	await shot("1c_stones")
	await at(Vector3(1.0, 0.0, -3.5), Vector2(0.2, -2.6))
	await shot("1d_leaves")


## in the ring every stone lies against both its neighbours, whichever goes where: measured on the shapes one sees
func _touch() -> void:
	var worst := 0.0
	for order in 3:
		var pts := []
		for i in CampFire.STONES:
			var n: int = (i * [1, 3, 7][order] + order) % CampFire.STONES
			var t := CampFire.ring_place(i) * Transform3D(Basis.from_scale(Vector3(CampFire.widen(i), 1, 1)))
			var all := PackedVector3Array()
			var v: PackedVector3Array = (FirePiece.look(n).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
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
	var s := await fetch("stone")
	check("a stone is in both hands", f.hand().held == s and f.other().held == s, [f.hand().held, f.other().held, job()])
	await shot("2_stone")
	var number := s.number()
	await lay(0, "3_laying")
	check("it lies in its gap, and the hands are free", j.fire.filled[0] == number + 1 and k.thing(FirePiece.FIRST + number) == null and f.hand().held == null, [j.fire.filled, f.hand().held])
	for i in 5:
		await fetch("stone")
		await lay(i + 1)
		if i == 3:
			await shot("4_five")
	check("six stones", filled() == 6, j.fire.filled)
	await fetch("stick")
	var one := f.hand().held as FirePiece
	await at(j.fire.global_position, Vector2(0.3, -7.1))
	await wait(0.2)
	check("no wood before the leaves", one != null and one.what() == "stick" and job() != "journey_lay.gd", [one, job()])
	await fetch("log")
	check("one in each hand", f.hand().held is FirePiece and f.other().held is FirePiece and f.hand().held != f.other().held, [f.hand().held, f.other().held])
	await shot("5_wood_in_both")


## somebody else was quicker with this gap: then the piece stays in the hand
func _friend_first() -> void:
	var a := j.fire.pieces("leaf")[0]
	var b := j.fire.pieces("leaf")[1]
	var i := open_gap("leaf")
	var mine := a.number() + 1
	j.lay(a.id, i)
	j.lay(b.id, i)
	await wait(0.1)
	check("two never lie in one gap", j.fire.filled[i] == mine and is_instance_valid(b) and k.thing(b.id) == b, j.fire.filled)
	var s := j.fire.pieces("stone")[0]
	s.global_position = Vector3(0.6, 0.7, -8.3)
	s.settle()
	await wait(1.0)
	check("a stone that falls just lies there", s.global_position.y > -0.1 and s.stays() == INF, s.global_position)


func _rest() -> void:
	await fetch("leaf")
	await shot("6_leaves_in_hand")
	await lay(open_gap("leaf"), "7_leaves")
	await fetch("leaf")
	await lay(open_gap("leaf"))
	check("three handfuls of leaves", j.fire.missing("leaf") == 0, j.fire.filled)
	await wait(6.0)
	var seen := 0
	for i in CampFire.slots():
		seen += int(CampFire.slot_kind(i) == "leaf" and j.fire._slots[i].visible and j.fire._slots[i].material_override == CampFire._tinder)
	check("and one sees them there", seen == 3, seen)
	await fetch("stick")
	var next := j.fire.pieces("stick").filter(func(q: Item) -> bool: return q.holders.is_empty())[0] as FirePiece
	var beside := next.global_position + Vector3(0.05, -next.global_position.y, 0.05)
	await at(beside, Vector2(beside.x + 0.5, beside.z - 0.7))
	await wait(0.2)
	check("pointing beside a stick is enough for the other hand", f.job == "take" and f.over is FirePiece, [f.job, f.over, f._hit.get("collider")])
	await fetch("stick")
	check("two sticks in two hands", f.hand().held is FirePiece and f.other().held is FirePiece, [f.hand().held, f.other().held])
	await lay(open_gap("stick"), "8_stick")
	await lay(open_gap("stick"))
	check("both lie there", j.fire.missing("stick") == 1 and f.hand().held == null and f.other().held == null, [j.fire.filled, f.hand().held, f.other().held])
	await fetch("log")
	await lay(open_gap("log"), "8b_log")
	check("a log too", j.fire.missing("log") == 3, j.fire.filled)
	while j.fire.missing("stone") > 0:
		var was := filled()
		await fetch("stone")
		await lay(open_gap("stone"))
		if filled() == was:
			break
	check("the ring is closed", j.fire.missing("stone") == 0, [j.fire.filled, f.hand().held])
	while j.fire.near(j.fire.global_position, 20.0):
		var it := j.fire.near(j.fire.global_position, 20.0)
		j.lay(it.id, j.fire.gap(it.what(), it.global_position, c.place))
	await wait(0.2)
	check("all of it is there, and doesn't burn", j.fire.complete() and h.wood.size() == 7 and h.wood.all(func(b: Hearth.Burning) -> bool: return not b.late and b.lit == 0.0) and h.flame == 0.0 and not h.closed, [j.fire.filled, h.wood.size()])
	await at(j.fire.global_position, Vector2(0.4, -7.2))
	await shot("8_laid")
	await at(j.fire.global_position, Vector2(0.9, -4.0))
	await shot("8c_laid_front")


func _strike() -> void:
	var one := await fetch("flint")
	var two := await fetch("flint")
	check("a flint in each hand", one != two and f.hand().held is FirePiece and f.other().held is FirePiece, [f.hand().held, f.other().held])
	await at(j.fire.global_position + Vector3.UP * 0.1, Vector2(0.1, -4.35))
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
			var mid: Vector3 = f._job._mid()
			check("both flints are at the leaves", f.hand().held.drawn().origin.distance_to(mid) < 0.25 and f.other().held.drawn().origin.distance_to(mid) < 0.25, [mid, f.hand().held.drawn().origin, f.other().held.drawn().origin])
			await shot("9_strike")
	check("three or four strikes, and it glows", j.fire.glow >= 1.0 and n >= 2 and n < 10, n)
	check("not yet a fire", not j.fire.burns)
	f.grip = false
	await wait(0.9)
	await shot("10_catches")
	await until(func() -> bool: return j.fire.burns, 4.0)
	await wait(0.7)
	await shot("11_small_flames")
	check("it burns by itself, small at first", j.fire.burns and Journey.warm() and h.flame < 0.5 and h.flame > 0.05 and not h.cold, [j.fire.blown, h.flame])
	await wait(4.5)
	await shot("11b_burns")
	await calm()
	check("and then it is a good fire", h.flame > 0.7, h.flame)
	check("the flints are still in the hands", f.state == FlatHands.CARRY and f.hand().held is FirePiece and f.other().held is FirePiece, f.state)
	check("the wood carries it", h.wood.all(func(b: Hearth.Burning) -> bool: return b.lit > 0.0) and Clearing.fire_power() > 0.3)


## poles and pot lie beside the fire: over it they go by hand, one after the other
func _tripod() -> void:
	var t := k.get_node("Travel") as Travel
	var ground := Vector3(0.6, 0.0, -3.6)
	for i in 2:                                              # the flints first
		await at(ground + Vector3(0.25 * i, 0, 0), Vector2(0.6, -2.7))
		await press()
	check("the hands are free", f.hand().held == null and f.other().held == null, f.state)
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
		var it := j.fire.near(j.fire.global_position, 20.0, "stone")
		j.lay(it.id, j.fire.gap("stone", it.global_position, c.place))
	var moved := j.fire.pieces("log")[0]
	moved.global_position = Vector3(1.0, 0.3, -8.0)
	moved.settle()
	var n := moved.id
	await wait(1.0)
	main.to_front()
	await wait(0.3)
	check("the menu has no loose stones", k.items.all(func(it: Item) -> bool: return not it is FirePiece))
	await start_again()
	await wait(0.6)
	check("half way it goes on half way", filled() == 6 and not Journey.warm() and h.wood.is_empty() and j.fire.pieces().size() == CampFire.slots() + 2 - 6, [j.fire.filled, j.fire.pieces().size()])
	check("and what somebody has moved lies where it was moved to", k.thing(n) != null and k.thing(n).global_position.distance_to(Vector3(1.0, 0.05, -8.0)) < 0.35, k.thing(n).global_position if k.thing(n) else null)


func _over() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.6)
	check("the endless game has its fire", not Journey.on and Journey.warm() and h.flame > 0.3 and not h.closed and k.get_node("Tripod").visible and k.of("cauldron")[0].global_position.y > 0.4, [Journey.on, Journey.warm(), h.flame, h.closed, k.get_node("Tripod").visible, k.of("cauldron")[0].global_position])
	check("and its ring", j.land().get_node("Logs").mesh != null)
