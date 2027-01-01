extends "res://evening/tests/save.gd"
## Buying in the village by hand, in a shop made of boards (stand_in.gd):
##   godot --headless --fixed-fps 60 res://market/tests/buy.tscn

const AT := Vector2(8.5, 4)

var m: Market
var s: Stall
var r: StandInShop
var ear := StandInShop.Listens.new()


func tests() -> Array[Callable]:
	super()
	m = k.get_node("Market")
	return [_every_ware, _full_shelves, _by_hand, _put_back, _both_hands, _basket, _every_cart_has_it, _in_two_places, _one_round, _press_by_press, _not_enough, _with_the_jar, _nobody_steals, _friend_later, _borrowed, _a_station, _sets_it_up, _todays_cut, _cut_in_the_basket, _every_cut_lies_still, _in_a_pot, _nobody_at_the_cart, _saved, _hours, _everybody_gone]


func opens(shop: String) -> void:
	for o: String in m.stalls.keys():
		m.close_stall(o)
	if r:
		r.queue_free()
	r = StandInShop.build(k, shop, Vector3(AT.x, Clearing.high(AT), AT.y), 0.0)
	ear = StandInShop.Listens.new()
	s = m.open_stall(shop, r, ear)
	await wait(0.1)


## stands in the shop, looking at this
func at(p: Vector3, x := 0.0, z := 0.0) -> void:
	await stand(AT.x + x, AT.y + z, p)


func has_coins(n: int) -> void:
	e.coins = n
	e.purse.tell(n)


## in the kitchen, and not where the shop stands
func on_a_table(p: Vector3) -> bool:
	var t := k.table_at(Vector2(p.x, p.z))
	return t != null and t.gap(Vector2(p.x, p.z)) < 0.05


func on_shelf(id: String) -> Item:
	return k.thing(s.stock.get(id, -1))


## off the shelf with it
func grab(id: String) -> Item:
	var it := on_shelf(id)
	var p := it.global_position
	var q := r.to_local(p)
	await at(p + Vector3.UP * 0.02, q.x * 0.35, clampf(q.z, -0.15, 1.2))
	await click()
	await wait(0.6)
	return it


## before the counter, looking at its balance
func at_counter(x := 0.0, z := 0.0) -> void:
	var q := s.before()
	await stand(q.x + x, q.y + z, s._mid)


## holds the button there until it is over, and says how long that took
func buys(most := 6.0) -> float:
	await at_counter()
	await wait(0.1)
	var t := 0.0
	f.grip = true
	while t < most:
		await get_tree().physics_frame
		t += 1.0 / 60
		if t > 0.4 and not f.working():
			break
	f.grip = false
	await wait(0.2)
	return t


## a short press at the counter
func lays_down() -> void:
	await at_counter()
	await wait(0.1)
	await click()
	await wait(1.4)


func _every_ware() -> void:
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	g.crowd.on = false
	check("two pieces of meat that somebody forgot don't lie on each other on a new cart with one board", _with_one_board())
	for id: String in ["second_board", "coals"]:             # the knives' table and a pot, which a new cart gets later
		y().owned.append(id)
		y().give(Worth.gift(id), PackedInt32Array())
	var sum := 0
	for id: String in Worth.WARES:
		var w: Dictionary = Worth.WARES[id]
		sum += w.price
		var kind := Market.kind_of(id)
		check("%s: a thing one can take" % id, Cards.all.has(kind) and Cards.all[kind].has("grips"), kind)
		if w.has("gift"):
			check("%s: comes to the cart" % id, Worth.gift(w.gift).get("price", 0) > 0 and Gifts.there(Worth.gift(w.gift)), Worth.gift(w.gift))
		else:
			check("%s: a crate at the cart" % id, Pantry.lines().has(id))
	print("       everything together: %d coins" % sum)
	var odd := []
	for id: String in Worth.WARES.keys() + Worth.CUTS.map(func(c_: Array) -> String: return c_[0]):
		var n: String = Names.said(id) if not Worth.ware(id).has("gift") else Worth.ware(id).called
		var card: Dictionary = Cards.all["ware_" + id if Worth.ware(id).has("cut") else Market.kind_of(id)]
		if n.begins_with("Ware") or card.get("called", Names.said(id)) != n:
			odd.append([id, n, card.get("called")])
	check("the word under the dot is what it is, not what the game calls it", odd.is_empty(), odd)
	check("travelers bring none of it", y().next_one() == "beef", y().next_one())
	var both := []
	for one: Dictionary in Worth.gifts():
		if not one.has("shop") and not one.has("gone") and not one.has("parts"):
			both.append_array(one.get("foods", []).filter(func(f: String) -> bool: return Worth.WARES.has(f)))
	check("no food is in a shop and in a traveler's sack", both.is_empty(), both)
	for c_: Array in Worth.CUTS:
		var kind: String = c_[0]
		check("%s: a food that is cut and cooked like any other" % kind, Foods.has(kind) and Larder.has(kind) and Cards.all.has("ware_" + kind) and Foods.whole(kind).volume > 1e-4, [Foods.has(kind), Larder.has(kind)])
		var all: Dictionary = Flavour.of(kind, Cards.all[kind].mass * 1000.0)
		check("  all of it brings ten units", absf(all.cut - 10.0) < 0.1, all)


