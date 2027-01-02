extends "res://evening/tests/save.gd"
## A new cart begins with very little, and everything else comes one by one (evening/kits.gd). In five parts that can run side by side:
##   PART=endless godot --headless --fixed-fps 60 res://evening/tests/small_start.tscn      or journey, stations, saves, moved

var ENDLESS := [0, 5, 11]                                    # board, ladle, knife and three bowls
const FULL := ["cutting", "stoves"]
var y: Gifts


func tests() -> Array[Callable]:
	super()
	y = e.gifts
	ENDLESS += k.of("bowl").map(func(it: Item) -> int: return it.id).filter(func(i: int) -> bool: return i > 7 and i < 100)
	var part := OS.get_environment("PART")
	if part == "journey":
		return [_journey_first, _journey_steps, _journey_goes_on, _clean_up]
	if part == "moved":
		return [_table_moved_before, _table_moved_between, _in_its_place, _in_its_place_again, _in_its_place_on_the_road, _clean_up]
	if part == "stations":
		return [_stations_on_the_road, _stations_go_on, _clean_up]
	if part == "saves":
		return [_older_save, _older_journey, _both_carts, _kitchen_before_kits, _full, _clean_up]
	return [_first_morning, _wishes, _friends_knife, _steps, _all_there, _clean_up]


## the table without the food that lies on it in tests
func _early() -> void:
	main.world.child_entered_tree.connect(func(_n: Node) -> void: Kitchen.loose = false)


func _begin(all: bool, journey := false) -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(all, journey)
	await start_again()
	g.crowd.on = false
	g.next_kids = []


func _spots() -> Array:
	return k.tables.map(func(t: Table) -> String: return t.spot).filter(func(s: String) -> bool: return s != "" and not s.begins_with("shop"))


## what the table is laid with, and what stands about to work with: number -> kind. Not the trades of the shops, nor what the pantry keeps
func _lying() -> Dictionary:
	var out := {}
	for it in k.items:
		if it.global_position.y < -10.0:                     # baskets that come with the kitchen cart wait out of sight
			continue
		if (it.id < 100 or it.id >= 6000 and it.id < 6020) and not it is Food or it.id >= 6900 and it.id < 6910 or it.id in [39500, 39501, 39502, 39503, 39510, 39511, 39512, 39513, 39514, 39515, 39520, 39600, 39860, 39861, Tripod.POT, Liquids.BUCKET, CampTripod.BIG, CampTripod.LADLE]:
			out[it.id] = it.kind
	return out


func _pieces() -> Array:
	var on: OnCart = (k.get_node("Moves") as Moves).cart
	return ["pot", "pot_2", "rest", "rest_2", "tray"].filter(on.here)


func _hot(at: String) -> bool:
	var was: Transform3D = k.thing(ENDLESS[3]).global_transform
	k.thing(ENDLESS[3]).global_position = Places.on_counter(at, Embers.TALL + 0.002).origin
	var warm: float = l.embers.under(k.thing(ENDLESS[3]))
	k.thing(ENDLESS[3]).global_transform = was
	return warm > 0.5


func _first_morning() -> void:
	await _begin(false)
	await wait(0.5)
	var had := _lying()
	check("board, knife, ladle and three bowls", had.keys().filter(func(i: int) -> bool: return i < 6910).all(func(i: int) -> bool: return i in ENDLESS) and ENDLESS.all(func(i: int) -> bool: return had.has(i)), had)
	check("one basket, the axe, the rake, the jar, the pot over the fire and its bucket, and the travelers' pot with its ladle", had.keys().filter(func(i: int) -> bool: return i > 6910).size() == 8 and had.has(39510), had)
	check("neither the knives' table nor the stoves, and no stand for a tray", _spots() == ["end_right"], _spots())
	check("no coals on the cart, and nothing gets warm there", _pieces() == ["rest", "tray"] and not _hot("pot") and not _hot("pot_2"), _pieces())
	var foods: Array = e.can().foods
	check("carrots, onions and salt", foods.size() == 4 and foods.all(func(s: String) -> bool: return s in ["carrot", "onion", "salt", "spoon"]), foods)
	var pot: Item = k.of("cauldron")[0]
	check("nothing in the pot yet", l.brews[pot.id].everything().is_empty(), l.brews[pot.id].everything())
	check("but soup for everybody in the one over the travelers' fire", l.brews[CampTripod.BIG].parts.has("broth") and l.brews[CampTripod.BIG].heat > 80.0, l.brews[CampTripod.BIG].everything())
	check("no whole chickpeas either", k.of("chickpea_sack").is_empty() and not "chickpeas" in foods)
	check("and nothing of it falls or floats", ENDLESS.all(func(i: int) -> bool: return i == 5 or k.thing(i).global_position.y > 0.9), had)


