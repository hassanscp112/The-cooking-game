extends Node
## The trader at the camp in pictures:   SHOTS=DIR [ONLY="pulls sells"] [WALK=1] xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path game res://trader/tests/trader.tscn
## [name, seconds after it set off, seen from: cart trader, the eye, what it looks at, width]. WALK=1 only says how much room its way leaves
var main: Main
var out := OS.get_environment("SHOTS")


func _ready() -> void:
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	Saved.dir = "user://trader_look/"
	DirAccess.make_dir_recursive_absolute(Saved.dir)
	Saved.start_new(true, true)
	main.start()
	(main.kitchen.get_node("Guests") as Guests).coming = true
	for i in 30:
		await get_tree().process_frame
	main.hud.visible = false
	main.set_process(false)
	(main.kitchen.get_node("Guests") as Guests).crowd.on = OS.has_environment("CROWD")
	for i in 30:
		await get_tree().process_frame
	if OS.has_environment("WALK"):
		_walk()
		get_tree().quit()
		return
	RenderingServer.render_loop_enabled = false
	(main.kitchen.get_node("Day") as Day).running = true
	var r := main.kitchen.get_node("Trader") as Rounds
	var t := r.trader
	var cook := main.kitchen.my_cook()
	Day.number = 3
	Day.hour = TraderWay.SETS_OFF - 0.02
	for i in 120:
		await get_tree().process_frame
	print("LINE camp ", r.today.camp, " long ", TraderWay.line().long(), " stand ", TraderWay.line().at)
	if r.today.camp.is_empty():
		print("LINE it doesn't come: warm %s stage %s counts %s hour %s goods %s" % [Journey.warm(), Journey.on, Stock.counts, Day.hour, r._for_camp()])
		get_tree().quit()
		return
	var at: float = r.today.camp.at
	var l := TraderWay.line()
	var stands: float = l.plan[0].t1 - at
	var only := OS.get_environment("ONLY").split(" ", false)
	var left := false
	for w: Array in [
			["pulls_side", 20.0, "trader", Vector3(-3.2, 1.5, 0.2), Vector3(0.2, 0.85, 1.0), 52],
			["pulls_front", 24.0, "trader", Vector3(-1.3, 1.5, -2.6), Vector3(0.1, 0.85, 0.8), 50],
			["pulls_hands", 28.0, "trader", Vector3(-1.1, 1.35, -0.9), Vector3(0.0, 0.85, 0.1), 50],
			["pulls_right", 32.0, "cart", Vector3(3.0, 1.5, 0.4), Vector3(0, 0.6, -0.8), 52],
			["pulls_behind", 36.0, "cart", Vector3(-1.6, 1.5, 3.0), Vector3(0, 0.6, -0.4), 50],
			["turns_in", stands - 5.0, "cart", Vector3(-3.0, 1.9, 2.6), Vector3(0, 0.6, -0.8), 55],
			["lets_down", stands + 0.5, "trader", Vector3(-1.7, 1.4, -1.5), Vector3(0, 0.85, 0.2), 50],
			["round_it", stands + 3.5, "cart", Vector3(-2.6, 1.7, -3.6), Vector3(0.3, 0.7, -1.2), 52],
			["sells", stands + 12.0, "cart", Vector3(-2.3, 1.62, 0.2), Vector3(0.2, 0.75, 0.0), 58],
			["sells_boxes", stands + 13.0, "cart", Vector3(-1.15, 1.58, -0.55), Vector3(0.05, 0.70, -0.55), 60],
			["sells_scale", stands + 14.0, "cart", Vector3(-1.0, 1.55, 0.62), Vector3(0.1, 0.75, 0.62), 55],
			["sells_behind", stands + 15.0, "cart", Vector3(0.9, 1.4, 2.9), Vector3(0, 0.6, 0.6), 50],
			["from_camp", stands + 16.0, "camp", Vector3(2.5, 1.7, 5.5), Vector3(9.2, 1.0, 11.7), 60],
			["habit", stands + 26.0, "cart", Vector3(-1.9, 1.7, 1.3), Vector3(0.4, 0.95, 0.4), 50],
			["goes_round", -4.0, "cart", Vector3(-2.6, 1.7, -3.6), Vector3(0.3, 0.7, -1.2), 52],
			["lifts", -5.9, "trader", Vector3(-1.7, 1.4, -1.5), Vector3(0, 0.85, 0.2), 50],
			["goes", -14.0, "cart", Vector3(-3.0, 1.9, 2.6), Vector3(0, 0.6, -0.8), 55],
			["gone", -60.0, "cart", Vector3(-3.0, 1.9, 2.6), Vector3(0, 0.6, -0.8), 55]]:
		var goal: float = at + w[1]
		if w[1] < 0.0:
			if not left:                                     # the day goes on to the afternoon
				Day.hour = TraderWay.GOES + 0.01
				cook.place = Vector2(0, 3)
				for i in 100:
					await get_tree().process_frame
				left = true
				print("LINE left ", r.today.camp.left, " ", r.today.camp.has)
			goal = r.today.camp.left - w[1]
		if only and not w[0] in only:
			continue
		if goal - CartLine.secs() > 8.0:
			Day.hour = _hour_at(goal - 6.0)
		while CartLine.secs() < goal:
			_look(w, t, cook)
			await get_tree().process_frame
		main.title_cam.fov = w[5]
		main.view.use_camera(main.title_cam)
		_look(w, t, cook)
		for i in 2:
			await get_tree().process_frame
		_look(w, t, cook)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(w[0] + ".png"))
		print("LINE %s secs %.1f at %.1f spot %s cart %s down %.2f inside %s keeper %s open %s draws %d triangles %d" % [w[0], CartLine.secs() - at, t._at, t.spot, t.cart.global_position, t.cart.down, t.inside, t.keeper, r.is_open(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _look(w: Array, t: Trader, cook: Cook) -> void:
	var from := _from(t, w[2])
	var eye := from * (w[3] as Vector3)
	var to := Vector2(from.origin.x, from.origin.z) if w[2] != "camp" else Vector2(9, 11)
	cook.place = Vector2(eye.x, eye.z) + (Vector2(eye.x, eye.z) - to).normalized() * 2.0
	main.title_cam.make_current()
	main.title_cam.look_at_from_position(eye + (Vector3.UP * Clearing.high(Vector2(eye.x, eye.z)) if w[2] == "camp" else Vector3.ZERO), from * (w[4] as Vector3))


static func _hour_at(secs: float) -> float:
	var h := Day.PARTS.morning[0] as float
	while CartLine.secs_at(h) < secs and h < 29.0:
		h += 0.002
	return h


func _from(t: Trader, what: String) -> Transform3D:
	return t.cart.global_transform if what == "cart" else Transform3D() if what == "camp" else Transform3D(Basis(Vector3.UP, t.yaw), t.global_position)


## every metre of its way: how far from its middle line the next thing is that a cook can't walk through, and from the axle
func _walk() -> void:
	var l := TraderWay.line()
	print("LINE long %.1f stand at %.1f turned %.2f axle %s" % [l.long(), l.at.stand, l.turned(l.at.stand), l.axle(l.at.stand)])
	var d := 0.0
	while d < l.long():
		var a := l.axle(d)
		var p := l.puller(d)
		var near := INF
		for b: Vector3 in main.kitchen.blocks:
			near = minf(near, Vector2(b.x, b.y).distance_to(a) - b.z)
		var bad := []
		for s: float in [-0.60, 0.60]:
			var right := Vector2(cos(l.turned(d)), -sin(l.turned(d)))
			var q := a + right * s
			if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) > 0.02:
				bad.append(s)
		if Clearing.room_for(p, Clearing.high(p), true).distance_to(p) > 0.02:
			bad.append("pull")
		if bad or near < 0.7:
			print("LINE %.0f m puller %s axle %s blocks %.2f bad %s" % [d, p, a, near, bad])
		d += 0.5
	for g: Array in [["kitchen cart", KitchenComes.way()]]:
		var least := INF
		var c := l.axle(l.at.stand)
		for q: Vector2 in g[1].line:
			least = minf(least, q.distance_to(c))
		print("LINE %s comes as near as %.2f to the axle" % [g[0], least])
