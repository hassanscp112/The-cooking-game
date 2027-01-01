extends "res://evening/tests/film.gd"
## The rail with ten slips, a bowl in the hand before one of them, and a real family at the counter:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_rail.tscn -- OUT_DIR


func story() -> void:
	k.get_node("Day").set_to(16.5, 6)
	Kitchen.loose = false
	g.next_kids = ["kid_spoon", "kid_egg"]
	g.next_kind = "wanderer"
	g.call_one()
	g.next_kids = []
	await get_tree().process_frame
	await get_tree().process_frame
	var all: Array = g.who.values()
	for i in 3000:                                           # until one of the small ones hangs at the counter with its slip
		if all.any(func(u: Traveler) -> bool: return u is Little and u.climb > 0.0):
			break
		await get_tree().physics_frame
	await wait(0.4)
	await see("family", Vector2(0.45, -0.75), Vector3(0.05, 1.15, 0.80), 0.4)
	await wait(0.6)
	await shot("family_2")
	await wait(3.0)
	await shot("family_3")
	for kind: String in ["lantern", "sleeper", "nest", "door", "wanderer", "lantern", "sleeper"]:
		g.next_kind = kind
		var m := g.call_one()
		if m < 0:
			m = 200 + e.slips.size()
			e.slips[m] = {say = "Something warm. The road was long.", by = kind, spot = e._free_spot(), line = "", page_asked = "", draws = ""}
			g.who[m] = all[0]                                 # only so that its slip isn't taken away
		await get_tree().process_frame
		await get_tree().process_frame
		e._seen[m] = {slip = false, coins = false}
		e.lay_slip(m)
	await wait(1.0)
	print("slips ", e.slips.size())
	while e.papers._busy or e.papers._queue:                 # the drawings take their time beside the game
		await get_tree().process_frame
	e.papers.hidden = true
	await see("ten", Vector2(0.0, -1.05), Vector3(0.0, 1.0, 0.70), 0.6)
	await see("ten_left", Vector2(0.6, -0.7), Vector3(0.45, 1.0, 0.70), 0.6)
	e.papers.hidden = false
	await see("read", Vector2(0.0, -0.8), Vector3(Evening.SPOTS[4], 1.05, Evening.SLIP_Z), 1.5)
	var bowl: Item = k.items.filter(func(it: Item) -> bool: return it.kind == "bowl")[3]
	var l: Liquids = k.get_node("Liquids")
	l.brews[bowl.id] = Brew.new({water = 330.0, broth = 60.0, carrot = 60.0, beetroot = 40.0}, 64.0)
	var h: Hand = k.flat.hand()
	k.grab(h, bowl, bowl.easy_grip(h.side, Vector3.ZERO, Vector3(0.2 * h.side, -0.3, -1)))
	for it: Item in k.items:
		if it.kind == "jug":
			it.global_position.x += 0.5
	await see("bowl", Vector2(-0.1, -1.0), Vector3(Evening.SPOTS[1], 1.0, 0.45), 1.2)
	print("offered ", e.papers.offered)
