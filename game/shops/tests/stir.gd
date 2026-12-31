extends "res://market/tests/film_village.gd"
## The grocery with somebody in it: pictures at hours, and a walk under what hangs there: does it swing, is it heard, does it come to rest again?
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://shops/tests/stir.tscn -- OUT_DIR [HOUR ..]      with hours: only the pictures

var heard := {}


func story() -> void:
	m = k.get_node("Market")
	e.guests().crowd.on = false
	e.coins = 400
	e.purse.tell(400)
	enter("grocery")
	main.hud.visible = false
	var room: Shops = s.root
	room.brushed.connect(func(what: String, _at: Vector3, _f: float) -> void: heard[what] = heard.get(what, 0) + 1)
	for h: String in OS.get_cmdline_user_args().slice(1):
		(k.get_node("Day") as Day).set_to(float(h), 1)
		await see("w", spot(-2.4, 2.6), there(0.8, 1.35, -1.6), 1.5)
		await see("in_" + h, spot(-2.7, 3.4), there(0.8, 1.45, -1.6), 0.6)
		await see("buy_" + h, spot(0.9, 1.5), there(3.3, 1.15, 1.75), 1.2)
		await see("street_" + h, spot(-9.5, 13.5), there(0.0, 4.2, 0.0), 1.2)
		await see("far_" + h, spot(4.0, 40.0), there(0.5, 4.5, 0.0), 1.2)
		await see("garden_" + h, spot(-5.2, -11.5), there(-0.5, 2.0, -4.0), 1.2)
	if OS.get_cmdline_user_args().size() > 1:
		return
	var most := 0.0
	for way: Array in [[Vector2(-2.6, 0.3), Vector2(-0.4, 0.3)], [Vector2(-1.0, -2.9), Vector2(0.8, -2.9)], [Vector2(-0.4, 3.0), Vector2(-0.4, 1.7)]]:
		await see("w", spot(way[0].x, way[0].y), there(way[1].x, 2.4, way[1].y), 0.8)
		for i in 24:
			var q: Vector2 = way[0].lerp(way[1], i / 23.0)
			k.my_cook().place = spot(q.x, q.y)
			await get_tree().process_frame
			for w in room._swings:
				most = maxf(most, w.length())
		if way[0].x < -2.0:
			await see("swung", spot(-1.4, 2.6), there(-1.4, 2.7, 0.2), 0.1)
	await wait(9.0)
	var rest := 0.0
	for w in room._swings:
		rest = maxf(rest, w.length())
	print("swung %.2f m, heard %s, after nine seconds %.3f m" % [most, heard, rest])
