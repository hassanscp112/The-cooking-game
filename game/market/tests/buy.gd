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
	return [_every_ware, _full_shelves, _a_kilo, _another_kilo, _put_back, _both_hands, _basket, _full_basket, _in_two_places, _all_gone, _one_round, _press_by_press, _not_enough, _with_the_jar, _nobody_steals, _friend_later, _borrowed, _a_station, _sets_it_up, _todays_cut, _cut_in_the_basket, _every_cut_lies_still, _in_a_pot, _nobody_at_the_cart, _saved, _hours, _everybody_gone, _on_a_journey, _carried_home]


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


## so many lie at this place
func lie(place: String) -> int:
	return s.shelves[place].left if s.shelves.has(place) else 0


## what this cook has of it and hasn't paid
func has(id: String) -> int:
	return s.carries(c).get(id, 0)


## stands where one sees it and looks at it
func look_at_it(place: String) -> void:
	var p: Vector3 = s.wares[place].origin
	var q := r.to_local(p)
	await at(p + Vector3.UP * 0.02, q.x * 0.35, clampf(q.z, -0.15, 1.2))


## off the shelf with it: one press. Gives back what the hand has then, if there is no basket
func grab(place: String) -> Item:
	await look_at_it(place)
	await click()
	await wait(0.75)
	return f.hand().held


## a press of R
func lays_back(place: String) -> void:
	await look_at_it(place)
	await wait(0.1)
	f.back = true
	await wait(0.9)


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
	for id: String in ["second_board", "coals", "baskets"]:  # the knives' table, a pot and a basket for everybody, which a new cart gets later
		y().owned.append(id)
		y().give(Worth.gift(id), PackedInt32Array())
	var sum := 0
	for id: String in Worth.WARES:
		var w: Dictionary = Worth.WARES[id]
		if not w.has("gift") and not w.has("tag") and not Pantry.lines().has(id):      # its food isn't in the game yet, or it lies at a station, see stock/tests/list.gd
			print("       not there yet: ", id)
			continue
		sum += w.price
		check("%s: a thing one can take" % id, Cards.all.has("ware_" + id) and Cards.all["ware_" + id].has("grips"), id)
		check("%s: fits into the basket" % id, Cards.all["ware_" + id].get("trug", false) == true, id)
		if w.has("gift"):
			check("%s: comes to the cart" % id, Worth.gift(w.gift).get("price", 0) > 0 and Gifts.there(Worth.gift(w.gift)), Worth.gift(w.gift))
		elif w.has("tag"):
			check("%s: a tag, and dearer than what one cuts off it" % id, w.has("says") and w.price >= 4 and w.price <= 20 and w.shop == "trader" and Worth.meat(id) and Market.paid_kind(id) == "", w)
		else:
			check("%s: one knows how much it is, and it costs little" % id, w.get("lot", 0) > 0 and w.has("says") and w.price >= 1 and w.price <= (6 if Worth.meat(id) else 4), w)
			var kilo: float = Cards.all[id].mass * w.lot if Worth.vessel(id) == "" else 1.0
			if kilo < 0.95 or kilo > 1.3:
				print("       %s: %s, %.2f kg for %d" % [id, w.says, kilo, w.price])
			check("%s: paid, it is a thing again" % id, Worth.vessel(id) == "" and Market.paid_kind(id) == id or Market.paid_kind(id) == "" and Cards.all.has("bag_" + id), Market.paid_kind(id))
	print("       one of everything: %d coins" % sum)
	var odd := []
	for id: String in Worth.for_sale() + Worth.CUTS.map(func(c_: Array) -> String: return c_[0]):
		var n: String = Cards.all.get(Worth.vessel(id), {}).get("called", Names.said(id)) if not Worth.tagged(id) else Worth.ware(id).get("called", Worth.ware(id).get("tag"))
		var card: Dictionary = Cards.all["ware_" + id]
		if n.begins_with("Ware") or card.get("called", Names.said(id)) != n:
			odd.append([id, n, card.get("called")])
	check("the word under the dot is what it is, not what the game calls it", odd.is_empty(), odd)
	check("travelers bring none of it", y().next_one() == "beef", y().next_one())
	var both := []
	for one: Dictionary in Worth.gifts():
		if not one.has("shop") and not one.has("gone") and not one.has("parts"):
			both.append_array(one.get("foods", []).filter(func(f: String) -> bool: return Worth.WARES.has(f) and Worth.ware(f).shop != "trader"))
	check("only the very first beef is in a shop and in a traveler's sack, and what comes from far away", both == ["meat"], both)
	for c_: Array in Worth.CUTS:
		var kind: String = c_[0]
		check("%s: a food that is cut and cooked like any other" % kind, Foods.has(kind) and Larder.has(kind) and Cards.all.has("ware_" + kind) and Foods.whole(kind).volume > 1e-4, [Foods.has(kind), Larder.has(kind)])
		var all: Dictionary = Flavour.of(kind, Cards.all[kind].mass * 1000.0)
		check("  all of it brings ten units", absf(all.cut - 10.0) < 0.1, all)


