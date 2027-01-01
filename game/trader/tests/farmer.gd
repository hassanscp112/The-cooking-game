extends Node
## The farmer's morning in pictures, each at a second of the day, from near:   SHOTS=DIR [ONLY="walks_side takes"] xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path game res://trader/tests/farmer.tscn
## [name, seconds since half past five, seen from: cart horse farmer, the eye, what it looks at, width]
var main: Main
var out := OS.get_environment("SHOTS")


static func hour_at(secs: float) -> float:
	var h := Day.PARTS.morning[0] as float
	while CartLine.secs_at(h) < secs and h < 20.0:
		h += 0.002
	return h


func _ready() -> void:
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	main.start()
	main.hud.visible = false
	main.set_process(false)
	(main.kitchen.get_node("Guests") as Guests).crowd.on = false
	for i in 30:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	(main.kitchen.get_node("Day") as Day).running = true
	var r := main.kitchen.get_node("Trader") as Rounds
	var f := r.farmer
	var l := FarmerWay.line()
	var at := {}
	for w: Dictionary in l.plan:
		print("LINE ", w)
		if w.what == "fills":
			at["%s%d" % [w.shop, w.stop]] = w
		else:
			at["goes%d" % at.size()] = w
	var g0: Dictionary = at.grocery0
	var g2: Dictionary = at.grocery2
	var b0: Dictionary = at.butcher0
	var only := OS.get_environment("ONLY").split(" ", false)
	var cook := main.kitchen.my_cook()
	for w: Array in [
			["yard", 6.0, "cart", Vector3(-3.6, 1.7, -3.4), Vector3(0, 0.9, -1.6), 50],
			["walks_side", 34.0, "farmer", Vector3(-3.4, 1.5, 0.6), Vector3(0.6, 0.95, 1.2), 52],
			["walks_front", 38.0, "farmer", Vector3(-1.6, 1.6, -3.6), Vector3(0.5, 0.95, 1.2), 50],
			["walks_hand", 42.0, "farmer", Vector3(-0.9, 1.5, -1.5), Vector3(0.3, 1.2, 0.0), 50],
			["walks_right", 46.0, "cart", Vector3(3.4, 1.6, -2.6), Vector3(0, 0.9, -1.8), 52],
			["straps", 50.0, "horse", Vector3(1.5, 1.45, -1.2), Vector3(0.25, 1.05, -0.3), 46],
			["straps_left", 52.0, "horse", Vector3(-1.5, 1.45, 0.9), Vector3(-0.25, 1.05, -0.1), 46],
			["rope", 44.0, "farmer", Vector3(-0.55, 1.45, -1.0), Vector3(0.45, 1.15, 0.2), 50],
			["rope_side", 45.0, "farmer", Vector3(1.7, 1.25, -1.5), Vector3(0.35, 1.1, 0.1), 48],
			["rope_back", 48.0, "farmer", Vector3(-0.3, 1.6, 1.7), Vector3(0.4, 1.1, 0.0), 50],
			["hitched", g0.out - 0.5, "horse", Vector3(-1.9, 1.3, -1.6), Vector3(-0.3, 0.95, -0.9), 45],
			["rest_box", g0.fill + 0.5, "farmer", Vector3(0.9, 1.35, -0.9), Vector3(0, 0.98, -0.3), 55],
			["hand_box", g2.fill + 0.45, "farmer", Vector3(0.75, 1.5, -0.55), Vector3(0, 0.98, -0.3), 60],
			["hand_shelf", g2.fill + 0.95, "farmer", Vector3(0.95, 1.6, 0.0), Vector3(0.1, 1.0, -0.6), 60],
			["above", 54.0, "cart", Vector3(-2.5, 4.2, 2.2), Vector3(0, 0.5, -1.8), 55],
			["lets_go", g0.t0 + 0.55, "farmer", Vector3(-1.4, 1.6, -0.9), Vector3(0.2, 1.05, 0.4), 50],
			["takes", g0.out + 0.75, "farmer", Vector3(-1.9, 1.6, -1.2), Vector3(0, 1.0, -0.4), 50],
			["has_it", g0.out + 1.6, "farmer", Vector3(-1.7, 1.6, -1.5), Vector3(0, 1.0, -0.2), 50],
			["carries", g0.out + 3.2, "farmer", Vector3(-1.2, 1.5, -2.4), Vector3(0, 1.0, -0.1), 50],
			["in_door", g0.fill - 2.0, "farmer", Vector3(0.9, 1.7, 2.2), Vector3(0, 1.0, -0.4), 55],
			["fills_a", g0.fill + 0.75, "farmer", Vector3(1.5, 1.7, -0.3), Vector3(0, 1.0, -0.5), 55],
			["fills_b", g0.fill + 1.3, "farmer", Vector3(-1.4, 1.75, 0.1), Vector3(0, 1.0, -0.6), 55],
			["fills_c", g2.fill + 1.0, "farmer", Vector3(1.3, 1.8, 0.5), Vector3(0, 1.0, -0.6), 55],
			["fills_d", g2.fill + 2.2, "farmer", Vector3(-1.2, 1.7, 0.7), Vector3(0, 1.0, -0.6), 55],
			["puts_down", g0.t1 - 0.6, "farmer", Vector3(-1.9, 1.6, -1.2), Vector3(0, 1.0, -0.4), 50],
			["empty_ones", g2.out + 0.2, "cart", Vector3(-2.6, 1.9, 0.4), Vector3(-0.3, 0.9, 0.0), 50],
			["butcher", b0.fill + 1.0, "farmer", Vector3(1.4, 1.7, 0.2), Vector3(0, 1.0, -0.5), 55],
			["after", l.plan[-1].t1 + 200.0, "cart", Vector3(-3.6, 1.9, -3.4), Vector3(0, 0.6, -0.8), 50]]:
		if only and not w[0] in only:
			continue
		var ahead := 5.0
		Day.hour = hour_at(w[1] - ahead)
		await get_tree().process_frame
		await get_tree().process_frame
		for k in int(ahead * 60.0) - 2:
			if k % 20 == 0:
				var eye := _from(f, w[2]) * (w[3] as Vector3)
				cook.place = Vector2(eye.x, eye.z) + (Vector2(eye.x, eye.z) - Vector2(f.spot.x, f.spot.z)).normalized() * 2.0
				main.title_cam.global_position = eye
				main.title_cam.make_current()
			await get_tree().process_frame
		main.title_cam.fov = w[5]
		main.view.use_camera(main.title_cam)
		main.title_cam.look_at_from_position(_from(f, w[2]) * (w[3] as Vector3), _from(f, w[2]) * (w[4] as Vector3))
		for i in 2:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(w[0] + ".png"))
		print("LINE %s secs %.1f of %.1f at %.1f spot %s carried %d held %.1f draws %d triangles %d" % [w[0], CartLine.secs(), w[1], f._at, f.spot, f._carried, f._held, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _from(f: Farmer, what: String) -> Transform3D:
	return f.cart.global_transform if what == "cart" else f.horse.global_transform if what == "horse" else Transform3D(Basis(Vector3.UP, f.yaw), f.global_position)
