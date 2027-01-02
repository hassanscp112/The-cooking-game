extends "res://tests/run.gd"
## Two things at once, one in each hand:
##   godot --headless --fixed-fps 60 res://tests/arms.tscn

var l: Liquids


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	OnTable.ladle(k)
	OnTable.loose(k)
	l = k.get_node("Liquids")
	await wait(0.3)
	var only := OS.get_cmdline_user_args()
	for f: Callable in [_teapot_first, _glass_first, _swapping, _swaps_too_early, _put_both, _left_works, _soup, _a_click_takes, _one_goes_over, _with_a_finger, _catching, _big_pot, _to_a_traveler, _nothing_lost]:
		if only and String(f.get_method()) not in only:
			continue
		await f.call()
		for h in k.my_cook().hands:
			k.release(h)
		k.tidy()
		await wait(0.5)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func fill(it: Item, what: Dictionary, degrees := 80.0) -> void:
	l.brews[it.id] = Brew.new(what, degrees)


func ml(it: Item) -> float:
	return l.brews[it.id].amount()


func right() -> Item:
	return k.my_cook().hands[0].held


func left() -> Item:
	return k.my_cook().hands[1].held


func swap() -> void:
	k.flat.swap = true
	await wait(0.4)


## presses there and keeps pressing
func press_at(p: Vector3) -> void:
	await look_at_place(func() -> Vector3: return p)
	k.flat.grip = true


func _teapot_first() -> void:
	var q := thing("quri")
	var g := thing("glass", 0)
	await stand(-1.0)
	fill(q, {tea = 300.0, water = 60.0})
	await pick(q, Vector3(0, 0.05, 0))
	check("the teapot is in the right hand", right() == q and left() == null)
	await look(g, Vector3(0, 0.05, 0))
	await click()
	await wait(0.6)
	check("a click on a glass, and the left hand has it", right() == q and left() == g, [right(), left()])
	check("nothing was poured by the click", ml(q) > 359.0 and ml(g) < 0.5, [ml(q), ml(g)])
	var c := k.my_cook()
	var side := c.facing().inverse() * (g.global_position - c.head)
	check("it waits at the left", side.x < -0.12 and side.z < -0.25, side)
	check("and stands upright", g.global_basis.y.y > 0.97, g.global_basis.y)
	await press_at(Vector3(-0.7, 0.95, 0.0))
	await wait(1.5)
	check("keep pressing and it runs", k.flat.working() and k.flat.job == "raise", k.flat.job)
	var at := g.global_position
	await drag(Vector2(0, -0.30), 0.5)
	await wait(1.2)
	check("the glass holds still meanwhile", g.global_position.distance_to(at) < 0.01, g.global_position.distance_to(at))
	k.flat.grip = false
	await wait(0.8)
	check("tea is in the glass", ml(g) > 25.0, ml(g))
	check("and next to nothing beside it", ml(g) + ml(q) > 352.0, [ml(g), ml(q)])
	check("both are still in your hands", right() == q and left() == g)


func _glass_first() -> void:
	var q := thing("quri")
	var g := thing("glass", 3)
	await stand(-2.05, -0.05)
	fill(q, {tea = 300.0, water = 60.0})
	await pick(g, Vector3(0, 0.05, 0))
	check("the glass is in the right hand", right() == g)
	await look(q, Vector3(0, 0.06, 0))
	await click()
	await wait(0.7)
	check("the teapot comes into the right one, the glass goes over", right() == q and left() == g, [right(), left()])
	await press_at(Vector3(-0.7, 0.95, 0.0))
	await wait(2.5)
	k.flat.grip = false
	await wait(0.6)
	check("and it pours", ml(g) > 25.0, ml(g))


func _swapping() -> void:
	var a := thing("carrot", 1)
	await stand(-0.6)
	await pick(a)
	await look(thing("pot"), Vector3(0, 0.05, 0))
	check("a carrot over the pot goes in", k.flat.job == "drop", k.flat.job)
	await stand(-0.6)
	var o := thing("onion")
	await look(o, Vector3.ZERO)
	check("an onion is taken as well", k.flat.job == "take", k.flat.job)
	await click()
	await wait(0.6)
	check("one in each hand", held() == o and k.flat.second() == a, [held(), k.flat.second()])
	await swap()
	check("the other one leads", held() == a and k.flat.second() == o, [held(), k.flat.second()])
	check("and both stay where they are", right() == a and left() == o)