## everything anybody may say on the first days can be done with what is there
func _wishes() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var can := e.can()
	var said := {}
	for day: int in [1, 2, 5, 9]:
		can.day = day
		for who: String in ["wanderer", "lantern", "sleeper", "door", "nest"] + Kids.KINDS:
			for i in 120:
				can.recent = []
				var w := Wishes.pick(who, can, r)
				said[w.say if w.get("say", "") else w.get("draws", "")] = w.want
	var no := []
	for s: String in said:
		var w: Dictionary = said[s]
		var foods: Array = w.get("has", [])
		if w.get("least", 0) > 2 or foods.any(func(x: String) -> bool: return not x in ["carrot", "onion", "root"]) or w.has("what") and not "soup" in w.what \
				or w.has("colour") and not w.colour.any(func(x: String) -> bool: return x in ["orange", "yellow"]) or ["sour", "spicy", "sweet", "smoky", "fragrant", "any"].any(func(x: String) -> bool: return w.has(x)):
			no.append([s, w])
	check("nobody asks for what two vegetables can't be", no.is_empty(), no)
	check("and still they say many things", said.size() > 25, said.size())
	print("       %d different wishes on the first days: %s" % [said.size(), " / ".join(said.keys().slice(0, 40))])


func _friends_knife() -> void:
	var was := k.of("knife").size()
	k.add_cook(77, 1, "Friend")
	await wait(0.2)
	check("a friend who comes has a knife of their own", was == 1 and k.of("knife").size() == 2 and k.of("knife").all(func(i: Item) -> bool: return i.shelved and i.global_position.distance_to(Places.on_counter("rest").origin) < 0.3), [was, k.of("knife").map(func(i: Item) -> Vector3: return i.global_position)])
	k.add_cook(78, 2, "Another")
	await wait(0.2)
	check("and the next one too", k.of("knife").size() == 3)
	k.drop_cook(77)
	k.drop_cook(78)
	await wait(0.2)


## the short way: it is brought, paid, untied and carried to its flag
func _sets_up(id: String) -> void:
	y._comes(0, id)
	y.lay(id)
	await wait(0.1)
	var price: int = Worth.gift(id).price
	e.coins = price
	y._in_bowl(0, price)
	y.cut(0)
	await wait(0.3)
	var it := k.thing(Gifts.FIRST)
	if it == null:
		check("%s can be untied" % id, false, y.slots[0])
		return
	var to := y.place(id).origin
	var ground := to.y < 0.9
	check("%s: its flag stands where one can get to" % id, ground or k.tables.any(func(t: Table) -> bool: return t.gap(Vector2(to.x, to.z)) <= 0.0), to)
	if ground:
		var near := INF
		for i in 16:                                         # a cook must get so close that arms reach
			var p := Vector2(to.x, to.z) + Vector2.from_angle(i * TAU / 16.0) * 1.0
			near = minf(near, k.room_for(p, p).distance_to(p))
		check("%s: and there is room to stand beside it" % id, near < 0.15, near)
	it.global_position = to + Vector3.UP * 0.02
	check("%s is set up" % id, await until(func() -> bool: return id in y.owned, 3.0), y.slots[0])
	await wait(0.7)


func _new(was: Dictionary) -> Array:
	return _lying().keys().filter(func(i: int) -> bool: return not was.has(i))


const BRINGS := {bread = [7, 8, 9, 10], blades = [6001, 6002, 6003], tray = [39860], coals = [1, 6013], cream = [2], second_board = [4, 6, 12, 13, 14, 15, 16, 17, 18, 19, 6004, 6005, 6006, 6007, 6011, 39861], second_pot = [3, 6012, 6014],
	baskets = [39511, 39512, 39513], rods = [6900, 6901, 6902, 6903, 6908, 6909], saws = [39502, 39503], barrow = [39520], beef = []}


