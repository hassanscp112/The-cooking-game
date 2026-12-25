extends "res://evening/tests/film.gd"
## What the evening costs a phone: draws and triangles from a few places, with all its papers, coins, bundles and cozy things and without them.
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_cost.tscn -- OUT_DIR
## The whole camp may have 300 draws and 150 to 200 thousand triangles.


func story() -> void:
	for id: String in ["cushions", "lanterns", "cloths", "mittens"]:
		e.gifts.owned.append(id)
		e.gifts.came.emit(id)
	for i in 2:
		e.gifts._comes(i, ["manqal", "oven"][i])
		e.gifts.lay(["manqal", "oven"][i])
		e.gifts.slots[i].paid = 30
	e.gifts._tell_bowls()
	var who := ["wanderer", "lantern", "sleeper", "door", "nest"]
	for i in 5:
		var m := 100 + i
		e.slips[m] = {say = "Something hot, please.", by = who[i], spot = i, line = ""}
		e.papers.lay(m, e.slip_place(m))
		e.purse.lay(500 + i, Vector3(-0.6 + 0.33 * i, 1.0, 0.47), 10)
	e.coins = 180
	e.purse.tell(180)
	await wait(1.2)
	await cost("behind the counter", Vector2(0.0, -1.1), Vector3(0.0, 1.0, 0.55))
	await cost("from the road", Vector2(-1.0, 9.6), Vector3(-0.3, 0.9, 2.0))
	await cost("at the bundles", Vector2(-2.9, 5.5), Vector3(-3.3, 0.4, 7.0))
	await cost("from the fire", Vector2(1.2, 6.2), Vector3(-0.6, 0.9, 0.5))


func cost(what: String, from: Vector2, at: Vector3) -> void:
	await see(what.replace(" ", "_"), from, at, 0.4)
	var with := await count()
	var hidden: Array[Node3D] = []
	for c in [e, e.purse.jar]:
		if c.visible:
			c.visible = false
			hidden.append(c)
	var without := await count()
	for c in hidden:
		c.visible = true
	if "each" in OS.get_cmdline_user_args():                 # which part of it costs how many draws
		for m: Node in e.find_children("*", "GeometryInstance3D", true, false) + e.purse.jar.find_children("*", "GeometryInstance3D", true, false):
			if m.is_visible_in_tree():
				m.visible = false
				var less := await count()
				m.visible = true
				if less[0] != with[0]:
					print("COST    %d  %s" % [with[0] - less[0], e.get_path_to(m)])
	print("COST %-20s all %d draws, %d triangles, shadows %d draws, %d triangles | the evening's part of it: %d, %d, %d, %d" % [what, with[0], with[1], with[2], with[3], with[0] - without[0], with[1] - without[1], with[2] - without[2], with[3] - without[3]])


func count() -> Array:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await RenderingServer.frame_post_draw
	var r: RID = main.view.view.get_viewport_rid()
	var out_ := []
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out_.append(RenderingServer.viewport_get_render_info(r, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		out_.append(RenderingServer.viewport_get_render_info(r, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	RenderingServer.render_loop_enabled = false
	return out_
