extends "res://journey/tests/fire.gd"
## The cart fills up, it rains, somebody sells hoops and cloth, and the cook puts them on the cart:
##   godot --headless --fixed-fps 60 res://journey/tests/roof.tscn   (SHOTS=DIR and a screen: pictures)
## ONLY=_sold,_onto_the_cart: only these steps


func tests() -> Array[Callable]:
	super()
	var all: Array[Callable] = [_begin, _full, _rain, _sold, _onto_the_cart, _more_room, _saved, _from_the_camp, _endless, _clean_up]
	var only := OS.get_environment("ONLY").split(",", false)      # ONLY=_sold,_onto_the_cart: just these
	return all.filter(func(c_: Callable) -> bool: return only.is_empty() or c_.get_method() in only or c_ in [_begin, _clean_up])


func p() -> Pantry:
	return k.get_node("Pantry")


## so many crates and sacks stand where there is no cart
func beside() -> int:
	return Array(p().stood).filter(func(q: String) -> bool: return p().line_of(q).stands.origin.y < 0.9).size()


func _begin() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	await wait(0.3)
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	h.start()
	g.crowd.on = false
	await wait(0.8)
	check("it doesn't rain on the first day", range(24).all(func(q: int) -> bool: return JourneyRain.due(1, q) == 0.0) and j.next_gift(e.gifts) != "roof")
	check("a light cart stands straight", absf(j.cart.wheels[0].rotation.x) < 0.02 and not j.cart._pan.visible)


func _full() -> void:
	p().bring(["mushroom", "meat", "garlic", "potato", "parsley", "lemon", "tomato"])
	await wait(1.5)
	var lean := absf(j.cart.wheels[0].rotation.x)
	check("nine crates: the wheels lean", p().stood.size() == 9 and lean > 0.05, [p().stood, lean])
	p().bring(["beetroot", "lentils", "chili", "dill"])
	await wait(1.5)
	check("a pan dangles, and what is too much waits beside it", j.cart._pan.visible and beside() == p().stood.size() - 10 and beside() >= 2, [p().stood, beside()])
	c.place = Vector2(3.0, -4.6)
	await at(Vector3(0.7, 0.9, -0.3), c.place)
	await wait(0.4)
	await shot("r1_full")


func _rain() -> void:
	(k.get_node("Day") as Day).set_to(16.5, 2)
	await wait(4.0)
	check("it rains on the second evening", JourneyRain.now > 0.95 and k.get_node("Journey/Rain/Drops").visible)
	await wait(4.0)
	check("the fire ducks, and burns on", h.flame < 0.62 and h.flame >= 0.3, h.flame)
	var hot := 0
	var luck := RandomNumberGenerator.new()
	luck.seed = 2
	for i in 60:
		hot += int(Wishes.pick("sleeper", e.can(), luck).want.get("heat", []) == Worth.STEAMING)
	check("most want something hot", hot > 25, hot)
	await at(Vector3(0, 0.9, -4.0), Vector2(1.4, -8.0))
	await wait(0.4)
	await shot("r2_rain")


