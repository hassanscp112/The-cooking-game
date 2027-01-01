extends "res://tests/film_wade.gd"
## A cook in the hay barn, in the real game: up the steps in the hay and down again, between the hens, over the sleeper, and what the hens do by the clock.
##   godot --headless --fixed-fps 60 res://village/hay/tests/run.tscn              (with a display and OUT_DIR behind --: pictures too)

var house: Transform3D
var hay: Node3D
var out := ""
var bad := 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var a := OS.get_cmdline_user_args()
	out = a[0] if a else ""
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	await frames(60)
	var v: Village = get_tree().root.find_child("Village", true, false)
	hay = v.own.hay
	house = hay.global_transform
	for part: String in ["_climbs", "_hens_flee", "_hens_come", "_sleeper", "_clock", "_cost"]:
		await call(part)
	print("all good" if bad == 0 else "%d BAD" % bad)
	get_tree().quit(mini(bad, 1))


func says(good: bool, what: String) -> void:
	print("ok   " if good else "BAD  ", what)
	bad += int(not good)


func w(x: float, z: float) -> Vector2:
	var p := house * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


func me() -> Vector3:
	return house.affine_inverse() * Vector3(c.place.x, c.stride.feet, c.place.y)


func shot(n: String) -> void:
	if out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("LOAD %s: %d draws, %d triangles" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	RenderingServer.render_loop_enabled = false


func _climbs() -> void:
	hour(15.0)
	var p := w(-5.1, 6.2)
	await put(p.x, p.y, w(-5.1, 0.0), -0.1)
	await shot("before_the_steps")
	await walk([w(-5.1, 4.0), w(-5.1, 2.0), w(-5.1, 0.0)], false, -0.2)
	await frames(30)
	says(absf(me().y - 2.0) < 0.2, "up the steps in the hay just by walking: feet %.2f m over the floor" % me().y)
	await walk([w(-4.3, 0.3), w(-3.2, 0.9)], false, -0.2)
	await frames(30)
	says(absf(me().y - 2.7) < 0.25, "and on top of the lower pile: %.2f m" % me().y)
	c.yaw = atan2(c.place.x - w(0, -0.8).x, c.place.y - w(0, -0.8).y)
	await frames(10)
	await shot("on_the_hay")
	await walk([w(-1.7, 1.6)], false, -0.3)
	var flew: bool = hay._chaff.emitting
	for i in 40:
		await get_tree().process_frame
		flew = flew or hay._chaff.emitting
	says(me().y < 0.2 and flew, "down with one step off it: feet at %.2f m, stalks fly: %s" % [me().y, flew])


func _nearest() -> float:
	var best := 99.0
	var m := me()
	for h: Dictionary in hay.hens._all:
		if h.at.y < 0.4 and h.at != Vector3.INF:
			best = minf(best, Vector2(h.at.x - m.x, h.at.z - m.z).length())
	return best


func _hens_flee() -> void:
	hour(11.0)
	var p := w(4.0, 11.0)
	await put(p.x, p.y, w(4.0, 5.0), -0.35)
	await frames(60)
	var close := 99.0
	var scared := 0
	for to: Vector2 in [w(4.0, 5.5), w(3.4, 2.6), w(3.6, 6.0), w(5.8, 6.6), w(7.6, 4.0)]:
		var t := 0
		while c.place.distance_to(to) > 0.5 and t < 300:
			t += 1
			var d := to - c.place
			c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.y), 0.1)
			f.walk = Vector2(0, -1)
			await get_tree().process_frame
			close = minf(close, _nearest())
			scared = maxi(scared, hay.hens._all.filter(func(h: Dictionary) -> bool: return h.scare > 0.5).size())
	f.walk = Vector2.ZERO
	says(close > 0.30, "running right through them the nearest hen was %.2f m from the cook's middle" % close)
	says(scared >= 2, "%d of them fluttered away at once" % scared)


func _hens_come() -> void:
	var p := w(3.4, 5.2)
	await put(p.x, p.y, w(4.0, 7.0), -0.5)
	await frames(900)
	var m := me()
	var here: int = hay.hens._all.filter(func(h: Dictionary) -> bool: return Vector2(h.at.x - m.x, h.at.z - m.z).length() < 1.6).size()
	says(here >= 2, "after standing still for 15 s, %d hens have come to look" % here)
	var seen := Vector2.ZERO
	for h: Dictionary in hay.hens._all:
		if Vector2(h.at.x - m.x, h.at.z - m.z).length() < 1.6:
			seen += w(h.at.x, h.at.z) - c.place
	c.yaw = atan2(-seen.x, -seen.y)
	c.pitch = -0.75
	await frames(20)
	await shot("hens_come")


func _sleeper() -> void:
	hour(10.0)
	var p := w(3.4, 1.0)
	await put(p.x, p.y, w(3.75, -1.6), -0.3)
	await shot("before_the_sleeper")
	var low := 9.0
	var high := -9.0
	for i in 300:
		await get_tree().process_frame
		low = minf(low, hay._breath)
		high = maxf(high, hay._breath)
	says(low < 0.1 and high > 0.85, "the hill breathes: %.2f to %.2f" % [low, high])
	await walk([w(3.7, -0.5), w(3.75, -1.6)], false, -0.4)
	says(hay._stirred > 0.0, "whoever steps on the sleeper wakes it half: %.1f s" % hay._stirred)
	await walk([w(3.0, 1.6)], false, -0.3)
	await frames(260)
	says(hay._stirred == 0.0, "and then it sleeps on")


func _clock() -> void:
	var p := w(1.5, 6.0)
	await put(p.x, p.y, w(5.2, 1.5), -0.1)
	hour(20.6)
	await frames(120)
	var on: int = hay.hens._all.filter(func(h: Dictionary) -> bool: return h.at.y > 0.5 and h.at.x > 4.7).size()
	says(on == 7, "at half past eight %d of 7 sit on the ladder" % on)
	var gap := 9.0
	for i in 7:
		for j in i:
			gap = minf(gap, hay.hens._all[i].at.distance_to(hay.hens._all[j].at))
	says(gap > 0.30, "no two on one place: %.2f m" % gap)
	await shot("evening")
	hour(7.0)
	await frames(120)
	on = hay.hens._all.filter(func(h: Dictionary) -> bool: return h.at.y > 0.5).size()
	says(on == 0, "at seven in the morning %d are still up there" % on)
	for s: Array in [[9.5, 1, "in the nest", 0.36], [13.0, 3, "on the sleeper", 0.78], [14.0, 0, "on the cart's load", 3.33]]:
		hour(s[0])
		await frames(90)
		says(absf(hay.hens._all[s[1]].at.y - s[3]) < 0.12, "at %.1f one sits %s: %.2f m" % [s[0], s[2], hay.hens._all[s[1]].at.y])
	# two players whose clocks agree see the same
	var a := []
	for i in 7:
		a.append(hay.hens._does(i, 700.25)[0])
	await frames(50)
	says(range(7).all(func(i: int) -> bool: return a[i] == hay.hens._does(i, 700.25)[0]), "the same second gives the same places")


func _cost() -> void:
	hour(11.0)
	await frames(30)
	var t := Time.get_ticks_usec()
	for i in 200:
		hay.hens._process(1.0 / 60.0)
		hay._process(1.0 / 60.0)
	var each := (Time.get_ticks_usec() - t) / 200000.0
	says(each < 1.0, "hens and sleeper take %.2f ms of each frame here" % each)