func y() -> Gifts:
	return e.gifts


func _full_shelves() -> void:
	await opens("grocery")
	check("nothing lies there while nobody is near", s.stock.is_empty() and not k.items.any(func(it: Item) -> bool: return it.id >= Market.FIRST and it.id <= Market.LAST))
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	check("one of everything lies on the shelf", s.stock.size() == s.wares.size() and s.foods().size() == Worth.for_sale("grocery").size() + 1, [s.stock.size(), s.wares.size(), s.foods().size()])
	var off := []
	for id: String in s.stock:
		var it := on_shelf(id)
		if it == null or it.global_position.distance_to(s.wares[id].origin) > 0.01:
			off.append(id)
	check("right where it belongs", off.is_empty(), off)
	check("the keeper saw somebody come in", ear.heard.has("came_in"), ear.heard)
	check("the purse lies on the counter", s._pouch.visible and s._pouch.collision_layer == 1)
	var free := Worth.WARES.keys().filter(func(id: String) -> bool: return Worth.WARES[id].has("start"))
	check("what every cart has from the first morning costs nothing", free.size() == 2 and free.all(func(id: String) -> bool: return id in Pantry.MORNING and Worth.WARES[id].price == 0 and m.has(id)), free)
	check("and its slate says so", s._slates["onion"][2] == "have" and s._slates["garlic"][2] == "2", [s._slates["onion"][2], s._slates["garlic"][2]])


func _by_hand() -> void:
	has_coins(30)
	var it := await grab("garlic")
	check("garlic is in the hand", f.hand().held == it, f.hand().held)
	check("its slate says somebody has it", await until(func() -> bool: return s._slates["garlic"][2] == "2b", 1.0), s._slates["garlic"][2])
	check("the slate on the counter says what it costs", s._slates[""][2] == "2", s._slates[""][2])
	await wait(1.2)
	check("and the next one lies on the shelf", on_shelf("garlic") != null and on_shelf("garlic") != it and on_shelf("garlic").shelved)
	await _pays(it)                                          # right away: between two tests everything goes home


func _pays(it: Item) -> void:
	await at_counter()
	await wait(0.1)
	var j := f._job as EasyJob
	check("the ring says what a hold does", f.job == "pay" and j != null and j.ring().word == "Buy for 2 coins" and not j.ring().grey and j.ring().part == 0.0, [f.job, j.ring() if j else null])
	f.grip = true
	check("it lies on the tray", await until(func() -> bool: return s.on_tray == ["garlic"], 1.5), [s.on_tray, f.hand().held])
	check("half of it is done", absf(j.part() - 0.5) < 0.01, j.part())
	check("the keeper sees it", ear.heard.has("weighs"), ear.heard)
	var low := {tilt = 0.0}
	check("the purse is over the bowl", await until(func() -> bool:
		low.tilt = minf(low.tilt, s._tilt)
		return s.payer == k.me() and s._pouch.global_position.distance_to(s.bowl_at()) < 0.35, 1.5), s._pouch.global_position - s.bowl_at())
	check("the tray went down", low.tilt < -0.3, low.tilt)
	await wait(0.1)
	check("the hand has it by the neck", f.hand().shown.origin.distance_to(s.neck()[0]) < 0.12, f.hand().shown.origin.distance_to(s.neck()[0]))
	var rung := {high = 0.0, over = -1.0}
	check("it is paid", await until(func() -> bool: return m.has("garlic"), 2.0), [e.coins, s.inside, s.on_tray])
	check("the ring is full", j.part() == 1.0 and j.ring().word == "Buy for 2 coins", j.ring())
	await until(func() -> bool:
		rung.high = maxf(rung.high, absf(s._sway.x))
		rung.over = maxf(rung.over, s._tilt)
		return false, 0.6)
	check("the plank tips over and the bell swings", rung.over > 0.6 and rung.high > 0.15, rung)
	check("nobody has to let go for that", not f.working())
	f.grip = false
	check("coins", e.coins == 28 and s.inside == 0 and s.on_tray.is_empty(), [e.coins, s.inside, s.on_tray])
	check("the cooks have garlic", "garlic" in e.can().foods, e.can().foods)
	check("it is known next time too", "food_garlic" in y().owned, y().owned)
	check("the keeper heard coins and is content", ear.heard.has("coin") and ear.heard.has("paid"), ear.heard)
	check("the shelf says it is yours", s._slates["garlic"][2] == "have", s._slates["garlic"][2])
	await wait(0.6)
	check("the purse is back on the counter", s.payer == 0 and s._pouch.global_position.distance_to(s._lies.origin) < 0.01, s._pouch.global_position - s._lies.origin)
	check("and says how many are left", s._have[2] == "28", s._have[2])
	check("the hands are free for the next thing", f.hand().held == null and f.other().held == null)
	check("the keeper clears the tray", await until(func() -> bool: return not is_instance_valid(it) or not it.is_inside_tree(), 5.0), it)


