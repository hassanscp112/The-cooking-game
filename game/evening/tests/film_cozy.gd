extends "res://evening/tests/film.gd"
## The small things that only make it nicer:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_cozy.tscn -- OUT_DIR


func story() -> void:
	var day: Day = k.get_node("Day")
	for id: String in ["cushions", "lanterns", "cloths", "mittens"]:
		e.gifts.owned.append(id)
		e.gifts.came.emit(id)
	g.next_kind = "sleeper"
	var m := g.call_one()
	var t: Traveler = g.who[m]
	Engine.time_scale = 6.0
	while t.state != "waiting":
		await wait(0.3)
	Engine.time_scale = 1.0
	await see("1_logs", Vector2(0.2, 2.6), Vector3(-1.6, 0.4, 5.2))
	await see("2_cloth", Vector2(-1.2, 2.6), Vector3(0.1, 0.9, 0.7))
	await see("3_behind", Vector2(0.1, -1.1), Vector3(-0.3, 0.9, -0.5))
	day.set_to(21.5, 1)
	await wait(0.3)
	await see("4_night", Vector2(-0.2, 1.6), Vector3(0.1, 1.1, 7.0))
	await see("5_road", Vector2(0.8, 10.2), Vector3(0.1, 1.1, 3.0))
	k.release(k.flat.hand()) if k.flat.hand().held else null
	var j := e.purse.jar
	await see("jar", Vector2(j.global_position.x, 1.5), j.global_position + Vector3.UP * 0.1, 0.2)
	k.flat.grip = true
	await wait(0.05)
	k.flat.grip = false
	await wait(1.4)
	await see("6_jar", Vector2(-1.0, 3.0), Vector3(-2.0, 0.9, 6.0))
