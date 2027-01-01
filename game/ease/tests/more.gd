extends "res://tests/beginner.gd"
## The second round of what makes life easier:   godot --headless --fixed-fps 60 res://ease/tests/more.tscn [-- _word ...]


func tests() -> Array[Callable]:
	return [_waits]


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