func _steps() -> void:
	var order := []
	await _begin(false)
	for i in 14:
		var id := y.next_one()
		order.append(id)
		var was := _lying()
		await _sets_up(id)
		if BRINGS.has(id):
			var now := _new(was)
			now.sort()
			check("%s: this is new and nothing else" % id, now == BRINGS[id], [now, BRINGS[id]])
			for n: int in now:
				var it := k.thing(n)
				var off := it.global_position.distance_to(it.home.origin)
				check("   %s %d lies where it belongs" % [it.kind, n], off < (0.1 if it.kind == "walnut" else 0.05), [it.global_position, it.home.origin])
		match id:
			"beef": check("meat is in its crate, and somebody may ask for it", "beef" in e.can().foods and Wishes.fits(Wishes.ALL.meat, "wanderer", e.can()), e.can().foods)
			"bread": check("now something to dip", Wishes.fits(Wishes.ALL.dip, "nest", e.can()))
			"tray": check("with its stand by the fire", "tray_stand" in _spots())
			"coals":
				check("the first coals glow", "pot" in _pieces() and _hot("pot") and not _hot("pot_2"))
				check("with water in the pot", l.brews[1].parts.get("water", 0.0) > 6000.0, l.brews[1].parts)
			"cream": check("it is cream", l.brews[2].parts.get("cream", 0.0) > 3000.0 and "cream" in e.can().foods, l.brews[2].parts)
			"second_board": check("its table and a second rest", "cutting" in _spots() and "rest_2" in _pieces() and k.thing(6004).home.origin.distance_to(Places.on_counter("rest_2").origin) < 0.3, [_spots(), _pieces()])
			"second_pot": check("the stoves, and coals under the pot", "stoves" in _spots() and _hot("pot_2") and l.brews[3].parts.keys() == ["water"], [_spots(), l.brews[3].parts])
			"rods": check("the pond has its rods", k.has_node("Fishing"))
		if i in [3, 8]:                                      # a friend comes right now, and somebody stops here and goes on
			var has := _lying()
			var laid := k._laid.size()
			var pieces := _pieces()
			var spots := _spots()
			k.become(bytes_to_var(var_to_bytes(k.whole())))
			await wait(0.2)
			check("a friend sees the same after %s" % id, _lying() == has and _pieces() == pieces and _spots() == spots and k._laid.size() == laid, [_lying(), has, _pieces(), _spots(), laid, k._laid.size()])
			for older: bool in [false, true]:
				e.save()
				var w := Saved.read()
				if older:
					w.game = "older"
					Saved.write(w)
				e.open = false
				main.to_front()
				await wait(0.2)
				await start_again()
				g.crowd.on = false
				check("and who goes on%s has just that" % (" with a newer game" if older else ""), _lying() == has and _pieces() == pieces and _spots() == spots and y.next_one() not in order, [_lying(), has, _pieces(), _spots(), y.next_one()])
	print("       they bring: ", ", ".join(order))
	print("       that costs: ", ", ".join(order.map(func(id: String) -> String: return str(Worth.gift(id).price))))


## with everything it is the kitchen it always was
func _all_there() -> void:
	await _sets_up("food_chickpeas")
	check("chickpeas come from the shop like any other food", k.of("chickpea_sack").size() == 1 and "chickpeas" in e.can().foods, e.can().foods)
	for id: String in Kits.ids():
		if id != "jug" and id not in y.owned:
			await _sets_up(id)
	await wait(0.5)
	var small := _lying()
	var homes := {}
	for i: int in small:
		homes[i] = k.thing(i).home.origin
	var laid := k._laid.size()
	var spots := _spots()
	await _begin(true)
	await wait(0.5)
	var full := _lying()
	var diff := full.keys().filter(func(i: int) -> bool: return not small.has(i)) + small.keys().filter(func(i: int) -> bool: return not full.has(i))
	diff = diff.filter(func(i: int) -> bool: return i < 39600 or i > 39620)      # the village's bowls
	check("nothing of the first kitchen is missing", diff.is_empty(), diff)
	check("and all at its place", small.keys().all(func(i: int) -> bool: return not full.has(i) or homes[i].distance_to(k.thing(i).home.origin) < 0.01), small.keys().filter(func(i: int) -> bool: return full.has(i) and homes[i].distance_to(k.thing(i).home.origin) >= 0.01).map(func(i: int) -> Array: return [i, full[i], homes[i], k.thing(i).home.origin]))
	check("its tables too", FULL.all(func(s: String) -> bool: return s in spots) and "tray_stand" in spots, spots)
	check("laid as it was", absi(laid - k._laid.size()) <= 2, [laid, k._laid.size()])
	check("a full cart has it all from the start, only its pot is empty too", _pieces().size() == 5 and l.brews[Tripod.POT].everything().is_empty() and l.brews[CampTripod.BIG].parts.size() > 1, _pieces())


