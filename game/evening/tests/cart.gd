extends "res://tests/moving.gd"
## A traveler comes, writes, eats, answers, pays, and a hand pushes the coins into the jar:
##   godot --headless --fixed-fps 60 res://evening/tests/cart.tscn -- [_a_visit _pushing ...]
## (the hands and the walking come from tests/moving.gd)

var e: Evening
var g: Guests
var l: Liquids


func tests() -> Array[Callable]:
	e = k.get_node("Evening")
	g = k.get_node("Guests")
	g.next_kids = []                                         # nobody brings a child unless a test wants one
	l = k.get_node("Liquids")
	e._luck.seed = 5
	e.on = true
	g.crowd.on = false
	Saved.dir = "user://test_%d/" % OS.get_process_id()      # nobody's own cart
	return [_hours, _a_visit, _stays_for_tea, _two_slips, _each_its_own, _ten, _makes_room, _into_the_rail, _a_child, _a_family, _the_side_pot, _side_is_bad, _side_comes_between, _side_for_a_family, _pushing, _bowl_taken_back, _a_late_friend, _the_notebook, _how_they_liked_it, _comes_back, _a_day, _the_lantern, _clean_up]


func fresh() -> void:
	for t: Traveler in g.who.values():
		t.queue_free()
	g.who.clear()
	g._meals.clear()
	g._asked.clear()
	e.slips.clear()
	e._seen.clear()
	e._taken.clear()
	e.papers.clear()
	e.purse.clear()
	e.coins = 0
	e.purse.tell(0)


