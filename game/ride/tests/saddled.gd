extends "res://tests/both.gd"
## All that tests/camp.gd and tests/both.gd do with the carts, but the horse wears its saddle, and both baskets on it are full:
##   godot --headless --fixed-fps 60 res://ride/tests/saddled.tscn -- trip journey        (KITCHEN=1 ... -- whole journey)

func call_words(words: Array) -> void:
	var e: Evening = k.get_node("Evening")
	e.gifts.owned.append("saddle")
	e.gifts.give(Worth.gift("saddle"), PackedInt32Array())
	await secs(1.0)
	var r: Ride = k.get_node("Ride")
	for i in 2:
		for n in 18:
			r.basket(i).add(["carrot", "onion", "tomato"][n % 3])
	await secs(0.5)
	await super(words)
	for i in 2:
		check("the basket hangs on the horse, all of it in there", r.saddled and r.basket(i) != null and r.basket(i).things.size() == 18, [r.saddled, r.basket(i)])
		if r.basket(i):
			var at := r.horse.global_transform.affine_inverse() * r.basket(i).global_position
			check("and where the bent ash is", at.distance_to(Vector3(0.428 * (1 - 2 * i), 1.030, 0.42)) < 0.08, at)


## pictures with the cart behind it, or both carts and a second horse beside it:   OUT=dir (KITCHEN=1) ... -- seen journey
func seen() -> void:
	if OS.has_environment("KITCHEN"):
		_packed(Travel.START)
		await secs(2.0)
	else:
		await harness_only()
	_outside()
	var h := (k.get_node("Ride") as Ride).horse
	for p: Array in [["cart_left", Vector3(-2.6, 1.9, 1.2), Vector3(0, 1.15, 0.5)], ["cart_right", Vector3(2.4, 1.7, 0.4), Vector3(0, 1.1, 0.5)], ["cart_over", Vector3(-0.9, 3.0, 2.2), Vector3(0, 1.0, 0.3)], ["cart_near", Vector3(-1.5, 1.35, 0.9), Vector3(-0.35, 1.1, 0.4)], ["cart_between", Vector3(0.9, 2.7, -0.9), Vector3(0.7, 1.0, 0.5)]]:
		cam.look_at_from_position(h.global_transform * (p[1] as Vector3), h.global_transform * (p[2] as Vector3))
		RenderingServer.render_loop_enabled = true
		await frames(3)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [OS.get_environment("OUT"), p[0], OS.get_environment("KITCHEN")])
		RenderingServer.render_loop_enabled = false