func y() -> Gifts:
	return e.gifts


func _full_shelves() -> void:
	await opens("grocery")
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.6)
	check("a heap of everything", s.foods().size() == Worth.for_sale("grocery").size() and s.shelves.size() == s.wares.size(), [s.foods().size(), s.wares.size()])
	var odd := []
	for place: String in s.shelves:
		var sh: Shelf = s.shelves[place]
		if sh.left != sh.most or sh.most % sh.lot or sh.most < sh.lot * 4:
			odd.append([place, sh.left, sh.most, sh.lot])
	check("full, and only whole kilos", odd.is_empty(), odd)
	check("sixteen tomatoes, and one sees sixteen", lie("tomato") == 16 and s.shelves.tomato.seen() == 16 and s.shelves.tomato._see.multimesh.visible_instance_count == 16, [lie("tomato"), s.shelves.tomato.seen()])
	check("the keeper saw somebody come in", ear.heard.has("came_in"), ear.heard)
	check("the purse lies on the counter", s._pouch.visible and s._pouch.collision_layer == 1)
	check("what the cart has costs nothing where nothing runs out", s._slates["onion"][2] == "have" and s._slates["carrot"][2] == "have" and s._slates["tomato"][2] == "1", [s._slates["onion"][2], s._slates["tomato"][2]])


## one press is a kilo, in the basket
func _a_kilo() -> void:
	has_coins(30)
	await look_at_it("tomato")
	await wait(0.5)
	check("without a basket one can't carry four tomatoes", f.job == "full" and (f._job as EasyJob).ring().word == "Take a basket first" and (f._job as EasyJob).ring().grey, f.job)
	await wear()
	await look_at_it("tomato")
	await wait(0.5)
	check("under the dot stands how much a press takes", main.hud._word == "A kilo of tomatoes", main.hud._word)
	await click()
	check("a kilo is in the basket", await until(func() -> bool: return trug().things.size() == 4, 1.5) and has("tomato") == 4, trug().things)
	check("and not on the shelf any more", lie("tomato") == 12 and s.shelves.tomato._see.multimesh.visible_instance_count == 12, lie("tomato"))
	await wait(0.6)
	check("the hand is free again", f.hand().held == null and not f.working())
	check("its slate says somebody has it, and what it costs", await until(func() -> bool: return s._slates["tomato"][2] == "1b", 1.0), s._slates["tomato"][2])
	check("the slate on the counter says what all of it costs", s._slates[""][2] == "1", s._slates[""][2])


## press again, and it is more. And hold, then it goes on
func _another_kilo() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.3)
	s.shelves.tomato.by(99)
	trug().things.clear()
	await grab("tomato")
	check("the first kilo", has("tomato") == 4 and lie("tomato") == 12, [has("tomato"), lie("tomato")])
	await click()
	await wait(0.75)
	check("press again: another kilo, and nothing goes back", has("tomato") == 8 and lie("tomato") == 8, [has("tomato"), lie("tomato")])
	check("the slate counts both", await until(func() -> bool: return s._slates["tomato"][2] == "2b" and s._slates[""][2] == "2", 1.0), [s._slates["tomato"][2], s._slates[""][2]])
	f.grip = true
	await wait(1.25)
	f.grip = false
	await wait(0.5)
	check("hold: one after the other, until none is left", has("tomato") == 16 and lie("tomato") == 0 and s.shelves.tomato._see.multimesh.visible_instance_count == 0, [has("tomato"), lie("tomato")])
	await click()
	await wait(0.6)
	check("an empty shelf gives nothing", has("tomato") == 16 and lie("tomato") == 0 and f.hand().held == null, has("tomato"))
	var t := await buys()
	check("four kilos for four coins", e.coins == 26 and m.has("tomato") and trug().things.size() == 16 and trug().things.all(func(o: Dictionary) -> bool: return o.kind == "tomato"), [e.coins, trug().things])
	print("       it took %.1f s" % t)
	check("the cooks have tomatoes", "tomato" in e.can().foods, e.can().foods)
	check("it is known next time too", "food_tomato" in y().owned, y().owned)
	check("the shelf says it is yours", s._slates["tomato"][2] == "have", s._slates["tomato"][2])


