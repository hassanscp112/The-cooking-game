extends Node
## What a phone offers: only the endless game. PHONE=1 godot --headless --fixed-fps 60 res://tests/on_phone.tscn
## With a folder as argument, and a screen, it leaves pictures there
var main := Main.new()
var bad := 0
var fine := 0
var to := ""


func _ready() -> void:
	Phone.is_one = true
	main.lively = true
	main.hasty = true
	Settings.keep = false
	Saved.dir = "user://phone_%d/" % OS.get_process_id()
	if OS.get_cmdline_user_args():
		to = OS.get_cmdline_user_args()[0]
	_a_journey_from_a_computer()
	add_child(main)
	main.hud.touch = true
	await _wait(1.5)
	var t := main.title
	_check("no village on a phone", main.find_children("*", "Village", true, false).is_empty() and not VillageLand.there())
	_check("a journey is saved here, but not for a phone", Saved.there() and not Saved.for_here())
	await _choose("COOK")
	_check("COOK: at once an empty cart or a full one, no journey", t.words == (["EMPTY CART", "FULL CART", "BACK"] as Array[String]), t.words)
	await _shot("words")
	await _choose("BACK")
	_check("one step back", t.words.has("COOK"), t.words)
	await _choose("COOK")
	await _choose("EMPTY CART")
	_check("does somebody have to show you how to cook?", t.words == (["TEACH ME", "I CAN COOK", "BACK"] as Array[String]), t.words)
	await _shot("asks")
	await _choose("BACK")
	_check("back to the carts, for there is no journey here", t.words.has("EMPTY CART"), t.words)
	await _choose("EMPTY CART")
	main.menu.choose("TEACH ME")
	await _wait(3.0)
	_check("it is the endless one", main.cooking and not Journey.on)
	_check("and the first thing is water", Guide.at(main.kitchen).sheet.get("key", "") == "fetch", Guide.at(main.kitchen).sheet)
	_check("the journey is laid aside, and not offered", Saved.old().size() == 1 and Saved.old_ones().is_empty(), Saved.old())
	await _shot("first")
	main.to_front()
	await _wait(1.5)
	await _choose("COOK")
	_check("it can go on", t.words == (["GO ON", "NEW CART", "BACK"] as Array[String]), t.words)
	await _choose("NEW CART")
	_check("a new one: no journey either", t.words == (["EMPTY CART", "FULL CART", "BACK"] as Array[String]), t.words)
	await _choose("BACK")
	_check("back to the cart one has", t.words.has("GO ON"), t.words)
	await _choose("NEW CART")
	await _choose("FULL CART")
	main.menu.choose("I CAN COOK")
	await _wait(3.0)
	_check("a full one", main.cooking and not Journey.on)
	for p: Array in [[Vector2(20, 2), "east"], [Vector2(-20, 2), "west"]]:    # both ends of the road
		main.kitchen.my_cook().place = p[0]
		await _wait(0.5)
		_check("nobody falls out of the world in the " + p[1], main.kitchen.my_cook().place.is_finite(), main.kitchen.my_cook().place)
	for page: String in ["comfort", "controls", "settings"]:
		main.hud.board.show_page(page, main.kitchen.my_cook().camera, false)
		await _shot(page)
	main.hud.board.put_away()
	main._joined({parts = {Journey = {on = true}}})
	await _wait(1.5)
	_check("a friend's journey can't be joined, and one reads why", not main.cooking and main.hud._note.text.contains("journey"), main.hud._note.text)
	print("%d checks fine, %d wrong" % [fine, bad])
	get_tree().quit(bad)


func _a_journey_from_a_computer() -> void:
	Saved.write({cart = {day = 7, coins = 40, parts = {Journey = {on = true}}}})


func _choose(w: String) -> void:
	main.menu.choose(w)
	await _wait(1.3)


func _shot(title: String) -> void:
	if to:
		await _wait(0.8)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(to + "/" + title + ".png")


func _wait(s: float) -> void:
	var t := 0.0
	while t < s:
		t += get_process_delta_time()
		await get_tree().process_frame


func _check(what: String, ok: bool, got: Variant = "") -> void:
	print("fine   " if ok else "WRONG  ", what, "  ", got)
	if ok:
		fine += 1
	else:
		bad += 1
