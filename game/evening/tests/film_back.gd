extends "res://evening/tests/film.gd"
## Somebody comes back for a dish it loved: its slip, the bowl, its answer. Pictures one after the other, for a short film:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_back.tscn -- OUT_DIR [how high the picture is]

var reel := 0


func story() -> void:
	var high := int(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 720
	get_window().size = Vector2i(high * 16 / 9, high)
	var l: Liquids = k.get_node("Liquids")
	var b := k.items.filter(func(i: Item) -> bool: return i.kind == "bowl")[2] as Item
	b.global_transform = Transform3D(Basis(), Vector3(0.62, Kitchen.TOP + 0.002, -0.52))
	l.brews[b.id] = Brew.new({water = 250.0, broth = 60.0, beet = 90.0, onion = 40.0, carrot = 20.0, cream = 12.0}, 66.0)
	l.brews[b.id].melted["~salt"] = 3.3
	for v in k.items.filter(func(i: Item) -> bool: return i.kind == "pot" and i != e.side.the_pot()):      # the pots it was cooked in
		l.brews[v.id] = Brew.new({water = 2600.0, broth = 620.0, beet = 930.0, onion = 410.0, carrot = 200.0, cream = 125.0}, 96.0)
	await wait(0.4)
	var dish := Dish.of(k, b)
	print("the dish ", Meal.key(dish), " ", dish.get("colour"), " ", Judge.fault(dish))
	e.pages = [{key = Meal.key(dish), name = "Red Sunset", dish = Meal.short(dish), by = "wanderer", day = 0}]
	g.next_kind = "wanderer"
	var m := g.call_one()
	await wait(0.1)
	for i in 400:
		if e.slips[m].page_asked and "again, please" in e.slips[m].say:
			break
		e.slips.erase(m)
		e.recent.clear()
		e._wishes(m, "wanderer")
	print(e.slips[m].say)
	var p := e.slip_place(m).origin
	while not e.papers.has(m) or g.who[m].state != "waiting":
		await wait(0.2)
	var t: Traveler = g.who[m]
	await _look(Vector2(0.25, -0.85), p + Vector3.UP * 0.05, 0.6)
	await film(2.8)
	b.global_transform = Transform3D(Basis(), Vector3(p.x - 0.20, Kitchen.TOP + 0.002, 0.44))      # a cut: now it is cooked
	await _look(Vector2(-0.62, -0.30), p + Vector3(-0.19, 0.0, -0.17), 0.1)
	await film(1.8)
	await _look(Vector2(0.20, -0.85), p + Vector3(0.0, 0.35, 0), 0.0)
	var after := 5.0
	for i in 200:
		var s: Dictionary = e._seen.get(m, {})
		if s.is_empty() or after <= 0.0:
			break
		if t.state == "at_counter" or t._holding:
			k.flat.look_to(p + Vector3(0.0, 0.42, 0))
		await film(0.2)
		if s.has("said"):
			after -= 0.2


func _look(from: Vector2, at: Vector3, secs: float) -> void:
	var c := k.my_cook()
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(from)
	await wait(0.05)
	k.flat.look_to(at)
	await wait(secs)


## 15 pictures a second
func film(secs: float) -> void:
	for i in int(secs * 15.0):
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, reel], 0.95)
		RenderingServer.render_loop_enabled = false
		reel += 1
		await get_tree().process_frame
