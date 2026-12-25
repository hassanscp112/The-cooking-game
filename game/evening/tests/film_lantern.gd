extends "res://evening/tests/film.gd"
## Pictures of the end of a day:   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_lantern.tscn -- OUT_DIR


func story() -> void:
	var day: Day = k.get_node("Day")
	g.next_kind = "nest"
	g.call_one()
	g.next_kind = "wanderer"
	g.call_one()
	await wait(28.0)
	day.set_to(21.6, 1)
	day.running = true
	var l: Vector3 = Clearing.LANTERNS[1]
	var from := Vector2(l.x - 0.15, l.z - 0.80)
	await see("1_aim", from, l, 0.4)
	k.flat.grip = true
	await wait(0.75)
	await shot("2_turn")
	await wait(0.75)
	k.flat.grip = false
	await shot("3_out")
	await see("4_dark", Vector2(0.4, -1.25), Vector3(0.0, 1.0, 2.0), 0.6)
	for i in 4:
		await wait(1.25)
		await shot("5_night_%d" % i)
