extends "res://tests/moving.gd"
## Pictures of the line that shows where a thing will lie (input/laying.gd), out of the cook's eyes:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 res://tests/laying_shots.tscn -- OUT_DIR [_board]

var out := ""


func old_table() -> bool:
	return false


func _early() -> void:
	RenderingServer.render_loop_enabled = false              # nothing is drawn but the pictures. Needs --fixed-fps
	out = OS.get_cmdline_user_args()[0]


func _ready() -> void:
	process_priority = 1000
	_early()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	await wait(0.8)
	var only := OS.get_cmdline_user_args().slice(1)
	for t: Callable in [_board, _tray, _ground, _oven, _others, _glass, _tables]:
		if only.is_empty() or String(t.get_method()) in only:
			await t.call()
			for h in c.hands:
				if h.held:
					k.release(h)
			await wait(0.3)
	get_tree().quit()


func shot(title: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(title + ".png"))
	RenderingServer.render_loop_enabled = false
	print("SHOT ", title, " job ", f.job, " held ", f.hand().held, " place ", f._place.origin.snappedf(0.01), " ", roundi(rad_to_deg(Laying._yaw(f._place.basis))), " hands ", c.hands[0].shown.origin.snappedf(0.01), c.hands[1].shown.origin.snappedf(0.01))


func look(x: float, y: float, z: float) -> void:
	f.look_to(Vector3(x, y, z))
	await wait(0.5)


func wheel(n: int) -> void:
	for i in absi(n):
		f.turn += Laying.NOTCH * signf(n)
		await get_tree().process_frame
	await wait(0.3)


func _board() -> void:
	var b := thing("board")
	var side := b.global_transform * Vector3(-0.15, 0.02, 0.0)
	await stand(0.9, -1.25, b.global_position)
	f.look_to(b.global_position + Vector3(0, 0.03, -0.20))
	await wait(0.2)
	await click()
	await wait(0.9)
	await look(0.9, 1.0, -0.42)
	await shot("board_1_held")
	await wheel(2)
	await shot("board_2_turned_30")
	await wheel(4)
	await shot("board_3_turned_90")
	await wheel(3)
	await shot("board_3b_turned_135")
	await wheel(3)
	await shot("board_3c_turned_180")
	await wheel(-6)
	await look(0.55, 1.0, -0.42)
	await shot("board_4_where_knives_are")
	await look(0.9, 1.0, -0.42)
	f.grip = true
	await wait(0.05)
	f.grip = false
	for i in 6:
		await wait(0.06)
		await shot("board_5_down_%d" % i)
	await wait(0.5)
	await shot("board_6_lies")


func _tray() -> void:
	var t := thing("carry_tray")
	await stand(-0.7, -1.25, t.global_position)
	await click()
	await wait(1.0)
	await look(-0.55, 1.0, -0.45)
	await shot("tray_1_held")
	await wheel(3)
	await shot("tray_2_turned_45")
	await click()
	await wait(0.16)
	await shot("tray_3_down")
	await wait(0.8)
	await shot("tray_4_lies")


func _ground() -> void:
	var b := thing("basket")
	await stand(b.global_position.x, -1.25, b.global_position)
	await click()
	await wait(0.9)
	await stand(1.0, -3.0, Vector3(1.0, 0.0, -4.0))
	await wait(0.4)
	await shot("ground_1_basket")
	k.release(f.other())
	k.release(f.hand())
	await wait(0.3)
	b = thing("board", 1)
	await stand(4.55, b.global_position.z, b.global_position)
	f.look_to(b.global_position + Vector3(-0.1, 0.03, 0))
	await wait(0.2)
	await click()
	await wait(0.9)
	await stand(3.0, -3.0, Vector3(3.0, 0.0, -4.0))
	await wait(0.4)
	await wheel(1)
	await shot("ground_2_board")


func _oven() -> void:
	var m := Moves.at(k)
	var p := m._cook_at("oven")
	var at := m.stands("oven").origin
	await stand(p.x, p.y, Vector3(at.x, 0.6, at.z))
	await wait(0.3)
	for turn: float in [0.0, 0.2, -0.2, 0.4, -0.4]:
		var way := (Vector2(at.x, at.z) - c.place).normalized().rotated(turn)
		f.look_to(Vector3(c.place.x + way.x, 0.45, c.place.y + way.y))
		await wait(0.1)
		if f.job == "lift":
			break
	print("oven ", f.job)
	f.grip = true
	await wait(0.8)
	f.grip = false
	await wait(0.5)
	await shot("oven_1_lifted")
	c.place += Vector2(c.facing().z.x, c.facing().z.z) * 1.6
	c.pitch = -0.5
	await wait(0.8)
	await shot("oven_2_back")
	await wheel(3)
	await wait(0.4)
	await shot("oven_3_turned")


func _others() -> void:
	for kind: String in ["pan", "knife", "jug", "ladle", "pot", "lid"]:
		var it := thing(kind)
		if it == null:
			continue
		it.shelve(false)
		await stand(4.1, -2.4, Vector3(4.95, 1.0, -2.75))
		it.global_position = Vector3(4.6, 1.2, -2.5)
		f._spot = it.global_position
		f._start_take(it)
		await wait(0.9)
		await look(4.9, 1.0, -2.75)
		await shot("other_" + kind)
		await wheel(6)
		await shot("other_%s_90" % kind)
		await click()
		await wait(0.18)
		await shot("other_%s_down" % kind)
		await wait(0.6)
		for h in c.hands:
			if h.held:
				k.release(h)
		await wait(0.3)


func _glass() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	main.touch.used = true
	var b := thing("board")
	await stand(0.9, -1.25, b.global_position)
	f.look_to(b.global_position + Vector3(0, 0.03, -0.20))
	await wait(0.2)
	await click()
	await wait(0.9)
	await look(0.9, 1.0, -0.42)
	await shot("glass_1")
	f.turning = true
	await wait(0.05)
	f.turning = false
	await wait(0.2)
	await shot("glass_2_turned")


## the tables with what stands on them
func _tables() -> void:
	var m := Moves.at(k)
	for s: String in ["cutting", "stoves", "tray"]:
		var p := m._cook_at(s)
		var at := m.stands(s).origin
		await stand(p.x, p.y, Vector3(at.x, 0.6, at.z))
		await wait(0.3)
		for h: float in [0.9, 0.8, 0.7, 0.55, 0.4]:
			var edge := Vector2(at.x, at.z).move_toward(p, m.ALL[s].room[3] * 0.5)
			f.look_to(Vector3(edge.x, h, edge.y))
			await wait(0.1)
			if f.job == "lift" and m.which(Vector2(f._hit.position.x, f._hit.position.z)) == s and m.cart.of(f._hit.collider) == "":
				break
		await shot("table_%s_0" % s)
		f.grip = true
		await wait(0.8)
		f.grip = false
		await wait(0.5)
		c.place += Vector2(c.facing().z.x, c.facing().z.z) * 0.9
		c.pitch = -0.5
		await wait(0.8)
		await shot("table_%s_1" % s)
		await wheel(6)
		await wait(0.8)
		await shot("table_%s_2" % s)
		print("fits: ", m.haul(s).fits)
		await click()
		await wait(0.9)
		await shot("table_%s_3" % s)
