extends "res://tests/beginner.gd"
## The second round of what makes life easier:   godot --headless --fixed-fps 60 res://ease/tests/more.tscn [-- _word ...]


func tests() -> Array[Callable]:
	return [_waits, _claims, _shows, _misses, _tips, _tips_round, _tips_some]


## alone the world waits behind the slate, with a friend it doesn't
func _waits() -> void:
	var day: Day = k.get_node("Day")
	var ran := day.running
	day.running = true
	await stand(0.0, 1.8, Vector3(0, 1.2, 6))
	var it := thing("carrot")
	it.shelve(false) if it.shelved else null
	it.freeze = false
	it.global_position = Vector3(2.5, 2.4, 7.0)
	it.reset_physics_interpolation()
	await wait(0.1)
	check("nothing waits while you cook", not get_tree().paused)
	main.hud.show_pause(true)
	await wait(0.2)
	var was := [Day.hour, it.global_position, it.global_basis]
	await wait(2.0)
	check("alone behind the slate: the clock stands still", get_tree().paused and Day.hour == was[0], [was[0], Day.hour])
	check("and a carrot stays in the air", it.global_position == was[1] and it.global_basis == was[2] and it.global_position.y > 1.0, it.global_position)
	check("the slate itself comes up and says so", main.hud.board._in == 1.0 and _said("Everything waits"))
	main.hud.board.show_page("comfort", main.hud.board._cam, false)
	await wait(0.1)
	check("the same on its other pages", get_tree().paused)
	main.hud.show_pause(false)
	await wait(1.5)
	check("cook on: it falls and the clock goes", not get_tree().paused and it.global_position.y < 0.6 and Day.hour > was[0], it.global_position)
	main.hud.show_pause(true)
	await wait(0.3)
	k.add_cook(77, 1, "Friend")
	await wait(0.8)
	check("a friend comes in: at once it goes on", not get_tree().paused and main.hud.board.open())
	check("and the slate no longer says it waits", not _said("Everything waits"))
	main.hud.show_pause(false)
	await wait(0.2)
	main.hud.show_pause(true)
	await wait(0.3)
	check("with a friend nothing ever waits", not get_tree().paused)
	k.drop_cook(77)
	await wait(0.8)
	check("the friend is gone: now it does", get_tree().paused and _said("Everything waits"))
	main.hud.show_pause(false)
	await wait(0.1)
	main._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.1)
	check("a check has no window to lose", not get_tree().paused)
	main.lively = true
	main._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait(0.2)
	check("another window before the game: it waits", get_tree().paused)
	main._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait(0.1)
	check("back again: it goes on by itself", not get_tree().paused)
	main.lively = false
	day.running = ran


## is this written on the slate, as words or as the small ones at the right?
func _said(what: String) -> bool:
	return main.hud.board._sheet.get_children().any(func(l: Node) -> bool: return l is Chalk and what in [l.text, l.hint])


