extends "res://evening/tests/film.gd"
## The pot over the campfire feeds everybody: a good soup, a soup without salt, and a parent who shares its cup:
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 30 res://evening/tests/film_side.tscn -- OUT_DIR


func soup(more := {}, salt := 0.0075) -> void:
	var l: Liquids = k.get_node("Liquids")
	var pot := e.side.the_pot()
	var parts := {water = 6200.0, broth = 1200.0, carrot = 1300.0, onion = 700.0, mushroom = 500.0}
	parts.merge(more, true)
	l.brews[pot.id] = Brew.new(parts, 92.0)
	l.brews[pot.id].melted["~salt"] = l.brews[pot.id].amount() * salt


func story() -> void:
	k.get_node("Day").set_to(18.6, 3)
	Kitchen.loose = false
	g.next_kids = []
	e.papers.hidden = true
	var arg := OS.get_cmdline_user_args()
	if "bad" in arg:
		soup({}, 0.001)
	elif "salt" in arg:
		soup({}, 0.021)
	else:
		soup()
	k.drop_part("Seafood")
	if "family" in arg:
		g.next_kids = ["kid_spoon", "kid_bee"]
	g.next_kind = "wanderer"
	var n := g.call_one()
	g.next_kids = []
	var t: Traveler = g.who[n]
	if not "family" in arg:
		g.next_kind = "lantern"
		g.call_one()
	for i in 6000:
		if is_instance_valid(t.cup) and (t.state == "helping") != ("family" in arg or "sit" in arg):
			break
		await get_tree().physics_frame
	print(t.state, " ", t.pot_said)
	if "cart" in arg:
		await see("cup", Vector2(0.15, -0.72), Clearing.FIRE + Vector3(0.0, 1.1, 0.0), 0.1)
	elif t.state == "helping":
		await see("cup", Vector2(-1.25, 3.7), Clearing.FIRE + Vector3(-0.35, 1.12, 0.75), 0.1)
	else:
		var to: Vector3 = t.spot + Body.dir(t.yaw) * 1.35
		await see("cup", Vector2(to.x, to.z), t.spot + Vector3(0, 0.85, 0), 0.1)
	for i in 36:
		await wait(0.22)
		await shot("a_%02d" % i)
	print(e.slips)
