extends "res://evening/tests/save.gd"
## A traveler brings something, the cooks pay it, cut the rope and set it up:
##   godot --headless --fixed-fps 60 res://evening/tests/gifts.tscn


class Fake:
	extends RefCounted
	var title := "Mortars"
	var node := "res://evening/tests/stand_in.gd"


var y: Gifts
var _had := {}


func tests() -> Array[Callable]:
	super()
	y = e.gifts
	if not Plugs.all().any(func(p: RefCounted) -> bool: return p.title == "Mortars"):
		Plugs._all.append(Fake.new())
	return [_only_soup, _on_its_back, _a_few_today, _the_rest, _the_rope, _to_its_place, _a_way_of_cooking, _stop_and_go_on, _newer_game, _no_more, _for_a_friend, _real_ones, _cozy, _everything, _clean_up]


## a cart from the beginning, nobody comes by themselves
func _only_soup() -> void:
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	_nobody()
	check("nothing is there yet but soup", not y.everything and e.can().makes == ["soup"] and not k.has_node("Mortars") and not k.has_node("Tea"), [e.can().makes, k.parts.map(func(p: Node) -> String: return p.name)])
	check("a few foods for soup", "carrot" in e.can().foods and "oil" not in e.can().foods and "honey" not in e.can().foods, e.can().foods)
	check("first some meat", y.next_one() == "beef", y.next_one())
	check("nobody brings what the village sells", Worth.gifts().filter(func(o: Dictionary) -> bool: return o.has("shop")).size() == 15)
	check("two places are empty", y.room() == 0)


## the real one, or the one of stand_in.gd
func mortar() -> bool:
	return k.thing(39690) != null or k.items.any(func(it: Item) -> bool: return it.kind == "stone_mortar")


func _nobody() -> void:
	g.crowd.on = false


## it stands there already
func here(i: int, id: String, by: String) -> void:
	y._comes(i, id)
	y.lay(id)
	y.slots[i].by = by


func _on_its_back() -> void:
	var day: Day = k.get_node("Day")
	day.set_to(12.0, 2)
	e.today.meals = 1
	g.crowd.on = true
	g.crowd._in = 0.0
	g.next_kind = "lantern"
	await wait(0.3)
	g.next_kind = ""
	g.crowd.on = false
	check("somebody comes with it", y.slots[0].get("id") == "beef" and y.slots[0].how == "comes" and g.who.size() == 1, y.slots)
	var n: int = g.who.keys()[0]
	var t: Traveler = g.who[n]
	await wait(1.0)
	var d: float = y._shown[0].node.global_position.distance_to(t.global_position)
	check("on its back", d > 0.2 and d < 1.3 and y._shown[0].node.visible and y.slots[0].by == "lantern", [d, y.slots[0]])
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	t = g.who[n]
	await wait(0.5)
	d = y._shown[0].node.global_position.distance_to(t.global_position)
	check("also for a friend who comes just now", d > 0.2 and d < 1.3 and y.slots[0].how == "comes" and y._shown[0].node.visible, [d, y.slots[0]])
	check("no coins for what isn't there yet", y.at_hit({}) == -1)
	check("it sets it down by the road", await until(func() -> bool: return y.slots[0].how == "waits", 60.0) and y._shown[0].node.global_position.distance_to(Gifts.spot(0).origin) < 0.02, y.slots[0])
	print("       the traveler was %.2f m away" % t.global_position.distance_to(Gifts.spot(0).origin))
	check("nobody walks through it", k.blocks.any(func(b: Vector3) -> bool: return b == y._shown[0].block))
	check("and goes on to its seat", await until(func() -> bool: return t.state == "waiting", 60.0), t.state)
	check("the next one is something else", y.next_one() == "bread", y.next_one())
	await stand(y.middle(0).x, y.middle(0).z - 2.2, y.middle(0))
	y._take_away(0)                                          # an older cart, where somebody had brought a sack with garlic and oil
	here(0, "sack_1", "lantern")
	check("the next one is still the same", y.next_one() == "beef", y.next_one())
	check("looking at it shows the note", await until(func() -> bool: return e.papers.reading == Papers.GIFT and e.papers._in > 0.9, 2.0), [e.papers.reading, e.papers._in])