## an order has the sign of whoever cooks it
func _claims() -> void:
	var e: Evening = k.get_node("Evening")
	e.on = true
	var who := ["wanderer", "lantern", "sleeper"]
	for i in 3:
		e._slip(900 + i, "A soup, please", who[i], i)
		e.papers.lay(900 + i, e.slip_place(900 + i))
	var at := e.papers.at(900) + Vector3.UP * 0.05
	await stand(at.x, -1.1, at)
	await wait(0.3)
	check("empty hands at a slip: cook this", f.job == "claim" and main.hud._word == "Cook this", [f.job, main.hud._word])
	await click()
	await wait(0.6)
	check("a click, and it is mine", e.cook_of(900) == k.me() and e.sign_of(900) == {seat = 0, name = "You"} and e.papers.card.cook == e.sign_of(900), e.slips[900])
	check("only that one, and nothing is in the hand", e.cook_of(901) == 0 and f.hand().held == null and f.state == FlatHands.FREE)
	check("now it says give it back", main.hud._word == "Give it back", [main.hud._word, f.job])
	main.hud.orders.turn()
	await wait(0.3)
	check("seen among all orders too", main.hud.orders._cards[900].cook.get("name") == "You" and main.hud.orders._cards[901].cook.is_empty())
	main.hud.orders.turn()
	await wait(0.3)
	await click()
	await wait(0.6)
	check("once more: nobody's", e.cook_of(900) == 0)
	k.add_cook(77, 1, "Friend")
	e._claimed(900, 77)
	await wait(0.3)
	check("a friend's sign, with the name", e.sign_of(900) == {seat = 1, name = "Friend"} and main.hud._word == "Cook it instead", [e.sign_of(900), main.hud._word])
	await click()
	await wait(0.6)
	check("one can cook it instead", e.cook_of(900) == k.me())
	e._claimed(901, 77)
	k.drop_cook(77)
	await wait(0.2)
	check("a friend who has gone cooks nothing", e.cook_of(901) == 0 and e.sign_of(901).is_empty())
	await give(k.thing(6001))
	await stand(at.x, -1.1, at)
	await wait(0.3)
	check("a tool in the hand doesn't matter", f.job == "claim", [f.job, f._job, f._hit.get("collider"), e.papers.pointed()])
	await click()
	await wait(0.6)
	check("and it stays in the hand", e.cook_of(900) == 0 and f.hand().held == k.thing(6001), f.hand().held)
	await _both_empty()
	await give(thing("bread") if thing("bread") else thing("carrot"))
	await stand(at.x, -1.1, at)
	await wait(0.3)
	check("food goes to whoever wrote it", f.job != "claim", [f.hand().held.kind if f.hand().held else "-", f.job])
	await _both_empty()
	await stand(at.x, -1.1, at)
	e._claimed(900, k.me())
	var w := e.pack()
	e.unpack(w)
	check("a friend who comes later sees it", e.cook_of(900) == k.me() or not e.papers.has(900) and e.slips[900].cook == k.me(), e.slips[900])
	for i in 3:
		e.papers.lay(900 + i, e.slip_place(900 + i))
	check("who has an answer needs no cook", e.cook_of(900) == k.me())
	e.slips[900].eats = "soup"
	f._see()
	check("so the sign is gone, and nobody can take it", e.cook_of(900) == 0 and f.job != "claim", f.job)
	e._once_more(900, "Tea now", 1)
	f._see()
	check("the next wish is free", e.waits(900) and e.cook_of(900) == 0 and f.job == "claim", [e.slips[900], f.job])
	for i in 3:
		e.papers.take_away(900 + i)
		e.slips.erase(900 + i)
	e.on = false


