extends "res://tests/run.gd"
## Cooks eat and sit on the logs (yum/):   godot --headless --fixed-fps 60 res://tests/yum.tscn [-- _bread ...]   (`new_cart`: with hardly any station there yet)

var y: Yum
var f: FlatHands
var c: Cook


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	if "new_cart" in OS.get_cmdline_user_args():
		Saved.dir = "user://test_%d/" % OS.get_process_id()
	main.start()
	if "new_cart" in OS.get_cmdline_user_args():
		k.get_node("Evening").begin()
	y = k.get_node("Yum")
	f = k.flat
	c = k.my_cook()
	await wait(0.3)
	if "new_cart" in OS.get_cmdline_user_args():
		check("a new cart", k.get_node("Evening").open and k.items.filter(func(o: Item) -> bool: return not o.shelved).size() < 200, [k.items.size(), k.parts.size(), k.get_node_or_null("Oven")])
	var only := Array(OS.get_cmdline_user_args()).filter(func(w: String) -> bool: return w != "new_cart")
	for t: Callable in [_sit, _beside_a_traveler, _between_cooks, _bread, _click_throws, _on_the_log, _carrot, _small_piece, _bowl, _plate, _raw, _at_the_table, _friend_eats, _friends_plate, _cups, _late, _seated, _beside_a_guest, _all_1, _all_2, _all_3, _all_4]:
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		if y.seats.has(c.peer):
			y.act("up", [])
		for h in c.hands:
			k.release(h)
		for o in k.cooks.keys():
			if o != c.peer:
				k.drop_cook(o)
		f.grip = false
		f.walk = Vector2.ZERO
		await wait(0.7)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func to(x: float, z: float, at: Vector3) -> void:
	c.place = Vector2(x, z)
	await wait(0.1)
	await look_at_place(func() -> Vector3: return at)
	await wait(0.1)


func press(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.6)


## a new thing in the right hand, out in the open
func give(kind: String) -> Item:
	var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.3, 1.2, 2.3)))
	hold(c.hands[0], it)
	await wait(0.4)
	return it


func hold(h: Hand, it: Item) -> void:
	h.aim = it.global_transform * it.easy_grip(h.side, Vector3.ZERO, Vector3(0, 0.3, 1))
	var full := Kitchen._ids(k.riders(it))
	if not h.cook.local:                                      # as the news from a friend brings it
		h.cook.news.aim[h.number] = h.aim
		h.cook.news.squeeze[h.number] = 1.0
	k._hold(h.cook.peer, h.number, it.id, it.easy_grip(h.side, Vector3.ZERO, Vector3(0, 0.3, 1)))
	if not h.cook.local:
		k._load(it, h.cook.peer, full)


func friend(at: Vector2, yaw := 0.0, who := 77) -> Cook:
	var o := k.add_cook(who, k.free_seat(), "Friend")
	o.news = {head = Vector3(at.x, Cook.TALL + Clearing.high(at), at.y), air = 0.0, yaw = yaw, pitch = 0.0, aim = [o.hands[0].aim, o.hands[1].aim], squeeze = [0.0, 0.0], push = [0.0, 0.0], mood = [0, 0]}
	await wait(0.6)
	return o


## a step before that place, between the log and the fire
func before(i: int, along: float) -> void:
	var s := y._side(i, y.room(1, i, along)[2])
	var p := y._on(i, along)
	await to(p.x + s.x * 0.9, p.z + s.y * 0.9, on_log(i, along))


func on_log(i: int, along: float) -> Vector3:
	return y._on(i, along) + Vector3(0, -0.02, 0)


