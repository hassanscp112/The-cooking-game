extends "res://evening/tests/film.gd"
## The slips of a family on the counter, and one of the children's before your eyes:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_family.tscn -- OUT_DIR


func story() -> void:
	k.get_node("Day").set_to(16.5, 2)
	var list := [["wanderer", "", "Meat. The road was long."], ["kid_spoon", "us", ""], ["kid_egg", "not_green", ""], ["kid_light", "carrot", ""]]
	for i in list.size():
		var w: Dictionary = Kids.ALL.get(list[i][1], {})
		g.next_kind = ["wanderer", "lantern", "sleeper", "nest"][i]      # somebody has to be on the way for every slip
		var m := g.call_one()
		await get_tree().process_frame
		await get_tree().process_frame
		e._slip(m, w.get("say", list[i][2]), list[i][0], i, "", w.get("draws", ""))
		e.lay_slip(m)
	await wait(1.0)
	e.papers.hidden = true
	await see("counter", Vector2(0.12, -0.72), Vector3(0.10, 1.02, 0.60), 1.0)
	e.papers.hidden = false
	for i in [1, 2]:
		var p: Vector3 = Evening.SPOTS[i] * Vector3.RIGHT + Vector3(0, 1.08, Evening.SLIP_Z)
		await see("read_%d" % i, Vector2(p.x, -0.9), p, 1.5)