func jar_to_hand() -> void:
	var j := e.purse.jar
	await stand(j.global_position.x, 1.5, j.global_position + Vector3.UP * 0.1)
	await click()
	await wait(0.7)


func by_bundle(i: int) -> void:
	var p: Vector3 = y._shown[i].node.global_position
	var from := (Vector3(0, 0, 3.6) - p).normalized()
	await stand(p.x + from.x * 1.15, p.z + from.z * 1.15, y.middle(i))


func _a_few_today() -> void:
	e.coins = 3
	e.purse.tell(3)
	await jar_to_hand()
	check("the jar is in the hand", f.hand().held == e.purse.jar, f.hand().held)
	await by_bundle(0)
	check("the hand knows what to do", f.job == "pay", f.job)
	f.grip = true
	await wait(1.6)
	f.grip = false
	check("three coins are in the bowl", y.slots[0].paid == 3 and e.coins == 0, [y.slots[0], e.coins])
	check("two are missing", y.left(0) == 2 and not y.paid(0))
	await wait(0.6)
	check("the jar is upright again, still in the hand", f.hand().held == e.purse.jar and e.purse.jar.global_basis.y.y > 0.9, e.purse.jar.global_basis.y.y)


func _the_rest() -> void:
	e.coins = 50
	e.purse.tell(50)
	await jar_to_hand()
	await by_bundle(0)
	await click()
	await wait(1.6)
	check("a click pours for a moment, and never more than it costs", y.slots[0].paid == 5 and e.coins == 48, [y.slots[0].paid, e.coins])
	check("it is paid", y.paid(0))
	var j := e.purse.jar
	await stand(-2.4, 6.9, Vector3(-3.2, 0.0, 7.3))          # down on the road, on purpose
	await click()
	await wait(1.0)
	check("a click puts the jar down at the road", j.holders.is_empty() and j.laid and j.global_position.y < 0.3 and not e.purse.by(Vector3(1, 1, 0.6)), [j.holders, j.laid, j.global_position])
	check("it comes home by itself, where every coin gets to it", await until(func() -> bool: return j.global_position.distance_to(Evening.JAR) < 0.35, 6.0), j.global_position)
	await wait(1.0)
	check("and stands on the counter", j.global_position.y > Kitchen.TOP - 0.02 and j.global_basis.y.y > 0.95, [j.global_position, j.global_basis.y])
	await jar_to_hand()
	await stand(-0.6, 1.9, Vector3(-0.6, 0.0, 2.5))          # and beside the cart it may stay
	await click()
	await wait(Purse.ALONE + 1.5)
	check("beside the cart it stays where it was put", j.holders.is_empty() and j.global_position.y < 0.3 and j.global_position.distance_to(Evening.JAR) > 0.6, [j.holders, j.global_position])
	k.go_home(j)
	await wait(0.8)


func _the_rope() -> void:
	if f.hand().held:
		k.release(f.hand())
		await wait(0.3)
	await by_bundle(0)
	await click()
	await wait(1.0)
	check("one pull and the rope is off", y.slots[0].how == "loose", y.slots[0])
	var it := k.thing(Gifts.FIRST)
	check("now one can carry it", it != null and it.kind == "bundle_sack" and it.global_position.y < 0.3, it)
	check("and it says what is in it", Names.of(it) == Names.gift("sack_1") and Names.of(it) != "Bundle", Names.of(it))
	await wait(3.0)
	check("it waits where it is", it.global_position.distance_to(Gifts.spot(0).origin) < 0.15, it.global_position)
	check("a flag shows where it goes", y._flag != null and y._flag.global_position.distance_to(y.place("sack_1").origin) < 0.01)


func carry(i: int) -> void:
	var it := k.thing(Gifts.FIRST + i)
	var from := (Vector3(0, 0, 3.6) - it.global_position).normalized()
	await stand(it.global_position.x + from.x * 0.95, it.global_position.z + from.z * 0.95, it.global_position + Vector3.UP * 0.15)
	await click()
	await wait(0.8)