func _pays() -> void:
	await at_counter()
	await wait(0.1)
	var j := f._job as EasyJob
	check("the ring says what a hold does", f.job == "pay" and j != null and j.ring().word == "Buy for 3 coins" and not j.ring().grey and j.ring().part == 0.0, [f.job, j.ring() if j else null])
	f.grip = true
	check("it lies on the tray", await until(func() -> bool: return s.on_tray == {oil = 1}, 1.5), [s.on_tray, f.hand().held])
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
	check("it is paid", await until(func() -> bool: return m.has("oil"), 2.0), [e.coins, s.inside, s.on_tray])
	check("the ring is full", j.part() == 1.0 and j.ring().word == "Buy for 3 coins", j.ring())
	await until(func() -> bool:
		rung.high = maxf(rung.high, absf(s._sway.x))
		rung.over = maxf(rung.over, s._tilt)
		return false, 0.6)
	check("the plank tips over and the bell swings", rung.over > 0.6 and rung.high > 0.15, rung)
	check("nobody has to let go for that", not f.working())
	f.grip = false
	check("coins", e.coins == 47 and s.inside == 0 and s.on_tray.is_empty(), [e.coins, s.inside, s.on_tray])
	check("the keeper heard coins and is content", ear.heard.has("coin") and ear.heard.has("paid"), ear.heard)
	await wait(0.6)
	check("the purse is back on the counter", s.payer == 0 and s._pouch.global_position.distance_to(s._lies.origin) < 0.01, s._pouch.global_position - s._lies.origin)
	check("and says how many are left", s._have[2] == "47", s._have[2])
	check("the hands are free for the next thing", f.hand().held == null and f.other().held == null)


## R puts a kilo back, and only that
func _put_back() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	trug().things.clear()
	var full := lie("lemon")
	await look_at_it("lemon")
	await wait(0.1)
	check("nothing to put back yet", f.puts_back == null and main.hud._backs == "", main.hud._backs)
	await grab("lemon")
	await click()
	await wait(0.75)
	check("ten lemons", has("lemon") == 10 and lie("lemon") == full - 10, [has("lemon"), lie("lemon")])
	check("the button says what it does", main.hud._backs == "Put a kilo back" and main.hud.can_put_away(), main.hud._backs)
	await lays_back("lemon")
	check("R: a kilo lies there again", has("lemon") == 5 and lie("lemon") == full - 5 and s.shelves.lemon.seen() == full - 5, [has("lemon"), lie("lemon"), s.shelves.lemon.seen()])
	await lays_back("lemon")
	check("and again", has("lemon") == 0 and lie("lemon") == full and trug().things.is_empty(), [has("lemon"), lie("lemon")])
	check("then there is nothing more to put back", f.puts_back == null and main.hud._backs == "", main.hud._backs)
	await at_counter()
	await wait(0.2)
	check("and nothing is to be paid", f.job != "pay", f.job)


## without a basket: two hands, two things
func _both_hands() -> void:
	puts_basket_away()
	has_coins(50)
	var it := await grab("oil")
	check("a flask is in the hand", it != null and it.kind == "ware_oil" and lie("oil") == 3, [it, lie("oil")])
	await lays_back("oil")
	check("R: it stands there again", f.hand().held == null and not is_instance_valid(it) and lie("oil") == 4, [f.hand().held, lie("oil")])
	await grab("oil")
	await _pays()
	await grab("honey")
	await grab("lentils")
	var has_ := [k.my_cook().hands[0].held, k.my_cook().hands[1].held].map(func(i: Item) -> String: return i.kind if i else "")
	has_.sort()
	check("one in each hand, a bag of lentils too", has_ == ["ware_honey", "ware_lentils"], has_)
	await look_at_it("turmeric")
	await wait(0.1)
	check("a grey ring says what to do", f.job == "full" and (f._job as EasyJob).ring().word == "Take a basket first" and (f._job as EasyJob).ring().grey, f.job)
	await click()
	await wait(0.5)
	check("the third one stays where it is", lie("turmeric") == 4 and s.carries(c).size() == 2, s.carries(c))
	var t := await buys()
	check("one hold buys both", m.has("honey") and m.has("lentils") and e.coins == 41 and c.hands[0].held == null and c.hands[1].held == null, [e.coins, s.on_tray, c.hands[0].held, c.hands[1].held])
	print("       it took %.1f s" % t)