## "look, this one": a sign on what you look at, for everybody
func _shows() -> void:
	var s := Showing.at(k)
	var it := thing("carrot")
	it.shelve(false) if it.shelved else null
	it.freeze = true
	it.global_position = Vector3(1.6, 1.0, 5.6)
	it.reset_physics_interpolation()
	await stand(0.9, 6.6, it.global_position)
	await wait(0.3)
	check("the button is not in the way alone", not main.hud.can_show())
	k.flat.shows = true
	await wait(0.15)
	check("pressed: my sign is on the carrot", s.all.has(k.me()) and s.all[k.me()].kind == "thing" and s.all[k.me()].id == it.id, s.all)
	check("and it says what that is", s.all.has(k.me()) and s.all[k.me()].word == "Carrot", s.all)
	await wait(0.3)
	check("it is drawn over it, in the picture", main.hud.signs.shown.size() == 1 and not main.hud.signs.shown[0][1], main.hud.signs.shown)
	check("the hand points there", k.flat._points > 0.0 or k.my_cook().hands[0].mood == "press", k.my_cook().hands[0].mood)
	it.global_position += Vector3(0.5, 0.3, 0)
	await wait(0.1)
	check("carried away, the sign goes along", s.place(s.all[k.me()]).distance_to(it.global_position) < 0.35)
	await stand(0.9, 6.6, Vector3(0.9, 1.0, 12.0))
	await wait(0.2)
	check("looking elsewhere: it is at the edge", main.hud.signs.shown.size() == 1 and main.hud.signs.shown[0][1], main.hud.signs.shown)
	await wait(Showing.STAYS)
	check("after some seconds it is gone", s.all.is_empty() and main.hud.signs.shown.is_empty())
	var friend := k.add_cook(77, 1, "Ali")
	friend.head = Vector3(0.9, 1.5, 9.6)
	await wait(0.2)
	check("a friend there: the phone has the button", main.hud.can_show())
	s._do_show(77, "thing", it.id, Vector3.ZERO, "Carrot")
	await wait(0.3)
	check("the friend's sign has the friend's name and colour", main.hud.signs.shown.size() == 1 and main.hud.signs.shown[0][2] == Cook.COLORS[1] and main.hud.signs.shown[0][3] == "Ali", main.hud.signs.shown)
	main._button("show")
	await wait(0.2)
	check("the phone's button does the same, and both are there", s.all.size() == 2, s.all)
	await stand(0.9, 6.6, Vector3(0.9, 1.5, 9.6))
	await wait(0.3)
	k.flat.shows = true
	await wait(0.2)
	check("a friend can be shown too", s.all[k.me()].kind == "cook" and s.all[k.me()].id == 77 and s.all[k.me()].word == "Ali", s.all)
	await stand(0.9, 6.6, Vector3(0.9, 0.0, 7.6))
	await wait(0.3)
	k.flat.shows = true
	await wait(0.2)
	check("and a bare place", s.all[k.me()].kind == "place" and s.all[k.me()].word == "", s.all)
	s._do_show(77, "thing", 99999, Vector3.ZERO, "Nothing")
	check("what is gone has no sign", not s.all.has(77))
	s._do_show(77, "thing", it.id, Vector3.ZERO, "Carrot")
	k.drop_cook(77)
	await wait(0.2)
	check("who leaves takes the sign along", not s.all.has(77))
	check("nothing is asked of a wrong kind", not s._may_show(1, "rocket", 0, Vector3.ZERO, ""))


