extends "res://evening/tests/film.gd"
## Pictures of buying in the real shops of the village:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://market/tests/film_village.tscn -- OUT_DIR [WHAT ..]
## WHAT: shops (from the door and at the counter), cuts (the seven pieces on their best place), buys (a piece from the shelf to the cart)

var m: Market
var s: Stall


## a place in a shop, given in its own measures: x to the right for somebody in the street, z out of the door
func spot(x: float, z: float) -> Vector2:
	var p := s.root.global_transform * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


func there(x: float, y: float, z: float) -> Vector3:
	return s.root.global_transform * Vector3(x, y, z)


func enter(shop: String) -> void:
	s = m.stalls[shop]


func press(sec := 0.05) -> void:
	k.flat.grip = true
	await wait(sec)
	k.flat.grip = false


func story() -> void:
	m = k.get_node("Market")
	var grey := get_tree().root.find_child("Grey_People", true, false)
	if grey:
		grey.queue_free()
	e.gifts.everything = false
	(k.get_node("Pantry") as Pantry).only(["carrot"])
	e.guests().crowd.on = false
	e.coins = 400
	e.purse.tell(400)
	var a := OS.get_cmdline_user_args().slice(1)
	(k.get_node("Day") as Day).set_to(10.0, 1)
	if a.is_empty() or "shops" in a:
		await shops()
	if "light" in a:
		await light()
	if a.is_empty() or "cuts" in a:
		await cuts()


## how bright the real things are beside the painted room
func light() -> void:
	var night: Night = main.place.night
	for w: String in OS.get_environment("LAMPS").split(" ", false):      # so much of the lamps' strength, "0.3s": and no sun
		for shop: String in ["grocery", "butcher"]:
			enter(shop)
			for l: OmniLight3D in s.root.find_children("*", "OmniLight3D", true, false):
				l.light_energy = l.get_meta("was", l.light_energy)
				l.set_meta("was", l.light_energy)
				l.light_energy *= float(w)
			night.high.light_cull_mask = 0 if w.ends_with("s") else 1
			await see("l_%s_%s" % [shop, w], spot(-0.35, 1.0) if shop == "grocery" else spot(0.0, 0.45), there(0.6, 1.05, 0.6) if shop == "grocery" else there(0.0, 1.05, -0.8), 1.5)


func shops() -> void:
	enter("grocery")
	await see("w", spot(-1.0, 1.0), there(-2.4, 0.8, -0.6), 2.5)
	await see("g_door", spot(-1.9, 2.2), there(-0.6, 0.9, -1.0), 0.6)
	await see("g_shelf", spot(-0.7, -0.6), there(-2.5, 0.7, -0.7), 0.6)
	await see("g_shelf2", spot(-1.0, 0.8), there(-2.5, 0.8, 0.1), 0.6)
	await see("g_sacks", spot(-1.0, -0.8), there(-1.1, 0.35, -2.05), 0.6)
	await see("g_front", spot(-0.7, 0.9), there(-0.5, 0.15, 2.1), 0.6)
	await see("g_counter", spot(-0.35, 1.0), there(0.9, 1.0, 1.0), 0.6)
	enter("butcher")
	await see("w", spot(-1.0, 1.0), there(0.0, 0.9, -0.7), 2.5)
	await see("b_door", spot(-1.2, 1.9), there(0.3, 0.9, -1.2), 0.6)
	await see("b_left", spot(-1.4, 0.45), there(-1.6, 0.95, -0.7), 0.6)
	await see("b_cut", spot(-0.42, 0.45), there(-0.42, 1.05, -0.74), 0.6)
	await see("b_counter", spot(0.5, 0.45), there(0.7, 1.05, -0.8), 0.6)
	await see("b_bone", spot(1.2, 1.1), there(1.8, 0.2, 0.4), 0.6)
	enter("gear")
	await see("w", spot(0.0, 1.0), there(0.0, 0.9, -2.5), 2.5)
	await see("r_door", spot(-0.8, 3.0), there(-0.6, 1.0, -2.0), 0.6)
	await see("r_back", spot(-0.9, -0.6), there(-1.1, 0.9, -2.5), 0.6)
	await see("r_left", spot(-1.8, 0.7), there(-3.5, 0.9, 0.7), 0.6)
	await see("r_bowls", spot(-2.5, 1.9), there(-3.4, 0.75, 2.9), 0.6)
	await see("r_counter", spot(1.6, 0.8), there(2.9, 1.0, 0.8), 0.6)
	await see("r_camp", spot(0.8, 1.6), there(s.root.marks.camp.position.x, 0.9, s.root.marks.camp.position.z), 0.6)


func cuts() -> void:
	enter("butcher")
	for d in Worth.CUTS.size():
		(k.get_node("Day") as Day).set_to(10.0, d + 1)
		await see("w", spot(-0.42, 0.45), there(-0.42, 1.05, -0.74), 1.6 if d == 0 else 1.2)
		await shot("cut_%d_%s" % [d + 1, m.cut()])