func _sit() -> void:
	for i in 2:
		await before(i, 1.2)
		check("on log %d one can sit" % i, f.job == "sit", [f.job, c.place, f._hit.get("position"), on_log(i, 1.2), y.log_at(on_log(i, 1.2)), y.room(1, i, 1.2)])
		await press(0.06)
		check("a click and you sit", y.seats.has(c.peer) and c.sits.is_valid(), y.seats)
		await wait(0.4)
		check("as high as the log and you", absf(c.head.y - y.final_place(1).origin.y - Cook.SITS - Cook.ON_LOG) < 0.02, c.head.y)
		var d := Clearing.FIRE - c.head
		check("you look to the fire", absf(angle_difference(c.yaw, atan2(-d.x, -d.z))) < 0.7, angle_difference(c.yaw, atan2(-d.x, -d.z)))
		var was := c.head
		f.walk = Vector2(0, -1)
		await get_tree().process_frame
		await get_tree().process_frame
		check("a step and you are up", not c.sits.is_valid() and not y.seats.has(c.peer))
		check("the eyes don't jump", c.head.distance_to(was) < 0.12, c.head.distance_to(was))
		await wait(0.9)
		f.walk = Vector2.ZERO
		check("and stand", absf(c.head.y - Cook.TALL - Clearing.high(c.place)) < 0.06, c.head.y)


func _beside_a_traveler() -> void:
	var g: Guests = k.get_node("Guests")
	var n := g.call_one()
	var t: Traveler = g.who[n]
	var i := int(Clearing.camp().seats[t.seat_no].log)
	var at: float = Clearing._along(Clearing.camp().bars[i], Vector2(g.seats[t.seat_no].at.x, g.seats[t.seat_no].at.z)).x * y.long(i)
	await before(i, at)
	await press(0.06)
	check("beside the traveler, not on its place", y.seats.has(c.peer) and absf(y.seats[c.peer][1] - at) >= Yum.APART - 0.01, [y.seats, at])
	check("its own place is never given away", not y._may_sit(1, i, at, y.seats[c.peer][2]))
	check("others hear where a cook sits", y.cook_near(y.final_place(1).origin, 0.3) and not y.cook_near(Vector3.ZERO, 0.3))
	g._on_gone(n)


func _between_cooks() -> void:
	var o := await friend(Vector2(0.3, 3.4))
	y._do_sit(77, 1, 1.6, y.room(77, 1, 1.6)[2])
	check("a friend sits", o.sits.is_valid() and o.on_log)
	await before(1, 1.65)
	await press(0.06)
	check("next to the friend", y.seats.has(1) and absf(y.seats[1][1] - 1.6) >= Yum.APART - 0.01 and absf(y.seats[1][1] - 1.6) < 1.0, y.seats)
	await wait(0.5)
	k.drop_cook(77)
	await wait(0.1)
	check("who leaves the game leaves the log", not y.seats.has(77))


const SKY := Vector3(0.6, 1.7, 9.0)

func _bread() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("loaf_1")
	check("food and nothing before you: you can eat", f.job == "eat", f.job)
	var id := it.id
	await press(0.45)
	check("one bite is gone, no more", is_instance_valid(it) and Ware.eaten(it) > 0.1 and Ware.eaten(it) < 0.3, Ware.eaten(it))
	check("it stays in the hand", held() == it)
	await press(8.0)
	check("all of it is eaten", k.thing(id) == null and held() == null, Ware.eaten(it) if is_instance_valid(it) else "")
	await wait(0.4)
	check("and the hand is free", f.state == FlatHands.FREE, f.state)


func _click_throws() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("loaf_1")
	await press(0.06)
	check("a short click throws, as always", held() == null and Ware.eaten(it) == 0.0, held())


func _on_the_log() -> void:
	await before(1, 1.2)
	var it := await give("loaf_1")
	await look_at_place(func() -> Vector3: return on_log(1, 1.2))
	check("sitting down with a full hand", f.job == "sit", f.job)
	await press(0.06)
	await wait(0.6)
	check("it is still in the hand", held() == it and y.seats.has(1))
	await look_at_place(func() -> Vector3: return Clearing.FIRE + Vector3.UP * 0.2)
	check("and there you can eat", f.job == "eat", f.job)
	await press(1.2)
	check("a bite on the log", Ware.eaten(it) > 0.1, Ware.eaten(it))