## look at the empty place of a tool: what is missing there, who has it, where it lies
func _misses() -> void:
	var rest: ToolRest = k.get_node("Tools")
	var it: Item = k.thing(6001)
	var place := ToolRest.home_of(it).origin
	Showing.at(k).all.clear()                            # what was shown before would push the sign aside
	await _before(place)
	check("all at home: the cleaver is simply the cleaver", k.flat.over == it and Missing.now == null, [k.flat.over, k.flat.job])
	it.shelve(false)
	it.freeze = true
	it.global_position = Vector3(3.4, 0.05, 4.0)
	it.reset_physics_interpolation()
	await _before(place)
	check("gone: its empty place says what belongs there", Missing.now == it and main.hud._word == "Cleaver", [Missing.now, k.flat.over, k.flat._job, main.hud._word])
	check("and that it lies on the ground", main.hud._more == "On the ground", main.hud._more)
	check("the sign at the edge leads there", main.hud.signs.shown.size() == 1 and main.hud.signs.shown[0][1], main.hud.signs.shown)
	k.flat.grip = true
	await wait(0.1)
	k.flat.grip = false
	await wait(0.6)
	check("a click there doesn't hand you another one", k.my_cook().hands[0].held == null and k.my_cook().hands[1].held == null)
	it.freeze = false
	it.global_position = Vector3(1.0, 1.1, 5.0)
	it.freeze = true
	await wait(0.4)
	check("on a table it is only over there", main.hud._more == "Over there", [main.hud._more, k.flat.state, k.flat.over, k.flat.job, k.flat._job, k.flat._hit.get("position"), it.shelved, it.global_position])
	var friend := k.add_cook(77, 1, "Ali")
	friend.head = Vector3(4, 1.5, 6)
	k._hold(77, 0, it.id, Transform3D())
	await wait(0.5)
	check("a friend has it: that is said, in the friend's colour", main.hud._more == "Ali has it" and main.hud._tint == Cook.COLORS[1].lightened(0.45), [main.hud._more, it.holders])
	check("and the sign has the friend's hood", main.hud.signs.shown.size() == 1 and main.hud.signs.shown[0][2] == Cook.COLORS[1], main.hud.signs.shown)
	k.drop_cook(77)
	await wait(0.2)
	var mine: Item = k.thing(6003)
	mine.shelve(false)
	mine.global_position = Vector3(3.0, 0.2, 4.0)
	await _before(ToolRest.home_of(mine).origin)
	check("a kitchen knife isn't missed while another one is there", Missing.now == null and main.hud._more == "", [Missing.now, main.hud._more])
	var ladle: Item = k.thing(6013)
	if ladle:
		ladle.freeze = true
		ladle.global_position = Vector3(3.0, 1.2, 5.0)
		await _before(ladle.home.origin)
		check("the ladle's place on the cart knows, too", Missing.now == ladle, [Missing.now, k.flat.over, k.flat._job, ladle.home.origin])
	await stand(0.9, 6.6, Vector3(0.9, 1.0, 12.0))
	await wait(0.2)
	check("elsewhere nothing is missed", Missing.now == null and main.hud.signs.shown.is_empty())
	for o: Item in [it, mine, ladle]:
		if o:
			o.freeze = false
			o.global_transform = o.home
			o.reset_physics_interpolation()
	await wait(0.3)
	check("back again", it.shelved and mine.shelved)
	var wood := StaticBody3D.new()                           # a bundle that is opened takes what the dot was on with it, in the same picture
	k.flat._hit = {collider = wood, position = Vector3.ZERO, normal = Vector3.UP}
	wood.free()
	check("what was just taken away is no place to look at", Missing.look(k.flat).is_empty())


func _before(at: Vector3) -> void:
	await stand(at.x, at.z + 0.75, at)
	await wait(0.6)


## the big pot: hold on to its rim without moving, and it tips over in its ears
func _tips() -> void:
	var pot: Hung = k.thing(Tripod.POT)
	var l: Liquids = k.get_node("Liquids")
	var f := k.flat
	_soup(9000.0)
	var it := thing("carrot")
	it.shelve(false) if it.shelved else null
	it.freeze = false
	it.global_position = pot.global_position + Vector3(0.05, 0.42, 0)
	it.reset_physics_interpolation()
	await wait(1.5)
	check("a whole carrot swims in it", l.bits.of_things(pot.id).has(it.id), it.global_position - pot.global_position)
	await _at_pot(pot, 0.0)
	check("one is told how", f.job == "push" and main.hud._more == "Hold still to tip it out", [f.job, main.hud._more, main.hud._word])
	f.grip = true
	await wait(0.25)
	check("nothing at first", main.hud._ring_now.is_empty())
	await wait(0.9)
	check("holding still: a ring fills", main.hud._ring_now.get("word", "") == "Tip it out" and pot.tip == 0.0, main.hud._ring_now)
	var was: float = l.brews[pot.id].amount()
	f.grip = false
	await wait(1.0)
	check("let go before it is full: nothing happened", pot.tip == 0.0 and l.brews[pot.id].amount() > was - 30.0, [pot.tip, l.brews[pot.id].amount()])
	# a push stays a push
	await _at_pot(pot, 0.0)
	f.grip = true
	await wait(0.3)
	for i in 12:
		f.drag += Vector2(0.01, 0.0)
		await get_tree().process_frame
	await wait(2.5)
	check("whoever pushes only pushes", pot.tip == 0.0 and pot.lean.length() > 0.03, [pot.tip, pot.lean])
	f.grip = false
	await wait(2.0)
	await _once_over(pot, 0.0, it)
	await _at_pot(pot, 0.0)
	check("nothing in it: nothing is said", main.hud._more == "", main.hud._more)
	f.grip = true
	await wait(2.5)
	check("and it doesn't tip", pot.tip == 0.0)
	f.grip = false