func _sold() -> void:
	(k.get_node("Day") as Day).set_to(17.0, 2)                # tidying up between two tests puts the clock back
	check("now somebody brings the roof", j.next_gift(e.gifts) == "roof", e.gifts.slots.slice(0, 2))
	e.gifts.bring(0, "roof")
	await wait(2.4)
	check("it waits by the road", e.gifts.slots[0].how == "waits" and e.gifts.left(0) == 60)
	e.coins = 70
	e.purse.tell(70)
	var out := e.gifts.at(0)
	var b := e.gifts.bowl_at(0)
	check("right beside the cart", Vector2(out.origin.x, out.origin.z).distance_to(Vector2(-OpenCart.HALF.x, 0.4)) < 3.3, out.origin)
	await at(out * Vector3(0, 0.7, 0), flat(out * Vector3(0.3, 0, -2.3)))
	await wait(0.3)
	await shot("r3_kit")
	e.gifts._in_bowl(0, 45)
	await wait(0.6)
	check("some coins today", e.gifts.left(0) == 15 and e.coins == 25 and j.roof == Journey.NONE and not e.gifts.paid(0))
	e.gifts._in_bowl(0, 15)
	await wait(0.6)
	check("and the rest: it is paid", e.coins == 10 and e.gifts.paid(0) and j._outlines.is_empty())
	check("nobody brings a second one", j.next_gift(e.gifts) != "roof")
	await at(out * Vector3(0, 0.4, -0.3), flat(out * Vector3(0, 0, -1.2)))
	await wait(0.3)
	check("its rope can be cut", job() == "evening_rope.gd", job())
	await hold(0.05)
	await wait(0.62)
	c.place = flat(out * Vector3(1.6, 0, -1.9))
	await at(out * Vector3(0, 0.5, 0.4), c.place)
	await shot("r4_falls")
	await wait(1.4)
	check("the rope is gone: the folded roof and a shelf", j.roof == Journey.LOOSE and j.parts().size() == 2 and j._outlines.size() == 2 and "roof" in e.gifts.owned and e.gifts.slots[0].is_empty() and k.thing(Gifts.FIRST) == null, [j.roof, j.parts().size(), j._outlines.size()])
	var bad := []
	for it in j.parts():
		var low := 9.0
		for q: Vector3 in it.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var w := it.global_transform * q
			low = minf(low, w.y - Clearing.high(Vector2(w.x, w.z)))
		if low < -0.04 or low > 0.04:
			bad.append([it.number(), low])
	check("both stand on the ground, nothing in it and nothing in the air", bad.is_empty(), bad)
	await calm()
	await shot("r4_loose")
	var hood: RoofPart = j.parts().filter(func(q: RoofPart) -> bool: return q.hoop())[0]
	var top := hood.global_transform * Vector3(0, JourneyRoof.LEG + 0.25, 0)
	await look(top + hood.global_transform.basis * Vector3(1.1, 0.35, 0.75), top + Vector3(0, -0.15, 0), "r4_near")
	await look(top + hood.global_transform.basis * Vector3(0.45, 0.0, 1.35), top + Vector3(0, -0.35, 0), "r4_side")


func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## walks up to a piece and takes it
func fetch_part(kind: String) -> RoofPart:
	var it: RoofPart = null
	for o in j.parts():
		if o.kind == kind and o.holders.is_empty():
			it = o
	var m := it.global_transform * (it.shapes_middle() if not it.hoop() else Vector3(0, 0.7, JourneyRoof.BENT))
	var from := flat(m) + (c.place - flat(m)).normalized() * 0.95
	if it.hoop():                                            # beside it, not in it
		var side := (it.global_transform.basis * Vector3(0.3, 0, 1.0)).normalized()
		from = flat(m + side * 0.85)
	await at(m, from)
	await wait(0.15)
	if f.over != it:
		print("  not that one: ", [kind, f.over, job(), f._hit.get("position"), m])
	it = f.over as RoofPart
	await hold(0.05)
	await wait(0.7)
	await calm()
	check("%s: in both hands" % kind, it != null and f.hand().held == it and f.other().held == it, [f.hand().held, f.other().held, job()])
	return it


func watch(secs: float) -> void:
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		for o in c.hands:
			if f.hand().held:
				eyes = minf(eyes, o.shown.origin.distance_to(c.head))


var eyes := 9.0                              # how near a hand came to the eyes meanwhile,
var sleeve := 9.0                               # and an arm, all the time a piece is carried or put


func _process(_dt: float) -> void:
	if is_instance_valid(c) and is_instance_valid(f) and f.hand().held is RoofPart:
		for o in c.hands:
			for bone: Array in [[o.shown.origin, o.elbow], [o.elbow, c.shoulder(o.side)]]:
				sleeve = minf(sleeve, Geometry3D.get_closest_point_to_segment(c.head, bone[0], bone[1]).distance_to(c.head))