func trug() -> Trug:
	return k.get_node("Gather").trug_of(k.me())


## what is in the basket -> how many
func in_it() -> Dictionary:
	var n := {}
	for o: Dictionary in trug().things if trug() else []:
		n[o.kind] = n.get(o.kind, 0) + 1
	return n


## somewhere outside
func puts_basket_away() -> void:
	if trug():
		k.get_node("Gather").act("lay", [trug().id, Transform3D(Basis(), Vector3(AT.x + 6.0, Clearing.high(AT + Vector2(6, 8)), AT.y + 8.0)), false])


func wear() -> void:
	if trug() == null:
		k.get_node("Gather").act("wear", [39510])
		await wait(0.5)


func _basket() -> void:
	await wear()
	trug().things.clear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.3)
	for id: String in ["spinach", "cucumber", "black_pepper", "chili"]:
		await grab(id)
	await wait(0.4)
	check("everything goes into the basket", s.carries(c) == {spinach = 3, cucumber = 4, black_pepper = 1, chili = 6} and trug().things.size() == 14, s.carries(c))
	check("the hand is free again", f.hand().held == null, f.hand().held)
	var t := trug()
	has_coins(40)
	var secs := await buys()
	check("one hold pays it all", e.coins == 35 and m.has("spinach") and m.has("chili") and m.has("black_pepper") and m.has("cucumber"), [e.coins, y().owned])
	check("in less than five seconds", secs < 5.0, secs)
	print("       it took %.1f s" % secs)
	check("the basket is back on the arm", await until(func() -> bool: return t.worn == k.me(), 1.0), t.worn)
	check("the keeper keeps the bowl, the vegetables stay in there", t.things.size() == 13 and t.things.all(func(o: Dictionary) -> bool: return o.kind in ["spinach", "cucumber", "chili"]), t.things)
	await stand(AT.x, AT.y + 8.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.8)
	check("nothing of it is taken away outside", t.things.size() == 13, t.things.size())
	check("nobody asks for what only lies in the shop", "cucumber" in e.can().foods and "pumpkin" not in e.can().foods, e.can().foods)


## as much as goes in, and then the ring is grey
func _full_basket() -> void:
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	trug().things.clear()
	for i in 30:
		if not trug().holds("ware_potato", 4):
			break
		k.get_node("Gather")._throw("ware_pumpkin", trug().global_transform, trug())
		await wait(0.1)
	await wait(0.6)
	await look_at_it("potato")
	await wait(0.1)
	check("a full basket says so", f.job == "full" and (f._job as EasyJob).ring().word == "No more room", [f.job, trug().things.size()])
	trug().things.clear()



## honey stands in two places, and beside the second one there is a row that is only painted: one can take it wherever one sees it
func _in_two_places() -> void:
	await wear()
	trug().things.clear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.3)
	check("it stands in either place", lie("honey") == 3 and lie("honey_2") == 4 and s.foods().count("honey") == 1 and "honey_2" not in s.foods(), [lie("honey"), lie("honey_2")])
	var row: Vector3 = (r.find_child("also_honey_1", true, false) as Node3D).global_position
	for w: Array in [["the pots", s.wares.honey_2.origin], ["their slate", (r.find_child("price_honey_2", true, false) as Node3D).global_position], ["the painted ones beside them", row + Vector3(0.1, 0.03, 0)]]:
		await at(w[1], 1.0, 1.5)
		await wait(0.1)
		check("a look at %s means the honey there" % w[0], f.job == "take" and f._job.get("_id") == "honey" and f._job.get("_at") == "honey_2", [f.job, f._job.get("_id") if f._job else "", f._job.get("_at") if f._job else ""])
	await at(row + Vector3(0.5, 0.0, 0), 1.0, 1.5)
	await wait(0.1)
	check("beside them it doesn't", f.job != "take", f.job)
	await at(row, 1.0, 1.5)
	await click()
	await wait(0.9)
	check("a press takes one that stands there", lie("honey_2") == 3 and lie("honey") == 3 and in_it() == {bag_honey = 1}, [lie("honey"), lie("honey_2"), trug().things])
	trug().things.clear()


