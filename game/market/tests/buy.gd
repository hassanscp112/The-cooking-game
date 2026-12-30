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
	return [_every_ware, _full_shelves, _by_hand, _basket, _not_enough, _with_the_jar, _nobody_steals, _friend_later, _a_station, _sets_it_up, _todays_cut, _cut_in_the_basket, _every_cut_lies_still, _in_a_pot, _nobody_at_the_cart, _saved, _hours, _everybody_gone]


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


func onto_tray() -> void:
	await at(s.table.spot_on() + Vector3.UP * 0.01, 0.1, 0.05)
	await click()
	await wait(0.9)


func press_purse() -> void:
	await at(s._pouch.global_position + Vector3.UP * 0.05, 0.1, 0.05)


func _every_ware() -> void:
	Saved.start_new(false)
	main.to_front()
	await wait(0.2)
	await start_again()
	g.crowd.on = false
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
	check("travelers bring none of it", y().next_one() == "cushions", y().next_one())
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
	check("one of everything lies on the shelf", s.stock.size() == s.wares.size() and s.wares.size() == 18, [s.stock.size(), s.wares.size()])
	var off := []
	for id: String in s.stock:
		var it := on_shelf(id)
		if it == null or it.global_position.distance_to(s.wares[id].origin) > 0.01:
			off.append(id)
	check("right where it belongs", off.is_empty(), off)
	check("the keeper saw somebody come in", ear.heard.has("came_in"), ear.heard)
	check("the purse lies on the counter", s._pouch.visible and s._pouch.collision_layer == 1)
	check("what is there from the start costs nothing", not Worth.WARES.has("carrot") and m.has("garlic") == false)


func _by_hand() -> void:
	has_coins(30)
	var it := await grab("garlic")
	check("garlic is in the hand", f.hand().held == it, f.hand().held)
	await wait(1.2)
	check("and the next one lies on the shelf", on_shelf("garlic") != null and on_shelf("garlic") != it and on_shelf("garlic").shelved)
	await onto_tray()
	check("it lies on the tray", f.hand().held == null and s.over_tray(it.global_position), [f.hand().held, it.global_position - s.table.spot_on()])
	check("and is weighed", s.on_tray == ["garlic"] and s.left() == 2 and ear.heard.has("weighs"), [s.on_tray, s.left(), ear.heard])
	check("the slate says it", s._slates[""][2] == "2", s._slates[""][2])
	check("the tray went down", s._tilt < -0.7, s._tilt)
	await wait(1.0)
	check("it stays lying there", s.over_tray(it.global_position) and it.linear_velocity.length() < 0.05, it.linear_velocity)
	await _pays()                                            # right away: between two tests everything goes home
	await _again_for_nothing()


func _pays() -> void:
	await press_purse()
	check("the hand knows what to do", f.job == "pay", f.job)
	await click()
	await wait(0.42)
	check("the purse is over the bowl", s.payer == k.me() and s._pouch.global_position.distance_to(s.bowl_at()) < 0.35, s._pouch.global_position - s.bowl_at())
	check("the hand has it by the neck", f.hand().shown.origin.distance_to(s.neck()[0]) < 0.12, f.hand().shown.origin.distance_to(s.neck()[0]))
	await wait(1.6)
	check("it is paid", e.coins == 28 and s.inside == 0 and s.on_tray.is_empty(), [e.coins, s.inside, s.on_tray])
	check("the cooks have garlic", m.has("garlic") and "garlic" in e.can().foods, e.can().foods)
	check("it is known next time too", "food_garlic" in y().owned, y().owned)
	check("the keeper heard coins and is content", ear.heard.has("coin") and ear.heard.has("paid"), ear.heard)
	check("the shelf says it is yours", s._slates["garlic"][2] == "have", s._slates["garlic"][2])
	await wait(0.6)
	check("the purse is back on the counter", s.payer == 0 and s._pouch.global_position.distance_to(s._lies.origin) < 0.01, s._pouch.global_position - s._lies.origin)
	check("and says how many are left", s._have[2] == "28", s._have[2])