# ------------------------------------------------------------ a journey

func _journey() -> Journey:
	return k.get_node("Journey")


func _journey_first() -> void:
	await _begin(false, true)
	await wait(0.5)
	var had := _lying()
	check("board, knife, ladle and three bowls", Journey.on and had.keys().filter(func(i: int) -> bool: return i < 6910).all(func(i: int) -> bool: return i in ENDLESS) and ENDLESS.all(func(i: int) -> bool: return had.has(i)), had)
	check("one basket hangs on the cart", had.has(39510) and not had.has(39511) and not had.has(39860), had)
	var foods: Array = e.can().foods
	check("carrots, onions and salt", foods.size() == 3 and ["carrot", "onion", "salt"].all(func(s: String) -> bool: return s in foods) and (k.get_node("Pantry") as Pantry).has("spoon"), foods)


func _burns() -> void:
	_journey().unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	_journey().fire._hearth().start()


const ON_ROAD := {beef = [], blades = [6001, 6002, 6003, 6004, 6005], jug = [3, 6, 7], tray = [39860], baskets = [39511], rods = [6900, 6901, 6902, 6903, 6908, 6909], saws = [39502, 39503], barrow = [39520], saddle = [39514, 39515]}


func _journey_steps() -> void:
	_burns()
	await wait(0.5)
	var order := []
	for i in 20:
		var id := y.next_one()
		order.append(id)
		if id == "":
			break
		var was := _lying()
		await _sets_up(id)
		if ON_ROAD.has(id):
			var now := _new(was)
			now.sort()
			check("%s: this is new and nothing else" % id, now == ON_ROAD[id], [now, ON_ROAD[id]])
			for n: int in now:
				var it := k.thing(n)
				check("   %s %d lies where it belongs" % [it.kind, n], it.global_position.distance_to(it.home.origin) < 0.05 and it.global_position.y > -0.5, [it.global_position, it.home.origin])
				if n in [3, 6, 7, 39860, 6004, 6005, 6001, 6002, 6003]:
					check("   and that is on the cart", Journey._aboard(it.global_position), it.global_position)
		if id == "jug":
			check("it has water in it", l.brews[3].parts.keys() == ["water"], l.brews[3].parts)
	print("       they bring: ", ", ".join(order))
	check("nothing twice, and then it is all there", order.size() > 11 and order.all(func(s: String) -> bool: return order.count(s) == 1) and y.next_one() == "", [order, y.next_one()])


func _journey_goes_on() -> void:
	var has := _lying()
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.2)
	check("a friend sees the same", _lying() == has, [_lying(), has])
	for older: bool in [false, true]:
		e.save()
		var w := Saved.read()
		if older:
			w.game = "older"
			Saved.write(w)
		e.open = false
		main.to_front()
		await wait(0.2)
		await start_again()
		g.crowd.on = false
		await wait(0.3)
		check("and who goes on%s has just that" % (" with a newer game" if older else ""), Journey.on and _lying() == has, [_lying(), has])
		check("all of it still on the cart", [3, 7, 39860, 6001, 6002, 6003].all(func(i: int) -> bool: return k.thing(i) and Journey._aboard(k.thing(i).global_position)), [3, 7, 39860, 6001, 6002, 6003].map(func(i: int) -> Variant: return k.thing(i).global_position if k.thing(i) else null))
	await _begin(false)
	await wait(0.3)
	check("and the endless game begins with little again", _lying().size() == ENDLESS.size() + 8 and _spots() == ["end_right"], [_lying(), _spots()])


