extends Control
## What an order looks like on its slip, before and after the answer, as large as before one's eyes:
##   xvfb-run -a godot --rendering-driver opengl3 res://evening/tests/film_orders.tscn -- OUT_DIR [how wide one is] [ids ..., or what somebody puts together: pizza:cheese+corn+onion]

const MANY := ["margherita", "pizza_garden", "double", "burger_garden", "beef_stew", "shakshuka", "hummus", "falafel_bread", "shawarma_chicken", "kebab_bread", "tea_mint", "masgouf", "noodles_egg", "dolma_onions", "rice_chicken", "roast_chicken", "burger_plain", "carrot_soup"]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var wide := int(a[1]) if a.size() > 1 else 320
	var ids: Array = Array(a.slice(2)) if a.size() > 2 else MANY
	var high := wide * 180 / 256
	var in_row := 6
	var rows := ceili(ids.size() / float(in_row))
	get_window().size = Vector2i(in_row * (wide + 10), rows * 2 * (high + 10))
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RenderingServer.set_default_clear_color(Color(0.2, 0.18, 0.16))
	for i in ids.size():
		var o := Orders.order(ids[i]) if ":" not in ids[i] else {name = "", what = [ids[i].get_slice(":", 0)], of = Array(ids[i].get_slice(":", 1).split("+"))}
		var says: String = o.name + "." if o.name else Orders.OWN.get(o.what[0], ["A soup."])[0]
		for after in 2:
			var p := Paper.new()
			add_child(p)
			p.size = Vector2(wide, high)
			p.small = wide < 120                              # as they stand in the rail
			p.position = Vector2(5 + (wide + 10) * (i % in_row), 5 + (high + 10) * (i / in_row * 2 + after))
			var right: Array = o.of.map(func(k: String) -> bool: return i % 3 == 0 or k != o.of[-1])
			var d := Orders.drawn(o)
			Sketch.of(d)
			p.put((Paper.KINDS + ["other"])[i % 6], says, "" if after == 0 else Judge.EXACT[i % 6] if i % 3 == 0 else Judge.NEARLY[i % 3] % Orders.word(o.of[-1], o), 1.0, d, "", [-1, 2, 0][i % 3] if after else -1, o, right if after else [])
	for i in 4:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0] + "/orders.png")
	print("done")
	get_tree().quit()
