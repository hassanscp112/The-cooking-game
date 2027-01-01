extends "res://stock/tests/unload.gd"
## The mortar's bowls and its lemon jug get emptier on a journey, and one box from the grocery fills all of them:
##   godot --headless --fixed-fps 60 res://stock/tests/mortar_box.tscn -- [_box ...]        SHOTS=dir and a screen: pictures of the bowls at every level

const BOX := "mortar_box"
var mo: Mortars


func tests() -> Array[Callable]:
	super()
	var all: Array[Callable] = [_endless_game, _less, _pours_less, _one_sees_it, _box, _in_the_hand, _dry_ones, _in_a_basket, _kept]
	return all + ([_look_at_them] if OS.get_environment("SHOTS") else [])


func _with_mortar(journey := true) -> void:
	await _begins(journey)
	y().give(Worth.gift("mortar"), PackedInt32Array())
	await wait(1.0)
	mo = k.get_node("Mortars")


func bowl(kind: String) -> Item:
	for id: int in mo.stocks:
		if mo.stocks[id].kind == kind:
			return mo.stocks[id].it
	return null


func share(it: Item) -> float:
	return st.left(it) / Stock.full(it)


func jug() -> Item:
	return k.of("lemon_jug")[0]


## all of them, so much less
func _empties(to: float) -> void:
	for it in st.vessels(BOX):
		if it == jug():
			st._sets(it, to * Stock.full(it))
		else:
			st.level[it.id] = to * Stock.full(it)


## tips a bowl over a place, as a hand does
func _tip(it: Item, at: Vector3, secs: float) -> void:
	var was := it.global_transform
	it.freeze = true
	it.global_transform = Transform3D(Basis(Vector3.BACK, 1.9), at)
	await wait(secs)
	it.global_transform = was
	it.freeze = false
	await wait(0.2)


func _endless_game() -> void:
	await _with_mortar(false)
	var it := bowl("cumin")
	check("in the endless game nothing is counted there", mo.stocks.size() == 16 and not Stock.runs_out(it) and not Stock.runs_out(jug()) and st.vessels(BOX).is_empty() and not mo.counted(mo.stocks[it.id]))
	await _tip(it, it.global_position + Vector3(0.1, 0.25, 0), 1.0)
	check("one sees that some of it fell out", mo.stocks[it.id].full < 0.95, mo.stocks[it.id].full)
	await wait(2.5)
	check("and then it is full again", mo.stocks[it.id].full == 1.0, mo.stocks[it.id].full)


func _less() -> void:
	await _with_mortar()
	var all := st.vessels(BOX)
	check("sixteen bowls and the jug are counted, all full", all.size() == 17 and all.all(func(it: Item) -> bool: return Stock.runs_out(it) and is_equal_approx(share(it), 1.0)), [all.size(), all.map(share)])
	check("the shop knows that one can use the box", m.has(BOX) and st.has(BOX) == 1.0 and st.room(BOX) == 0.0 and st.belongs_in("bag_" + BOX) == null, [m.has(BOX), st.has(BOX)])
	st.level[bowl("cumin").id] = 15.0
	check("it has as much as the emptiest of them", is_equal_approx(st.has(BOX), 15.0 / 40.0) and st.belongs_in("bag_" + BOX) == bowl("cumin"), [st.has(BOX), st.belongs_in("bag_" + BOX)])
	st.level[bowl("cumin").id] = 30.0
	check("nobody opens it for a bowl that is more than half full", st.belongs_in("bag_" + BOX) == null)
	check("there are %s" % "ware_mortar_box", Cards.all.has("ware_" + BOX) and Cards.all.has("bag_" + BOX) and Worth.ware(BOX).price == 4)
	check("hummus: its chickpeas are there", e.can().foods.has("sumac") and e.can().foods.has("garlic"), e.can().foods)
	st.level[bowl("sumac").id] = 0.0
	check("nobody asks for what is used up", not e.can().foods.has("sumac"), e.can().foods)