# ------------------------------------------------------------ older saves

func _older(c: Dictionary) -> void:
	e.open = false
	main.to_front()
	await wait(0.2)
	Saved.write({game = "older", cart = c, whole = {}})
	await start_again()
	g.crowd.on = false
	await wait(0.3)


func _older_save() -> void:
	await _older({day = 3, hour = 12.0, coins = 30, gifts = {everything = false, shops = true, owned = ["cushions", "mortar"], slots = []}, parts = {}})
	var had := _lying()
	check("an older cart keeps the whole first kitchen", BRINGS.values().all(func(a: Array) -> bool: return a.all(func(i: int) -> bool: return had.has(i))) and _pieces().size() == 5 and FULL.all(func(s: String) -> bool: return s in _spots()), [had, _pieces(), _spots()])
	check("and its foods", ["beef", "mushroom", "carrot", "onion", "bread", "cream", "walnut"].all(func(s: String) -> bool: return s in e.can().foods), e.can().foods)
	check("what it had bought", k.has_node("Mortars") and k.has_node("Trays") and k.has_node("Fishing"))
	check("and nobody brings what it has", y.next_one() == ("sack_8" if Worth.gift("catdish").is_empty() else "catdish"), y.next_one())   # the cats' dish is newer than such a cart


## a pan, irons or a basket of loaves that hang in the air because the table under them is missing. None of them comes as a gift on a journey: one buys them
func _hang() -> Array:
	var on: OnCart = (k.get_node("Moves") as Moves).cart
	return OnCart.ALL.filter(func(p: String) -> bool: return on.here(p) and on.line(p).at.origin.y > -5.0 and not on.on_wood(Vector2(on.line(p).at.origin.x, on.line(p).at.origin.z)))


func _stations_on_the_road() -> void:
	await _begin(false, true)
	_burns()
	check("no table in the camp yet", not _spots().any(func(s: String) -> bool: return s in FULL), _spots())
	for id: String in ["pan", "flour", "burger", "ramen", "masgouf"]:
		if not Worth.gift(id):
			continue
		await _sets_up(id)
		check("   and nothing hangs in the air", _hang().is_empty(), _hang())
		check("   its table stands there", Kits.ON[id] in _spots(), _spots())
	check("one tray at most", k.of("carry_tray").size() <= 1, k.of("carry_tray").size())
	var t: Table = k.tables.filter(func(o: Table) -> bool: return o.spot == "stoves")[0]
	var eggs: Vector3 = (k.get_node("Moves") as Moves).cart.line("eggs").at.origin
	check("eggs beside the pan", t.gap(Vector2(eggs.x, eggs.z)) <= 0.0, eggs)


func _stations_go_on() -> void:
	var has := _spots()
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.2)
	check("a friend sees the same tables", _spots() == has and _hang().is_empty(), [_spots(), has, _hang()])
	for older: bool in [false, true]:
		e.save()
		var w := Saved.read()
		if older:
			w.game = "older"
			w.whole.tables = w.whole.tables.filter(func(s: String) -> bool: return s not in FULL)      # as it was when they were missing
			Saved.write(w)
		e.open = false
		main.to_front()
		await wait(0.2)
		await start_again()
		g.crowd.on = false
		await wait(0.3)
		var now := _spots()
		now.sort()
		var was := has.duplicate()
		was.sort()
		check("and who goes on%s has them, too" % (" with a newer game" if older else ""), Journey.on and now == was and _hang().is_empty(), [now, was, _hang()])


func _older_journey() -> void:
	await _older({day = 3, hour = 12.0, coins = 30, gifts = {everything = false, shops = true, owned = ["cushions"], slots = []}, parts = {Journey = {on = true, fire = {burns = true, poles = 1.0}, roof = 0}}})
	var had := _lying()
	check("an older journey keeps what it had", Journey.on and [0, 3, 7, 11, 6001, 6002, 6003, 6004, 6005, 20, 21, 22, 39510, 39511, 39860, 39502, 39520, 6900].all(func(i: int) -> bool: return had.has(i)), had)
	check("and has nothing new", not [1, 2, 8, 6011, 6012, 39861].any(func(i: int) -> bool: return had.has(i)), had)
	check("its foods too", "beef" in e.can().foods and "mushroom" in e.can().foods, e.can().foods)