## Q while a bowl still fills by itself: the hand that leads now has an onion in it, and an onion has no inside. A release build stopped there without a word
func _swaps_too_early() -> void:
	var c := k.my_cook()
	var pot := thing("pot")
	var bowl := thing("bowl", 1)
	fill(bowl, {})
	for x: Array in [[c.hands[0], bowl], [c.hands[1], thing("onion")]]:
		x[0].grip = x[1].easy_grip(x[0].side, Vector3.ZERO, Vector3.BACK)
		k.grab(x[0], x[1], x[0].grip)
	await wait(0.4)
	await look_at_place(func() -> Vector3: return pot.global_position + Vector3.UP * 0.12)
	await wait(0.5)
	check("the bowl would be filled", k.flat.job == "dip out", k.flat.job)
	k.flat.grip = true
	await wait(0.05)
	k.flat.grip = false
	await wait(0.3)
	check("and fills by itself", k.flat._job._busy and k.flat._posing)
	await swap()
	var on := k.flat.jobs.filter(func(j: HandJob) -> bool: return j.get("_busy") is bool and j._busy).map(func(j: HandJob) -> String: return j.title())
	check("with the onion leading nothing goes on", k.flat.second() == bowl and k.flat.hand().held == thing("onion") and on.is_empty() and not k.flat._posing, [k.flat.job, k.flat.hand().held, on, k.flat._posing])


func _put_both() -> void:
	var a := thing("carrot", 1)
	var o := thing("onion")
	await stand(-0.6)
	await pick(a)
	await look(o, Vector3.ZERO)
	await click()
	await wait(0.6)
	await put(-0.30, 0.25)
	await wait(0.3)
	check("the last one is put down first", o.holders.is_empty() and absf(o.global_position.x + 0.30) < 0.12, o.global_position)
	check("then the other one leads", held() == a, held())
	await put(-0.55, 0.30)
	await wait(0.3)
	check("and is put down next", a.holders.is_empty() and held() == null and absf(a.global_position.x + 0.55) < 0.12, a.global_position)


## what the left hand has works too: it goes over into the right one by itself
func _left_works() -> void:
	var kn := thing("knife")
	var m := thing("mushroom")
	var c := thing("carrot")
	await stand(-0.5)
	await pick(m)
	await look(kn, Vector3(0, 0, 0))
	await click()
	await wait(0.6)
	check("mushroom and knife", held() == kn and k.flat.second() == m, [held(), k.flat.second()])
	await look(c, Vector3(0, 0, 0))
	check("the knife cuts", k.flat._job != null and k.flat._with == kn.holders[0].number, [k.flat.job, k.flat._with])
	var before := k.items.size()
	k.flat.grip = true
	await wait(0.2)
	await drag(Vector2(0, 0.35), 0.4)
	k.flat.grip = false
	await wait(1.0)
	check("with the right hand", right() == kn, right())
	check("there are two pieces now", k.items.size() > before or c.cuts > 0, [before, k.items.size()])
	check("and the mushroom is still in the other one", left() == m, left())


func _soup() -> void:
	var pot := thing("pot")
	var ladle := thing("ladle")
	var b := thing("bowl", 1)
	OnTable.ladle(k, 0.12)                                   # beside that bowl, not across it
	await stand(0.25)
	fill(pot, {water = 2600.0})
	await pick(b, Vector3(0.0, 0.03, 0.0))
	check("a bowl", held() == b, held())
	await look(ladle, ladle.card.grips[0].bar)
	check("the ladle is taken too", k.flat.job == "take" and k.flat.over == ladle, [k.flat.job, k.flat.over])
	await click()
	await wait(0.7)
	check("ladle right, bowl left", right() == ladle and left() == b, [right(), left()])
	fill(ladle, {water = 90.0})
	await press_at(Vector3(0.7, 0.95, 0.1))
	var least := 1.0
	var most := 0.0
	for i in 54:
		await get_tree().process_frame
		if Vector2(ladle.global_position.x - b.global_position.x, ladle.global_position.z - b.global_position.z).length() > 0.13:      # once it is there it begins to pour by itself
			least = minf(least, ladle.global_basis.y.y)
			most = maxf(most, 66.0 - ml(ladle))
	check("the ladle stays level on its way there and loses nothing", least > 0.97 and most < 1.0, [least, most])
	check("keep pressing: into the bowl", k.flat.job == "pour" and k.flat.working(), k.flat.job)
	await drag(Vector2(0, 0.5), 0.6)
	await wait(1.2)
	k.flat.grip = false
	await wait(0.7)
	check("the soup is in the bowl", ml(b) > 62.0, ml(b))


