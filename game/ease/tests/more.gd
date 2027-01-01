extends "res://tests/beginner.gd"
## The second round of what makes life easier:   godot --headless --fixed-fps 60 res://ease/tests/more.tscn [-- _word ...]


func tests() -> Array[Callable]:
	return [_waits, _claims]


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