func _to_its_place() -> void:
	var it := k.thing(Gifts.FIRST)
	await carry(0)
	check("in both arms", f.hand().held == it and f.other().held == it, [f.hand().held, f.other().held])
	await stand(-2.0, 5.0, Vector3(-2.0, 0.0, 4.0))
	await click()
	await wait(1.6)
	check("one can set it down on the way", f.hand().held == null and it.global_position.y < 0.2 and y.slots[0].how == "loose", [f.hand().held, it.global_position])
	await wait(3.0)
	check("there it stays", it.global_position.distance_to(Vector3(-2.0, 0, 4.0)) < 0.6, it.global_position)
	await carry(0)
	check("and pick it up again", f.hand().held == it)
	var to := y.place("sack_1").origin
	await stand(to.x + 0.95 * signf(-to.x), to.z, to)
	await click()
	check("near the flag it goes to its place", await until(func() -> bool: return "sack_1" in y.owned, 3.0), y.slots)
	await wait(0.2)
	check("the bundle is gone, the place by the road empty", y.slots[0].is_empty() and k.thing(Gifts.FIRST) == null and y.room() == 0 and y._flag == null)
	check("and there are oil and pepper", "oil" in e.can().foods and "black_pepper" in e.can().foods, e.can().foods)
	check("the next is on its way soon", y.next_one() == "beef", y.next_one())


## the short way, for what has been tried above
func quick(i: int) -> void:
	var g_ := Worth.gift(y.slots[i].id)
	e.coins = g_.price
	y._in_bowl(i, g_.price)
	y.cut(i)
	await wait(0.4)
	var it := k.thing(Gifts.FIRST + i)
	it.global_position = y.place(g_.id).origin + Vector3.UP * 0.02
	await wait(0.5)


func _a_way_of_cooking() -> void:
	here(0, "mortar", "lantern")
	here(1, "bowls", "door")
	await wait(1.0)
	check("two wait side by side", y.slots[0].how == "waits" and y.slots[1].how == "waits" and y.room() == -1, y.slots)
	check("one can't carry it off", k.thing(Gifts.FIRST) == null)
	y.cut(0)
	await wait(0.1)
	check("nor cut its rope before it is paid", y.slots[0].how == "waits")
	var block: Vector3 = y._shown[0].block
	check("nobody walks through the bundle", block in k.blocks)
	await quick(0)
	check("the mortar stands there", k.has_node("Mortars") and "mortar" in y.owned, y.owned)
	check("on its own table, with its things", k.tables.any(func(t: Table) -> bool: return t.spot == "back_left") and mortar())
	check("somebody may ask for something cold now", "cold" in e.can().makes, e.can().makes)
	check("and where the bundle was one can walk", not block in k.blocks)
	await stand(2.4, -2.6, Vector3(0, 1, 0))
	f.walk = Vector2(0, -1)
	await wait(0.5)
	f.walk = Vector2.ZERO
	check("who stood in its way gets out", k.table_gap(c.place) > 0.1, [c.place, k.table_gap(c.place)])
	var had := k.items.filter(func(i: Item) -> bool: return i.kind == "bowl").size()
	await quick(1)
	check("three more bowls", k.items.filter(func(i: Item) -> bool: return i.kind == "bowl").size() == had + 3)
	check("they stand still on the cart", range(3).all(func(i: int) -> bool: return k.thing(Gifts.THINGS + i).global_position.y > 0.95), range(3).map(func(i: int) -> Vector3: return k.thing(Gifts.THINGS + i).global_position))