## `look_`: pictures at these moments, from your eyes and from `eye`
func pull(done: Callable, most: float, name_: String, at_: Array, eye := Vector3.INF, to := Vector3.ZERO) -> float:
	var secs := 0.0
	arms = 0.0
	f.grip = true
	while not done.call() and secs < most:
		await get_tree().process_frame
		secs += get_process_delta_time()
		for o in c.hands:
			eyes = minf(eyes, o.shown.origin.distance_to(c.head))
			if secs > 0.4 and o.global_position.distance_to(c.shoulder(o.side)) > arms:
				arms = o.global_position.distance_to(c.shoulder(o.side))
				_when = "%s at %.2f s, %s from %s" % [o.number, secs, o.global_position, c.place]
		for n in at_.size():
			if secs >= at_[n] and secs - get_process_delta_time() < at_[n]:
				print("       at %.2f: head %s looks %s, hands %s %s" % [secs, c.head, c.gaze().z, c.hands[0].shown.origin, c.hands[1].shown.origin])
				await shot("%s_%d" % [name_, n])
				if eye != Vector3.INF:
					await look(eye, to, "%s_from_%d" % [name_, n])
	for i in 24:
		await get_tree().process_frame
	f.grip = false
	await wait(0.2)
	if not done.call():
		print("       not done: ", [f._job.on if f._job is EasyJob else f._job, f._job.at_it if f._job is EasyJob else 0, f._job.spot() if f._job is EasyJob else 0, c.place, f.state, j._roof.shown if j._roof else -1.0])
	print("       %s: %.2f s, longest arm %.2f (%s)" % [name_, secs, arms, _when])
	return secs


var arms := 0.0


func _onto_the_cart() -> void:
	var it := await fetch_part("roof_hood")
	await shot("r5_roof")
	c.place = Vector2(-2.9, 2.6)
	await at(Vector3(0, 1.2, 0), c.place)
	await wait(0.5)
	await shot("r5_carried")
	await look(Vector3(-0.6, 1.9, 4.6), Vector3(-2.6, 1.2, 1.6), "r5_carried_from")
	await at(Vector3(-0.8, 1.2, 0.0), Vector2(-1.7, 2.0))
	await wait(0.4)
	await shot("r5_before")
	check("the ring says what to do", job() == "journey_roof.gd", job())
	await press()
	check("a click sets it onto the end of the cart", j.hooped() and j.pulled == 0.0 and not j.covered() and k.thing(RoofPart.FIRST) == null and f.hand().held == null, [j.stands, j.pulled, f.hand().held])
	await shot("r5_on")
	var off := []
	for q in k.items:
		if q.id < 39000 and not q.shelved and q.holders.is_empty() and q.kind not in ["bucket", "ladle", "cauldron"] and q.global_position.distance_to(q.home.origin) > 0.05:
			off.append([q.kind, q.global_position])
	check("and pushes nothing away", off.is_empty(), off)
	await at(j._roof.trail() + Vector3(0, 0.6, 0.7), Vector2(-1.6, 1.2))
	await wait(0.3)
	check("one can take hold of it again", job() == "journey_roof.gd", job())
	f.grip = true
	await until(func() -> bool: return JourneyRoof.standing(j._roof.shown, j.hung) == 2, 3.0)
	await wait(0.4)
	f.grip = false
	await wait(0.5)
	var far := j.pulled
	check("let go, and it stays as far as it is", far > 0.2 and far < 0.6 and not f.working(), [far, f.state])
	await shot("r6_half")
	await look(Vector3(-0.4, 1.7, 3.9), Vector3(-0.2, 1.6, 0), "r6_half_from")
	var w := j.pack()
	j.unpack(w)
	check("a friend who comes now sees the same", j.hooped() and j.pulled == far and j.parts().size() == 1 and not j.shelved() and absf(j._roof.shown - far) < 0.02, [j.pulled, j._roof.shown])
	await at(j._roof.trail() + Vector3(0, 0.6, 0.7), Vector2(0.0, 1.2))
	await wait(0.2)
	var secs := await pull(func() -> bool: return j.covered(), 5.0, "r6_pull", [0.4, 0.9, 1.5, 2.0], Vector3(2.2, 2.0, 4.1), Vector3(0.0, 1.6, 0))
	check("and then it is over the whole cart", j.covered() and j._cloth == null and not j.roofed() and secs < 3.4, [j.pulled, secs])
	await wait(0.5)
	await shot("r6_done")
	check("every hoop stands in its place", range(4).all(func(i: int) -> bool: return absf(j._roof._hoops[i].position.x - JourneyRoof.HOOPS[i]) < 0.001) and j._roof.shown == 1.0)
	it = await fetch_part("roof_shelf")
	await shot("r7_shelf_carried")
	await at(Vector3(JourneyRoof.RACK.x + 0.29, 1.02, 0.25), Vector2(JourneyRoof.RACK.x + 0.2, 1.9))
	await wait(0.4)
	check("the shelf has its place", job() == "journey_shelf.gd", job())
	await pull(func() -> bool: return j.shelved(), 3.0, "r7_shelf", [0.5, 0.8])
	check("no hand came right before the eyes", eyes > 0.30, eyes)
	check("and no arm, also on the way to the cart", sleeve > 0.14, sleeve)      # a sleeve is 6 cm thick and the picture begins at 6: nearer, one sees into it
	for b: Array in OpenCart.BARS:                           # it hangs from the irons under the table, and its bars end before the table's own strips
		for m: float in OpenCart.HELD + [1.0]:
			var q: Vector2 = OpenCart.SHELF + b[0].lerp(b[1], m) - Vector2(OpenCart.PARKED.origin.x, OpenCart.PARKED.origin.z)
			check("the shelf's bar lies under the table there", q.y < OpenCart.TAIL.x - 0.02 and q.y > OpenCart.FOOT.z + 0.036 and q.x < -OpenCart.HALF.x - 0.07 and q.x > -OpenCart.HALF.x - 0.01 - 2.0 * OpenCart.TAIL.y, q)
	check("the shelf is on: all of the roof is there", j.roofed() and j.shelved() and j.parts().is_empty() and j._outlines.is_empty(), [j.roof, j.stands])