func _put_back() -> void:
	var it := await grab("lemon")
	check("a lemon", f.hand().held == it, f.hand().held)
	await wait(1.2)
	await grab("lemon")
	check("press there again and it goes back", f.hand().held == null and not is_instance_valid(it), [f.hand().held, it])
	check("one lies there", on_shelf("lemon") != null and on_shelf("lemon").shelved)
	await at_counter()
	await wait(0.2)
	check("and nothing is to be paid", f.job != "pay", f.job)


## without a basket: two hands, two things, and a sack for both of them
func _both_hands() -> void:
	has_coins(50)
	await grab("spinach")
	await grab("chili")
	var has := [k.my_cook().hands[0].held, k.my_cook().hands[1].held].map(func(i: Item) -> String: return i.kind if i else "")
	has.sort()
	check("one in each hand", has == ["chili", "spinach"], has)
	await grab("turmeric")
	check("a grey ring says what to do", f.job == "full" and (f._job as EasyJob).ring().word == "Take a basket first" and (f._job as EasyJob).ring().grey, f.job)
	check("the third one stays where it is", on_shelf("turmeric") != null and on_shelf("turmeric").shelved and s.carries(c).size() == 2, s.carries(c))
	var t := await buys()
	check("one hold buys both", m.has("spinach") and m.has("chili") and e.coins == 41 and c.hands[0].held == null and c.hands[1].held == null, [e.coins, s.on_tray, c.hands[0].held, c.hands[1].held])
	print("       it took %.1f s" % t)
	var it := await grab("lentils")
	check("a sack in both arms", c.hands[0].held == it and c.hands[1].held == it, [c.hands[0].held, c.hands[1].held])
	t = await buys()
	check("is bought like everything else", m.has("lentils") and e.coins == 36 and c.hands[0].held == null and c.hands[1].held == null, [e.coins, s.on_tray, c.hands[0].held])
	print("       it took %.1f s" % t)


func trug() -> Trug:
	return k.get_node("Gather").trug_of(k.me())


func wear() -> void:
	if trug() == null:
		k.get_node("Gather").act("wear", [39510])
		await wait(0.5)