func _both_carts() -> void:
	await _begin(true, true)
	await wait(0.5)
	var had := _lying()
	check("both carts to try the road: all of it", Journey.on and [1, 3, 7, 8, 11, 6001, 6011, 6006, 39510, 39511, 39512, 39860].all(func(i: int) -> bool: return had.has(i)) and "beef" in e.can().foods, had)


## the kitchen cart is there already, and some of what usually comes before it isn't
func _kitchen_before_kits() -> void:
	var w := Journey.with_both_carts()
	w.merge({day = 5, hour = 12.0, coins = 30})
	w.gifts.kits = true
	w.gifts.owned.append("beef")
	await _older(w)
	var had := _lying()
	check("the kitchen cart brings its own things", [1, 8, 9, 10, 6011, 6006, 6007, 39510, 39512, 39513].all(func(i: int) -> bool: return had.has(i)) and ENDLESS.all(func(i: int) -> bool: return had.has(i)), had)
	check("and not what is still to come", not [3, 6, 7, 6001, 6003, 39511, 39860].any(func(i: int) -> bool: return had.has(i)), had)
	for id: String in ["blades", "jug", "tray", "baskets"]:
		var was := _lying()
		await _sets_up(id)
		var now := _new(was)
		now.sort()
		check("%s: this is new and nothing else" % id, now == ON_ROAD[id], [now, ON_ROAD[id]])
		for n: int in now:
			var it := k.thing(n)
			check("   %s %d lies where it belongs" % [it.kind, n], it.global_position.distance_to(it.home.origin) < 0.05 and it.global_position.y > 0.5, [it.global_position, it.home.origin])


func _full() -> void:
	await _begin(true)
	await wait(0.5)
	check("a full cart: everything", BRINGS.values().all(func(a: Array) -> bool: return a.all(func(i: int) -> bool: return _lying().has(i))) and _pieces().size() == 5 and y.next_one() == "cushions", [_lying(), _pieces(), y.next_one()])


# ------------------------------------------------------------ players have put things elsewhere before these come, see moves/

## is this over its table, and nothing in something else? `ids`: what has just come
func _lies_well(what: String, ids: Array, spot := "") -> void:
	for n: int in ids:
		var it := k.thing(n)
		if it == null:
			check("%s: %d is there" % [what, n], false)
			continue
		var p := it.global_position
		var on := k.tables.filter(func(t: Table) -> bool: return t.gap(Vector2(p.x, p.z)) <= 0.0)
		check("%s: %s %d lies on %s" % [what, it.kind, n, spot if spot else "the cart"], p.y > Kitchen.TOP - 0.02 and p.y < Kitchen.TOP + 0.3 and on.any(func(t: Table) -> bool: return t.spot == spot), [p, on.map(func(t: Table) -> String: return t.spot)])


func _nothing_in_another(what: String) -> void:
	var on: OnCart = (k.get_node("Moves") as Moves).cart
	var bad := []
	for a: String in OnCart.ALL:
		for b: String in OnCart.ALL:
			if a < b and on.here(a) and on.here(b) and not Geometry2D.intersect_polygons(on._on_table(a, on.line(a).at), on._on_table(b, on.line(b).at)).is_empty():
				bad.append([a, b])
	for it in k.items:
		if it.shelved or it.holders or it.inside or it is Haul or it is Food or it is Trug or it.kind in ["walnut", "ladle"] or it.global_position.y < 0.9 or it.global_position.y > 1.6:
			continue
		for o in k.items:
			if o.id > it.id and not (o.shelved or o.holders or o.inside or o is Haul or o is Food or o is Trug or o.kind == "ladle") and it.global_position.distance_to(o.global_position) < (it.wide() + o.wide()) * 0.45 and it.home.origin.distance_to(o.home.origin) > 0.12 and not o in k.riders(it) and not it in k.riders(o):
				bad.append([it.kind, it.id, o.kind, o.id, it.global_position, o.global_position])
	check("%s: nothing stands in something else" % what, bad.is_empty(), bad)