## the last kilo is sold: the heap is empty until somebody fills it
func _all_gone() -> void:
	await wear()
	trug().things.clear()
	has_coins(20)
	await look_at_it("garlic")
	f.grip = true
	await wait(2.3)
	f.grip = false
	await wait(0.5)
	check("all twenty are in the basket", has("garlic") == 20 and lie("garlic") == 0, [has("garlic"), lie("garlic")])
	await buys()
	check("paid, and gone from the shelf", e.coins == 16 and lie("garlic") == 0 and trug().things.size() == 20, [e.coins, lie("garlic"), trug().things.size()])
	await wait(2.0)
	check("nothing comes back by itself", lie("garlic") == 0 and s.shelves.garlic._see.multimesh.visible_instance_count == 0)
	m.all(m.fills, ["grocery", {garlic = 20, tomato = 16}])
	check("until it is filled", lie("garlic") == 20 and lie("tomato") == 16 and s.shelves.garlic._see.multimesh.visible_instance_count == 20, [lie("garlic"), lie("tomato")])


## a kilo of all that is left in this shop, in one round
func _one_round() -> void:
	has_coins(200)
	await wear()
	trug().things.clear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.3)
	var had := e.coins
	var cost := 0
	var list := s.foods().filter(func(id: String) -> bool: return not m.has(id) and id not in ["lemon", "parsley", "pumpkin"])
	for id: String in list:
		if not trug().holds("ware_" + id, Worth.pieces(id)):
			print("       no room any more for ", id)
			continue
		cost += Worth.cost(id, Worth.pieces(id))
		await grab(id)
	list = s.carries(c).keys()
	check("a lot fits into one basket", list.size() >= 5 and f.hand().held == null, [list, s.carries(c), f.hand().held])
	var secs := await buys(8.0)
	check("%d kinds for %d coins in one hold" % [list.size(), cost], e.coins == had - cost and list.all(func(id: String) -> bool: return m.has(id)), [had, e.coins, list.filter(func(id: String) -> bool: return not m.has(id))])
	check("not longer than five seconds", secs < 5.0, secs)
	print("       it took %.1f s" % secs)
	trug().things.clear()


## a short press lays it down, the next one pays. And what lies there can be taken off again
func _press_by_press() -> void:
	await wear()
	puts_basket_away()
	has_coins(300)
	await opens("gear")
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	var it := await grab("bowls")
	check("a tag in the hand", it != null and it.kind == "ware_bowls", it)
	await lays_down()
	check("a short press only lays it down", s.on_tray == {bowls = 1} and s.inside == 0 and e.coins == 300 and f.hand().held == null, [s.on_tray, s.inside, e.coins])
	await wait(1.0)
	check("it stays lying there", s.over_tray(it.global_position) and it.linear_velocity.length() < 0.05, it.linear_velocity)
	await stand(s.before().x, s.before().y, it.global_position)
	await wait(0.1)
	check("the ring is half full", f.job == "pay" and absf((f._job as EasyJob).part() - 0.5) < 0.01, f.job)
	await click()
	await wait(0.7)
	check("a short press on it takes it back", f.hand().held == it and s.on_tray.is_empty(), [f.hand().held, s.on_tray])
	await lays_down()
	await at_counter()
	await stand(s.before().x, s.before().y, s.bowl_at())
	await wait(0.1)
	await click()
	check("a short press beside it pays", await until(func() -> bool: return m.has("bowls"), 4.0) and e.coins == 292, [e.coins, s.on_tray])
	await wait(0.8)
	await grab("bowls_2")
	await at_counter()
	f.grip = true
	await until(func() -> bool: return s.on_tray == {bowls_2 = 1}, 2.0)
	f.grip = false
	await wait(1.0)
	check("let go on the way: it stays as far as it is", s.on_tray == {bowls_2 = 1} and not m.has("bowls_2") and s.payer == 0 and e.coins + s.inside == 292, [s.on_tray, s.payer, e.coins])
	await buys()
	check("hold again, and it goes on", m.has("bowls_2") and e.coins == 272, e.coins)