func _basket() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	for id: String in ["tomato", "cucumber", "oil", "black_pepper"]:
		await grab(id)
	await wait(0.4)
	var kinds: Array = trug().things.map(func(o: Dictionary) -> String: return o.kind)
	kinds.sort()
	check("everything goes into the basket", kinds == ["cucumber", "tomato", "ware_black_pepper", "ware_oil"], kinds)
	check("the hand is free again", f.hand().held == null, f.hand().held)
	await grab("oil")
	check("press on the oil again: it is back on the shelf", not trug().things.any(func(o: Dictionary) -> bool: return o.kind == "ware_oil") and f.hand().held == null, trug().things)
	await wait(1.2)
	await grab("oil")
	check("and in again", trug().things.size() == 4, trug().things)
	var t := trug()
	has_coins(40)
	var secs := await buys()
	check("one hold pays it all", e.coins == 23 and m.has("tomato") and m.has("oil") and m.has("black_pepper") and m.has("cucumber"), [e.coins, y().owned])
	check("in less than five seconds", secs < 5.0, secs)
	print("       it took %.1f s" % secs)
	check("the basket is back on the arm", await until(func() -> bool: return t.worn == k.me(), 1.0), t.worn)
	check("the keeper keeps the jars, the vegetables stay in there", t.things.map(func(o: Dictionary) -> String: return o.kind) in [["tomato", "cucumber"], ["cucumber", "tomato"]], t.things)
	await stand(AT.x, AT.y + 8.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("nothing of it is taken away outside", t.things.size() == 2, t.things.size())
	check("nobody asks for what only lies in the shop", "tomato" in e.can().foods and "honey" not in e.can().foods and "pumpkin" not in e.can().foods, e.can().foods)


## an onion lies there too: one may take it, and nobody wants coins for it
func _every_cart_has_it() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	var n := trug().things.size()
	var onions := func() -> int: return trug().things.filter(func(o: Dictionary) -> bool: return o.kind == "onion").size()
	await grab("onion")
	await wait(0.4)
	check("an onion is in the basket", onions.call() == 1 and trug().things.size() == n + 1, trug().things)
	await wait(1.2)
	check("and the next one lies on the shelf", on_shelf("onion") != null and on_shelf("onion").shelved)
	check("there is nothing to pay", s.carries(c).is_empty() and s._slates[""][2] == "", [s.carries(c), s._slates[""][2]])
	await at_counter()
	await wait(0.2)
	check("and at the counter nobody asks for anything", f.job != "pay", f.job)
	await stand(AT.x, AT.y + 8.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(1.0)
	check("outside it is still there", onions.call() == 1, trug().things)


## honey stands in two places, and beside the second one there is a row that is only painted: one can take it wherever one sees it
func _in_two_places() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	check("one lies in either place", on_shelf("honey") != null and on_shelf("honey_2") != null and s.foods().count("honey") == 1 and "honey_2" not in s.foods(), s.stock)
	check("either has its slate", s._slates["honey"][2] == "12" and s._slates["honey_2"][2] == "12", [s._slates["honey"][2], s._slates["honey_2"][2]])
	var first := on_shelf("honey")
	var it := on_shelf("honey_2")
	var row: Vector3 = (r.find_child("also_honey_1", true, false) as Node3D).global_position
	for w: Array in [["the pot", it.global_position + Vector3.UP * 0.05], ["its slate", (r.find_child("price_honey_2", true, false) as Node3D).global_position], ["the painted ones beside it", row + Vector3(0.1, 0.03, 0)]]:
		await at(w[1], 1.0, 1.5)
		await wait(0.1)
		check("a look at %s means the honey there" % w[0], f.job == "take" and f._job.get("_id") == "honey" and f._job.get("_at") == "honey_2", [f.job, f._job.get("_id") if f._job else "", f._job.get("_at") if f._job else ""])
	await at(row + Vector3(0.5, 0.0, 0), 1.0, 1.5)
	await wait(0.1)
	check("beside them it doesn't", f.job != "take", f.job)
	await at(row, 1.0, 1.5)
	await click()
	check("a press takes the one that stands there", await until(func() -> bool: return "honey" in s.carries(c), 2.5) and (not is_instance_valid(it) or not it.shelved) and on_shelf("honey") == first and first.shelved, [s.carries(c), it])
	await wait(1.4)
	check("and the next one is there", on_shelf("honey_2") != null and on_shelf("honey_2") != it and on_shelf("honey_2").shelved)
	check("both slates say that somebody has it", s._slates["honey"][2] == "12b" and s._slates["honey_2"][2] == "12b", [s._slates["honey"][2], s._slates["honey_2"][2]])
	await grab("honey")
	check("in the other place it goes back too", await until(func() -> bool: return "honey" not in s.carries(c), 1.5), s.carries(c))


## all that is left in this shop, in one round
func _one_round() -> void:
	has_coins(200)
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	var had := e.coins
	var cost := 0
	var list := s.foods().filter(func(id: String) -> bool: return not m.has(id) and id not in ["honey", "lemon", "parsley"])
	for id: String in list:
		cost += Market.price(id)
		await grab(id)
	check("all of it fits into one basket, the sacks too", s.carries(c).size() == list.size() and f.hand().held == null, [list, s.carries(c), f.hand().held])
	var secs := await buys(8.0)
	check("%d things for %d coins in one hold" % [list.size(), cost], e.coins == had - cost and list.all(func(id: String) -> bool: return m.has(id)), [had, e.coins, list.filter(func(id: String) -> bool: return not m.has(id))])
	check("not longer than five seconds", secs < 5.0, secs)
	print("       it took %.1f s" % secs)


## a short press lays it down, the next one pays. And what lies there can be taken off again
func _press_by_press() -> void:
	await wear()
	k.get_node("Gather").act("lay", [trug().id, Transform3D(Basis(), Vector3(AT.x + 6.0, Clearing.high(AT + Vector2(6, 8)), AT.y + 8.0)), false])
	has_coins(30)
	var it := await grab("lemon")
	await lays_down()
	check("a short press only lays it down", s.on_tray == ["lemon"] and s.inside == 0 and e.coins == 30 and f.hand().held == null, [s.on_tray, s.inside, e.coins])
	await wait(1.0)
	check("it stays lying there", s.over_tray(it.global_position) and it.linear_velocity.length() < 0.05, it.linear_velocity)
	await stand(s.before().x, s.before().y, it.global_position)
	await wait(0.1)
	check("the ring is half full", f.job == "pay" and absf((f._job as EasyJob).part() - 0.5) < 0.01, f.job)
	await click()
	await wait(0.7)
	check("a short press on the lemon takes it back", f.hand().held == it and s.on_tray.is_empty(), [f.hand().held, s.on_tray])
	await lays_down()
	await at_counter()
	await stand(s.before().x, s.before().y, s.bowl_at())
	await wait(0.1)
	await click()
	check("a short press beside it pays", await until(func() -> bool: return m.has("lemon"), 4.0) and e.coins == 26, [e.coins, s.on_tray])
	await wait(0.8)
	var two := await grab("parsley")
	await at_counter()
	f.grip = true
	await until(func() -> bool: return s.on_tray == ["parsley"], 2.0)
	f.grip = false
	await wait(1.0)
	check("let go on the way: it stays as far as it is", s.on_tray == ["parsley"] and not m.has("parsley") and s.payer == 0 and e.coins + s.inside == 26, [s.on_tray, s.payer, e.coins])
	await buys()
	check("hold again, and it goes on", m.has("parsley") and e.coins == 22, e.coins)


func _not_enough() -> void:
	has_coins(5)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	var it := await grab("honey")
	check("a whole pot of honey is in the hands", f.hand().held == it, f.hand().held)
	await at_counter()
	await wait(0.1)
	var j := f._job as EasyJob
	check("the ring is grey and says how many are missing", j != null and j.ring().grey and j.ring().word == "7 coins short", j.ring() if j else null)
	await buys()
	check("the empty purse is shaken over the bowl, and the keeper says so", ear.heard.has("short"), ear.heard)
	check("nothing is paid, and the honey is still in the hand", s.inside == 0 and e.coins == 5 and f.hand().held == it and not m.has("honey"), [s.inside, e.coins, f.hand().held])
	check("the purse is back", s.payer == 0)
	await grab("honey")
	check("back onto the shelf with it", f.hand().held == null, f.hand().held)
	await at_counter()
	it = await grab("honey")
	await lays_down()
	check("one can't even lay it down", f.hand().held == it, [f.hand().held, s.on_tray])
	has_coins(12)
	await buys()
	check("with twelve it is bought, to the last coin", m.has("honey") and e.coins == 0, e.coins)


## the baskets by the door
func _borrowed() -> void:
	if trug():
		k.get_node("Gather").act("lay", [trug().id, Transform3D(Basis(), Vector3(AT.x + 6.0, Clearing.high(AT + Vector2(6, 9)), AT.y + 9.0)), false])
	for t: Trug in m.lent():                                 # the shop that stood here before had its door at the same place, and its basket somewhere else beside it
		if t.global_position.distance_to(s._basket.origin) > 0.4:
			m.takes_back(t)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	check("one stands by the door", await until(func() -> bool: return m.lent().size() == 1, 3.0), m.lent())
	var t: Trug = m.lent()[0]
	check("on the floor, and not in the way", absf(t.global_position.y - Clearing.high(Vector2(t.global_position.x, t.global_position.z))) < 0.02, t.global_position)
	var q := Vector2(t.global_position.x, t.global_position.z)
	await stand(q.x + (AT.x - q.x) * 0.6, q.y - 0.7, t.global_position + Vector3.UP * 0.3)
	await wait(0.1)
	await click()
	check("a press, and it is on your arm", await until(func() -> bool: return t.worn == k.me(), 1.5), [f.job, f.over])
	check("the next one stands there", await until(func() -> bool: return m.lent().size() == 2, 3.0), m.lent().size())
	k.get_node("Gather").act("lay", [t.id, Transform3D(Basis(), Vector3(AT.x + 6.0, Clearing.high(AT + Vector2(6, 7)), AT.y + 7.0)), false])
	check("left lying about empty, it is taken back", await until(func() -> bool: return m.lent().size() == 1, Stall.FORGOT + 3.0), m.lent().size())


func _with_the_jar() -> void:
	k.release(f.hand()) if f.hand().held else null
	has_coins(20)
	await opens("butcher")                                   # at the grocer's everything is bought by now
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	var id := "bone"
	var it := await grab(id)
	var j := e.purse.jar
	j.global_position = Vector3(AT.x, 1.2, AT.y)
	k.grab(f.other(), j, j.global_transform.affine_inverse() * f._comes_to(f.other(), j)[0])
	await buys()
	check("the clay jar pays too", m.has(id) and e.coins == 20 - Market.price(id), [e.coins, m.has(id), s.on_tray])
	check("and the jar is still in the hand", c.hands.any(func(h: Hand) -> bool: return h.held == j))
	for h in c.hands:
		if h.held:
			k.release(h)
	k.go_home(j)
	await wait(0.3)
	if is_instance_valid(it):
		k.vanish(it)


func _nobody_steals() -> void:
	await wait(1.0)
	var it := await grab("lamb")
	check("lamb is in the hand", f.hand().held == it)
	var id := it.id
	await stand(AT.x, AT.y + 3.0, Vector3(AT.x, 1.0, AT.y + 9.0))
	await wait(0.4)
	check("at the door it is still there", f.hand().held == it)
	await stand(AT.x, AT.y + 7.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("outside it is gone, without a word", f.hand().held == null and k.thing(id) == null and ear.heard.has("back"), [f.hand().held, ear.heard])
	await wear()
	k.get_node("Gather")._throw("chanterelle", trug().global_transform, trug())
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	await grab("tail_fat")
	await wait(0.4)
	check("tail fat is in the basket", trug().things.any(func(o: Dictionary) -> bool: return o.kind == "tail_fat"), trug().things)
	await stand(AT.x, AT.y + 7.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("out of the basket too, and the rest stays in there", not trug().things.any(func(o: Dictionary) -> bool: return o.kind == "tail_fat") and trug().things.size() == 1, trug().things.map(func(o: Dictionary) -> String: return o.kind))


func _friend_later() -> void:
	has_coins(50)
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	await grab("tail_fat")
	await wait(0.4)
	await lays_down()
	var was := [s.on_tray.duplicate(), s.stock.duplicate()]
	var t := s.basket()
	check("the basket stands on the tray", t != null and s.on_tray == ["tail_fat"], [t, s.on_tray])
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.5)
	check("a friend who comes now sees the same", s.on_tray == was[0] and s.stock == was[1], [s.on_tray, was[0]])
	var loose := s.stock.values().filter(func(id: int) -> bool: return k.thing(id) == null or not k.thing(id).shelved)
	check("and full shelves", loose.is_empty(), loose)
	t = s.basket()
	check("the basket still stands there", t != null)
	if t:
		await stand(s.before().x, s.before().y, t.global_position + Vector3.UP * 0.30)
		await wait(0.1)
		await click()
		await wait(0.8)
		check("a short press on it, and it is back on the arm", t.worn == k.me(), [t.worn, f.job])


func _a_station() -> void:
	await opens("gear")
	has_coins(200)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	check("a tag for each station", s.stock.size() == 7, s.stock.keys())
	if trug():
		k.get_node("Gather").act("lay", [trug().id, Transform3D(Basis(), Vector3(AT.x + 4.0, Clearing.high(AT + Vector2(4, 8)), AT.y + 8.0)), false])
	var it := await grab("mortar")
	check("the tag is in the hand", f.hand().held == it, f.hand().held)
	await wait(0.3)
	check("forty coins", s._slates[""][2] == "40", s._slates[""][2])
	await buys()
	check("the mortar is bought", m.has("mortar") and e.coins == 160, [m.has("mortar"), e.coins])
	check("the keeper keeps the tag and lets it down", not is_instance_valid(it) or not it.is_inside_tree(), ear.heard)
	check("it is told which one", ear.heard.has("lets_down mortar"), ear.heard)
	var i := y().slot_of("mortar")
	check("it stands at the cart, tied up and paid", i >= Gifts.BY_ROAD and y().slots[i].how == "waits" and y().left(i) == 0, y().slots)
	check("both places by the road are still free for travelers", y().room() == 0)
	check("and nobody brings a second one", y().next_one() != "mortar", y().next_one())


func _sets_it_up() -> void:
	var i := y().slot_of("mortar")
	var n: Node3D = y()._shown[i].node
	check("one sees it there", n.visible and n.global_position.distance_to(Gifts.spot(i).origin) < 0.02, n.global_position)
	var p := n.global_position
	await stand(p.x, p.z + 1.2, y().middle(i))
	await wait(0.2)
	check("the hand would cut the rope", f.job in ["cut", "untie", "rope"], f.job)
	await click()
	check("the rope is off", await until(func() -> bool: return y().slots[i].get("how", "") == "loose", 4.0), y().slots[i])


## the days go round and one piece lies on the best place
func _todays_cut() -> void:
	var day: Day = k.get_node("Day")
	day.set_to(12.0, 1)
	day.running = false
	await opens("butcher")
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await until(func() -> bool: return on_shelf("cut_hen") != null, 3.0)
	check("on the first day it is a hen", s._cut == "cut_hen" and m.cut() == "cut_hen" and on_shelf("cut_hen") != null, [s._cut, s.stock])
	var seen := []
	for d in range(1, 9):
		day.set_to(12.0, d)
		await until(func() -> bool: return on_shelf(Worth.cut_of(d)) != null, 3.0)
		var it := on_shelf(Worth.cut_of(d))
		seen.append(it.kind.trim_prefix("ware_cut_") if it else "")
		var b := it.global_transform * it.skin.mesh.get_aabb()
		var lies := s._best.origin
		check("day %d: %s lies on its place" % [d, seen[-1]], absf(b.position.y - lies.y) < 0.004 and Vector2(b.get_center().x - lies.x, b.get_center().z - lies.z).length() < 0.02, [b, lies])
		print("       %s: %.2f x %.2f x %.2f m, %.1f kg" % [seen[-1], b.size.x, b.size.y, b.size.z, it.mass])
		check("  and only that one", k.items.filter(func(o: Item) -> bool: return o.kind.begins_with("ware_cut_")).size() == 1)
	check("seven days, then again", seen.slice(0, 7).all(func(n: String) -> bool: return seen.count(n) == (2 if n == "hen" else 1)) and seen[7] == seen[0], seen)
	day.set_to(12.0, 5)
	await until(func() -> bool: return on_shelf("cut_lamb_leg") != null, 3.0)
	has_coins(50)
	var it := await grab("cut_lamb_leg")
	check("a leg of lamb in the hand", f.hand().held == it and it.kind == "ware_cut_lamb_leg", f.hand().held)
	check("the slate says 20, and shows a basket: you have it with you", s._slates.cut[2] == "20b", s._slates.cut[2])
	await wait(1.5)
	check("there is only one of it", k.items.filter(func(o: Item) -> bool: return o.kind == it.kind).size() == 1)
	await lays_down()
	check("it is weighed", s.on_tray == ["cut_lamb_leg"] and s.sum() == 20, s.on_tray)
	var lay := it.global_position
	await wait(3.0)
	check("round as it is, it stays there", it.global_position.distance_to(lay) < 0.05 and s.on_tray == ["cut_lamb_leg"], it.global_position - lay)
	m.pay(s, 20)
	await until(func() -> bool: return s.on_tray.is_empty(), 5.0)
	await wait(0.3)
	var mine := k.items.filter(func(o: Item) -> bool: return o.kind == "cut_lamb_leg")
	check("paid: now it is food, on the same place", mine.size() == 1 and mine[0] is Limb and s.over_tray(mine[0].global_position) and e.coins == 30, [mine, e.coins])
	check("the best place is empty for today, and so is its slate", m.cut() == "" and s._slates.cut[2] == "", s._slates.cut[2])
	await wait(1.6)
	check("nobody puts another one there", on_shelf("cut_lamb_leg") == null and s.on_tray.is_empty(), s.stock)
	check("the shop doesn't count it any more", not m.strange(mine[0]))
	await at(mine[0].global_position, 0.1, 0.05)
	await click()
	await wait(0.6)
	check("one can take it", f.hand().held == mine[0], f.hand().held)
	await stand(AT.x, AT.y + 6.0, Vector3(AT.x, 1.0, AT.y + 9.0))
	await wait(1.0)
	check("and walk away with it", f.hand().held == mine[0])
	day.set_to(12.0, 6)
	await wait(0.2)
	check("also the next day", f.hand().held == mine[0] and m.cut() == "cut_goat_shoulder", m.cut())
	await stand(AT.x, AT.y + 1.0, Vector3(AT.x, 1.0, AT.y))
	k.release(f.hand())
	await wait(0.5)
	await stand(0.0, 2.0, Vector3(0, 1, 0))
	check("who forgets it in the shop finds it at the cart", await until(func() -> bool: return is_instance_valid(mine[0]) and mine[0].global_position.distance_to(mine[0].home.origin) < 0.15 and on_a_table(mine[0].home.origin), Stall.LEAVES + 6.0), mine[0].global_position if is_instance_valid(mine[0]) else "gone")


## each on its own board, and there it stays. A leg may turn onto its flat side
func _with_one_board() -> bool:
	var one := k.make("cut_hen", 64990, m.cut_home("cut_hen"))
	var other := m.cut_home("cut_lamb_leg")
	var good := one.global_position.distance_to(other.origin) > 0.3 and on_a_table(other.origin) and on_a_table(one.global_position)
	k.remove_item(64990)
	return good


func _lie_still(kinds: Array) -> bool:
	var were := {}
	for i: Item in k.items:
		if i.kind in kinds:
			were[i] = i.global_transform
	await wait(2.5)
	var boards := k.items.filter(func(i: Item) -> bool: return i.kind == "board")
	var used := []
	for i: Item in were:
		var mid := i.skin.global_transform * i.skin.get_aabb().get_center()
		var on := boards.filter(func(b: Item) -> bool: return Vector2(b.global_position.x - mid.x, b.global_position.z - mid.z).length() < 0.12)
		if on.is_empty() or on[0] in used or i.linear_velocity.length() > 0.05:
			print("ROLLED ", i.kind, " ", mid, " ", were[i].origin)
			return false
		used.append(on[0])
	return were.size() == kinds.size()


func _every_cut_lies_still() -> void:
	for c_: Array in Worth.CUTS:
		for i: Item in k.items.duplicate():
			if i.kind.begins_with("cut_"):
				k.remove_item(i.id)
		m.hands_over(c_[0], k.new_id(), m.cut_home(c_[0]))
		check("%s lies still on the board" % c_[0], await _lie_still([c_[0]]))


func _cut_in_the_basket() -> void:
	var day: Day = k.get_node("Day")
	day.set_to(12.0, 8)
	has_coins(40)
	var t: Trug = k.items.filter(func(i: Item) -> bool: return i is Trug)[0]
	t.things.clear()
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await until(func() -> bool: return on_shelf("cut_hen") != null, 4.0)
	await wait(0.4)
	await grab("cut_hen")
	check("a whole hen goes into the basket", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["ware_cut_hen"], [t.things, f.hand().held])
	await buys()
	check("paid, it is a hen for the pot", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["cut_hen"] and e.coins == 30, [t.things, e.coins])
	await wait(0.4)
	check("and on your arm", t.worn == k.me())
	await stand(AT.x, AT.y + 6.0, Vector3(AT.x, 1.0, AT.y + 9.0))
	await wait(1.0)
	check("nobody takes it back on the way", t.things.size() == 1, t.things)
	check("the save knows both pieces", m.keep() == {sold = 8, cuts = ["cut_lamb_leg", "cut_hen"]} or m.keep() == {sold = 8, cuts = ["cut_hen", "cut_lamb_leg"]}, m.keep())
	var had := m.keep()
	for i: Item in k.items.duplicate():
		if i.kind == "cut_lamb_leg":
			k.remove_item(i.id)
	t.things.clear()
	m.kept(had)
	await wait(0.2)
	check("they lie on two boards and not on each other", await _lie_still(["cut_lamb_leg", "cut_hen"]))
	check("and a newer game lays them at the cart", m.keep().cuts.size() == 2 and k.items.filter(func(i: Item) -> bool: return i.kind.begins_with("cut_")).all(func(i: Item) -> bool: return on_a_table(i.global_position)), m.keep())


## it is cooked like other meat, and whoever likes it pays more
func _in_a_pot() -> void:
	var soup := {what = "soup", how = "pot", grams = 420.0, heat = 65.0, cool = false, thick = 0.2, cloud = 0.3, colour = Color(0.6, 0.4, 0.2), raw = 0.0, right = 1.0, over = 0.0, burnt = 0.0, muddy = 0.0, word = "good",
		taste = {salt = 0.8, sweet = 1.0, savoury = 1.0}, lumps = 0.0, kinds = {broth = 0.6, carrot = 0.2, lamb = 0.2}, biggest = 2.0, dry = 0.0, fills = 0.8, bad = "", parts = []}
	var plain := Judge.judge(soup, {})
	var with := Judge.judge(soup.merged({cut = 0.2}), {})
	check("a good dish with it pays two more", with.coins == plain.coins + 2 and plain.coins == Worth.PRICE.soup, [plain.coins, with.coins])
	check("and they say so", with.line in Judge.CUT, with.line)
	check("a thin slice in a big pot doesn't", Judge.judge(soup.merged({cut = 0.01}), {}).coins == plain.coins)
	check("nor when it isn't good", Judge.judge(soup.merged({cut = 0.2, burnt = 0.5}, true), {}).coins == Judge.judge(soup.merged({burnt = 0.5}, true), {}).coins)
	check("a child pays one more", Judge.judge(soup.merged({cut = 0.2}), {}, "kid_pot").coins == Judge.judge(soup, {}, "kid_pot").coins + 1)
	var pot := k.thing(k.items.filter(func(i: Item) -> bool: return i.kind == "pot")[0].id)
	var soups: Liquids = k.get_node("Liquids")
	var b: Brew = soups.brews[pot.id]
	print("       in the pot: ", b.parts, " ", b.melted)


func _nobody_at_the_cart() -> void:
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	check("all cooks are in the village", m.nobody_at_the_cart())
	g.crowd.on = true
	g.crowd._in = 0.0
	(k.get_node("Day") as Day).set_to(12.0, 2)
	await wait(6.0)
	check("so nobody sets off for the cart", g.who.is_empty(), g.who.size())
	await stand(0.0, -1.3, Vector3(0, 1, 0))
	check("back at the cart", not m.nobody_at_the_cart())
	check("somebody comes", await until(func() -> bool: return not g.who.is_empty(), 60.0), g.who.size())
	g.crowd.on = false


func _saved() -> void:
	has_coins(30)
	await opens("gear")
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	await grab("tea")
	await lays_down()
	m.pay(s, 7)
	await wait(0.3)
	check("seven of thirteen are in the bowl", s.inside == 7 and e.coins == 23, [s.inside, e.coins])
	check("the save counts them as yours", e.to_keep().coins == 30, e.to_keep().coins)
	e.save()
	await start_again()
	check("and so it goes on", e.coins + m.inside() == 30, [e.coins, m.inside()])
	check("what was bought is still there", m.has("garlic") and m.has("mortar") and m.has("lemon"), y().owned)
	g.crowd.on = false


func _hours() -> void:
	check("open from morning to evening", Market.hours_at(5.0) == 0.0 and Market.hours_at(6.0) == 1.0 and Market.hours_at(20.9) == 1.0 and Market.hours_at(22.0) == 0.0)
	var day: Day = k.get_node("Day")
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.3)
	day.set_to(22.5, 2)
	await wait(2.0)
	check("nobody is shut in", s.open == 1.0, s.open)
	await stand(0.0, -1.3, Vector3(0, 1, 0))
	await wait(2.0)
	check("but behind the last one it closes", s.open == 0.0 and ear.heard.has("shut"), [s.open, ear.heard])
	day.set_to(10.0, 3)
	await wait(2.0)
	check("and it opens again in the morning", s.open == 1.0 and ear.heard.back() == "open", [s.open, ear.heard])


func _everybody_gone() -> void:
	await stand(0.0, -1.3, Vector3(0, 1, 0))
	await wait(Stall.LEAVES + 1.5)
	var left := k.items.filter(func(it: Item) -> bool: return m.strange(it))
	check("then the shelves are empty again, they cost nothing", left.is_empty(), left.map(func(it: Item) -> String: return it.kind))
	check("coins in the bowl are back in the purse", s.inside == 0, s.inside)
