extends "res://market/tests/buy.gd"
## Buys one of everything by hand in the three real shops, and says from how many places in the shop a hand gets at each thing:
##   godot --headless --fixed-fps 60 res://market/tests/village.tscn    (SHOPS="butcher gear": only these)

var v: Village
var ways := {}


func tests() -> Array[Callable]:
	super()
	v = get_tree().root.find_child("Village", true, false)
	var a := OS.get_environment("SHOPS").split(" ", false)
	var out: Array[Callable] = [_starts, _shops_are_open]
	for shop: String in names():
		if a.is_empty() or shop in a:
			out.append(_buys.bind(shop))
	out.append(_new_cart)
	return out


static func names() -> Array:
	return ["grocery", "butcher", "gear"]


func hangs(id: String) -> Array:
	var st: Stall = m.stalls.gear
	return [(st.root.hung[id] as Node3D).visible, (st.root.get_node("Mini_" + id) as Node3D).visible]


func _starts() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(false)
	await start_again()
	g.crowd.on = false
	await wait(0.3)
	(k.get_node("Day") as Day).set_to(13.0, 1)               # the village has bought something over night, and by now the farmer has been here
	await wait(1.5)


func _shops_are_open() -> void:
	check("all three shops are there", m.stalls.size() == 3, m.stalls.keys())
	for shop: String in m.stalls:
		var st: Stall = m.stalls[shop]
		var mine := Worth.for_sale(shop)
		var odd := st.shelves.values().filter(func(h: Shelf) -> bool: return h.left != h.most or h.left % h.lot or h.left < h.lot).map(func(h: Shelf) -> Array: return [h.place, h.left, h.lot])
		check("every shelf there is full, and holds whole kilos", odd.is_empty(), odd)
		print("       ", shop, ": ", st.shelves.values().map(func(h: Shelf) -> String: return "%s %d%s" % [h.place, h.left, "" if h.room else "*"]), " (*: one real piece for all of them)")
		check("the %s has a place for each of its %d wares" % [shop, mine.size()], mine.all(func(id: String) -> bool: return st.wares.has(id)), mine.filter(func(id: String) -> bool: return not st.wares.has(id)))
		check("and a slate for each", mine.all(func(id: String) -> bool: return st._slates.has(id)), mine.filter(func(id: String) -> bool: return not st._slates.has(id)))
		check("somebody stands behind the counter", is_instance_valid(st.keeper) and st.keeper is Keeper)
		check("a balance, a bowl and a purse", st._tray != null and st._bowl != null and st.root.find_child("purse", true, false) != null)
	check("the butcher has a best place", (m.stalls.butcher as Stall)._cut != "", (m.stalls.butcher as Stall)._cut)


## From how many places in the shop a look at this point means it: [the good places, how many there are]. The nearest to the middle first
func places(p: Vector3, on: Callable, rings := [0.75, 0.95, 1.4, 1.9]) -> Array:
	var all := []
	for ring: float in rings:
		for i in 16:
			var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 16.0) * ring
			if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) > 0.03 or q.distance_to(s.centre) > s.wide:
				continue
			if not s.by_cart and q.distance_to(s.centre) > Vector2(p.x, p.z).distance_to(s.centre) + 0.3:
				continue
			all.append(q)
	all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(s.centre) < b.distance_to(s.centre))
	var good := []
	for q: Vector2 in all:
		await stand(q.x, q.y, p)
		if on.call():
			good.append(q)
	return [good, all.size()]


func means_it(id: String) -> bool:
	return f.job == "take" and f._job.get("_at") == id