func _everywhere() -> Dictionary:
	var on: OnCart = (k.get_node("Moves") as Moves).cart
	var out := {}
	for p: String in OnCart.ALL:
		if on.here(p):
			out[p] = (on.line(p).at as Transform3D).origin.snappedf(0.01)
	for i: int in _lying():
		out[i] = k.thing(i).global_position.snappedf(0.02)
	return out


func _same_for_all(what: String) -> void:
	var has := _everywhere()
	k.become(bytes_to_var(var_to_bytes(k.whole())))
	await wait(0.3)
	_alike("%s: a friend sees the same" % what, has)
	Saved.write({game = Saved.game(), cart = e.to_keep(), whole = k.whole()})
	main.to_front()
	await wait(0.3)
	await start_again()
	g.crowd.on = false
	await wait(0.3)
	_alike("%s: and it stays so when one goes on" % what, has)
	Saved.write({game = "older", cart = e.to_keep(), whole = {}})
	var pieces := has.keys().filter(func(p: Variant) -> bool: return p is String)
	main.to_front()
	await wait(0.2)
	await start_again()
	g.crowd.on = false
	await wait(0.3)
	var now := _everywhere()
	check("%s: in another version of the game the coals and rests stand there too" % what, pieces.all(func(p: String) -> bool: return now.has(p) and now[p].distance_to(has[p]) < 0.03), [has, now])


func _alike(what: String, has: Dictionary) -> void:
	var now := _everywhere()
	var off := has.keys().filter(func(i: Variant) -> bool: return not now.has(i) or now[i].distance_to(has[i]) > 0.05)
	check(what, off.is_empty() and now.size() == has.size(), off.map(func(i: Variant) -> Array: return [i, has[i], now.get(i)]))


func _table_moved_before() -> void:
	await _begin(false)
	await wait(0.5)
	var m := k.get_node("Moves") as Moves
	m.goes("stoves", Moves.flat(Vector2(-2.6, -12.0), 0.3))      # something else stood where they belong, so this is kept free for them, see Moves._keep_room
	m.goes("cutting", Moves.flat(Vector2(1.9, -11.6), 2.6))
	await _sets_up("second_pot")
	await _sets_up("second_board")
	await wait(1.0)
	_lies_well("a table elsewhere", [6012, 3], "stoves")
	_lies_well("a table elsewhere", [6011, 6004, 6005, 4, 6], "cutting")
	check("its pot stands on its coals", l.embers.under(k.thing(6012)) > 0.5 and k.thing(6012).global_position.distance_to(m.cart.line("pot_2").at.origin) < 0.12, [k.thing(6012).global_position, m.cart.line("pot_2")])
	check("and the knives lie in their rest", k.thing(6004).shelved and k.thing(6004).global_position.distance_to(m.cart.line("rest_2").at.origin) < 0.3, [k.thing(6004).global_position, m.cart.line("rest_2")])
	_nothing_in_another("a table elsewhere")
	await _same_for_all("a table elsewhere")


func _table_moved_between() -> void:
	await _begin(false)
	await wait(0.5)
	var m := k.get_node("Moves") as Moves
	await _sets_up("pan")                                    # brings the stoves, and then they are carried away
	m.goes("stoves", Moves.flat(Vector2(-2.6, -12.0), 0.3))
	await wait(0.3)
	await _sets_up("second_pot")
	await wait(1.0)
	_lies_well("carried away before its pot came", [6012, 3], "stoves")
	check("the pot stands on its coals there", l.embers.under(k.thing(6012)) > 0.5, k.thing(6012).global_position)
	m.goes("stoves", Moves.first("stoves"))
	await wait(0.5)
	_lies_well("and carried back", [6012, 3], "stoves")
	check("the pot stands on its coals here too", l.embers.under(k.thing(6012)) > 0.5 and m.cart.line("pot_2").at.origin.distance_to(Places.on_counter("pot_2").origin) < 0.01, [k.thing(6012).global_position, m.cart.line("pot_2")])
	_nothing_in_another("and carried back")
	await _same_for_all("and carried back")