func _carrot() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("carrot") as Food
	var was := it.volume()
	await press(0.45)
	check("a bite off a carrot", is_instance_valid(it) and it.volume() < was * 0.97 and it.volume() > was * 0.4, it.volume() / was if is_instance_valid(it) else "")
	check("and the bitten piece doesn't lie about", k.items.filter(func(o: Item) -> bool: return o is Food and o.root == it.root).size() == 1)
	var id := it.id
	await press(9.0)
	check("and the rest", k.thing(id) == null)


func _small_piece() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("walnut")
	if y.way(it) == "":
		return
	var id := it.id
	await press(0.45)
	check("a small thing goes in at once", k.thing(id) == null or y.way(it) == "chunk")


func soup() -> Liquids:
	return k.get_node("Liquids")


func _bowl() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("bowl")
	check("nothing to eat in an empty bowl", f.job != "eat", f.job)
	soup().brews[it.id].add({"water": 260.0, "~salt": 2.0}, 60.0)
	await wait(0.5)
	check("soup can be drunk", f.job == "eat" and y.way(it) == "sip", [f.job, y.way(it)])
	var was: float = soup().brews[it.id].amount()
	await press(0.6)
	var now: float = soup().brews[it.id].amount()
	check("a sip", now < was - 20.0 and now > was * 0.4, [was, now])
	await wait(0.5)
	check("nothing is spilled when you stop", soup().brews[it.id].amount() > now - 3.0, soup().brews[it.id].amount())
	await press(9.0)
	check("and all of it", soup().brews[it.id].amount() < 5.0, soup().brews[it.id].amount())
	check("the bowl stays", held() == it)


func plate(with: String, n: int, h: Hand) -> Item:
	var it := k.make("flat_plate", k.new_id(), Transform3D(Basis(), Vector3(0.6, 1.2, 2.6)))
	for i in n:
		k.make(with, k.new_id(), Transform3D(Basis(), Vector3(0.6 + 0.045 * cos(i * TAU / n), 1.225, 2.6 + 0.045 * sin(i * TAU / n))))
	hold(h, it)                                              # it takes along what lies on it
	await wait(0.5)
	return it


func _plate() -> void:
	await to(0.6, 2.2, SKY)
	var it := await plate("falafel", 5, c.hands[0])
	check("a plate of things", y.way(it) == "scoop" and f.job == "eat" and it.cargo.size() == 5, [y.way(it), f.job, it.cargo.size()])
	await press(1.0)
	check("fingers take one", it.cargo.size() == 4, it.cargo.map(func(o: Item) -> String: return "%s %d" % [o.kind, o.id]))
	await press(8.0)
	check("until none is left", it.cargo.is_empty(), it.cargo.size())
	check("and the plate stays", held() == it)


func _raw() -> void:
	await to(0.6, 2.2, SKY)
	await give("lamb")
	check("raw meat: one can, but", f.job == "eat", f.job)
	await press(0.45)
	check("it tastes bad", f._job._word == "disgusted", f._job._word)


