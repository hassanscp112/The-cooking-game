extends "res://market/tests/buy.gd"
## A full basket is unloaded with one press, a handful at a time, and a bag is poured into its jar:
##   godot --headless --fixed-fps 60 res://stock/tests/unload.tscn -- [_basket ...]        OUT=dir: what the cook sees of it, and a friend, on a screen

const FOODS := ["tomato", "potato", "garlic", "lentils", "oil", "black_pepper", "flour", "honey"]

var st: Stock
var b: Trug
var ga: Gather
var _n := 0
var _dir := ""


func tests() -> Array[Callable]:
	super()
	return [_basket, _a_bag_in_the_hand, _what_is_full_stays, _an_empty_crate, _walks_away, _is_saved, _endless, _empty_bags, _at_the_grill, _at_the_big_stations]


func _begins(journey := true) -> void:
	_dir = OS.get_environment("OUT")
	RenderingServer.render_loop_enabled = false              # a picture is drawn only when one is taken. Needs --fixed-fps
	main.to_front()
	await wait(0.2)
	Saved.start_new(false, journey)
	await start_again()
	ga = k.get_node("Gather")
	g.crowd.on = false
	(k.get_node("Day") as Day).set_to(11.0, 1)
	m = k.get_node("Market")
	st = Stock.at(k)
	for id: String in FOODS:
		y().owned.append("food_" + id)
	y().give(Worth.gift("food_tomato"), PackedInt32Array())
	y().give({id = "x", foods = FOODS}, PackedInt32Array())
	await wait(0.8)
	for t: Trug in ga.trugs():
		if t.worn == 0 and b == null or not is_instance_valid(b):
			b = t
	ga.act("wear", [b.id])
	await wait(0.6)


func _fill(what: Dictionary) -> void:
	b.things.clear()
	for kind: String in what:
		for i in what[kind]:
			b.add(kind)
	b._dirty = true


func in_b() -> Dictionary:
	var out := {}
	for e in b.things:
		out[e.kind] = out.get(e.kind, 0) + 1
	return out


## before them, as one comes to the table, and the look goes to the middle of them
func _before(ids: Array, z := -1.0) -> void:
	var mid := Vector3.ZERO
	for id: String in ids:
		mid += (st.place(id) as Node3D).global_position / ids.size()
	var q := Clearing.room_for(Vector2(mid.x, mid.z + z), 0.0, true)
	await stand(q.x, q.y, mid)
	await wait(0.4)


func _presses() -> float:
	f.back = true
	var steps := 0
	while (f.working() or steps < 10) and steps < 1800:
		if _dir and steps % 4 == 0:
			await _pic()
		steps += 1
		await get_tree().physics_frame
	await wait(0.6)
	return steps / 60.0


func _pic() -> void:
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [_dir, _n])
	_n += 1


func _has(ids: Array) -> Dictionary:
	var out := {}
	for id: String in ids:
		out[id] = st.has(id)
	return out