func _again_for_nothing() -> void:
	var it: Item = k.items.filter(func(i: Item) -> bool: return i.kind == "garlic" and s.over_tray(i.global_position))[0]
	await at(it.global_position, 0.1, 0.05)
	await click()
	await wait(0.6)
	check("one takes what was paid", f.hand().held == it, f.hand().held)
	await stand(AT.x, AT.y + 8.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("and carries it home", f.hand().held == it and k.thing(it.id) == it)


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
	check("they hop into the basket", kinds == ["cucumber", "tomato", "ware_black_pepper", "ware_oil"], kinds)
	var t := trug()
	await onto_tray()
	check("the basket stands on the tray", t.worn == 0 and s.basket() == t and t.things.size() == 4, [t.worn, t.global_position - s.table.spot_on()])
	check("all that is in it is weighed", s.on_tray.size() == 4 and s.sum() == 17, [s.on_tray, s.sum()])
	await _all_at_once()


func _all_at_once() -> void:
	var t := s.basket()
	has_coins(40)
	await press_purse()
	await click()
	await wait(2.6)
	check("one press pays it all", e.coins == 23 and m.has("tomato") and m.has("oil") and m.has("black_pepper") and m.has("cucumber"), [e.coins, y().owned])
	check("the keeper keeps the jars, the vegetables stay in the basket", t.things.map(func(o: Dictionary) -> String: return o.kind) in [["tomato", "cucumber"], ["cucumber", "tomato"]], t.things)
	await at(t.global_position + Vector3.UP * 0.33, 0.1, 0.05)
	await click()
	await wait(0.8)
	check("and it goes back to your side", t.worn == k.me(), t.worn)
	await stand(AT.x, AT.y + 8.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("nothing of it is taken away outside", t.things.size() == 2, t.things.size())
	k.get_node("Gather").act("lay", [t.id, Transform3D(Basis(), Vector3(AT.x + 4.0, Clearing.high(AT + Vector2(4, 8)), AT.y + 8.0)), false])
	check("nobody asks for what only lies in the shop", "tomato" in e.can().foods and "honey" not in e.can().foods and "pumpkin" not in e.can().foods, e.can().foods)


func _not_enough() -> void:
	has_coins(5)
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	var it := await grab("honey")
	check("a whole pot of honey is in the hands", f.hand().held == it, f.hand().held)
	await onto_tray()
	check("twelve coins", s.left() == 12, [s.left(), s.on_tray, it.global_position - s.table.spot_on()])
	await press_purse()
	await click()
	await wait(2.4)
	check("all five are in the bowl, and it isn't bought", s.inside == 5 and e.coins == 0 and not m.has("honey"), [s.inside, e.coins])
	check("seven are missing", s._slates[""][2] == "7", s._slates[""][2])
	await press_purse()
	await click()
	await wait(1.0)
	check("the empty purse is shaken over the bowl, and the keeper says so", ear.heard.has("short"), ear.heard)
	await wait(1.5)
	await at(it.global_position + Vector3.UP * 0.05, 0.1, 0.05)
	await click()
	await wait(0.8)
	check("take it off the tray, and the coins are yours again", f.hand().held == it and e.coins == 5 and s.inside == 0, [f.hand().held, e.coins, s.inside])


func _with_the_jar() -> void:
	k.release(f.hand()) if f.hand().held else null
	has_coins(20)
	var it := await grab("lemon")
	await onto_tray()
	var j := e.purse.jar
	j.global_position = Vector3(AT.x, 1.2, AT.y)
	k.grab(f.hand(), j, j.grips()[0] if j.has_method("grips") else f.hand().grip)
	await at(s.bowl_at(), 0.1, 0.05)
	await wait(0.4)
	check("the clay jar pays too", f.job == "pay" and f.hand().held == j, [f.job, f.hand().held])
	await click()
	await wait(2.2)
	check("the lemon is bought", m.has("lemon") and e.coins == 16, [e.coins, m.has("lemon")])
	check("and the jar is still in the hand", f.hand().held == j)
	k.release(f.hand())
	k.go_home(j)
	await wait(0.3)
	if is_instance_valid(it):
		k.vanish(it)


func _nobody_steals() -> void:
	await wait(1.0)
	var it := await grab("spinach")
	check("spinach is in the hand", f.hand().held == it)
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
	await grab("parsley")
	await wait(0.4)
	check("parsley is in the basket", trug().things.any(func(o: Dictionary) -> bool: return o.kind == "parsley"), trug().things)
	await stand(AT.x, AT.y + 7.0, Vector3(AT.x, 1.0, AT.y + 12.0))
	await wait(0.5)
	check("out of the basket too, and the rest stays in there", not trug().things.any(func(o: Dictionary) -> bool: return o.kind == "parsley") and trug().things.size() == 1, trug().things.map(func(o: Dictionary) -> String: return o.kind))


func _friend_later() -> void:
	has_coins(50)
	await wear()
	await at(Vector3(AT.x, 1.0, AT.y - 1.0))
	await wait(1.4)
	await grab("parsley")
	await wait(0.4)
	await onto_tray()
	var was := [s.on_tray.duplicate(), s.stock.duplicate()]
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.5)
	check("a friend who comes now sees the same", s.on_tray == was[0] and s.stock == was[1] and s.on_tray == ["parsley"], [s.on_tray, was[0]])
	var loose := s.stock.values().filter(func(id: int) -> bool: return k.thing(id) == null or not k.thing(id).shelved)
	check("and full shelves", loose.is_empty(), loose)
	var t := s.basket()
	check("the basket still stands there", t != null)
	if t:
		await at(t.global_position + Vector3.UP * 0.33, 0.1, 0.05)
		await click()
		await wait(0.8)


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
	await onto_tray()
	check("forty coins", s.left() == 40, [s.left(), it.global_position - s.table.spot_on()])
	await press_purse()
	await click()
	await wait(2.6)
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
	check("the slate says 20", s._slates.cut[2] == "20", s._slates.cut[2])
	await wait(1.5)
	check("there is only one of it", k.items.filter(func(o: Item) -> bool: return o.kind == it.kind).size() == 1)
	await onto_tray()
	check("it is weighed", s.on_tray == ["cut_lamb_leg"] and s.sum() == 20, s.on_tray)
	var lay := it.global_position
	await wait(3.0)
	check("round as it is, it stays there", it.global_position.distance_to(lay) < 0.05 and s.on_tray == ["cut_lamb_leg"], it.global_position - lay)
	await press_purse()
	await click()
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
	check("a whole hen hops into the basket", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["ware_cut_hen"], [t.things, f.hand().held])
	await onto_tray()
	await until(func() -> bool: return s.on_tray == ["cut_hen"], 3.0)
	check("the basket on the balance", s.on_tray == ["cut_hen"], s.on_tray)
	m.pay(s, 10)
	await until(func() -> bool: return s.on_tray.is_empty(), 3.0)
	check("paid, it is a hen for the pot", t.things.map(func(d: Dictionary) -> String: return d.kind) == ["cut_hen"] and e.coins == 30, [t.things, e.coins])
	await at(t.global_position + Vector3.UP * 0.33, 0.1, 0.05)
	await click()
	await wait(0.8)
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
	await onto_tray()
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