## who sits with dinner in the hand eats it, wherever they look: into the fire, at the pot, at a pan on the coals, down at their feet
func _seated() -> void:
	k.get_node("Guests").process_mode = Node.PROCESS_MODE_DISABLED      # one you look at takes the plate, and rightly so
	for seat: Array in [[1, 0.6], [1, 1.7], [0, 1.5]]:
		await before(seat[0], seat[1])
		await press(0.06)
		await wait(0.5)
		check("sits", y.seats.has(c.peer))
		var d := Clearing.FIRE - c.head
		var ahead := atan2(-d.x, -d.z)
		var not_so := {}
		for kind: String in ["plate", "hummus", "bowl", "glass", "loaf_1", "carrot", "kebab", "falafel"]:
			var it: Item
			if kind == "plate":
				it = await plate("falafel", 5, c.hands[0])
			else:
				it = await give("flat_plate" if kind == "hummus" else kind)
				if kind in ["bowl", "glass"]:
					soup().brews[it.id].add({water = 200.0 if kind == "bowl" else 70.0}, 60.0)
				elif kind == "hummus":                           # what was pounded and mixed is no thing of its own: it lies in the plate as a heap
					var mo := k.get_node("Mortars") as Mortars
					var w: Dictionary = Crush.KINDS.chickpea
					for n in 40:
						mo.crumbs.fly(mo.crumbs.make("chickpea", w.shape, w.size, w.one), it.global_position + Vector3(0.03 * cos(n), 0.05 + 0.004 * n, 0.03 * sin(n)), Vector3.ZERO, mo.bed(it))
					await wait(0.8)
					check("there is something on it", not mo.bed(it).empty() and y.way(it) == "scoop", y.way(it))
			await wait(0.5)
			for i in 45:                                         # all over the picture
				c.yaw = ahead + (i % 9 - 4) * 0.20
				c.pitch = 0.25 - (i / 9) * 0.30
				await wait(0.05)
				var on: Object = f._hit.collider if f._hit else null
				if f.job not in ["eat", "drink"] and not (f.job == "feed" and on is KittenBody):      # a cat you point at gets a bite
					var w := "%s%s: %s at %s" % [kind, "" if c.hands[0].held == it or c.hands[1].held == it else " (somebody took it)", f.job, on.kind if on is Item else on.name if on else "nothing"]
					not_so[w] = not_so.get(w, 0) + 1
			for o in k.riders(it):
				k.vanish(o)
			for h in c.hands:
				k.release(h)
			k.vanish(it)
			await wait(0.2)
		check("on the log dinner is eaten, seat %s" % [seat], not_so.is_empty(), not_so)
		y.act("up", [])
		await wait(1.0)
	k.get_node("Guests").process_mode = Node.PROCESS_MODE_INHERIT


## whoever is hungry beside you doesn't take the plate off your knees, but gets it when you turn to them with it
func _beside_a_guest() -> void:
	var g := k.get_node("Guests") as Guests
	await before(1, 1.7)
	await press(0.06)
	await wait(0.5)
	var it := await plate("falafel", 5, c.hands[0])
	var t := Traveler.new()
	k.add_child(t)
	t.set_process(false)
	for side: float in [-1.0, 1.0]:
		t.global_position = c.head + c.facing() * Vector3(side * 0.7, 0, 0) + Vector3.DOWN
		check("not while you look at the fire", not g._for_them(it, t))
		var yaw := c.yaw
		c.yaw -= side * 1.45
		check("but when you turn to them", g._for_them(it, t))
		c.yaw = yaw
	t.free()
	y.act("up", [])
	await wait(1.0)
	check("and standing up as before", g._for_them(it, null))


func _at_the_table() -> void:
	give_back()
	c.place = Vector2(0, -1.05)
	var it := await give("loaf_1")
	await look_at_place(func() -> Vector3: return free_spot())
	check("over the table it is put down, not eaten", f.job != "eat", f.job)
	check("nobody ate", Ware.eaten(it) == 0.0)


func _friend_eats() -> void:
	await to(0.6, 2.2, SKY)
	var it := await give("loaf_1")
	var o := await friend(Vector2(0.6, 3.2))
	await look_at_place(func() -> Vector3: return o.head)
	check("a friend's hood: feed them", f.job == "eat" and f._job._eater == 77, f.job)
	await press(0.5)
	check("they took a bite", Ware.eaten(it) > 0.1 and Ware.eaten(it) < 0.4, Ware.eaten(it))
	check("and it was at their mouth", o.chews > 0.0 or y._mouths.has(77))
	await wait(0.4)
	var hood: Dictionary = Tasting.at(k)._hoods.get(77, {})
	check("plain bread, but from a friend: they are pleased", hood and hood.face.shown == "pleased", hood)
	await look_at_place(func() -> Vector3: return o.head + Vector3.DOWN * 0.38)
	check("lower down you hold it out, as before", f.job == "offer", f.job)


func _friends_plate() -> void:
	await to(0.6, 2.2, SKY)
	var o := await friend(Vector2(0.6, 3.1))
	var it := await plate("falafel", 4, o.hands[0])
	await look_at_place(func() -> Vector3: return it.global_position + Vector3.UP * 0.01)
	check("from a friend's plate", f.job == "eat" and f._job._share, [f.job, it.global_position, k.riders(it).size(), it.holders.size(), y.way(it)])
	await press(0.9)
	check("one less on it", k.riders(it).size() == 3, k.riders(it).size())
	check("they still have it", o.hands[0].held == it)
	await press(0.06)
	await wait(0.5)
	check("a click takes the plate", held() == it, held())