## the place where it lay is empty, and its tag is gone
func _tag_gone(id: String) -> bool:
	return lie(id) == 0 and s._slates[id][2] == "have"


func _not_enough() -> void:
	has_coins(5)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	check("what is bought hangs there no more", _tag_gone("bowls") and _tag_gone("bowls_2"), [lie("bowls"), s._slates.bowls[2]])
	var it := await grab("tea")
	check("the tag of the tea kettle is in the hand", f.hand().held == it and it != null, f.hand().held)
	await at_counter()
	await wait(0.1)
	var j := f._job as EasyJob
	check("the ring is grey and says how many are missing", j != null and j.ring().grey and j.ring().word == "15 coins short", j.ring() if j else null)
	await buys()
	check("the empty purse is shaken over the bowl, and the keeper says so", ear.heard.has("short"), ear.heard)
	check("nothing is paid, and it is still in the hand", s.inside == 0 and e.coins == 5 and f.hand().held == it and not m.has("tea"), [s.inside, e.coins, f.hand().held])
	check("the purse is back", s.payer == 0)
	await lays_back("tea")
	check("back onto its place with it", f.hand().held == null and lie("tea") == 1, [f.hand().held, lie("tea")])
	it = await grab("tea")
	await lays_down()
	check("one can't even lay it down", f.hand().held == it, [f.hand().held, s.on_tray])
	await lays_back("tea")


## the baskets by the door
func _borrowed() -> void:
	if trug():
		k.get_node("Gather").act("lay", [trug().id, Transform3D(Basis(), Vector3(AT.x + 6.0, Clearing.high(AT + Vector2(6, 9)), AT.y + 9.0)), false])
	for old: Trug in m.lent():                               # one from the shops before
		k.vanish(old)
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
	await opens("butcher")
	await wear()
	trug().things.clear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	var id := "bone"
	await grab(id)
	check("a kilo of bones", has(id) == 3, s.carries(c))
	var j := e.purse.jar
	j.global_position = Vector3(AT.x, 1.2, AT.y)
	k.grab(f.other(), j, j.global_transform.affine_inverse() * f._comes_to(f.other(), j)[0])
	await buys()
	check("the clay jar pays too", m.has(id) and e.coins == 20 - Worth.cost(id, 3), [e.coins, m.has(id), s.on_tray])
	check("and the jar is still in the hand", c.hands.any(func(h: Hand) -> bool: return h.held == j))
	for h in c.hands:
		if h.held:
			k.release(h)
	k.go_home(j)
	await wait(0.3)


func _nobody_steals() -> void:
	await wait(1.0)
	puts_basket_away()
	await wait(0.4)
	var full := lie("lamb")
	var it := await grab("lamb")
	check("lamb is in the hand", f.hand().held == it and it != null and lie("lamb") == full - 1, [it, lie("lamb")])
	var id := it.id
	await stand(AT.x, AT.y + 3.0, Vector3(AT.x, 1.0, AT.y + 9.0))
	await wait(0.4)
	check("at the door it is still there", f.hand().held == it)
	await stand(AT.x, AT.y + 7.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.8)
	check("outside it is gone, without a word, and lies there again", f.hand().held == null and k.thing(id) == null and ear.heard.has("back") and lie("lamb") == full, [f.hand().held, ear.heard, lie("lamb")])
	await wear()
	trug().things.clear()
	k.get_node("Gather")._throw("chanterelle", trug().global_transform, trug())
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	await grab("tail_fat")
	await grab("chicken")
	await wait(0.4)
	check("tail fat and chicken are in the basket", s.carries(c) == {tail_fat = 2, chicken = 2} and lie("tail_fat") == 6, [s.carries(c), lie("tail_fat")])
	await stand(AT.x, AT.y + 7.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.8)
	check("out of the basket too, and the rest stays in there", trug().things.map(func(o: Dictionary) -> String: return o.kind) == ["chanterelle"] and lie("tail_fat") == 8 and lie("chicken") == 8, [trug().things, lie("tail_fat")])
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	puts_basket_away()
	await wait(0.4)
	it = await grab("lamb")
	k.release(f.hand())
	check("dropped on the floor it stays for a while, and then lies there again", lie("lamb") == full - 1 and await until(func() -> bool: return not is_instance_valid(it) and lie("lamb") == full, Stall.DROPPED + 3.0), [it, lie("lamb")])