func _basket() -> void:
	await _begins()
	var what := {onion = 2, tomato = 6, potato = 4, garlic = 5, bag_lentils = 1, bag_oil = 1, bag_black_pepper = 1}
	var ids := what.keys().map(func(x: String) -> String: return x.trim_prefix("bag_"))
	for id: String in ids:
		print("       %s at %s, room %s" % [id, (st.place(id) as Node3D).global_position, st.room(id)])
	for it: Item in ids.filter(func(x: String) -> bool: return st.place(x) is Item).map(func(x: String) -> Item: return st.place(x)):
		st._sets(it, 0.0)
	for id: String in ids:                                   # what one gets for nothing comes in a full crate
		st.pantry().gets(id, mini(0, int(st.room(id)) - int(what.get(id, 0)) - 2) if st.place(id) is Pantry.Crate else 0)
	await wait(0.3)
	_fill(what)
	var was := _has(ids)
	await _before(ids)
	check("it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	var at_ := Time.get_ticks_usec()
	for i in 20:
		f.puts_back._ago = -9.0
		f.puts_back._looks(b)
	at_ = (Time.get_ticks_usec() - at_) / 20
	check("looking for all the places takes less than 2 ms, and that five times a second", at_ < 2000, at_)
	var n := 0
	while in_b() and n < 4:
		n += 1
		if n > 1:
			await _before([in_b().keys()[0].trim_prefix("bag_")])
		var s_ := await _presses()
		print("       press %d: %.1f s, still in it %s" % [n, s_, in_b()])
	check("empty after %d" % n, in_b().is_empty() and n < 3, in_b())
	await wait(0.8)
	var now := _has(ids)
	for i in ids.size():
		var kind: String = what.keys()[i]
		var due: float = minf(what[kind] * Stock.much(kind), Stock.full(st.place(ids[i])) if st.place(ids[i]) is Item else 999.0)
		check("%s: all of it" % ids[i], absf(now[ids[i]] - was[ids[i]] - due) < 1.0, [was[ids[i]], now[ids[i]], due])
	check("nothing in the hands, nothing in the air", c.hands[0].held == null and c.hands[1].held == null and st._way.is_empty() and k.get_node("Toss").get_child_count() == 0, [c.hands[0].held, st._way])
	await wait(4.0)
	check("and nobody has an open bag", st._open.is_empty() and st._runs.is_empty() and not k.items.any(func(it: Item) -> bool: return it.kind.begins_with("bag_")), [st._open, st._runs])


func _a_bag_in_the_hand() -> void:
	await _begins()
	ga.act("lay", [b.id, ga.hung(0), true])
	for how in ["R", "a click"]:
		var jar := st.place("honey") as Item
		st._sets(jar, 0.0)
		await wait(0.2)
		await _before(["honey"])
		var it := k.make("bag_honey", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0.2, -0.3, -0.4)))
		f._choose_grip(c.hands[0], it)
		k.grab(c.hands[0], it, c.hands[0].grip)
		await wait(0.5)
		if how == "R":
			check("it says so", main.hud._backs == "Pour it in", main.hud._backs)
			await _presses()
		else:
			f.look_to(jar.global_position + Vector3.UP * 0.05)
			await wait(0.3)
			check("the jar says put", f.job == "put", f.job)
			await click()
			await until(func() -> bool: return not f.working(), 5.0)
		await wait(1.0)
		check("with %s it is in the jar, and the hand is empty" % how, absf(st.left(jar) - 620.0) < 1.0 and c.hands[0].held == null, [st.left(jar), c.hands[0].held])


func _what_is_full_stays() -> void:
	await _begins()
	var p := st.pantry()
	p.gets("tomato", p.crate("tomato").room() - 2)
	var jar := st.place("lentils") as Item
	st._sets(jar, Stock.full(jar) - 100.0)
	await wait(0.3)
	_fill({tomato = 5, bag_lentils = 1, mint = 2})
	await _before(["tomato", "lentils"])
	await _presses()
	check("two tomatoes had room, the rest is still yours", in_b() == {tomato = 3, bag_lentils = 1, mint = 2} and p.crate("tomato").room() == 0, [in_b(), p.crate("tomato").room()])
	await wait(0.5)
	check("and R has nothing to say", main.hud._backs == "", main.hud._backs)


func _an_empty_crate() -> void:
	await _begins()
	var cr := st.pantry().crate("garlic")
	st.pantry().gets("garlic", -cr.left)
	await wait(0.3)
	_fill({garlic = 4, tomato = 1})
	await _before(["garlic"])
	check("an empty crate says put", f.job == "put", [f.job, f._hit.get("collider")])
	await click()
	await until(func() -> bool: return not f.working(), 5.0)
	await wait(0.8)
	check("the garlic lies in it", cr.left == 4, [cr.left, in_b()])


func _walks_away() -> void:
	await _begins()
	var was := st.has("potato") + st.has("tomato") + st.has("lentils")
	st._sets(st.place("lentils"), 0.0)
	was = st.has("potato") + st.has("tomato") + st.has("lentils")
	_fill({potato = 10, tomato = 10, bag_lentils = 1})
	await _before(["tomato", "potato"])
	f.back = true
	await wait(0.7)
	f.walk = Vector2(0, 1)
	await wait(0.5)
	f.walk = Vector2.ZERO
	await wait(1.5)
	var got := st.has("potato") + st.has("tomato") - was
	check("whoever walks away stops it, and nothing is lost", not f.working() and got > 0 and got < 20 and got + b.things.size() == 21, [got, in_b()])


func _is_saved() -> void:
	await _begins()
	st._sets(st.place("lentils"), 0.0)
	_fill({potato = 10, bag_lentils = 1})
	var due: float = st.has("potato") + 10
	await _before(["potato", "lentils"])
	f.back = true
	var odd := []
	for i in 260:
		await get_tree().physics_frame
		if st.has("potato") + m.keep().goods.get("potato", 0) != due:
			odd.append([i, st.has("potato"), m.keep().goods, due])
		if st.has("lentils") + 500.0 * m.keep().goods.get("bag_lentils", 0) < 499.0:
			odd.append([i, "lentils", st.has("lentils"), m.keep().goods])
	check("whenever it is saved, all is there", odd.is_empty(), odd.slice(0, 4))