func _pours_less() -> void:
	await _with_mortar()
	for kind: String in ["chickpea", "pepper", "leaf"]:
		var it := bowl(kind)
		var s: Mortars.SpiceBowl = mo.stocks[it.id]
		await _tip(it, it.global_position + Vector3(0, 0.3, 0), 1.0)
		var left := st.left(it)
		check("%s: less after it was tipped" % kind, left < Stock.full(it) * 0.995 and absf(s.full - share(it)) < 0.02, [left, s.full])
		await wait(2.5)
		check("%s: and it stays so" % kind, is_equal_approx(st.left(it), left), [st.left(it), left])
		st.level[it.id] = float(Crush.KINDS[kind].one) * 3.5
		await _tip(it, it.global_position + Vector3(0, 0.3, 0), 2.0)
		check("%s: the last four fall, and then it is empty" % kind, st.left(it) == 0.0 and s.full == 0.0, [st.left(it), s.full])
		var was := mo.crumbs.flying.size()
		await _tip(it, it.global_position + Vector3(0, 0.3, 0), 0.6)
		check("%s: nothing comes out of an empty bowl" % kind, not mo._poured.keys().any(func(o: Vector2i) -> bool: return o.x == it.id), [mo._poured, was, mo.crumbs.flying.size()])


## the heap gets lower, and never goes through the bowl
func _one_sees_it() -> void:
	await _with_mortar()
	for it in st.vessels(BOX):
		if it == jug():
			continue
		var s: Mortars.SpiceBowl = mo.stocks[it.id]
		var last := INF
		var bad_ := []
		for q: float in [1.0, 0.75, 0.5, 0.25, 0.12, 0.05, 0.0]:
			st.level[it.id] = q * Stock.full(it)
			await wait(0.5)
			var high := -INF
			var inv := it.drawn().affine_inverse()
			for g in s.lying:
				var p := inv * g.at
				if p.length() < 0.001:                       # not there
					continue
				high = maxf(high, p.y)
				if p.y < float(it.card.solid[0].floor) - 0.001 or Vector2(p.x, p.z).length() > float(it.card.solid[0].wall[-1][0]):
					bad_.append([q, g.shape, p])
			if high > last + 0.0005:
				bad_.append([q, "higher", high, last])
			last = high
		check("%s: lower and lower, in its bowl, and gone at the end" % s.kind, bad_.is_empty() and last == -INF, [bad_, last])


func _box() -> void:
	await _with_mortar()
	_empties(0.2)
	st.level[bowl("garlic").id] = 0.0
	await wait(0.6)
	_fill({"bag_" + BOX: 1})
	await _in_front()
	check("it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	var secs := await _presses()
	await wait(0.5)
	check("all seventeen are full again", st.vessels(BOX).all(func(it: Item) -> bool: return share(it) > 0.98), st.vessels(BOX).map(share))
	check("and not too full", st.vessels(BOX).all(func(it: Item) -> bool: return share(it) < 1.02))
	check("one sees it", mo.stocks.values().all(func(s: Mortars.SpiceBowl) -> bool: return s.full > 0.97))
	check("the box is gone, the hand is empty, in under five seconds", in_b().is_empty() and c.hands[0].held == null and c.hands[1].held == null and secs < 5.0, [in_b(), secs])
	await wait(4.5)
	check("nothing of it is left", st._open.is_empty() and st._over.is_empty() and st._runs.is_empty() and not k.items.any(func(it: Item) -> bool: return it.kind == "bag_" + BOX))


## where a cook stands before them. The cook stands at the table's own -z
func _in_front(off := 0.0, far := 0.80) -> void:
	var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Mortars.SPOT)[0]
	var q := t.out(Vector2(off, -far))
	await stand(q.x, q.y, Vector3(t.at.x, t.top, t.at.y))
	await wait(0.5)


func _in_the_hand() -> void:
	await _with_mortar()
	for off: float in [0.0, 0.55, -0.55]:
		_empties(0.3)
		await wait(0.5)
		ga.act("lay", [b.id, ga.hung(0), true])
		await _in_front(off)
		var it := k.make("bag_" + BOX, k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0.2, -0.3, -0.4)))
		f._choose_grip(c.hands[0], it)
		k.grab(c.hands[0], it, c.hands[0].grip)
		await wait(0.5)
		f.look_to(bowl("garlic").global_position + Vector3.UP * 0.03)
		await wait(0.4)
		check("a click on a bowl with the box in the hand, from %.2f" % off, f.job == "put", [f.job, f._hit.get("collider")])
		await click()
		await until(func() -> bool: return not f.working(), 6.0)
		await wait(0.6)
		check("all full, and the hand is empty", st.has(BOX) > 0.97 and c.hands[0].held == null, [st.has(BOX), c.hands[0].held])