func _stop_and_go_on() -> void:
	here(1, "cushions", "nest")
	here(0, "manqal" if Gifts.there(Worth.gift("manqal")) else "lanterns", "nest")
	await wait(1.0)
	e.coins = 9
	y._in_bowl(0, 4)
	y._in_bowl(1, 2)
	var want := [y.slots[0].id, y.slots[1].id]
	main.to_front()
	await wait(0.3)
	check("the front page knows it", Saved.about().coins == 3, Saved.about())
	await start_again()
	_nobody()
	check("the same two wait, half paid", y.slots[0].get("id") == want[0] and y.slots[0].paid == 4 and y.slots[1].get("id") == want[1] and y.slots[1].paid == 2, y.slots)
	check("the mortar is still there", k.has_node("Mortars") and mortar() and y.owned == ["sack_1", "mortar", "bowls"], y.owned)
	check("the bowls too, and no more of them", range(3).all(func(i: int) -> bool: return k.thing(Gifts.THINGS + i) != null) and k.items.filter(func(i: Item) -> bool: return i.kind == "bowl").size() <= 8, k.items.filter(func(i: Item) -> bool: return i.kind == "bowl").size())
	check("the oil too", "oil" in e.can().foods and "honey" not in e.can().foods, e.can().foods)


func _newer_game() -> void:
	e.save()
	var w := Saved.read()
	w.game = "older"
	Saved.write(w)
	e.open = false
	main.to_front()
	await wait(0.2)
	await start_again()
	_nobody()
	check("a newer game: everything bought is still there", y.owned == ["sack_1", "mortar", "bowls"] and k.has_node("Mortars") and mortar() and "oil" in e.can().foods and "honey" not in e.can().foods, [y.owned, e.can().foods])
	check("three more bowls", range(3).all(func(i: int) -> bool: return k.thing(Gifts.THINGS + i) != null))
	check("what was half paid too", y.slots[0].get("paid") == 4 and y.slots[1].get("paid") == 2, y.slots)


## an older save knows a board and a knife that nobody brings any more: one half paid, another time there already
func _no_more() -> void:
	var had := y.keep()
	var coins := e.coins
	check("nobody brings what everybody has", not Gifts.there(Worth.gift("board")) and Gifts.there(Worth.gift("bowls_2")))
	check("each thing in a crate has a number of its own", y._numbers("bowls_2").size() == 4 and y._numbers("bowls_2")[0] == Gifts.THINGS + 5, y._numbers("bowls_2"))
	e.save()
	for half: bool in [true, false]:
		var w := Saved.read()
		w.game = "older"
		w.cart.coins = 20
		w.cart.gifts = had.duplicate(true)
		if half:
			w.cart.gifts.slots[1] = ["board", 7, "waits", "lantern"]
		else:
			w.cart.gifts.owned.append("board")
		Saved.write(w)
		e.open = false
		main.to_front()
		await wait(0.2)
		await start_again()
		_nobody()
		if half:
			check("what was half paid for it is in the jar again", y.slots[1].is_empty() and e.coins == 27 and y.slots[0].get("paid") == 4, [e.coins, y.slots])
		else:
			check("whoever had it still can play", "board" in y.owned and k.thing(Gifts.THINGS + 3) == null and e.coins == 20, [y.owned, e.coins])
	var w := Saved.read()
	w.game = "older"
	w.cart.gifts = had
	w.cart.coins = coins
	Saved.write(w)
	e.open = false
	main.to_front()
	await wait(0.2)
	await start_again()
	_nobody()


func _for_a_friend() -> void:
	var w := k.whole()
	k.drop_part("Mortars")
	y.clear()
	check("away", not mortar() and not k.tables.any(func(t: Table) -> bool: return t.spot == "back_left"))
	k.become(w)
	await wait(0.2)
	check("a friend sees the same", k.has_node("Mortars") and mortar() and y.owned == ["sack_1", "mortar", "bowls"] and y.slots[0].paid == 4 and y._shown[0].has("body"), [k.has_node("Mortars"), mortar(), y.owned, y._shown[0].keys()])
	_had = {}


func _everything() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(true)
	await start_again()
	_nobody()
	check("a cart to try things out: all ways of cooking are there", y.everything and k.has_node("Mortars") and "honey" in e.can().foods and "oil" in e.can().foods, e.can())
	check("small things still come, and it has all bowls", y.next_one() == "cushions" and "bowls" in y.owned and "bowls_2" in y.owned and k.items.filter(func(i: Item) -> bool: return i.kind == "bowl").size() >= 10, [y.next_one(), y.owned])
	var can := e.can().merged({day = 99}, true)
	var never := Wishes.all().keys().filter(func(w: String) -> bool: return not Wishes.all()[w].get("like", false) and not Wishes.fits(Wishes.all()[w], Wishes.all()[w].get("by", [""])[0], can) and w != "tea_mint")      # that one waits until somebody has found mint in the forest
	check("and every wish may come up with all of it", never.is_empty(), never)
	main.to_front()
	await wait(0.2)
	Saved.start_new(false)
	await start_again()
	_nobody()
	check("and from the beginning again: nothing of it", not k.has_node("Mortars") and not mortar() and "oil" not in e.can().foods and y.owned.is_empty(), [e.can().foods, y.owned])


