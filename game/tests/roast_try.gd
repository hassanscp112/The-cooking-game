extends "res://tests/play.gd"
## Plays the roast by itself for pictures and films, see tests/play.gd. More commands:
##   flick SPEED, haste TIMES, run S (time passes), raw, film_on NAME, film_off (every frame as a picture; start with --fixed-fps 24)


var _reel := ""
var _reel_was := ""
var _n := 0


func _ready() -> void:
	RenderingServer.frame_post_draw.connect(func() -> void:
		if _reel:
			get_viewport().get_texture().get_image().save_jpg(out.path_join("%s/%04d.jpg" % [_reel, _n]), 0.93)
			_n += 1)
	super()


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var r: Roast = main.kitchen.get_node_or_null("Roast")
	match w[0] if w else "":
		"flick":
			r.flick(float(w[1]), Vector2(float(w[2]), float(w[3])) if w.size() > 3 else Vector2.ZERO)
		"haste":
			Roast.haste = float(w[1])
		"raw":
			r.raw()
		"oven":                                             # oven HOT BURNS
			var o: Oven = main.kitchen.get_node("Oven")
			o.hot = float(w[1])
			o.burns = float(w[2])
		"bake":                                             # bake TIMES: so many times faster
			Oven.haste = float(w[1])
		"dish":                                             # dish x y z: a raw pizza lies there, seen from the oven's floor
			var o: Oven = main.kitchen.get_node("Oven")
			o.pizza.visible = true
			o.pizza.position = Vector3(float(w[1]), float(w[2]), float(w[3]))
		"glide", "also":                                            # glide peel|pizza|both x y z TURN S
			var o: Oven = main.kitchen.get_node("Oven")
			var to := Vector3(float(w[2]), float(w[3]), float(w[4]))
			var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			if w[1] != "pizza":
				t.tween_property(o.peel, "position", to, float(w[6]))
				t.tween_property(o.peel, "rotation:y", float(w[5]), float(w[6]))
			if w[1] != "peel":
				t.tween_property(o.pizza, "position", to + Vector3(0, 0.010, 0) if w[1] == "both" else to, float(w[6]))
				t.tween_property(o.pizza, "rotation:y", float(w[5]), float(w[6]))
			if w[0] == "glide":                                # `also`: the next command starts at once
				await t.finished
		"ocam":                                             # ocam X Y Z TX TY TZ FOV: a view in the oven's own space
			var o: Oven = main.kitchen.get_node("Oven")
			var a := o.room.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			var b := o.room.to_global(Vector3(float(w[4]), float(w[5]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [a.x, a.y, a.z, b.x, b.y, b.z, w[7]])
		"cost":                                             # what the last picture took
			var id := main.view.view.get_viewport_rid()
			print("COST draws %d triangles %d" % [RenderingServer.viewport_get_render_info(id, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(id, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		"film_on":                                          # every frame from here on is a picture; start with --fixed-fps
			DirAccess.make_dir_recursive_absolute(out.path_join(w[1]))
			RenderingServer.render_loop_enabled = true
			if _reel_was != w[1]:                                  # the same name again: it goes on
				_n = 0
			_reel = w[1]
			_reel_was = w[1]
		"film_off":
			_reel = ""
			RenderingServer.render_loop_enabled = false
		_:
			await super(c)
