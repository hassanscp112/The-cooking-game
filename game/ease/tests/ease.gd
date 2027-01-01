extends "res://tests/beginner.gd"
## What makes life easier:   godot --headless --fixed-fps 60 res://ease/tests/ease.tscn [-- _word ...]
## With KINDS=knife,bowl only these are put away.

const STREET := Vector2(1.2, 3.6)      # beside the logs: the counter is out of reach


func tests() -> Array[Callable]:
	return [_names, _orders, _smell, _works_on, _comfort, _in_reach, _full, _amid, _each_hand, _fingers, _all_away]


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	await get_tree().process_frame


func _mouse(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	main.mouse._hand(down)
	await wait(0.05)


func _names() -> void:
	var odd := []
	for kind: String in Cards.all:
		var n := Names.said(kind)
		if n.contains("_") or n.length() > 22 or n and n[0] != n[0].to_upper():
			odd.append([kind, n])
	check("every card has a name one can read", odd.is_empty(), odd)
	check("a fish has one name", Names.said("mangar_loin") == "Mangar" and Names.said("goat_leg_b") == "Goat leg", [Names.said("mangar_loin"), Names.said("goat_leg_b")])
	var bowls := k.items.filter(func(o: Item) -> bool: return o.kind in ["spice_bowl", "deep_bowl"])
	var words := {}
	for o: Item in bowls:
		words[Names.of(o)] = true
	print("      ", ", ".join(words.keys()))
	check("no two bowls at the mortar are called the same, and none just a bowl", bowls.size() == 16 and words.size() == 16 and not words.keys().any(func(w: String) -> bool: return w == "" or w.to_lower().contains("bowl") or w.contains("_")), words.keys())
	for i in [0, 4, 7, 11]:                                  # and that is what one reads there
		var o: Item = bowls[i]
		var to := Places.stand(Mortars.SPOT)
		await stand(to.x, to.y, o.global_position + Vector3.UP * 0.03)
		await wait(0.6)
		check("looking at it says %s" % Names.of(o), f.over == o and main.hud._word == Names.of(o), [f.over.kind if f.over else "nothing", main.hud._word])
	var l: Liquids = k.get_node("Liquids")
	check("the two jugs on the cart say what is in them", Names.of(k.thing(2)) == "Cream jug" and Names.of(k.thing(3)) == "Water jug", [Names.of(k.thing(2)), Names.of(k.thing(3))])
	var was: Dictionary = l.brews[3].parts.duplicate()
	l.brews[3].parts = {water = 900.0, cream = 600.0}
	check("with a mix in it a jug is a jug", Names.of(k.thing(3)) == "Jug", Names.of(k.thing(3)))
	l.brews[3].parts = was
	var blank := Worth.gifts().filter(func(g: Dictionary) -> bool: return not (g.has("gone") or g.id in ["roof", "kitchen"]) and Names.gift(g.id) == "Bundle")      # those two nobody carries as a bundle
	check("every gift says what is in it", blank.is_empty(), blank)
	check("a sack names its foods", Names.gift("sack_2") == "Spinach, parsley, lemon" and Names.gift("food_garlic") == "Garlic", Names.gift("sack_2"))
	var it := thing("jug")
	await stand(it.global_position.x, -1.1, it.global_position + Vector3.UP * 0.05)
	await wait(0.6)
	check("looking at the jug says so", main.hud._word == Names.of(f.over) and main.hud._word != "", main.hud._word)
	Settings.put("names", false)
	await wait(0.1)
	check("switched off it says nothing", main.hud._word == "")
	Settings.put("names", true)


func _orders() -> void:
	var o := main.hud.orders
	o.key(true)
	await wait(0.4)
	check("held: they are there", o.on and o.visible)
	o.key(false)
	await wait(0.3)
	check("let go: they are gone", not o.on and not o.visible)
	o.key(true)
	o.key(false)
	await wait(0.4)
	check("tapped: they stay", o.on and o.visible)
	check("nobody waits: it says so", o._none.visible)
	o.key(true)
	o.key(false)
	await wait(0.3)
	check("tapped again: gone", not o.on)
	var e: Evening = k.get_node("Evening")
	for i in 7:
		e._hear_slip(900 + i, "A soup, please", "wanderer", i, "", "") if e.has_method("_hear_slip") else null
		if not e.slips.has(900 + i):
			e.slips[900 + i] = {say = "A soup, please", by = "wanderer", spot = i, line = "", page_asked = "", draws = ""}
		e.papers.lay(900 + i, e.slip_place(900 + i))
	o.turn()
	await wait(0.4)
	var xs := o.waiting().map(func(n: int) -> float: return Evening.SPOTS[e.slips[n].spot])
	var sorted := xs.duplicate()
	sorted.sort()
	check("seven slips, from left to right", o._cards.size() == 7 and xs == sorted, [o._cards.size(), xs])
	var all := Rect2(Vector2.ZERO, main.hud.size)
	check("all of them fit, and the dot stays free", o._cards.values().all(func(p: Paper) -> bool: return all.encloses(Rect2(p.position, p.size)) and p.position.y + p.size.y < all.size.y * 0.5 - 8.0))
	check("not the big one as well", e.papers.reading == -1)
	main.hud.show_pause(true)
	await wait(0.1)
	check("the slate puts them away", not o.on)
	main.hud.show_pause(false)
	for i in 7:
		e.papers.take_away(900 + i)
		e.slips.erase(900 + i)
	await wait(0.3)


func _smell() -> void:
	var it := thing("carrot")
	var all := Morsels.at(k)
	await stand(0.0, 1.8, Vector3(0, 1.2, 6))
	var s := main.smell
	var b := 0.60
	var first := 9.0
	for i in 40:
		b += 0.012
		all.tell(it, {brown = b, black = 0.0, done = 1.0})
		await wait(0.2)
		if s.found and first > 8.0:
			first = b
	check("it smells before it is burnt, and not while it only gets golden", first > 0.76 and first < 0.86, first)
	check("later it burns", s.found.size() == 1 and s.found[0][1] > 0.9, s.found)
	var room := Rect2(Vector2(70, 120), Vector2(1140, 490))
	check("behind you: a sign at the edge", Smell.edge(c.camera, s.found[0][0], room) != Vector2.INF if s.found else false)
	f.look_to(it.global_position)
	await wait(0.1)
	check("in the picture: none", Smell.edge(c.camera, it.global_position, room) == Vector2.INF)
	await wait(5.0)
	check("it gets no darker any more: gone", s.found.is_empty(), s.found)
	var sides := []
	for a: float in [0.0, 0.8, 1.57, 2.4, 3.14, -2.4, -1.57, -0.8]:
		var p := c.camera.global_position + Basis(Vector3.UP, a) * -c.camera.global_basis.z * 3.0
		var q := Smell.edge(c.camera, p, room)
		if q != Vector2.INF:
			sides.append(room.grow(1.0).has_point(q) and (absf(sin(a)) < 0.1 or signf(q.x - room.get_center().x) == -signf(sin(a))))
	check("left is left, and it always stands on the glass", sides.size() >= 6 and sides.all(func(x: bool) -> bool: return x), sides)


func _works_on() -> void:
	Settings.put("works_on", true)
	var it: Item = thing("jug")
	var pot := thing("pot")
	await stand(pot.global_position.x, -1.15, pot.global_position + Vector3.UP * 0.12)
	await give(it)
	f.look_to(pot.global_position + Vector3.UP * 0.12)
	await wait(0.2)
	await _mouse(true)
	await wait(0.9)
	check("pouring", f.working(), FlatHands.WORDS[f.state])
	await _mouse(false)
	await wait(0.6)
	check("let go: the hand pours on", f.working(), FlatHands.WORDS[f.state])
	await _mouse(true)
	await _mouse(false)
	await wait(0.3)
	check("one click: it stops", f.state == FlatHands.CARRY and not f.grip, FlatHands.WORDS[f.state])
	Settings.put("works_on", false)
	await _mouse(true)
	await wait(0.9)
	await _mouse(false)
	await wait(0.2)
	check("switched off it stops when you let go", f.state == FlatHands.CARRY, FlatHands.WORDS[f.state])


func _comfort() -> void:
	check("up is up", Settings.way() == Vector2.ONE)
	Settings.put("flip", true)
	check("or down", Settings.way() == Vector2(1, -1))
	Settings.put("flip", false)
	main._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("it plays on in the background", not AudioServer.is_bus_mute(0))
	Settings.put("hush", true)
	main._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("or not", AudioServer.is_bus_mute(0))
	main._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check("back: it is heard again", not AudioServer.is_bus_mute(0))
	Settings.put("hush", false)


func _in_reach() -> void:
	var it := thing("knife")
	var home := ToolRest.home_of(it)
	await stand(home.origin.x, -Kitchen.TABLE.y - 0.40, home.origin)
	await give(it)
	f.back = true
	await wait(0.2)
	check("in reach the hand does it", f.state == FlatHands.PUTTING, FlatHands.WORDS[f.state])
	await wait(1.2)
	check("the knife is in its notch", it.shelved and it.global_position.distance_to(home.origin) < 0.005 and f.hand().held == null, it.global_position.distance_to(home.origin))
	var s := k.get_node("Pantry") as Pantry
	var crate: Pantry.Crate = s.crates.filter(func(x: Pantry.Crate) -> bool: return x.kind == "onion")[0]
	var n := k.of("onion").size()
	var fresh := k.make("onion", k.new_id(), Transform3D(Basis(), Vector3(STREET.x, 1.2, STREET.y)))
	await stand(STREET.x, STREET.y, Vector3(0, 1.1, 0))
	await give(fresh)
	var far := c.head.distance_to(crate.global_position)
	f.back = true
	await wait(2.5)
	check("an onion flies into its crate, and is one of them again", k.of("onion").size() == n, [far, n, k.of("onion").size()])
	f.back = true
	await wait(0.1)
	check("with empty hands nothing happens", f.state == FlatHands.FREE and not f.back)


## the key in the middle of some work, and right as it ends: the work goes on or it is over, and the thing is never half in the hand
func _amid() -> void:
	for a: Array in [["jug", "pot", "pour"], ["ladle#1", "pot", "stir"], ["knife", "carrot", "cut"], ["bowl#3", "pot", "fill"]]:
		var tool := thing(a[0].get_slice("#", 0), int(a[0].get_slice("#", 1)) if a[0].contains("#") else 0)
		var on := thing(a[1])
		var at := on.global_position + Vector3.UP * (0.12 if a[1] == "pot" else 0.0)
		for early: float in [0.0, 0.15, 0.5, 1.2]:
			await _both_empty()
			if not is_instance_valid(on):
				break
			await stand(at.x, -1.15, at)
			await give(tool)
			f.look_to(at)
			await wait(0.2)
			f.grip = true
			await wait(early)
			var was := f.working()
			f.back = true
			for i in 20:
				f.drag += Vector2.from_angle(i * 0.6) * 0.03
				await get_tree().process_frame
			f.grip = false
			f.back = true
			await wait(2.0)
			if was and tool.holders:
				check("the key right at the end counts", false, a[2])
			check("%s, the key after %.2f s%s" % [a[2], early, " of work" if was else ""], f.state in [FlatHands.FREE, FlatHands.CARRY] and (f.hand().held == null) == (f.state == FlatHands.FREE) and tool.global_position.is_finite() and tool.holders.size() <= 1, [FlatHands.WORDS[f.state], tool.global_position])


## something in each hand: the one goes home, the other one leads from the same moment on
func _each_hand() -> void:
	for a: Array in [["cleaver", "carrot"], ["carrot", "ladle"], ["knife", "onion"]]:
		await _both_empty()
		await stand(STREET.x, STREET.y, Vector3(0, 1.1, 0))
		var one := thing(a[0])
		var two := thing(a[1])
		await give(one)
		var o := f.other()
		k.grab(o, two, two.easy_grip(o.side, Vector3.ZERO, Vector3.BACK))
		await wait(0.3)
		var led := f.hand().held
		check("%s and %s: in both hands" % a, f.hand().held and f.second(), [f.hand().held, f.other().held])
		f.back = true
		await get_tree().process_frame
		await get_tree().process_frame
		var stays := two if led == one else one
		check("%s and %s: only the one that leads goes" % a, f.hand().held == stays and f.state == FlatHands.CARRY and f.second() == null, [f.hand().held, FlatHands.WORDS[f.state]])
		await wait(1.0)
	await _both_empty()


func _fingers() -> void:
	var h := main.hud
	h.touch = true
	h.cooking(true)
	for big: float in [1.0, 5.0, 10.0]:
		Settings.put("buttons", big)
		var spots := [[h.jump_at(), h.jump_wide()], [h.throw_at(), h.jump_wide()], [h.away_at(), h.jump_wide() * 0.78], [h._menu_at(), Hud.MENU * Settings.button()], [h.orders_at(), Hud.MENU * Settings.button()]]
		var apart := true
		for i in spots.size():
			for j in i:
				apart = apart and spots[i][0].distance_to(spots[j][0]) > spots[i][1] + spots[j][1]
		check("no button on another one, size %d" % big, apart)
	Settings.put("buttons", 5.0)
	var it := thing("knife")
	await stand(STREET.x, STREET.y, Vector3(0, 1.1, 0))
	await give(it)
	main.touch._down(3, h.away_at())
	main.touch._up(3)
	await wait(2.0)
	check("a finger on the button: it goes home", it.shelved and it.global_position.distance_to(ToolRest.home_of(it).origin) < 0.01, it.global_position)
	main.touch._down(3, h.orders_at())
	main.touch._up(3)
	await wait(0.3)
	check("a finger on the other one: all orders", h.orders.on)
	main.touch._down(3, h.orders_at())
	main.touch._up(3)
	await wait(0.3)
	check("and away", not h.orders.on)
	h.touch = false
	h.cooking(true)


func _full() -> void:
	var bowl := thing("bowl", 2)
	await stand(STREET.x, STREET.y, Vector3(0, 1.0, 0))
	(k.get_node("Liquids") as Liquids).fill(bowl, {water = 200.0}, 60.0)
	await give(bowl)
	var was: float = (k.get_node("Liquids") as Liquids).brews[bowl.id].amount()
	f.back = true
	await wait(1.5)
	var now: float = (k.get_node("Liquids") as Liquids).brews[bowl.id].amount()
	check("a full bowl comes to stand close by, and nothing is spilt", bowl.holders.is_empty() and Vector2(bowl.global_position.x, bowl.global_position.z).distance_to(c.place) < 1.7 and now > was - 8.0, [bowl.global_position, was, now])


## one of every kind: it goes home, or it stands close by. Never lost, never still in the hand
func _all_away() -> void:
	var stuck := []
	var lost := []
	var drift := []
	var homes := 0
	var near := []
	var only := OS.get_environment("KINDS").split(",", false)
	var part := OS.get_environment("PART").split("/")         # PART=0/4: every fourth one, to run four of these side by side
	var n := 0
	for it in kinds():
		n += 1
		if part.size() == 2 and n % int(part[1]) != int(part[0]):
			continue
		if only and it.kind not in only or it is Haul:
			continue
		await _both_empty()
		await stand(STREET.x, STREET.y, Vector3(0, 1.1, 0))
		if not is_instance_valid(it) or it.inside or it.carrier:
			continue
		var kind := it.kind
		if not await give(it):
			stuck.append(kind + " not in the hand")
			continue
		var id := it.id
		f.back = true
		await wait(0.1)
		var flies := Homeward.at(k).flies(it) if is_instance_valid(it) else false
		await wait(1.7)
		if not is_instance_valid(it) or k.thing(id) == null:
			if not flies:
				lost.append(kind)
			else:
				homes += 1
			continue
		if it.holders:
			stuck.append(kind)
		elif flies:
			homes += 1
			var off := it.global_position.distance_to(ToolRest.home_of(it).origin if ToolRest.belongs(it) else it.home.origin)
			if off > 0.15 and not it is Food:
				drift.append([kind, snappedf(off, 0.01)])
		else:
			near.append(kind)
			if it.global_position.distance_to(c.head) > 3.0:
				lost.append([kind, it.global_position])
			k.go_home(it)
	check("nothing stays in the hand", stuck.is_empty(), stuck)
	check("nothing gets lost", lost.is_empty(), lost)
	check("what flew home lies where it lay", drift.is_empty(), drift)
	print("%d went home, put down close by: %s" % [homes, near])
