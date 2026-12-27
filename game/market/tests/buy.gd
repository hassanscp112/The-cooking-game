extends "res://evening/tests/save.gd"
## Buying in the village by hand, in a shop made of boards (stand_in.gd):
##   godot --headless --fixed-fps 60 res://market/tests/buy.tscn

const AT := Vector2(0, -20)

var m: Market
var s: Stall
var r: StandInShop
var ear := StandInShop.Listens.new()


func tests() -> Array[Callable]:
	super()
	m = k.get_node("Market")
	return [_every_ware, _full_shelves, _by_hand, _basket, _not_enough, _with_the_jar, _nobody_steals, _friend_later, _a_station, _sets_it_up, _nobody_at_the_cart, _saved, _hours, _everybody_gone]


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
	check("what is bought and what is given is not the same yet", y().next_one() == "sack_1", y().next_one())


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