## from every side of the fire
func _tips_round() -> void:
	for a: float in [70.0, 180.0, -125.0]:
		await _once_over(k.thing(Tripod.POT), a)


func _soup(ml: float) -> void:
	(k.get_node("Liquids") as Liquids).brews[Tripod.POT] = Brew.new({water = ml * 0.9, tomato = ml * 0.1}, 90.0)


func _once_over(pot: Hung, a: float, it: Item = null) -> void:
	var l: Liquids = k.get_node("Liquids")
	var f := k.flat
	_soup(9000.0)
	await _at_pot(pot, a)
	f.grip = true
	var far := 0.0
	var hand := 0.0
	for i in 60 * 5:
		await get_tree().process_frame
		if i > 200 and l.brews[pot.id].amount() < 40.0 and absf(pot.tip) > 1.83:
			break
		if absf(pot.tip) > 0.3:
			hand = maxf(hand, k.my_cook().hands[0].aim.origin.distance_to(pot.global_transform * Vector3(0, Hung.EARS, 0)))
		far = maxf(far, absf(pot.tip))
	var me := (pot.hanging(Vector2.ZERO).affine_inverse() * k.my_cook().head).z
	check("from %d degrees: it tips away from you" % a, far > 1.8 and signf(pot.tip) == -signf(me), [far, pot.tip, me])
	check("the handle hangs on upright", pot.bail.visible and (pot.bail.global_basis.y.normalized().y > 0.97), pot.bail.global_basis.y)
	check("the hand stays at it", hand < 0.55, hand)
	if it:
		await wait(2.0)
		check("the carrot has fallen out, too", not l.bits.of_things(pot.id).has(it.id) and it.global_position.y < 0.5, it.global_position - pot.global_position)
	check("and it is empty", l.brews[pot.id].amount() < 40.0, l.brews[pot.id].amount())
	f.grip = false
	await wait(1.6)
	check("let go: it hangs as before", pot.tip == 0.0 and not pot.bail.visible and pot.skin.mesh == pot._whole and pot.pull == Vector2.INF, [pot.tip, pot.pull])


## only some of it, and a friend does it
func _tips_some() -> void:
	var pot: Hung = k.thing(Tripod.POT)
	var l: Liquids = k.get_node("Liquids")
	var f := k.flat
	_soup(14000.0)
	await _at_pot(pot, 0.0)
	f.grip = true
	while absf(pot.tip) < 0.95:
		await get_tree().process_frame
	await wait(0.3)
	f.grip = false
	await wait(2.0)
	var left: float = l.brews[pot.id].amount()
	check("let go halfway: the rest stays in", left > 500.0 and left < 12500.0, left)
	# a friend does it, and goes in the middle of it
	pot._hear_tip(1.2)
	await wait(0.8)
	check("a friend tips it: here, too", pot.tip > 0.8, pot.tip)
	await wait(2.5)
	check("the friend is gone: it comes back by itself", pot.tip == 0.0, pot.tip)
	var big: Hung = k.thing(CampTripod.BIG)
	check("the travelers' own can't be tipped", not big.may_tip())
	big._hear_tip(1.2)
	await wait(0.4)
	check("by nobody", big.tip == 0.0)
	pot._hear_tip(NAN)
	check("nor by nonsense", pot._tip_to == 0.0)


## before the big pot, `a` degrees round it, looking at its rim
func _at_pot(pot: Hung, a: float) -> void:
	var r := deg_to_rad(a)
	var at := pot.global_position + Vector3(sin(r), 0, cos(r)) * 0.95
	await stand(at.x, at.z, pot.global_position + Vector3(sin(r) * 0.28, 0.22, cos(r) * 0.28))
	await wait(0.6)