func _endless() -> void:
	await _begins(false)
	_fill({onion = 3, carrot = 2})
	await _before(["onion"], 0.9)
	check("in the endless game R says nothing of it", main.hud._backs == "", main.hud._backs)
	await wait(0.2)


## poured out, they are empty, and look like themselves
## the barbecue's spices and its sauce get less, too. The trader has more of them
func _at_the_grill() -> void:
	await _begins()
	check("nobody sells them to a camp without a grill", not m.has("rub_bowl") and not m.has("bbq_pot"), [m.has("rub_bowl"), m.has("bbq_pot")])
	y().give(Worth.gift("grill"), PackedInt32Array())
	await wait(1.0)
	check("with one the trader does", m.has("rub_bowl") and m.has("bbq_pot") and "rub_bowl" in Worth.for_sale("trader"), [m.has("rub_bowl"), m.has("bbq_pot")])
	for id: String in ["rub_bowl", "bbq_pot"]:
		var it := st.place(id) as Item
		check("%s: it runs out" % id, Stock.runs_out(it) and absf(st.left(it) - Worth.ware(id).lot) < 1.0, [st.left(it), Worth.ware(id).lot])
		st._sets(it, 0.0)
		await wait(0.3)
		_fill({"bag_" + id: 1})
		await _before([id])
		check("   it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
		await _presses()
		await wait(1.0)
		check("   full again", absf(st.left(it) - Worth.ware(id).lot) < 1.0 and in_b().is_empty(), [st.left(it), in_b()])


## Everything that stands at a big station, the far ones too: it runs out, the trader has more, and that goes back in with one press
func _at_the_big_stations() -> void:
	const AT := {masgouf = ["tamarind_bowl", "amba_bowl", "onion_bowl", "pickle_bowl", "sauce_pot"], rice = ["sauce_jug", "saffron_cup"], oven = ["sauce_crock"],
		shawarma = ["marinated_beef", "marinated_chicken"], ramen = ["scallions"], burger = ["bun_bottom"]}
	await _begins()
	for gift: String in AT:
		check("%s: nobody sells its things before it is there" % gift, AT[gift].all(func(id: String) -> bool: return not id in Worth.for_sale("trader") or not m.has(id)), AT[gift])
		y().give(Worth.gift(gift), PackedInt32Array())
		await wait(1.0)
		for id: String in AT[gift]:
			var at_ := st.place(id)
			check("%s is there" % id, at_ != null, at_)
			if at_ == null:
				continue
			var full := st.most(id)
			if at_ is Pantry.Crate:
				(k.get_node("Pantry") as Pantry).gets(id, -int(st.has(id)))
			else:
				for it in st.vessels(id):
					st._sets(it, 0.0)
			await wait(0.3)
			check("   it runs out, and no order asks for it then", st.has(id) < 0.5 and not st.enough(id), [st.has(id), st.enough(id)])
			check("   the trader has it, for %d" % Worth.ware(id).price, id in Worth.for_sale("trader") and m.has(id), id)
			var bag := "bag_" + id if Cards.all.has("bag_" + id) else id
			_fill({bag: 1})
			await _before([id])
			check("   it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
			await _presses()
			await wait(1.0)
			check("   %s: there is some again" % Cards.all[bag].get("called", Names.said(bag)), st.has(id) >= minf(Worth.ware(id).lot, full) * 0.97 and in_b().is_empty(), [st.has(id), full, Worth.ware(id).lot, in_b()])


func _empty_bags() -> void:
	await _begins()
	for id: String in ["rice", "oil", "lentils", "charcoal", "sauce_pot", "rub_bowl", "bun_bottom"]:
		var it := k.make("bag_" + id, k.new_id(), Transform3D(Basis(), Vector3(6.6, 2.0, 8.0))) as Item
		it.freeze = true
		it.call("runs_empty")
		await wait(1.5)
		var now := it.skin.mesh.surface_get_arrays(0)
		var at: Array = it.places()[it.card.model] if it.places().has(it.card.model) else [0.0, 0.0, 1.0, 1.0]
		var mine := Rect2(at[0], at[1], at[2], at[3]).grow(0.002)
		check("%s: nothing left in it, and its own picture" % id, now[0].size() == it._bare.surface_get_arrays(0)[0].size() and Array(now[Mesh.ARRAY_TEX_UV]).all(func(u: Vector2) -> bool: return mine.has_point(u)), now[0].size())
		k.remove_item(it.id)