## the other way round: begun at the horse's end, from the camp, in one go. And the folded roof put down on the way
func _from_the_camp() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	g.crowd.on = false
	await wait(0.6)
	j.comes_loose(Journey.roof_stands())
	await wait(1.2)
	var it := await fetch_part("roof_hood")
	await at(Vector3(-2.2, 0, 3.9), Vector2(-2.2, 2.6))
	await wait(0.3)
	await hold(0.05)
	await calm()
	await wait(1.2)
	check("put down it lies still, and not in the ground", it.holders.is_empty() and it.global_position.y > -0.1 and it.global_position.y < 1.0, [it.global_transform])
	await shot("r8_laid_down")
	await fetch_part("roof_hood")
	c.place = Vector2(2.9, -1.9)
	await at(Vector3(1.4, 1.1, -0.3), Vector2(2.2, -1.7))
	await wait(0.4)
	check("from the camp too", job() == "journey_roof.gd", job())
	var secs := await pull(func() -> bool: return j.covered(), 7.0, "r8_pull", [0.5, 0.85, 1.6, 2.6, 3.8], Vector3(-2.0, 2.0, -4.1), Vector3(0.2, 1.6, 0))
	check("in one go", j.covered() and j.hung == 1.0 and secs < 5.4 and j.dry()[1] == JourneyRoof.DRY, [j.pulled, j.hung, secs])
	await wait(0.5)
	await shot("r8_done")


