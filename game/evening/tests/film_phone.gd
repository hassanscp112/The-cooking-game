extends "res://evening/tests/film.gd"
## The papers on a small wide phone, with its buttons and fingers:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_phone.tscn -- OUT_DIR


func story() -> void:
	get_window().size = Vector2i(1200, 540)
	main.hud.touch = true
	main.hud.cooking(true)
	for i in 2:
		e.gifts._comes(i, ["manqal", "sack_2"][i])
		e.gifts.lay(["manqal", "sack_2"][i])
		e.gifts.slots[i].by = ["door", "sleeper"][i]
	g.next_kind = "lantern"
	var m := g.call_one()
	await wait(0.3)
	e.lay_slip(m)
	e.slips[m].say = "Dark and thick, with big pieces. No onion."
	await wait(1.0)
	var p := e.slip_place(m).origin
	await see("1_wish", Vector2(p.x, -0.95), p + Vector3.UP * 0.05)
	e._verdict(m, "Too much salt. I can taste the sea.", 2, "salty", "half")
	e._says(m)
	await see("2_answer", Vector2(p.x, -0.95), p + Vector3.UP * 0.05, 2.0)
	await see("3_note", Vector2(-2.9, 5.5), e.gifts.middle(1), 0.8)
	main.hud.board.show_page("pause", main.kitchen.my_cook().camera)
	await wait(1.0)
	await shot("4_menu")
