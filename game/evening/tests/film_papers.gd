extends Control
## All five hands and the plain one, with a short wish, a long one, an answer to most, and the cup from the pot over the campfire (none, liked, poured out):
##   xvfb-run -a godot --rendering-driver opengl3 res://evening/tests/film_papers.tscn -- OUT_DIR

const WISHES := ["Hot.", "Dark and thick, with big pieces. No onion.", "Something you would give to somebody who has walked for three days in the rain."]
const ANSWERS := ["Good.", "Too much salt. I can taste the sea.", "I asked for no onion. This one looked at me."]


func _ready() -> void:
	get_window().size = Vector2i(6 * 266, 3 * 190)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RenderingServer.set_default_clear_color(Color(0.2, 0.18, 0.16))
	for i in 6:
		for j in 3:
			var p := Paper.new()
			add_child(p)
			p.position = Vector2(5 + 266 * i, 5 + 190 * j)
			p.put((Paper.KINDS + ["other"])[i], WISHES[j], ANSWERS[j] if (i + j) % 3 else "", 1.0, {}, "", [-1, 2, 0][(i + j + j / 2) % 3])
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/papers.png")
	print("done")
	get_tree().quit()