func _cozy() -> void:
	for id: String in ["cushions", "lanterns", "cloths", "mittens"]:
		here(0, id, "nest")
		await wait(0.8)
		await quick(0)
	check("all four small things are up", ["cushions", "lanterns", "cloths", "mittens"].all(func(i: String) -> bool: return e.cozy._there.has(i)), e.cozy._there.keys())
	check("new mittens", c.sleeve.get_shader_parameter("tint") != Color.WHITE)
	var day: Day = k.get_node("Day")
	day.set_to(22.0, 3)
	await wait(0.3)
	check("the lanterns burn at night", e.cozy._lamps.size() == 2 and e.cozy._lamps[0][2].visible)
	day.set_to(12.0, 3)
	await wait(0.3)
	check("and not by day", not e.cozy._lamps[0][2].visible)
	g.next_kind = "lantern"
	var n := g.call_one()
	var t: Traveler = g.who[n]
	await until(func() -> bool: return t.state == "waiting", 60.0)
	check("a cushion is flat under whoever sits on it", await until(func() -> bool: return e.cozy._soft[t.seat_no] > 0.9, 20.0) and e.cozy._soft[(t.seat_no + 1) % 5] < 0.1, [e.cozy._soft, t.state, t.sitting])      # it may get up once for the fire
	var w := k.whole()
	y.clear()
	check("gone with the cart", e.cozy._there.is_empty() and e.cozy._lamps.is_empty() and c.sleeve.get_shader_parameter("tint") == Color.WHITE)
	k.become(w)
	await wait(0.2)
	check("and there again for a friend", e.cozy._there.size() == 4, e.cozy._there.keys())


## every way of cooking that is in the game: it can come into a running game, go, and come again, and leaves nothing behind
func _real_ones() -> void:
	for one: Dictionary in Worth.gifts():
		if one.get("parts", []).is_empty() or not Gifts.there(one) or one.id == "mortar":
			continue
		for p: String in one.parts:
			k.drop_part(p)
		await wait(0.2)
		y.give({foods = one.get("foods", [])}, PackedInt32Array())
		y.kits.table_for(one.id)                             # that stays, for the next one
		var pantry: Pantry = k.get_node("Pantry")
		await until(func() -> bool: return pantry.crates.all(func(c: Pantry.Crate) -> bool: return c.ids.all(func(id: int) -> bool: return k.thing(id) != null)), 10.0)      # the crates fill up by and by
		var before := k.items.map(func(it: Item) -> int: return it.id)
		var was := [k.items.size(), k.blocks.size(), k.tables.size(), k.parts.size()]
		for i in 2:
			y.give(one, y._numbers(one.id))
			await wait(0.5)
			check("%s is there" % one.id, one.parts.all(func(p: String) -> bool: return k.has_node(p)) and one.get("makes", []).all(func(m: String) -> bool: return m in e.can().makes), e.can().makes)
			var at := y.place(one.id).origin
			var gap: float = k.items.map(func(it: Item) -> float: return it.global_position.distance_to(at) if it.kind not in Pantry.lines() else 99.0).min()
			print("       %s: %.2f m from its flag to the nearest thing" % [one.id, gap])
			for p: String in one.parts:
				k.drop_part(p)
			await wait(0.2)
			var now := [k.items.size(), k.blocks.size(), k.tables.size(), k.parts.size()]
			check("and gone without a trace", now == was, [now, was, k.items.filter(func(it: Item) -> bool: return k.thing(it.id) != it or it.id not in before).map(func(it: Item) -> Array: return [it.id, it.kind, it.global_position])])