func _friend_later() -> void:
	has_coins(50)
	await wear()
	trug().things.clear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	await grab("tail_fat")
	await wait(0.4)
	await lays_down()
	s.will_have(k.get_node("Trader").today.get("free", {}).get("butcher", {}))      # the box that the farmer left: this shop was opened after the morning
	var was := [s.on_tray.duplicate(), s.pack()[0].duplicate()]
	var t := s.basket()
	check("the basket stands on the tray", t != null and s.on_tray == {tail_fat = 2}, [t, s.on_tray])
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.5)
	check("a friend who comes now sees the same", s.on_tray == was[0] and s.pack()[0] == was[1] and lie("tail_fat") == 6, [s.on_tray, was[0], lie("tail_fat"), s.pack()[0], was[1]])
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
	check("a tag for each station", s.shelves.size() == 7 and s.shelves.keys().all(func(id: String) -> bool: return lie(id) == (0 if m.has(id) else 1)), s.pack())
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
	await until(func() -> bool: return lie("cut_hen") == 1, 3.0)
	check("on the first day it is a hen", s._cut == "cut_hen" and m.cut() == "cut_hen" and lie("cut_hen") == 1, [s._cut, s.shelves.keys()])
	var seen := []
	for d in range(1, 9):
		day.set_to(12.0, d)
		var id_ := Worth.cut_of(d)
		await until(func() -> bool: return lie(id_) == 1, 3.0)
		seen.append(id_.trim_prefix("cut_") if lie(id_) else "")
		var b: AABB = s.shelves[id_].pile[0] * Gather.model("ware_" + id_).mesh.get_aabb()
		var lies := s._best.origin
		check("day %d: %s lies on its place" % [d, seen[-1]], absf(b.position.y - lies.y) < 0.004 and Vector2(b.get_center().x - lies.x, b.get_center().z - lies.z).length() < 0.02, [b, lies])
		print("       %s: %.2f x %.2f x %.2f m, %.1f kg for %d" % [seen[-1], b.size.x, b.size.y, b.size.z, Cards.all[id_].mass, Worth.ware(id_).price])
		check("  and only that one", s.shelves.keys().filter(func(o: String) -> bool: return o.begins_with("cut_")).size() == 1)
	check("seven days, then again", seen.slice(0, 7).all(func(n: String) -> bool: return seen.count(n) == (2 if n == "hen" else 1)) and seen[7] == seen[0], seen)
	day.set_to(12.0, 5)
	await until(func() -> bool: return lie("cut_lamb_leg") == 1, 3.0)
	has_coins(50)
	puts_basket_away()
	await wait(0.4)
	var it := await grab("cut_lamb_leg")
	check("a leg of lamb in the hand", f.hand().held == it and it.kind == "ware_cut_lamb_leg", f.hand().held)
	var price := int(Worth.ware("cut_lamb_leg").price)
	check("the slate says what it costs, and shows a basket: you have it with you", s._slates.cut[2] == "%db" % price, s._slates.cut[2])
	await wait(1.5)
	check("there is only one of it", k.items.filter(func(o: Item) -> bool: return o.kind == it.kind).size() == 1 and lie("cut_lamb_leg") == 0)
	await lays_down()
	check("it is weighed", s.on_tray == {cut_lamb_leg = 1} and s.sum() == price, s.on_tray)
	var lay := it.global_position
	await wait(3.0)
	check("round as it is, it stays there", it.global_position.distance_to(lay) < 0.05 and s.on_tray == {cut_lamb_leg = 1}, it.global_position - lay)
	m.pay(s, price)
	await until(func() -> bool: return s.on_tray.is_empty(), 5.0)
	await wait(0.3)
	var mine := k.items.filter(func(o: Item) -> bool: return o.kind == "cut_lamb_leg")
	check("paid: now it is food, on the same place", mine.size() == 1 and mine[0] is Limb and s.over_tray(mine[0].global_position) and e.coins == 50 - price, [mine, e.coins])
	check("the best place is empty for today, and so is its slate", m.cut() == "" and s._slates.cut[2] == "", s._slates.cut[2])
	await wait(1.6)
	check("nobody puts another one there", lie("cut_lamb_leg") == 0 and s.on_tray.is_empty(), s.on_tray)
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
	await until(func() -> bool: return lie("cut_hen") == 1, 4.0)
	await wait(0.4)
	await grab("cut_hen")
	check("a whole hen goes into the basket", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["ware_cut_hen"], [t.things, f.hand().held])
	await buys()
	check("paid, it is a hen for the pot", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["cut_hen"] and e.coins == 40 - int(Worth.ware("cut_hen").price), [t.things, e.coins])
	await wait(0.4)
	check("and on your arm", t.worn == k.me())
	await stand(AT.x, AT.y + 6.0, Vector3(AT.x, 1.0, AT.y + 9.0))
	await wait(1.0)
	check("nobody takes it back on the way", t.things.size() == 1, t.things)
	check("the save knows both pieces", m.keep().sold == 8 and m.keep().cuts in [["cut_lamb_leg", "cut_hen"], ["cut_hen", "cut_lamb_leg"]], m.keep())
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
	check("seven of twenty are in the bowl", s.inside == 7 and e.coins == 23, [s.inside, e.coins])
	check("the save counts them as yours", e.to_keep().coins == 30, e.to_keep().coins)
	e.save()
	await start_again()
	check("and so it goes on", e.coins + m.inside() == 30, [e.coins, m.inside()])
	check("what was bought is still there", m.has("garlic") and m.has("mortar") and m.has("oil"), y().owned)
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
	check("then nothing lies about", left.is_empty(), left.map(func(it: Item) -> String: return it.kind))
	check("coins in the bowl are back in the purse", s.inside == 0, s.inside)