## a bag of dry chickpeas is for the soaked ones too, and never for the cooked ones
func _dry_ones() -> void:
	await _with_mortar()
	var raw := bowl("chickpea_raw")
	var done := bowl("chickpea")
	check("the dry ones belong together", raw in st.vessels("chickpeas") and not done in st.vessels("chickpeas"), st.vessels("chickpeas"))
	check("salt too", bowl("salt") in st.vessels("salt"), st.vessels("salt"))


## what lies in the basket with it lies beside it or on it, never in it
func _in_a_basket() -> void:
	await _with_mortar()
	_fill({tomato = 3, onion = 2, egg = 2, bag_mortar_box = 1, butter_pot = 1})
	var says := []
	for q: float in [1.0, 0.5, 0.0]:
		_empties(q)
		says.append(load("res://input/jobs/a_market_take.gd").left_at_home(m, BOX))
	check("in the shop one reads how full they are", says == ["All are full at the cart", "Some are half full at the cart", "Some are nearly empty at the cart"], says)
	check("one fits in with the rest", b.things.size() == 9 and not b.room("bag_mortar_box") and b.room("tomato"), b.things.size())
	var box: Dictionary = b.things.filter(func(e: Dictionary) -> bool: return e.kind == "bag_mortar_box")[0]
	var nearest := INF
	for e in b.things:
		if e != box:
			for p: Vector4 in b._balls(box):
				nearest = minf(nearest, Vector3(p.x, p.y, p.z).distance_to(Vector3(e.at.x, e.at.y, e.at.z)) / (p.w + e.at.w))
	check("and nothing reaches into it", nearest > 0.75, nearest)            # the balls are an eighth wider than the box
	b.things.clear()
	b._dirty = true


func _kept() -> void:
	await _with_mortar()
	y().owned.append("mortar")
	st.level[bowl("garlic").id] = 90.0
	st.level[bowl("saffron").id] = 0.0
	st._sets(jug(), 60.0)
	await wait(0.4)
	e.save()
	main.to_front()
	await wait(0.5)
	await start_again()
	await wait(1.5)
	mo = k.get_node("Mortars")
	st = Stock.at(k)
	check("as much as before", absf(st.left(bowl("garlic")) - 90.0) < 0.2 and st.left(bowl("saffron")) == 0.0 and absf(st.left(jug()) - 60.0) < 0.5, [st.left(bowl("garlic")), st.left(bowl("saffron")), st.left(jug())])
	check("the others are full", share(bowl("cumin")) == 1.0)
	check("and one sees it", mo.stocks[bowl("saffron").id].full == 0.0, mo.stocks[bowl("saffron").id].full)


func _look_at_them() -> void:
	var into := OS.get_environment("SHOTS")
	await _with_mortar()
	main.set_process(false)
	main.title_cam.fov = 40.0
	main.view.use_camera(main.title_cam)
	main.title_cam.make_current()
	var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == Mortars.SPOT)[0]
	for q: float in [1.0, 0.7, 0.4, 0.15, 0.06, 0.0]:
		_empties(q)
		await wait(0.8)
		for side in 2:
			var at := Vector3(t.out(Vector2(0.45 if side == 0 else -0.25, 0.235)).x, t.top + 0.03, t.out(Vector2(0.45 if side == 0 else -0.25, 0.235)).y)
			var from := t.out(Vector2(0.45 if side == 0 else -0.25, -0.12))
			main.title_cam.look_at_from_position(Vector3(from.x, t.top + 0.42, from.y), at)
			RenderingServer.render_loop_enabled = true
			for i in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/bowls_%03d_%d.png" % [into, int(q * 100), side])
			RenderingServer.render_loop_enabled = false
	main.set_process(true)