func _a_click_takes() -> void:
	var j := thing("jug")
	var b := thing("bowl", 1)
	await stand(0.5)
	fill(j, {water = 900.0}, 20.0)
	await pick(j, Vector3(0, 0.12, 0))
	await look(b, Vector3(0, 0.03, 0))
	check("a full jug pours into a bowl on the table", k.flat.job == "pour", k.flat.job)
	await click()
	await wait(0.6)
	check("a click takes the bowl instead", right() == j and left() == b and ml(b) < 1.0, [right(), left(), ml(b)])


func _one_goes_over() -> void:
	var o := thing("onion", 1)
	await stand(-0.5)
	await pick(o)
	check("in the right hand", right() == o)
	await swap()
	check("alone it goes over into the left one", left() == o and right() == null and held() == o, [right(), left()])
	var c := k.my_cook()
	check("and waits there", (c.facing().inverse() * (o.global_position - c.head)).x < -0.1)
	await put(-0.1, 0.35)
	await wait(0.3)
	check("the left hand puts it down", o.holders.is_empty() and absf(o.global_position.x + 0.1) < 0.12, o.global_position)
	check("then the right hand leads again", k.flat.lead == 0)


func _with_a_finger() -> void:
	var was_big := get_window().size
	get_window().size = Vector2i(1600, 720)                    # as wide as a phone: in a square the buttons lie on your hands
	await wait(0.2)
	main.hud.touch = true
	main.hud.cooking(true)
	var q := thing("quri")
	var g := thing("glass", 2)
	await stand(-1.0)
	fill(q, {tea = 300.0, water = 60.0})
	await look(q)
	await _tap_on(q.global_transform * Vector3(0, 0.05, 0))
	check("a tap takes the teapot", held() == q, held())
	await look(g, Vector3(0, 0.0, 0))
	await _tap_on(g.global_transform * Vector3(0, 0.05, 0))
	check("a tap on a glass takes it as well", held() == q and k.flat.second() == g or held() == g and k.flat.second() == q, [held(), k.flat.second()])
	var was := held()
	await look_at_place(func() -> Vector3: return Vector3(-0.7, 0.95, 0.4))
	await wait(0.4)
	await _tap_on(k.flat.second().global_transform * k.flat.second().shapes_middle())
	check("a tap on what the other hand has: that one leads", held() != was and held() != null, held())
	var p := _on_glass(Vector3(-0.62, 0.93, 0.1))
	_finger(3, p, 1)
	await wait(2.4)
	check("a finger that stays down pours", k.flat.working(), k.flat.job)
	_finger(3, p, -1)
	await wait(0.6)
	check("into the glass", ml(g) > 20.0, [ml(g), ml(q), right(), left()])
	get_window().size = was_big
	main.hud.touch = false
	main.hud.cooking(true)
	main.touch.used = false


func _tap_on(p: Vector3) -> void:
	var s := _on_glass(p)
	_finger(3, s, 1)
	await wait(0.08)
	_finger(3, s, -1)
	await wait(0.7)


func _catching() -> void:
	var o := thing("onion")
	var c := thing("carrot", 1)
	await stand(-0.5)
	await pick(c)
	var me := k.my_cook()
	k.claim(o)
	o.global_position = me.head + me.facing() * Vector3(0.1, 0.0, -2.2)
	o.reset_physics_interpolation()
	o.fly(me.facing() * Vector3(0, 1.2, 7.0), Vector3.ZERO)
	await wait(0.8)
	check("the empty hand catches what flies by", held() == o and k.flat.second() == c, [held(), k.flat.second()])