func until(what: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if what.call():
			return true
		await get_tree().process_frame
		t += 1.0 / 60
	return what.call()


## a bowl of good hot soup, or a bad one
func soup(b: Item, more := {}) -> void:
	for o in k.riders(b):
		k.remove_item(o.id)
	var parts := {water = 330.0, broth = 60.0, carrot = 60.0, onion = 40.0}
	parts.merge(more, true)
	l.brews[b.id] = Brew.new(parts, more.get("_heat", 64.0))
	l.brews[b.id].parts.erase("_heat")
	l.brews[b.id].melted["~salt"] = l.brews[b.id].amount() * 0.0075


func bowl_at(i: int, x: float, z: float) -> Item:
	var b := thing("bowl", i)
	b.global_transform = Transform3D(Basis(), Vector3(x, Kitchen.TOP + 0.002, z))
	b.linear_velocity = Vector3.ZERO
	b.set_boss(k.me())                                       # somebody may have had it who was cleared away by fresh(),
	g._left.erase(b.id)                                      # or brought it back half full
	return b


func come(kind: String, wish := {}) -> int:
	g.next_kind = kind
	var n := g.call_one()
	g.next_kind = ""
	await get_tree().process_frame
	await get_tree().process_frame
	if wish:
		e.slips[n].want = wish.get("want", {})
		e.slips[n].say = wish.get("say", "Something.")
	return n


## its slip lies on the counter and it waits by the fire
func sits(n: int) -> bool:
	return e.slips.has(n) and e._seen[n].slip and g.who[n].state == "waiting"


func _hours() -> void:
	for part: String in Day.PARTS:
		var last := 0
		for d in [1, 3, 6, 10, 30]:
			var n := Crowd.wanted(d, part, 1, 6)
			check("%s, day %d: never fewer than before" % [part, d], n >= last and n >= Crowd.LEAST and n <= Crowd.MOST[0], n)
			last = n
	for n in range(2, 5):
		check("%d cooks have more to do" % n, Crowd.wanted(2, "day", n, 5) > Crowd.wanted(2, "day", n - 1, 5))
	check("more and more with every meal", Crowd.wanted(1, "day", 1, 12) > Crowd.wanted(1, "day", 1, 1))


func _a_visit() -> void:
	fresh()
	var n := await come("wanderer", {say = "Something hot.", want = {heat = Worth.WARM}})
	var t: Traveler = g.who[n]
	check("a wish is there before it has arrived", e.slips.has(n) and e.slips[n].by == "wanderer", e.slips)
	check("the slip lies there when it sits", await until(sits.bind(n), 60.0) and e.papers.has(n), t.state)
	check("on the counter, on the fire's side", absf(e.papers.at(n).z - Evening.SLIP_Z) < 0.01 and absf(e.papers.at(n).y - 1.0) < 0.02, e.papers.at(n))
	var x: float = Evening.SPOTS[e.slips[n].spot]
	var b := bowl_at(2, x + 0.02, Places.front("bowls"))
	soup(b)
	check("it fetches the bowl", await until(func() -> bool: return t.state == "at_counter" or t._holding, 30.0), t.state)
	check("it has said something", await until(func() -> bool: return _seen_said(n), 20.0), e.slips.get(n))
	check("that is what it wanted, and good", e.slips[n].verdict.asked and e.slips[n].verdict.good, e.slips[n].verdict)
	check("it pays five, and three because nobody has loved this one before", e.coins_in(n) == 5 + 3, e.coins_in(n))
	check("there is a page in the notebook", e.pages.size() == 1 and e.pages[0].by == "wanderer" and e.pages[0].dish.what == "soup" and e.pages[0].dish.kinds.has("carrot"), e.pages)
	print("       it is called ", e.pages[0].name, ", ", var_to_bytes(e.pages[0]).size(), " bytes")
	check("the coins lie there afterwards", await until(func() -> bool: return e.purse.heaps.has(n * 10), 90.0), [t.state if is_instance_valid(t) else "gone"])
	var p: Vector3 = e.purse.heaps[n * 10][0]
	check("right before its own slip, and not in its bowl", absf(p.x - x) < 0.01 and absf(p.z - Evening.SLIP_Z) < 0.13 and p.z < Evening.SLIP_Z and Vector2(p.x - b.global_position.x, p.z - b.global_position.z).length() > 0.13, [p, x, b.global_position])
	check("the jar is still empty", e.coins == 0)
	check("the traveler goes and the slip with it", await until(func() -> bool: return not e.slips.has(n) and not e.papers._slips.has(n), 60.0), e.slips)
	check("but the coins wait", e.purse.heaps.has(n * 10) and e.purse.heaps[n * 10][1] == 8)
	check("one meal today", e.today.meals == 1, e.today)


## who stays for one more thing has a new wish on its slip, and pays for that by itself
func _stays_for_tea() -> void:
	fresh()
	var n := await come("lantern", {say = "Something hot.", want = {heat = Worth.WARM}})
	var t: Traveler = g.who[n]
	await until(sits.bind(n), 60.0)
	t.had.append("glass")                                    # it has had its tea already: so it stays for something to eat
	e._verdict(n, "Good.", 3, "delighted", "bounce")
	e.slips[n].verdict = {}
	e.lay_coins(n)
	check("the first coins lie there", e.purse.heaps.has(n * 10) and e.purse.heaps[n * 10][1] == 3, e.purse.heaps)
	await wait(0.2)
	check("then there is a new wish on the same slip", e.slips[n].say == Evening.AFTER.food and e.slips[n].line == "" and not e.slips[n].has("verdict"), e.slips[n])
	var b := bowl_at(2, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
	soup(b)
	check("whatever is good counts as asked for", await until(func() -> bool: return e.slips[n].has("verdict"), 30.0) and e.slips[n].verdict.asked, e.slips[n])
	check("and there are two heaps in the end", await until(func() -> bool: return e.purse.heaps.has(n * 10 + 1), 90.0) and e.purse.heaps.has(n * 10), e.purse.heaps)
	check("both before that slip, one behind the other", [n * 10, n * 10 + 1].all(func(h: int) -> bool: return absf(e.purse.heaps[h][0].x - Evening.SPOTS[e.slips[n].spot]) < 0.01) and absf(e.purse.heaps[n * 10][0].z - e.purse.heaps[n * 10 + 1][0].z) > 0.05, e.purse.heaps)


func _seen_said(n: int) -> bool:
	return e._seen.get(n, {}).has("said")


func _two_slips() -> void:
	fresh()
	var a := await come("lantern", {want = {heat = Worth.WARM}})
	var b := await come("sleeper", {want = {heat = Worth.WARM}})
	check("both wait", await until(func() -> bool: return sits(a) and sits(b), 70.0), e.slips)
	check("two different places", e.slips[a].spot != e.slips[b].spot)
	var y := bowl_at(2, Evening.SPOTS[e.slips[b].spot], Places.front("bowls"))
	soup(y)
	check("the bowl beside a slip is for whoever wrote it", e.meant_for(b, y) and not e.meant_for(a, y))
	check("the right one comes", await until(func() -> bool: return g._meals.has(b), 5.0) and not g._meals.has(a), g._meals)
	var gap: Array = [1.2, -1.2, 0.0].filter(func(x: float) -> bool: return [a, b].all(func(n: int) -> bool: return absf(Evening.SPOTS[e.slips[n].spot] - x) > Evening.BESIDE))
	var far := bowl_at(3, gap[0], Places.front("bowls"))         # who is wide lays its slip further on
	check("a bowl beside nobody's slip is for anybody", e.meant_for(a, far) and e.meant_for(b, far))
	soup(far, {water = 100.0, _heat = 15.0})
	check("so the other one takes it", await until(func() -> bool: return g._meals.has(a), 5.0), g._meals)
	check("cold: half the coins, or none", await until(func() -> bool: return e.slips.get(a, {}).has("verdict"), 30.0) and e.coins_in(a) < 5, e.slips.get(a))


## as many as the cart ever has: every slip has a place, none lies on another, and a bowl before a slip is for that one
func _ten() -> void:
	fresh()
	for i in Evening.SPOTS.size():
		e.slips[700 + i] = {spot = e._free_spot(), say = "", by = "wanderer", line = "", pays = 0}
		e._seen[700 + i] = {slip = true, coins = false}
	var xs: Array = e.slips.values().map(func(s: Dictionary) -> float: return Evening.SPOTS[s.spot])
	xs.sort()
	var least := INF
	for i in xs.size() - 1:
		least = minf(least, xs[i + 1] - xs[i])
	check("ten slips beside each other in the rail", xs.size() == 10 and least > 0.155 and e._free_spot() == -1, xs)
	check("the first five are far apart", range(5).all(func(i: int) -> bool: return range(i).all(func(j: int) -> bool: return absf(Evening.SPOTS[i] - Evening.SPOTS[j]) > 0.33)))
	var wrong := e.slips.keys().filter(func(m: int) -> bool: return e.whose(Vector3(Evening.SPOTS[e.slips[m].spot] + 0.04, 1.0, Places.front("bowls"))) != m)
	check("a bowl belongs to the slip it stands before", wrong.is_empty(), wrong)
	e.slips[700].merge({eats = "all"})
	check("whoever has eaten isn't asked again", e.whose(Vector3(Evening.SPOTS[e.slips[700].spot], 1.0, Places.front("bowls"))) != 700)
	for i in Evening.SPOTS.size():
		e.slips.erase(700 + i)
		e._seen.erase(700 + i)


## all ten places are taken: whoever has paid and goes home leaves its place to the next one, but its answer stays until that one is there
func _makes_room() -> void:
	fresh()
	var a := await come("lantern")
	var t: Traveler = g.who[a]
	await until(sits.bind(a), 70.0)
	var spot: int = e.slips[a].spot
	soup(bowl_at(2, Evening.SPOTS[spot], Places.front("bowls")))
	var eats := await until(func() -> bool: return e.slips[a].has("eats"), 30.0)
	_nine()
	check("no place is left while it eats", eats and e._free_spot() == -1, e._free_spot())
	check("it has eaten and paid and goes", await until(func() -> bool: return t.state == "leaving", 60.0) and e._seen[a].coins, t.state)
	_nine()
	check("its place is free now, its slip still there", e._free_spot() == spot and e.papers.has(a), [e._free_spot(), spot])
	var b := await come("wanderer")
	check("the next one gets it", e.slips[b].spot == spot, e.slips[b])
	check("until that one is there one can still read the answer", e.papers.has(a) or not g.who.has(a), e.papers.has(a))
	check("and the old slip goes when the new one is laid", await until(func() -> bool: return e._seen.has(b) and e._seen[b].slip, 40.0) and not e.papers.has(a) and e.papers.has(b), [e.papers.has(a), e.papers.has(b)])


## nobody has written them, so they are gone again with the next picture
func _nine() -> void:
	for i in 9:
		e.slips[700 + i] = {spot = e._free_spot(), say = "", by = "wanderer", line = "", pays = 0}
		e._seen[700 + i] = {slip = true, coins = true}


## with a bowl of soup in the hand the slip it would go to comes up, and no bowl is ever put down on the rail
func _into_the_rail() -> void:
	fresh()
	var d := await come("sleeper", {want = {heat = Worth.WARM}})      # not the second one: the bread basket stands there
	await until(func() -> bool: return e._seen[d].slip, 70.0) # (else the quicker one takes the place beside it, and it lays its slip further on)
	var a := await come("lantern", {want = {heat = Worth.WARM}})
	check("both wait", await until(func() -> bool: return sits(a) and sits(d), 70.0), e.slips)
	var x: float = Evening.SPOTS[e.slips[d].spot]
	for i in 3:                                              # nothing in the way
		bowl_at(i + 2, 1.0 + 0.15 * i, -0.1)
	for it: Item in k.items:                                 # also not the pile of plates
		if it.kind == "dinner_plate" and it.holders.is_empty():
			it.set_boss(k.me())
			it.global_position = Vector3(8.5, 0.05, 4.0 + 0.35 * (it.id % 12))
	var b := bowl_at(2, 0.0, -0.26)
	soup(b)
	await stand(0.0, -1.05, b.global_position)
	await take(b)
	check("the soup is in the hand", f.hand().held == b, f.hand().held)
	check("nobody is meant yet", e.papers.offered == -1, e.papers.offered)
	await stand(x * 0.6, -1.05, Vector3(x, 1.0, Places.front("served") + 0.06))
	await wait(0.5)
	check("before a slip: that one comes up", e.papers.offered == d and e.papers.at(d).y > e.slip_place(d).origin.y + 0.02 and e.papers.at(a).y < e.slip_place(a).origin.y + 0.002, [e.papers.offered, d, e.papers.at(d), f.job, f.puts_at(), g._good(b), f._hit])
	f.look_to(e.papers.at(d) + Vector3.UP * 0.05)            # right at the slip, out of reach
	await wait(0.2)
	check("pointing at a slip means: this is for you", f.job == "put" and e.papers.offered == d and e.papers.reading == d, [f.job, f.puts_at(), e.papers.reading])
	await click()
	check("the bowl stands before the rail, not on it", await until(func() -> bool: return f.hand().held == null, 3.0) and b.global_position.y < 1.03 and b.global_position.z + b.wide() < 0.68 and absf(b.global_position.x - x) < 0.15, b.global_position)
	check("and the slip goes down again", await until(func() -> bool: return e.papers.at(d).y < e.slip_place(d).origin.y + 0.002, 1.0), e.papers.at(d))
	check("the right one comes for it", await until(func() -> bool: return g._meals.has(d), 6.0) and not g._meals.has(a), g._meals)


## Somebody small came along: what it wants hangs on what the big one gets. (The figures of the children are the travelers' thing: here a
## grown-up one has a child's slip)
func _a_child() -> void:
	fresh()
	e.pages.clear()
	check("there is room for a child, one for one cook", e.may_bring() == 1, e.may_bring())
	var big := await come("wanderer", {want = {heat = Worth.WARM}})
	var small := await come("lantern")
	e._luck.seed = 1
	var tries := 0
	while e.slips[small].by != "kid_spoon" or not e.slips[small].want.has("same") or e.slips[small].draws == "":
		e.slips.erase(small)
		e.recent.clear()
		var c := e.can()
		c.merge({parent = big, big = e.slips[big]})
		var w := Wishes.pick("kid_spoon", c, e._luck)
		w.merge({by = "kid_spoon", spot = 1, line = "", page_asked = "", draws = w.get("draws", "")}, true)
		e.slips[small] = w
		tries += 1
		if tries > 200:
			break
	check("it has drawn the big one and itself", e.slips[small].draws == "same" and e.slips[small].say == "" and e.slips[small].want == {same = big}, [tries, e.slips[small]])
	e.slips[small].spot = e._free_spot()
	check("both wait", await until(func() -> bool: return sits(big) and sits(small), 70.0), e.slips)
	var parcel: Array = bytes_to_var(var_to_bytes(e.pack())).slips.filter(func(s: Array) -> bool: return s[0] == small)
	check("a late friend gets the drawing", parcel[0][16] == "same", parcel)
	check("before the big one has eaten, whatever is right for that one", e._means(e.slips[small]).want == {heat = Worth.WARM}, e._means(e.slips[small]))
	var a := bowl_at(2, Evening.SPOTS[e.slips[big].spot], Places.front("bowls"))
	soup(a)
	check("the big one eats first", await until(func() -> bool: return e.slips[big].has("got"), 30.0) and e.slips[big].got.kinds.has("carrot"), e.slips[big])
	check("now it wants that very soup", e._means(e.slips[small]).want.get("like", {}) == e.slips[big].got and e._means(e.slips[small]).no != "")
	var b := bowl_at(3, Evening.SPOTS[e.slips[small].spot], Places.front("bowls"))
	soup(b)
	check("and gets it", await until(func() -> bool: return e.slips[small].has("verdict"), 30.0) and e.slips[small].verdict.asked and e.slips[small].verdict.good and e.slips[small].verdict.line in Kids.SAME + Kids.HOT, e.slips[small])
	check("for three coins, the big one pays five and three for the new dish", e.coins_in(small) == 3 and e.coins_in(big) == 8, [e.coins_in(small), e.coins_in(big)])
	check("it says so on its slip", await until(func() -> bool: return _seen_said(small), 20.0) and e.answer_of(small) != "")
	e.lay_coins(small)
	e._next_wish(small, true)
	check("if it stays for more, that is in words, and the drawing is gone", e.slips[small].say in Kids.AFTER.values() and e.slips[small].draws == "", e.slips[small])
	for i in Evening.SPOTS.size() - 1:
		e.slips[900 + i] = {spot = i, say = "", by = "nest"}
	check("no room, no children", e.may_bring() == 0)
	for i in Evening.SPOTS.size() - 1:
		e.slips.erase(900 + i)


## a real family: everybody writes, eats and pays for itself, and they go together
func _a_family() -> void:
	fresh()
	g.next_kids = ["kid_spoon", "kid_egg"]
	var big := await come("wanderer", {want = {heat = Worth.WARM}})
	g.next_kids = []
	var small: Array = g.who.keys().filter(func(m: int) -> bool: return m != big)
	check("three of them came", small.size() == 2 and small.all(func(m: int) -> bool: return e.parent_of(m) == big), g.who.keys())
	check("each has a wish of its own kind", small.all(func(m: int) -> bool: return e.slips.has(m) and Kids.is_one(e.slips[m].by) and Kids.ALL.values().any(func(w: Dictionary) -> bool: return w.get("say", "") == e.slips[m].say)), e.slips)
	for m: int in small:
		e.slips[m].want = {heat = Worth.WARM}                # whatever it wished for, today it is soup
		e.slips[m].erase("no")
	check("three slips stand in the rail, and all of them wait", await until(func() -> bool: return ([big] + small).all(sits), 90.0), [e.slips, g.who.values().map(func(t: Traveler) -> String: return t.state)])
	var spots: Array = ([big] + small).map(func(m: int) -> int: return e.slips[m].spot)
	check("each at a place of its own", spots[0] != spots[1] and spots[1] != spots[2] and spots[0] != spots[2], spots)
	var i := 2
	for m: int in [big] + small:
		var b := bowl_at(i, Evening.SPOTS[e.slips[m].spot], Places.front("bowls"))
		soup(b)
		i += 1
	check("all of them eat and pay, the small ones half", await until(func() -> bool: return ([big] + small).all(func(m: int) -> bool: return e.purse.heaps.has(e.heap_of(m))), 150.0) and small.all(func(m: int) -> bool: return e.coins_in(m) < 5 and e.coins_in(m) > 0), [e.purse.heaps, small.map(e.coins_in), g.who.values().map(func(t: Traveler) -> Array: return [t.state, t._holding, t.bowl, t.rests, t.global_position]), g._meals])
	check("then they go together", await until(func() -> bool: return g.who.values().all(func(t: Traveler) -> bool: return t.state in ["leaving", "away"]), 60.0), g.who.values().map(func(t: Traveler) -> String: return t.state))
	check("and nothing of them is left in the rail", await until(func() -> bool: return g.who.is_empty() and e.slips.is_empty(), 90.0), e.slips)


## the pot over the campfire: so many litres of a soup with this much salt
func side_soup(more := {}, salt := 0.0075, litres := 1.0) -> Item:
	var pot := e.side.the_pot()
	for id in l.bits.of_things(pot.id):
		k.remove_item(id)
	var parts := {water = 5200.0, broth = 1200.0, beetroot = 900.0, mushroom = 700.0}
	parts.merge(more, true)
	for p: String in parts:
		parts[p] *= litres
	l.brews[pot.id] = Brew.new(parts, 88.0)
	l.brews[pot.id].melted["~salt"] = l.brews[pot.id].amount() * salt
	return pot


func _the_side_pot() -> void:
	fresh()
	var pot := side_soup()
	l.brews[pot.id] = Brew.new({water = 7000.0}, 90.0)
	var a := await come("wanderer", {want = {heat = Worth.WARM}})
	var t: Traveler = g.who[a]
	await until(sits.bind(a), 60.0)
	check("nobody gets up for hot water", not await until(func() -> bool: return t.state == "helping", 12.0) and e.side.at == [0, 0])
	side_soup({"%rice" = 0.0})
	var had: float = l.brews[pot.id].amount()
	check("nor in the moment somebody has filled it", not await until(func() -> bool: return t.state == "helping", 4.0))
	check("but then it does", await until(func() -> bool: return t.state == "helping", 8.0), [e.side._calm, SidePot.fit(Dish.of(k, pot)), Dish.of(k, pot)])
	check("with its own cup", await until(func() -> bool: return is_instance_valid(t.cup) and t.cup.full > 0.5, 12.0), t.state)
	check("which it dips into the pot", Vector2(t.cup.global_position.x - pot.global_position.x, t.cup.global_position.z - pot.global_position.z).length() < 0.22, t.cup.global_position - pot.global_position)
	await wait(0.5)
	check("so there is a cup less in there", absf(had - l.brews[pot.id].amount() - Worth.SIDE_CUP) < 60.0, [had, l.brews[pot.id].amount()])
	check("it likes it", await until(func() -> bool: return e.slips[a].get("side", -1) == Worth.SIDE, 6.0) and t.face.shown in ["pleased", "delighted"], [e.slips[a], t.face.shown])
	check("and sits down with it, and waits for its own food", await until(func() -> bool: return t.state == "waiting" and t.sitting >= 1.0, 15.0) and is_instance_valid(t.cup), t.state)
	check("once is enough", not await until(func() -> bool: return t.state == "helping", 10.0))
	var late := e.pack()
	check("a friend who comes now hears of the cup", late.side.cups.has(a) and late.slips[0][17] == Worth.SIDE, late.side)
	var b := bowl_at(2, Evening.SPOTS[e.slips[a].spot], Places.front("bowls"))
	soup(b, {"~x" = 0.0})
	l.brews[b.id].melted["~salt"] = 20.0
	check("its own food comes: the cup is gone", await until(func() -> bool: return t._holding, 20.0) and t.cup == null, t.state)
	check("that one is too salty, and not paid", await until(func() -> bool: return e.slips[a].has("verdict") and e.slips[a].has("pays"), 20.0) and e.slips[a].pays == 0, e.slips[a])
	check("but what was in the cup is", await until(func() -> bool: return e.purse.heaps.has(a * 10), 60.0) and e.purse.heaps[a * 10][1] == Worth.SIDE, e.purse.heaps)


func _side_is_bad() -> void:
	fresh()
	var pot := side_soup({}, 0.021)
	await wait(1.0)
	var a := await come("lantern", {want = {heat = Worth.WARM}})
	var t: Traveler = g.who[a]
	check("on the way from the counter it goes to the pot first", await until(func() -> bool: return t.state == "helping", 60.0) and t.sitting == 0.0 and t.laid, [t.state, t.sitting])
	check("too salty", await until(func() -> bool: return e.slips[a].get("side", -1) == 0, 20.0) and t.face.shown == "salty", [e.slips[a], t.face.shown])
	check("it sits down without its cup", await until(sits.bind(a), 20.0) and t.cup == null, t.state)
	check("and doesn't try again", not await until(func() -> bool: return t.state == "helping", 10.0))
	l.brews[pot.id].add({water = 7000.0}, 90.0)
	check("until somebody has done something about it", await until(func() -> bool: return t.state == "helping", 14.0), e.side.had)
	check("now it is good", await until(func() -> bool: return e.slips[a].get("side", -1) == Worth.SIDE, 20.0), [e.slips[a], Dish.of(k, pot).taste])
	await until(sits.bind(a), 20.0)
	side_soup({}, 0.0001)
	var b := bowl_at(2, Evening.SPOTS[e.slips[a].spot], Places.front("bowls"))
	soup(b)
	check("its own order is paid as always, and the cup on top of it", await until(func() -> bool: return e.slips[a].has("pays"), 30.0) and e.coins_in(a) == e.slips[a].verdict.coins + Worth.SIDE and e.slips[a].verdict.coins >= Worth.price("soup"), [e.slips[a], t.state, b.quiet, b.boss])
	await until(func() -> bool: return e.purse.heaps.has(a * 10), 60.0)
	check("in one heap", e.purse.heaps[a * 10][1] == e.coins_in(a), e.purse.heaps)


func _side_comes_between() -> void:
	fresh()
	var pot := side_soup({"%x" = 0.0})
	var a := await come("nest", {want = {heat = Worth.WARM}})
	var t: Traveler = g.who[a]
	await until(func() -> bool: return is_instance_valid(t.cup), 60.0)
	var b := bowl_at(1, 0.0, -0.26)
	soup(b)
	var flat := k.flat
	k.flat = null
	var h: Hand = k.my_cook().hands[0]
	k.my_cook().place = OnTable.by("fire", Vector2(-1.5, 3.2))
	k.grab(h, b, b.easy_grip(h.side, Vector3.ZERO, Vector3(0.2 * h.side, -0.3, -1)))
	for i in 240:                                            # a cook holds the bowl out to it at the pot
		h.aim = Transform3D(Basis(), t.wants_at()) * h.grip
		if t._holding:
			break
		await get_tree().process_frame
	k.flat = flat
	check("a cook can give it its food at the pot, too", t._holding and t.bowl == b, [t.state, b.holders])
	check("the cup is out of its hand", t.cup == null and t.find_children("*", "", false, false).filter(func(c: Node) -> bool: return c is Cup and c._going == 0.0).is_empty())
	check("it eats, and sits down for the rest", await until(func() -> bool: return t.sitting >= 1.0, 40.0), t.state)
	check("the place at the pot is free again", e.side.at == [0, 0] and e.side._on_way.is_empty(), e.side.at)
	if b.holders:
		k.release(h)
	fresh()
	side_soup()
	l.brews[pot.id].add({water = 1.0}, 90.0)
	var c := await come("wanderer", {want = {heat = Worth.WARM}})
	t = g.who[c]
	await until(func() -> bool: return t.state == "helping", 60.0)
	l.brews[pot.id] = Brew.new({water = 3000.0}, 90.0)
	check("somebody has just washed the pot: it shrugs and sits down", await until(sits.bind(c), 30.0) and t.cup == null and not e.slips[c].has("side"), [t.state, e.slips[c]])


func _side_for_a_family() -> void:
	fresh()
	side_soup({carrot = 500.0}, 0.0075)
	g.next_kids = ["kid_bee", "kid_pot"]
	var a := await come("wanderer", {want = {heat = Worth.WARM}})
	g.next_kids = []
	var t: Traveler = g.who[a]
	check("the family sits, and only the big one gets up", await until(func() -> bool: return t.state == "helping", 90.0) and t.here().size() == 2 and t.here().all(func(o: Traveler) -> bool: return o.sitting >= 1.0), t.state)
	check("its children drink from its cup", await until(func() -> bool: return t.here().all(func(o: Traveler) -> bool: return e.slips[o.number].has("side")), 40.0), e.slips)
	check("they like it, and pay half", t.here().all(func(o: Traveler) -> bool: return e.slips[o.number].side == Kids.pays(Worth.SIDE)) and e.slips[a].side == Worth.SIDE, e.slips)
	check("and have shown it", t.here().any(func(o: Traveler) -> bool: return o.face.shown == "delighted"), t.here().map(func(o: Traveler) -> String: return o.face.shown))


## Ten have paid: every heap lies before its own slip and nearest to it, a cook reaches each of them from behind the counter, past the bowl too, and a new slip goes where no coins lie
func _each_its_own() -> void:
	fresh()
	e.set_process(false)
	for i in Evening.SPOTS.size():
		e.slips[700 + i] = {spot = i, say = "", by = "wanderer", line = "", pays = 3 + i}
		e._seen[700 + i] = {slip = true, coins = false}
	for i in k.of("bowl").size():                            # those of the part before lie about
		bowl_at(i, 1.0 + 0.02 * i, -0.3)
	var b := bowl_at(2, Evening.SPOTS[0], Places.front("bowls"))
	for i in Evening.SPOTS.size():
		e.lay_coins(700 + i)
	var wrong := range(Evening.SPOTS.size()).filter(func(i: int) -> bool:
		var xs: Array = Evening.SPOTS.duplicate()
		var lies: float = e.purse.heaps[e.heap_of(700 + i)][0].x
		xs.sort_custom(func(one: float, two: float) -> bool: return absf(one - lies) < absf(two - lies))
		return xs[0] != Evening.SPOTS[i])
	check("ten heaps, each before its own slip", e.purse.heaps.size() == 10 and wrong.is_empty(), [wrong, e.purse.heaps])
	for i: int in [0, 2, 6]:
		var p: Vector3 = e.purse.heaps[e.heap_of(700 + i)][0]
		await stand(p.x - 0.3 * signf(p.x), -1.10, p)
		f.look_to(p)
		await wait(0.15)
		check("a hand gets to number %d" % i, f.job == "coins" and f.hand().get("held") == null, [f.job, f._hit.get("position"), p])
	e.slips.erase(700)
	e._seen.erase(700)
	e.slips.erase(701)
	e._seen.erase(701)
	e.purse.heaps.erase(7010)
	check("the next slip goes where no coins lie", e._free_spot() == 1, e._free_spot())
	e.set_process(true)
	b.global_position = Vector3(1.0, 1.0, -0.2)
	fresh()


func _pushing() -> void:
	fresh()
	e._taken.clear()
	e.today.coins = 0
	e.purse.lay(9010, Vector3(0.42, Kitchen.TOP, Places.front("bowls")), 5)
	e.purse.lay(9020, Vector3(0.0, Kitchen.TOP, Places.front("bowls")), 8)
	e.purse.lay(9030, Vector3(1.20, Kitchen.TOP, Places.front("bowls")), 3)
	var p: Vector3 = e.purse.heaps[9010][0]
	await stand(0.42, -1.05, p)
	await wait(0.2)
	f.look_to(p)
	await wait(0.1)
	check("the hand means the coins", f.job == "coins", [f.job, f._hit.get("position")])
	await click()
	await wait(0.7)
	check("one click pushes them", not e.purse.heaps.has(9010), e.purse.heaps)
	check("and what lies on the way to the jar", not e.purse.heaps.has(9020), e.purse.heaps)
	check("but not what lies on the other side", e.purse.heaps.has(9030), e.purse.heaps)
	check("thirteen in the jar", e.coins == 13 and e.today.coins == 13, [e.coins, e.today])
	check("in chalk on the slate too", (k.get_node("Slate") as Slate).coins == 13)
	await wait(1.5)
	check("the tag says so when all are in", e.purse.shown == 13 and e.purse._way.is_empty(), e.purse.shown)
	check("the hand is free again", f.state == FlatHands.FREE)
	e._on_dawn(2)
	await wait(1.6)
	check("in the morning the forgotten ones are in it too", e.coins == 16 and e.purse.heaps.is_empty() and e.purse.shown == 16, [e.coins, e.purse.shown])
	check("a new day begins at nothing", e.today.meals == 0 and e.today.coins == 0, e.today)
	var slate: Slate = k.get_node("Slate")
	check("and on a clean slate", slate.meals.is_empty() and slate.coins == 0, [slate.meals, slate.coins])


func _bowl_taken_back() -> void:
	fresh()
	var n := await come("nest", {want = {heat = Worth.WARM}})
	await until(sits.bind(n), 60.0)
	var b := bowl_at(2, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
	soup(b)
	await until(func() -> bool: return _seen_said(n), 40.0)
	g.who[n].robbed()
	g._meals.erase(n)
	b.set_boss(1)
	b.global_position = Vector3(0.6, 1.002, -0.3)
	check("without its bowl it waits again, and its answer counts no more", await until(func() -> bool: return g.who[n].state == "waiting" and not e.slips[n].has("verdict"), 30.0), e.slips[n])
	check("and gets another chance", e.meant_for(n, b) and e.coins_in(n) == 0 and e.slips[n].line == "")


func _a_late_friend() -> void:
	fresh()
	var n := await come("door", {want = {heat = Worth.WARM}})
	await until(sits.bind(n), 60.0)
	e.purse.lay(950, Vector3(0.3, 1.0, Places.front("bowls")), 6)
	e.coins = 21
	var parcel: Array = bytes_to_var(var_to_bytes([g.pack(), e.pack()]))
	e.unpack(parcel[1])
	g.unpack(parcel[0])
	await wait(0.3)
	check("a late friend sees the slip", e.papers.has(n) and e.slips[n].by == "door", e.slips)
	check("the coins", e.purse.heaps.get(950, [0, 0])[1] == 6)
	check("and the jar", e.coins == 21 and e.purse.shown == 21)
	fresh()
	n = await come("door", {want = {heat = Worth.WARM}})     # somebody came just before the slip was laid, and hears of the food before they see that
	await until(func() -> bool: return g.who[n].state == "coming" and g.who[n].visible, 30.0)
	await wait(1.0)
	var b := bowl_at(2, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
	soup(b)
	check("the slip isn't there while it comes", not e.papers.has(n) and not g.who[n].laid, g.who[n].state)
	g._fetch(n, b.id)
	await wait(0.2)
	check("whoever fetches its food has a slip there", e.papers.has(n) and g.who[n].state == "fetching" and not g.who[n].laid, g.who[n].state)
	fresh()


func _the_notebook() -> void:
	fresh()
	e.pages.clear()
	var told := [0]
	var count := func() -> void: told[0] += 1
	e.pages_changed.connect(count)
	var d := {what = "soup", how = "pot", colour = Color(0.7, 0.3, 0.1), kinds = {water = 0.6, carrot = 0.2, onion = 0.1, salt = 0.001}, taste = {salt = 0.8}}
	var yes := {asked = true, good = true}
	var page := e._worth_a_page(d, yes, "nest")
	check("a first dish has a page", page.key == "soup:pot:carrot+onion" and page.name != "" and page.day == Day.number, page)
	check("but not one nobody asked for, and not a bad one", e._worth_a_page(d, {asked = false, good = true}, "nest").is_empty() and e._worth_a_page(d, {asked = true, good = false}, "nest").is_empty())
	e._into_book(page)
	e._into_book(page)
	check("only once in the book", e.pages.size() == 1 and told[0] == 1, told)
	d.taste.salt = 1.1
	check("more salt isn't a new dish", e._worth_a_page(d, yes, "door").is_empty())
	d.kinds.mushroom = 0.1
	check("another food is, with another name", e._worth_a_page(d, yes, "door").get("name", page.name) != page.name)
	e.rename(page.key, "  Red Sunset\n")
	check("one can give it a name", e.pages[0].name == "Red Sunset" and told[0] == 2, e.pages[0].name)
	e.rename(page.key, "   ")
	check("but not none", e.pages[0].name == "Red Sunset")
	check("travelers may ask for it", e.can().book.size() == 1 and e.can().book[0].name == "Red Sunset", e.can().book)
	e.pages.append({key = "tea:coals:nothing", name = "No Tea", dish = {what = "a stone"}, by = "nest", day = 1})
	check("but not for what can't be cooked here", e.can().book.size() == 1, e.can().book)
	var w := Wishes.pick("nest", e.can(), e._luck)
	for i in 400:
		if w.has("page"):
			break
		w = Wishes.pick("wanderer", e.can(), e._luck)
	check("then its name is on the slip", w.get("page", "") == page.key and "Red Sunset" in w.say, w)
	check("and that dish is meant, a bit more in it is fine", Judge.misses(page.dish, w.want) == "" and Judge.misses(d, w.want) == "" and Judge.misses({what = "soup", kinds = {water = 0.8, beef = 0.2}}, w.want) == "has:carrot")
	var parcel: Dictionary = bytes_to_var(var_to_bytes(e.pack()))
	e.pages = []
	e.unpack(parcel)
	check("a friend has the same book", e.pages.size() == 2 and e.pages[0].name == "Red Sunset")
	Saved.bring_home(page)
	Saved.bring_home(page.merged({name = "Better"}, true))
	var home := Saved.from_friends()
	check("and takes it home once, with its last name", home.size() == 1 and home[0].name == "Better" and Saved.from_friends().is_empty(), home)
	e.pages_changed.disconnect(count)
	e.pages.clear()


## every time somebody eats a dish out of the book, its page knows what they thought of it
func _how_they_liked_it() -> void:
	fresh()
	e.pages.clear()
	var n := await come("nest", {want = {heat = Worth.WARM}})
	var b := bowl_at(2, 0.2, Places.front("bowls"))
	soup(b)
	var v := e.judge(n, b)
	check("the first one loves it", v.asked and v.good and e.pages.is_empty() and Meal.ate(e.slips[n].page) == [1, 0, 0], v)
	n = await come("lantern", {want = {heat = Worth.WARM}})
	e.judge(n, b)
	check("another one before the page is in the book", e._all_pages().size() == 1 and e._all_pages()[0].ate == [2, 0, 0], e._all_pages())
	for m: int in e.slips:
		if e.slips[m].has("page"):
			e._into_book(e.slips[m].page)
			e.slips[m].erase("page")
	var told := [0]
	var count := func() -> void: told[0] += 1
	e.pages_changed.connect(count)
	e.slips[n].want = {has = ["beef"]}
	e.judge(n, b)
	check("good, but not what they asked for: all right", e.pages[0].ate == [2, 1, 0] and told[0] == 1, [e.pages[0], told])
	soup(b)
	l.brews[b.id].melted["~salt"] = 25.0
	e.judge(n, b)
	check("the same one much too salty: not liked", e.pages[0].ate == [2, 1, 1] and Meal.hearts(e.pages[0]) == 3.0, e.pages[0])
	soup(b, {cream = 40.0})
	e.slips[n].want = {has = ["pumpkin"]}
	e.judge(n, b)
	check("another dish doesn't count there", e.pages.size() == 1 and e.pages[0].ate == [2, 1, 1], e.pages)
	e.slips[n].want = {like = e.pages[0].dish}
	e.slips[n].page_asked = e.pages[0].key
	e.judge(n, b)
	check("they came back for it, and a bit different it is a page of its own, but the old one knows too", e.slips[n].has("page") and e.pages[0].ate == [3, 1, 1], e.pages[0])
	check("and it is saved", e.to_keep().pages[0].ate == [3, 1, 1])
	e.pages = [{key = e.pages[0].key, name = "Old", dish = e.pages[0].dish, by = "nest", day = 1}]
	e._counted(e.pages[0].key, Evening.NOT_LIKED)
	check("a page from an older save goes on from the one who loved it", e.pages[0].ate == [1, 0, 1], e.pages[0])
	e._counted("no such dish", 0)
	e.pages_changed.disconnect(count)
	e.pages.clear()
	e.recent.clear()


## somebody loved a dish, and comes back for it another day
func _comes_back() -> void:
	fresh()
	e.recent.clear()
	var d := {what = "soup", how = "pot", colour = Color(0.8, 0.5, 0.2), kinds = {water = 0.6, carrot = 0.12, onion = 0.08}, taste = {salt = 0.8}, thick = 0.2, cloud = 0.4, biggest = 1.5}
	e.pages = [{key = Meal.key(d), name = "Red Sunset", dish = Meal.short(d), by = "wanderer", day = Day.number - 1}]
	var n := await come("wanderer")
	for i in 300:
		if e.slips[n].page_asked:
			break
		e.slips.erase(n)
		e.recent.clear()
		e._wishes(n, "wanderer")
	check("its slip says which page it means", e.slips[n].page_asked == Meal.key(d) and "Red Sunset" in e.slips[n].say, e.slips[n])
	check("and has the drawing", e.remembers(n) == e.pages[0].dish)
	check("nobody else asks for it meanwhile", e.can().asked)
	e.rename(Meal.key(d), "Hot Orange")
	check("it has heard the new name", "Hot Orange" in e.slips[n].say and not "Red Sunset" in e.slips[n].say, e.slips[n].say)
	var parcel: Dictionary = bytes_to_var(var_to_bytes(e.pack()))
	e.slips[n].want = {}
	e.unpack(parcel)
	await get_tree().process_frame
	check("a late friend sees it too, and a cart that goes on still wants it", e.remembers(n) == e.pages[0].dish and e.slips[n].want == {like = e.pages[0].dish}, e.slips[n])
	await until(sits.bind(n), 60.0)
	var b := bowl_at(2, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
	soup(b, {cream = 40.0})
	check("a bit different is fine", await until(func() -> bool: return e.slips[n].has("verdict"), 30.0) and e.slips[n].verdict.asked and e.slips[n].verdict.good and e.slips[n].verdict.line in Judge.RICHER, e.slips[n])
	e.pages.clear()
	e.recent.clear()

	# the door always wants what it had
	fresh()
	e.last = Meal.short(d)
	n = await come("door")
	check("the door's last dish isn't in the book: no drawing", e.slips[n].page_asked == "" and e.slips[n].want == {like = e.last}, e.slips[n])
	fresh()
	e.pages = [{key = Meal.key(d), name = "Red Sunset", dish = Meal.short(d), by = "nest", day = Day.number}]
	n = await come("door")
	check("it is: then it has drawn it", e.slips[n].page_asked == Meal.key(d))
	e.pages.clear()
	e.last = {}


## they come by themselves, as many as keep a cook busy
func _a_day() -> void:
	fresh()
	var day: Day = k.get_node("Day")
	day.set_to(7.2, 1)
	g.coming = true
	await wait(0.2)
	check("the evening takes over", not g.coming and e.open)
	fresh()
	g.crowd.on = true
	e.today.meals = 0
	check("the first one comes alone", await until(func() -> bool: return g.who.size() == 1, 20.0) and not await until(func() -> bool: return g.who.size() > 1, 10.0), g.who.size())
	e.today.meals = 1
	var many := Crowd.wanted(1, "morning", 1, 1)
	check("then as many as a cook needs", await until(func() -> bool: return g.crowd.hungry() >= many, 40.0), [g.crowd.hungry(), many])
	await wait(12.0)
	check("and not one more, as long as nobody gets anything", g.crowd.hungry() <= many + 1, [g.crowd.hungry(), many])
	g.crowd.on = false
	e.open = false
	fresh()


## one ends the day oneself
func _the_lantern() -> void:
	fresh()
	e.open = true
	var day: Day = k.get_node("Day")
	day.running = true
	day.set_to(13.0, 2)
	g.crowd.on = false
	var n := await come("nest", {want = {heat = Worth.WARM}})
	await until(sits.bind(n), 60.0)
	day.set_to(13.0, 2)
	var lamp: Vector3 = Clearing.LANTERNS[1]
	k.tidy()
	await stand(lamp.x - 0.1, lamp.z - 0.75, lamp)
	await wait(0.3)
	check("by day there is nothing to put out", f.job != "lantern", f.job)
	day.set_to(19.5, 2)
	await wait(0.3)
	f.look_to(lamp)                                          # they lean towards the counter once they stand there
	await wait(0.1)
	check("in the evening the hand means the lantern", f.job == "lantern", [f.job, f._hit])
	f.grip = true
	await wait(0.7)
	check("the flame gets smaller", Night.lamp(1, Day.hour) < 0.95 and not e.dark, Night.lamp(1, Day.hour))
	f.grip = false
	await wait(0.5)
	check("let go too soon and it burns on", Night.out == 0.0 and not e.dark and Day.number == 2 and Day.hour < 20.0, Day.hour)
	e.purse.lay(970, Vector3(0.3, 1.0, Places.front("bowls")), 4)
	var had := e.coins
	f.grip = true
	await wait(1.6)
	f.grip = false
	check("held, it goes out", e.dark and not e.burns())
	await wait(0.8)
	g.crowd.on = true
	check("both are out", Night.lamp(0, 20.0) == 0.0 and Night.lamp(1, 20.0) == 0.0, Night.out)
	check("the morning comes in a few seconds", await until(func() -> bool: return Day.number == 3, 8.0), [Day.hour, Day.number])
	check("the coins are in the jar", e.coins == had + 4, e.coins)
	check("nobody else came in the night", g.who.size() == 1 and g.who.has(n), g.who.keys())
	g.crowd.on = false
	check("whoever was still hungry sleeps on the log", await until(func() -> bool: return g.who[n].asleep, 15.0))
	day.set_to(12.0, 3)
	await wait(0.2)
	day.set_to(19.0, 3)
	await wait(0.2)
	check("next evening they burn again", e.burns() and Night.out == 0.0, [e.dark, Night.out])
	var b := bowl_at(2, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
	soup(b)
	check("a meal wakes it up", await until(func() -> bool: return not g.who[n].asleep and g._meals.has(n), 10.0))
	e.open = false


func _clean_up() -> void:
	for n in DirAccess.get_files_at(Saved.dir):
		DirAccess.remove_absolute(Saved.dir + n)
	DirAccess.remove_absolute(Saved.dir)
	Saved.dir = "user://"
