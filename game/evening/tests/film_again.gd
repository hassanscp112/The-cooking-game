extends Control
## What somebody has drawn on its slip who comes back for a dish, by every hand, with few foods and many:
##   xvfb-run -a godot --rendering-driver opengl3 res://evening/tests/film_again.tscn -- OUT_DIR [how big, 1 is the little one on the counter]

const DISHES := [
	["Red Sunset", {what = "soup", colour = Color(0.72, 0.16, 0.20), thick = 0.3, cloud = 0.7, biggest = 2.2, kinds = {broth = 0.6, beetroot = 0.24, onion = 0.09, cream = 0.05, beef = 0.10}}],
	["The Best Soup Of Them All", {what = "soup", colour = Color(0.86, 0.52, 0.16), thick = 0.2, cloud = 0.4, biggest = 1.6, kinds = {water = 0.7, carrot = 0.2}}],
	["Everything", {what = "soup", colour = Color(0.55, 0.38, 0.2), thick = 0.6, cloud = 0.8, biggest = 2.0, kinds = {broth = 0.5, carrot = 0.1, onion = 0.1, mushroom = 0.1, beef = 0.1, bread = 0.05, walnut = 0.03, cream = 0.04, potato = 0.1}}],
	["Grandma", {what = "kebab", how = "coals", colour = Color(0.5, 0.3, 0.2), kinds = {lamb = 0.7, onion = 0.1, tail_fat = 0.1, sumac = 0.04}}],
	["Fish Hat", {what = "masgouf", colour = Color(0.7, 0.45, 0.2), kinds = {carp = 0.8, tamarind = 0.08, tomato = 0.1, lemon = 0.05}}],
]


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var k := float(a[1]) if a.size() > 1 else 1.0
	var one := Paper.SIZE * k + Vector2(10, 10)
	get_window().size = Vector2i(one * Vector2(3, 2))
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RenderingServer.set_default_clear_color(Color(0.2, 0.18, 0.16))
	for i in 5:
		var who: String = ["nest", "wanderer", "sleeper", "lantern", "other"][i]
		var lines: Array = Wishes.BACK.any + Wishes.BACK.get(who, [])
		var p := Paper.new()
		add_child(p)
		p.size = Paper.SIZE * k
		p.position = Vector2(5, 5) + one * Vector2(i % 3, i / 3)
		Sketch.of(DISHES[i][1])
		p.put(who, (lines[(i * 2) % lines.size()] if i != 4 else Wishes.HEARD[3]) % DISHES[i][0], "", 1.0, DISHES[i][1])
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a[0] + "/again.png")
	print("done")
	get_tree().quit()
