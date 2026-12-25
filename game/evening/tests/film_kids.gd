extends Control
## Slips of children: every hood, words, drawings, and their answers
##   xvfb-run -a godot --rendering-driver opengl3 res://evening/tests/film_kids.tscn -- OUT_DIR

const BIG := 1.9


func _ready() -> void:
	var one := Paper.SIZE * BIG + Vector2(14, 14)
	get_window().size = Vector2i(4 * one.x + 14, 4 * one.y + 14)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RenderingServer.set_default_clear_color(Color(0.2, 0.18, 0.16))
	var all := [
		["kid_pot", "soup", ""], ["kid_egg", "carrot", ""], ["kid_spoon", "us", ""], ["kid_bee", "bee", "Sweet! Sweet!"],
		["kid_pillow", "white", ""], ["kid_light", "sun", ""], ["kid_egg", "same", ""], ["kid_pot", "not_green", "I found something green."],
		["kid_bee", "three", ""], ["kid_spoon", "steam", "Mine had smoke on it."], ["kid_pillow", "small", "Too big. Doesn't fit in."], ["kid_light", "red", ""],
		["kid_egg", "egg", "That could be my brother."], ["kid_pot", "fish", ""], ["kid_bee", "noodles", ""], ["kid_spoon", "round", "It bit me!"],
	]
	for i in all.size():
		var a: Array = all[i]
		var w: Dictionary = Kids.ALL[a[1]]
		var p := Paper.new()
		add_child(p)
		p.size = Paper.SIZE * BIG
		p.position = Vector2(14, 14) + one * Vector2(i % 4, i / 4)
		p.put(a[0], w.get("say", ""), a[2], 1.0, {}, w.get("draws", ""))
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/kids.png")
	print("done")
	get_tree().quit()