## on a cart as empty as this the salt stands where the coals belong, the board where the jug does, and a bowl in the basket's place
func _in_its_place() -> void:
	await _begin(false)
	await wait(0.5)
	var m := k.get_node("Moves") as Moves
	m.cart.put("tray", Transform3D(Basis(), Places.on_counter("pot").origin + Vector3(0.05, 0, 0)))
	m.cart.put("rest", Transform3D(Basis(), Places.on_counter("rest").origin + Vector3(0.25, 0, 0.0)))
	_puts(k.thing(0), Places.on_counter("jug").origin + Vector3(0.02, 0.004, 0.10))
	_puts(k.thing(ENDLESS[3]), Places.on_counter("basket").origin + Vector3.UP * 0.004)
	_puts(k.thing(ENDLESS[4]), Places.on_counter("pot").origin + Vector3(-0.15, 0.004, 0.05))
	_puts(k.thing(ENDLESS[5]), Places.on_counter("tray_1").origin + Vector3.UP * 0.004)
	await wait(0.5)
	for id: String in ["coals", "cream", "bread", "blades", "tray"]:
		await _sets_up(id)
		await wait(1.0)
		_nothing_in_another(id)
	_lies_well("its place is taken", [0, 1, 2, 8, 9, 10, 7, 6001, 6002, 6003, 11, 39860] + ENDLESS.slice(3))
	check("the pot stands on its coals", l.embers.under(k.thing(1)) > 0.5, [k.thing(1).global_position, m.cart.line("pot")])
	check("the pot is as good as full", l.brews[1].amount() > 6000.0, l.brews[1].amount())
	check("the loaves are in their basket", [9, 10].all(func(i: int) -> bool: return k.thing(i).global_position.distance_to(k.thing(8).global_position) < k.thing(8).wide()), k.thing(8).global_position)
	check("the knives are in the rest, wherever that is", [6001, 6002, 6003, 11].all(func(i: int) -> bool: return k.thing(i).shelved and k.thing(i).global_position.distance_to(m.cart.line("rest").at.origin) < 0.3))
	await _same_for_all("its place is taken")


## the tray is there first, and only then the coals: two things want the free place
func _in_its_place_again() -> void:
	await _begin(false)
	await wait(0.5)
	var m := k.get_node("Moves") as Moves
	m.cart.put("tray", Transform3D(Basis(), Places.on_counter("pot").origin))
	for id: String in ["bread", "tray", "blades", "coals", "cream"]:
		await _sets_up(id)
		await wait(1.0)
		_nothing_in_another(id)
	_lies_well("two want the free place", [0, 1, 2, 8, 9, 10, 7, 6001, 6002, 6003, 11, 39860] + ENDLESS.slice(3))
	check("the pot stands on its coals", l.embers.under(k.thing(1)) > 0.5, [k.thing(1).global_position, m.cart.line("pot")])
	var salt := (k.get_node("Pantry") as Pantry).sack("salt")
	check("the salt still belongs on its tray", salt.home.origin.distance_to(m.cart.line("tray").at.origin) < 0.2, [salt.home.origin, m.cart.line("tray").at.origin])
	await _same_for_all("two want the free place")


func _puts(it: Item, to: Vector3) -> void:
	it.global_position = to
	it._goal = it.global_transform
	it.reset_physics_interpolation()


func _in_its_place_on_the_road() -> void:
	await _begin(false, true)
	_burns()
	await wait(0.5)
	var j := _journey()
	_puts(k.thing(0), j.stand * (j._lies()[3] as Transform3D).origin + Vector3(0, 0.01, 0))
	_puts(k.thing(11), j.stand * (j._lies()[6] as Transform3D).origin + Vector3(-0.06, 0.01, 0))      # clear of the bowls beside it, else they throw it about
	await wait(0.3)
	for id: String in ["jug", "blades", "tray"]:
		await _sets_up(id)
		await wait(1.0)
		_nothing_in_another(id)
	for n: int in [0, 3, 6, 7, 39860, 6001, 6002, 6003, 6004, 6005]:
		check("%s %d lies on the cart" % [k.thing(n).kind, n], Journey._aboard(k.thing(n).global_position) and k.thing(n).global_position.y > 0.9, k.thing(n).global_position)