func _big_pot() -> void:
	var pot := thing("pot")
	var c := thing("carrot", 1)
	fill(pot, {})
	await stand(-0.2)
	await pick(c)
	await look(pot, Vector3(0.198, 0.13, 0))
	check("nobody takes a pot with one hand", k.flat.job != "take", k.flat.job)
	await stand(-0.2)
	await put(-0.1, 0.35)
	await wait(0.3)
	check("with that hand empty again", held() == null, held())
	await look(pot, Vector3(0.0, 0.05, -0.17))
	await click()
	await wait(0.7)
	check("with two it goes", right() == pot and left() == pot, [right(), left()])
	check("it doesn't count as a second thing", k.flat.second() == null and not k.flat.one_free())
	await swap()
	check("and swapping does nothing then", right() == pot and left() == pot)
	await put(0.0, -0.22)
	await wait(0.6)
	check("both hands let go", right() == null and left() == null)


## somebody hungry sits by the fire: you go there with something, a click on them, and it goes from your hand into theirs
func _to_a_traveler() -> void:
	var g: Guests = k.get_node("Guests")
	g.coming = false
	var q := thing("quri")
	for n in 3:
		g.next_kind = ["door", "knight", "sleeper"][n]
		var t: Traveler = g.who[g.call_one()]
		t.new_run()
		t.skip_to(t.spot, t.yaw, true, "")
		t.wait_here()
		await wait(0.6)
		var c := k.my_cook()
		var to := g.wants_at(t)
		c.place = Vector2(to.x, to.z) + Vector2(-0.35 if n else 0.0, -0.95)
		c.yaw = PI
		await wait(0.4)
		var it := thing("bowl", 1) if n == 1 else thing("glass", n)
		fill(it, {"broth": 300.0, "#carrot": 4} if n == 1 else {tea = 60.0, water = 40.0, sugar = 6.0}, 70.0)
		if n == 0:
			fill(q, {tea = 200.0})
			k.grab(k.my_cook().hands[0], q, q.easy_grip(1.0, Vector3(0, 0.05, 0), Vector3.BACK))
			await wait(0.3)
		var h := k.my_cook().hands[int(n != 2)]
		k.grab(h, it, it.easy_grip(h.side, Vector3(0, 0.03, 0), Vector3.BACK))
		await wait(0.5)
		check("something for them in the hand", h.held == it and g.wants(t, it), [h.held, t.state])
		await look_at_place(func() -> Vector3: return t.global_transform * t.puppet.joint("chest"))
		check("pointing at them: give it", k.flat.job == "give", [k.flat.job, g.wants_at(t).snappedf(0.01), k.my_cook().place])
		await click()
		var s := 0.0
		while h.held == it and s < 3.0:
			await wait(0.05)
			s += 0.05
		check("a click, and they have it", h.held == null and t.bowl == it and s < 2.2, [s, h.held, t.bowl, t.state])
		await wait(0.4)
		if n == 0:
			check("the teapot stays in the other hand", right() == q and k.flat.hand().held == q, right())
		check("both hands are free for the next thing", k.flat.state in [FlatHands.FREE, FlatHands.CARRY], k.flat.state)
		await wait(0.5)
		t.queue_free()
		g.who.erase(t.number)
		if n == 0:
			k.release(k.my_cook().hands[0])
		k.tidy()
		await wait(0.4)


## quick and without a plan: whatever one does, nothing hangs in the air afterwards
func _nothing_lost() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	await stand(-0.4)
	for i in 60:
		var it: Item = k.items[r.randi() % k.items.size()]
		if it.kind == "walnut" or it.inside or it.afloat or it.global_position.distance_to(Vector3(-0.4, 0.95, 0)) > 1.4:
			continue
		k.flat.look_to(it.global_position + Vector3.UP * 0.02)
		await get_tree().process_frame
		k.flat.grip = true
		await wait(r.randf_range(0.02, 0.5))
		if r.randf() < 0.3:
			k.flat.drag += Vector2(r.randf_range(-0.2, 0.2), r.randf_range(-0.1, 0.3))
		k.flat.grip = false
		if r.randf() < 0.25:
			k.flat.swap = true
		await wait(r.randf_range(0.02, 0.5))
	await wait(1.0)
	var c := k.my_cook()
	for h in c.hands:
		if h.held:
			check("the hand is at what it holds", h.shown.origin.distance_to(h.held.drawn() * h.leads().origin) < 0.06 and h in h.held.holders, [h.held.kind, h.shown.origin.distance_to(h.held.drawn() * h.leads().origin)])
			check("which is near you", h.held.global_position.distance_to(c.head) < 1.2, h.held.global_position.distance_to(c.head))
	for it in k.items:
		check("nobody else has a hand on it", it.holders.all(func(h: Hand) -> bool: return h.held == it), it.kind)