func _more_room() -> void:
	await wait(1.0)
	var wait_ := p().stood.filter(func(q: String) -> bool: return p().line_of(q).stands.origin.y < 0.9)
	check("six more places, and nothing goes there by itself", j.room() == 16 and wait_.size() >= 2 and wait_.size() == j.ground.size(), [j.room(), wait_, j.ground])
	c.place = Journey.WAITS + Vector2(-0.12, 1.38)
	await at(Vector3(Journey.WAITS.x + 0.18, 0.4, 0.5), c.place)
	await wait(0.4)
	await shot("r8a_crates_wait")
	for what: String in wait_:
		if p().sack(what):                                   # a sack is a thing like any other: somebody takes it
			var it := p().sack(what)
			check("a sack stays on the ground too", it.global_position.y < 0.5 and it.home.origin.y < 0.5, [what, it.global_position])
			k.grab(c.hands[0], it, it.global_transform.affine_inverse() * c.hands[0].aim)
			await wait(1.4)
			check("once it is taken, it belongs on the shelf", it.home.origin.y > 0.95 and not j.ground.has(what), [what, it.home.origin])
			k.release(c.hands[0])
			it.global_transform = it.home
			await wait(0.6)
			continue
		var o := p().crate(what).position
		c.place = Vector2(o.x + 0.1, o.z + 1.0)
		await at(p().crate(what).gives(o).global_position, c.place)
		await wait(0.3)
		check("a click would take one of it, holding lifts all of it", job() == "journey_crate.gd" and f._job._gives != null, [what, job(), f._hit.get("position"), o])
		await shot("r8b_%s_1" % what)
		var most := 0.0
		var was := o
		f.grip = true
		for i in 125:
			await get_tree().process_frame
			var q := p().crate(what)
			most = maxf(most, was.distance_to(q.position))
			was = q.position
			for t in q.ids.map(func(n: int) -> Item: return k.thing(n)):
				if t and t.shelved and t.global_position.distance_to(q.position) > 0.35:
					most = 9.0
			if i in [15, 45, 65, 85, 105]:
				await shot("r8b_%s_%d" % [what, 2 + i / 20])
				was = p().crate(what).position               # a picture takes some frames
		f.grip = false
		await wait(0.5)
		check("both hands have lifted it onto the shelf, with what is in it, and nothing jumped", not j.ground.has(what) and p().crate(what).position.y > 0.95 and most < 0.09 and p().stood.count(what) == 1, [what, most, p().crate(what).position, p().stood])
	await shot("r8c_all_up")
	check("now nothing waits beside it", j.ground.is_empty() and beside() == 0 and p().stood.all(func(q: String) -> bool: return not Pantry.lines()[q].has("thing") or k.items.any(func(it: Item) -> bool: return it.global_position.distance_to(p().line_of(q).stands.origin) < 0.05)), p().crates.map(func(c: Pantry.Crate) -> float: return c.position.x))
	check("what is in the crates went along", p().crates.all(func(c: Pantry.Crate) -> bool: return c.gives(c.position) != null and c.gives(c.position).global_position.distance_to(c.position) < 0.35))
	(k.get_node("Day") as Day).set_to(16.5, 5)
	h.start()
	await wait(8.0)
	check("the rain finds the fire, and not the food", JourneyRain.now > 0.9 and h.wet > 0.9 and h.flame >= 0.3 and j.dry() == [Vector4.ZERO, JourneyRoof.DRY], h.flame)
	await at(Vector3(0, 1.4, -3.0), Vector2(3.6, -9.6))
	await wait(0.4)
	await shot("r9a_roof")
	await at(Vector3(0, 1.1, 0), Vector2(0, -1.6))
	await wait(0.4)
	await shot("r9c_at_the_cart")
	c.place = Vector2(1.2, 5.0)
	await at(Vector3(0, 1.4, -2.0), c.place)
	await wait(0.4)
	await shot("r9_from_the_road")
	c.place = Vector2(JourneyRoof.RACK.x - 0.76, -0.17)
	await at(Vector3(JourneyRoof.RACK.x + 0.29, 1.15, 0.15), c.place)
	await wait(0.4)
	await shot("r9b_at_the_board")
	if OS.get_environment("SHOTS"):                          # dry, in the morning and at night, and from close by
		for hour: float in [9.0, 18.4, 22.5]:
			(k.get_node("Day") as Day).set_to(hour, 6)
			Linen.soak(0.0)
			for q: Array in [["road", Vector2(2.6, 4.2), Vector3(-0.2, 1.7, 0)], ["near", Vector2(1.0, 1.7), Vector3(0.7, 2.05, 0.2)], ["in", Vector2(0.4, -1.5), Vector3(-0.3, 2.35, 0.0)]]:
				c.place = q[1]
				await at(q[2], c.place)
				await wait(0.8)
				await shot("r10_%02d_%s" % [int(hour), q[0]])
		(k.get_node("Day") as Day).set_to(16.5, 5)
		await wait(0.3)
	var clear := AABB(Vector3(OpenCart.HALF.x + 0.30, 0.95, -0.90), Vector3(0.45, 1.3, 1.5))
	check("the driver's end is free", p().crates.all(func(q: Pantry.Crate) -> bool: return not clear.has_point(q.position)))
	var was := p().crates.map(func(q: Pantry.Crate) -> Vector3: return q.position)
	var food := k.items.filter(func(it: Item) -> bool: return it.holders.is_empty() and Journey._aboard(it.global_position))
	var lay := food.map(func(it: Item) -> Vector3: return it.global_position)
	var road := Transform3D(Basis(Vector3.UP, 0.4), Vector3(6, 0.1, 3))
	for i in 20:
		j.carry(Transform3D.IDENTITY.interpolate_with(road, (i + 1) / 20.0))
		await wait(0.02)
	var behind := []
	for i in was.size():
		if p().crates[i].position.distance_to(road * was[i]) > 0.01:
			behind.append(p().crates[i].kind)
	for i in food.size():
		if food[i].global_position.distance_to(road * lay[i]) > 0.03:
			behind.append(food[i].kind)
	check("on the road every crate, what is in it, and the roof ride along", behind.is_empty() and was.size() >= 10 and j._roof.global_position.distance_to(road.origin) < 0.01, behind)
	check("and nothing is said to be dry", j.dry() == [Vector4.ZERO, Vector4.ZERO])
	await at(road * Vector3(-0.4, 1.3, 0), Vector2(5.0, 7.5))
	await wait(0.2)
	await shot("t_on_the_road")
	j.carry(Transform3D.IDENTITY)
	await wait(0.5)
	check("back again it is as before", range(was.size()).all(func(i: int) -> bool: return p().crates[i].position.distance_to(was[i]) < 0.01) and range(food.size()).all(func(i: int) -> bool: return food[i].global_position.distance_to(lay[i]) < 0.03))
	k.bring_part("Tea")
	await wait(1.2)
	check("a kettle takes a place too", j.room() == 15 and j._packed.is_empty() and j._places()[15].origin.is_equal_approx(OpenCart.PARKED * j.cart.places()[Journey.TEA].origin))
	k.bring_part("Mortars")
	await wait(1.2)
	var packed: Array = j._packed.map(func(n: Node3D) -> Vector3: return n.position)
	check("a mortar too, and one sees its crate", j.room() == 14 and packed.size() == 1 and packed[0].is_equal_approx(j._places()[14].origin), packed)
	var kettle: Item = k.of("kettle")[0]
	check("the kettle still stands", kettle.global_basis.y.y > 0.99 and kettle.global_position.distance_to(kettle.home.origin) < 0.03, [kettle.global_position, kettle.home.origin])
	for i in 20:
		j.carry(Transform3D.IDENTITY.interpolate_with(road, (i + 1) / 20.0))
		await wait(0.02)
	check("on the road the crate with its cloth rides along", j._packed.size() == 1 and j._packed[0].global_position.distance_to(road * packed[0]) < 0.01, [j._packed.map(func(n: Node3D) -> Vector3: return n.global_position), road * packed[0]])
	j.carry(Transform3D.IDENTITY)
	await wait(0.5)
	check("and stands in its place again", j._packed.size() == 1 and j._packed[0].position.is_equal_approx(packed[0]))


func _saved() -> void:
	main.to_front()
	await wait(0.3)
	check("no rain and no roof in the menu", JourneyRain.now == 0.0 and j._roof == null and j.parts().is_empty())
	await start_again()
	await wait(1.0)
	check("saved it still has its roof", j.roofed() and j._roof != null and "roof" in e.gifts.owned and beside() == 0)


func _endless() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.5)
	(k.get_node("Day") as Day).set_to(16.5, 2)
	await wait(2.0)
	check("in the endless game it never rains, and nobody sells a roof", JourneyRain.now == 0.0 and not Gifts.there(Worth.gift("roof")) and h.wet == 0.0 and e.gifts.next_one() != "roof", e.gifts.next_one())
