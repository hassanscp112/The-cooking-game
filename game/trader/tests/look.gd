extends Node
## The two carts from near, full of goods:   SHOTS=DIR xvfb-run godot --rendering-driver opengl3 --fixed-fps 60 --path game res://trader/tests/look.tscn
const AT := Vector2(102.0, 45.6)                             # in the village street, before the grocery
var main: Main
var out := OS.get_environment("SHOTS")


func _ready() -> void:
	main = Main.new()
	get_tree().root.add_child.call_deferred(main)
	for i in 6:
		await get_tree().process_frame
	main.start()
	main.hud.visible = false
	main.set_process(false)
	(main.kitchen.get_node("Guests") as Guests).crowd.on = false
	Day.hour = float(OS.get_environment("HOUR")) if OS.get_environment("HOUR") else 9.0
	main.kitchen.my_cook().place = AT + Vector2(-9, 3)
	for i in 30:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	var small := GoodsCart.new(GoodsCart.SMALL)
	var big := GoodsCart.new(GoodsCart.BIG)
	for c: GoodsCart in [small, big]:
		c.kitchen = main.kitchen
		main.kitchen.add_child(c)
	var foods := Worth.for_sale("grocery")
	for i in small.size():
		small.load(i, ["ware_" + ["tomato", "cucumber", "lemon", "pepper", "onion", "spinach", "carrot", "chili", "beetroot", "parsley"][i]])
	for i in big.size():
		big.load(i, ["ware_" + foods[i % foods.size()]])
	small.goes(AT, 1.57 + 0.15)
	big.goes(AT + Vector2(6.0, 0.6), 1.57 + 0.15)
	_scale(small)
	var only := OS.get_environment("ONLY").split(" ", false)
	for w: Array in [["small_buyer", small, Vector3(-1.9, 1.62, -0.5), Vector3(0, 0.72, -0.35), 52], ["small_near", small, Vector3(-1.0, 1.45, -0.9), Vector3(0.05, 0.72, -0.75), 52],
			["small_scale", small, Vector3(-1.0, 1.35, 0.75), Vector3(0, 0.68, 0.62), 45], ["small_front", small, Vector3(-2.2, 1.5, -3.2), Vector3(0, 0.5, -0.7), 48],
			["small_behind", small, Vector3(1.9, 1.3, 2.4), Vector3(0, 0.5, 0), 48], ["small_low", small, Vector3(-2.3, 0.45, 0.6), Vector3(0, 0.45, -0.3), 48],
			["big_side", big, Vector3(3.3, 1.7, 0.6), Vector3(0, 0.8, -0.2), 50], ["big_near", big, Vector3(1.5, 1.6, 0.4), Vector3(0.3, 0.9, 0.2), 52], ["big_front", big, Vector3(-2.6, 1.9, -3.9), Vector3(0, 0.7, -0.8), 48],
			["big_behind", big, Vector3(1.6, 1.5, 3.0), Vector3(0, 0.8, 0.3), 48], ["big_show", big, Vector3(3.4, 1.9, -1.6), Vector3(0, 0.72, -0.35), 46], ["small_show", small, Vector3(-2.5, 1.75, -1.1), Vector3(0, 0.60, -0.30), 46], ["both", big, Vector3(-3.5, 2.2, -7.5), Vector3(0, 0.6, 2.0), 55]]:
		if only and not w[0] in only:
			continue
		var c: GoodsCart = w[1]
		main.title_cam.fov = w[4]
		main.title_cam.make_current()
		main.view.use_camera(main.title_cam)
		main.title_cam.look_at_from_position(c.global_transform * w[2], c.global_transform * w[3])
		for i in 2:
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.path_join(w[0] + ".png"))
		print("LINE %s %d draws %d triangles" % [w[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	get_tree().quit()


func _scale(c: GoodsCart) -> void:
	var n := Node3D.new()
	n.position = Vector3(0.02, 0.600, 0.620)
	c.add_child(n)
	GoodsCart.part("Foot", n)
	var s := Node3D.new()
	s.position.y = 0.106
	n.add_child(s)
	GoodsCart.part("Scale", s)
	GoodsCart.part("Brass", s, "res://trader/art/brass.png")