## Where food runs out, what one carries home is all one has
func _on_a_journey() -> void:
	puts_basket_away()
	main.to_front()
	await wait(0.2)
	Saved.start_new(false, true)
	await start_again()
	g.crowd.on = false
	(k.get_node("Day") as Day).set_to(10.0, 1)
	await opens("grocery")
	await wear()
	trug().things.clear()
	has_coins(40)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(0.5)
	var st := Stock.at(k)
	check("nothing is for nothing here", s._slates["onion"][2] == "1" and s._slates["tomato"][2] == "1", [s._slates["onion"][2], s._slates["tomato"][2]])
	await look_at_it("onion")
	await wait(0.5)
	check("one sees what the cart still has", main.hud._word == "A kilo of onions" and main.hud._more == "%d at the cart" % int(st.has("onion")), [main.hud._word, main.hud._more])
	await look_at_it("tomato")
	await wait(0.5)
	check("and what it hasn't", main.hud._more == "None at the cart", main.hud._more)
	for id: String in ["onion", "tomato", "tomato", "lentils", "oil", "black_pepper"]:
		await grab(id)
	await buys()
	check("a bag of lentils, oil and pepper come along too", in_it() == {onion = 3, tomato = 8, bag_lentils = 1, bag_oil = 1, bag_black_pepper = 1} and e.coins == 30, [trug().things.map(func(o: Dictionary) -> String: return o.kind), e.coins])
	check("there is a crate for the tomatoes now, and nothing in it", m.has("tomato") and st.has("tomato") == 0.0, st.has("tomato"))
	check("and nobody asks for tomatoes before they are in it", "tomato" not in e.can().foods, e.can().foods)
	puts_basket_away()
	await grab("honey")
	await buys()
	check("without a basket the pot is in the hand again", c.hands.any(func(h: Hand) -> bool: return h.held != null and h.held.kind == "bag_honey") and e.coins == 26, [c.hands[0].held, c.hands[1].held, e.coins])
	check("its slate says the same as before", s._slates["tomato"][2] == "1", s._slates["tomato"][2])


## what somebody forgot is brought to the cart
func _carried_home() -> void:
	var st := Stock.at(k)
	for h in c.hands:
		if h.held:
			k.release(h)
	await wear()
	await stand(0.0, -1.3, Vector3(0, 1, 0))
	check("the honey is in its pot after a while", await until(func() -> bool: return st.has("honey") > 600.0, Stall.LEAVES + 6.0), st.has("honey"))