## press on it, from the middle one of all the places from where one can, and it is in the basket
func grab_here(id: String) -> void:
	var h: Shelf = s.shelves[id]
	if h.left < 1:
		check("%s lies there" % id, false, s.counts())
		return
	var p := h.top() + Vector3.UP * 0.02
	var w: Array = await places(p, means_it.bind(id))
	ways[id] = "%d of %d" % [w[0].size(), w[1]]
	if w[0].size() < mini(3, w[1]) or w[0].is_empty():
		check("%s: a look at it is enough" % id, false, [p, w[1], f.job, f._job.get("_id") if f._job else ""])
		if w[0].is_empty():
			return
	var q: Vector2 = w[0][w[0].size() / 2]
	await stand(q.x, q.y, p)
	await wait(0.05)
	var food: String = s.shelves[id].id
	if main.hud._word != Worth.ware(food).get("says", Worth.ware(food).get("called", Names.said(food))):
		words.append([id, main.hud._word])
	var price: Variant = root_of("price_" + id)
	if price != null and not Worth.ware(id).has("cut"):
		await stand(q.x, q.y, price)
		by_slate[id] = means_it(id)
		if not by_slate[id]:
			print("       the slate of %s, %.2f m away: %s %s, there is %s" % [id, c.head.distance_to(price), f.job, f._job.get("_id") if f._job else "", f._hit.get("collider")])
		await stand(q.x, q.y, p)
	var kinds := lies_in(id)
	var was := h.left
	var n := mini(h.lot, h.left)
	var from := Engine.get_physics_frames()
	await click()
	check("%s: %d in the basket, and gone from the shelf" % [id, n], await until(func() -> bool: return lies_in(id) == kinds + n and h.left == was - n and c.hands[0].held == null and c.hands[1].held == null and not f.working(), 3.0), [s.carries(c), kinds, lies_in(id), h.left, was, c.hands[0].held, c.hands[1].held, ways[id], c.place.distance_to(q)])
	longest = maxf(longest, (Engine.get_physics_frames() - from) / 60.0)
	if h.room:
		check("  and one sees it", h.room._shelves[h.room._shelf[id]].x == h.left, [h.room._shelves[h.room._shelf[id]], h.left])


## so many of these are in the basket
func lies_in(id: String) -> int:
	var food: String = s.shelves[id].id if s.shelves.has(id) else Stall.food(id)
	return trug().things.filter(func(o: Dictionary) -> bool: return o.kind in ["ware_" + food, food, "bag_" + food]).size() if trug() else 0


func root_of(n: String) -> Variant:
	var at := s.root.find_child(n, true, false) as Node3D
	return at.global_position if at else null


var longest := 0.0
var by_slate := {}
var words := []                   # a wrong one under the dot