func _cups() -> void:
	await to(0.6, 2.2, SKY)
	var a := await give("bowl")
	var o := await friend(Vector2(0.6, 3.5))      # not in my way: whoever stands isn't pushed aside any more
	var b := k.make("bowl", k.new_id(), Transform3D(Basis(), Vector3(0.6, 1.2, 2.9)))
	hold(o.hands[0], b)
	o.news.aim[0] = Transform3D(Basis(), Vector3(0.6, 1.2, 2.95)) * o.hands[0].grip
	await wait(0.2)
	for it: Item in [a, b]:
		soup().brews[it.id].add({water = 200.0}, 60.0)
	await wait(0.5)
	await look_at_place(func() -> Vector3: return o.head)
	check("two drinks: cheers", f.job == "cheers", f.job)
	var near := 9.0
	f.grip = true
	for i in 90:
		await get_tree().process_frame
		if y.toasts.has(b.id):                                   # as a friend's own device does it
			o.news.aim[0] = Transform3D(Basis(), y.toasts[b.id][0]) * o.hands[0].grip
		near = minf(near, a.global_position.distance_to(b.global_position))
		if i == 5:
			f.grip = false
	check("the cups meet", near < 0.22 and near > 0.15, near)
	check("and it was heard", f.done.has("cheers"))
	check("nothing went over", soup().brews[a.id].amount() > 190.0, soup().brews[a.id].amount())


func _late() -> void:
	await friend(Vector2(0.3, 3.4))
	y._do_sit(77, 1, 1.6, y.room(77, 1, 1.6)[2])
	var w := y.pack()
	k.cooks[77].sits = Callable()
	k.cooks[77].on_log = {}
	y.seats.clear()
	y.unpack(w)
	await wait(0.1)
	check("a late friend sees who sits", y.sits_here(k.cooks[77]))


## every food there is: can one bite into it, and is there less of it then?
func _all_1() -> void: await _all(0)
func _all_2() -> void: await _all(1)
func _all_3() -> void: await _all(2)
func _all_4() -> void: await _all(3)


func _all(part: int) -> void:
	await to(0.6, 2.2, SKY)
	var not_so := []
	var how := {}
	var kinds := Cards.all.keys().filter(func(q: String) -> bool: return Cards.all[q].get("food", false) or Cards.all[q].get("goes_in", false) or Cards.all[q].has("eaten") or Foods.has(q))
	kinds.sort()
	for i in range(part, kinds.size(), 4):
		var kind: String = kinds[i]
		var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.6, 1.2, 2.6)))
		var w := y.way(it)
		how[w] = how.get(w, []) + [kind]
		if w == "" or it.card.has("two"):
			k.vanish(it)
			continue
		hold(c.hands[0], it)
		await wait(0.35)
		var id := it.id
		var was: float = it.volume() if it is Food else 0.0
		await look_at_place(func() -> Vector3: return SKY, 0.1)
		if f.job != "eat":
			not_so.append([kind, w, f.job])
		else:
			f.grip = true
			await wait(0.5)
			f.grip = false
			await wait(0.35)
			var left: Item = k.thing(id)
			if left and Ware.eaten(left) < 0.05 and not (left is Food and left.volume() < was * 0.97):
				not_so.append([kind, w, "nothing gone", left.volume() / maxf(was, 1e-9) if left is Food else 0.0, f.job, y.heard])
			if left and left != held():
				not_so.append([kind, w, "not in the hand any more"])
		for h in c.hands:
			k.release(h)
		if k.thing(id):
			k.vanish(k.thing(id))
		await wait(0.2)
	for w: String in how:
		print("WAY ", w if w else "none", ": ", " ".join(how[w]))
	check("every food can be eaten (%d)" % part, not_so.is_empty(), not_so)
