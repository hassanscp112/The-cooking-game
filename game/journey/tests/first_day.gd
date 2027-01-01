extends "res://evening/tests/save.gd"
## A piece of the first day on the open cart, with the guests that really come: nobody before the fire burns, then bowls of soup are served, eaten and paid.
## Says how many coins that makes in a minute. The soup is put into the bowls by the test, so the cooking itself isn't timed:
##   godot --headless --fixed-fps 60 res://journey/tests/first_day.tscn
const COOKING := 45.0        # seconds a cook takes for one bowl
const MINUTES := 6.0


func tests() -> Array[Callable]:
	super()
	return [_day, _clean_up]


func _day() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	g.crowd.on = true
	g.next_kids = []
	var j: Journey = k.get_node("Journey")
	await wait(12.0)
	check("nobody comes to a cold camp", g.who.is_empty())
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	j.fire._hearth().start()
	check("somebody comes when it burns", await until(func() -> bool: return not g.who.is_empty(), 40.0))
	var t := 0.0
	var busy := 0.0
	var bowl := 0
	var served := {}
	var paid := {}
	while t < MINUTES * 60.0:
		await get_tree().process_frame
		t += 1.0 / 60.0
		busy -= 1.0 / 60.0
		for h: int in e.purse.heaps:
			paid[h] = e.purse.heaps[h][1]
		if busy > 0.0:
			continue
		for n: int in e.slips:
			if n in served or not sits(n):
				continue
			var b := bowl_at(bowl % k.of("bowl").size(), Evening.SPOTS[e.slips[n].spot] + 0.02, 0.23)
			bowl += 1
			soup(b, {_heat = 78.0})
			served[n] = t
			busy = COOKING
			break
	var sum := 0
	for h: int in paid:
		sum += int(paid[h])
	check("guests eat and pay on the open cart", paid.size() >= 3 and e.today.meals >= 3, [served.size(), e.today.meals, paid])
	print("       %d bowls, %d meals, %d coins in %.0f minutes: %.1f a minute, %d on a whole day of %d minutes" % [served.size(), e.today.meals, sum, MINUTES, sum / MINUTES, sum / MINUTES * 17, 17])