func _buys(shop: String) -> void:
	s = m.stalls[shop]
	has_coins(400)
	(k.get_node("Day") as Day).set_to(10.0, 1)
	var mid := s.centre
	await stand(mid.x, mid.y, s.table.spot_on())
	await wait(2.0)
	check("%s: open, and something lies everywhere" % shop, s.open > 0.9 and s.shelves.values().all(func(h: Shelf) -> bool: return h.left > 0), [s.open, s.counts()])
	# the basket by the door
	var b: Array = m.lent().filter(func(t: Trug) -> bool: return t.worn == 0 and t.global_position.distance_to(s._basket.origin) < 0.4)
	check("%s: a basket stands ready" % shop, b.size() == 1, s._basket)
	if trug():
		m.takes_back(trug())
		await wait(0.2)
	if b:
		var t: Trug = b[0]
		var p := t.global_position + Vector3.UP * 0.15
		var w: Array = await places(p, func() -> bool: return f.job in ["wear", "trug", "take"] and f._hit and f._hit.collider == t)
		ways.basket = "%d of %d" % [w[0].size(), w[1]]
		check("one can reach it", w[0].size() > 0, [p, w[1], f.job])
		if w[0]:
			await stand(w[0][0].x, w[0][0].y, p)
			await click()
			await wait(1.2)
		check("a press, and it is on the arm", trug() == t, [trug(), f.job, f.hand().held])
	await wear()
	# all of it, in rounds of as much as fits
	var left := s.foods().filter(func(id: String) -> bool: return s.shelves.has(id))      # (what the farmer left here by chance lies in a box "free_1", it is bought further down)
	var secs := []
	for round in 4:
		var got := []
		for id: String in left:
			if not m.could_have_room(trug(), "ware_" + id, s.shelves[id].lot):
				continue
			var was := lies_in(id)
			await grab_here(id)
			if lies_in(id) > was:
				got.append(id)
		var had := e.coins
		var all := s.carries(c)
		var cost := Stall.worth(all)
		await at_counter()
		check("%s: at the counter the ring says %d coins" % [shop, cost], f.job == "pay" and (f._job as EasyJob).ring().word == ("Buy for %d coins" % cost if cost > 1 else "Buy for 1 coin") or cost == 0, [f.job, (f._job as EasyJob).ring() if f._job is EasyJob else {}])
		secs.append(await buys(9.0))
		check("%s: %d things paid with one hold" % [shop, got.size()], e.coins == had - cost and got.all(func(id: String) -> bool: return m.has(id) or Worth.ware(id).has("cut")), [had, e.coins, cost, s.on_tray])
		check("%s: the basket is back on the arm" % shop, await until(func() -> bool: return trug() != null, 1.0))
		left = left.filter(func(id: String) -> bool: return id not in got)
		for h in c.hands:
			if h.held:
				k.vanish(h.held)
		await wait(0.4)
		if left.is_empty():
			break
	check("%s: all of it is yours" % shop, left.is_empty(), left)
	for place: String in s.wares:                            # the same food somewhere else in the shop
		if s.shelves.has(place) and s.shelves[place].id != place:
			while trug().things and not trug().holds("ware_" + s.shelves[place].id, s.shelves[place].lot):      # a shop may have more places than a basket holds
				trug().pop()
			await grab_here(place)
	trug().things.clear()
	print("       from so many places a look is enough: ", ways)
	check("%s: the word under the dot is what one sees" % shop, words.is_empty(), words)
	print("       at the slate too: %d of %d %s" % [by_slate.values().count(true), by_slate.size(), by_slate.keys().filter(func(id: String) -> bool: return not by_slate[id])])
	print("       paying took ", secs.map(func(x: float) -> String: return "%.1f s" % x), ", the longest reach %.1f s" % longest)
	w_counter()
	if shop == "gear":
		var down := []
		await until(func() -> bool:
			for id: String in ["tea", "manqal", "mortar", "pan", "flour_table"]:
				if id not in down and hangs(id) == [true, true]:
					down.append(id)
					print("       %.1f s: %s is down" % [Engine.get_physics_frames() / 60.0, id])
			return down.size() == 5, 25.0)
		check("all five have come down, one after the other", down.size() == 5, down)
		var out := s.centre + (Vector2(root_of("door").x, root_of("door").z) - s.centre).normalized() * (s.wide + 7.0)
		await stand(out.x, out.y, s.table.spot_on())
		await wait(0.5)
	for id: String in ["tea", "manqal", "mortar", "pan", "flour_table"] if shop == "gear" else []:
		check("%s is gone when you have left, and stands on the carved camp" % id, hangs(id) == [false, true], hangs(id))
	ways = {}
	by_slate = {}
	words = []
	longest = 0.0


## what one sees of it: where bell and basket have come to stand
func w_counter() -> void:
	var inv := s.root.global_transform.affine_inverse()
	print("       one stands at %s, the basket at %s, the bell at %s" % [inv * Vector3(s.before().x, s._mid.y, s.before().y), inv * s._basket.origin, inv * s._bell.global_position if s._bell else null])


func _new_cart() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(false)
	await start_again()
	await wait(0.2)
	for id: String in ["tea", "manqal", "mortar", "pan", "flour_table"]:
		check("%s hangs there again" % id, hangs(id) == [true, false], hangs(id))
	check("a new cart: nothing is bought", not Worth.for_sale().any(func(id: String) -> bool: return m.has(id) and id not in Pantry.MORNING and not Worth.ware(id).has("station")), y().owned)       # eggs and the like are always there in this game
	(k.get_node("Day") as Day).set_to(13.0, 1)
	await wait(1.5)
	check("and every shelf is full again by noon", m.stalls.values().all(func(st: Stall) -> bool: return st.shelves.values().all(func(h: Shelf) -> bool: return h.left == h.most)), m.stalls.values().map(func(st: Stall) -> Dictionary: return st.counts()))
	check("the shops are still there", m.stalls.size() == 3 and m.stalls.values().all(func(st: Stall) -> bool: return is_instance_valid(st.keeper)))
