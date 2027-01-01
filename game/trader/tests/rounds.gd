extends "res://market/tests/village.gd"
## The day of the two who bring food into the land. The trader: it comes, lets its cart down, one buys everything from it by hand, it goes again, also when the
## game was stopped in between, when a friend joins late, and when the clock makes a jump. The farmer: fills every shelf of the village by noon.
##   godot --headless --fixed-fps 60 res://trader/tests/rounds.tscn    (ONLY="buys": only what has this in its name, after the beginning)

var rounds: Rounds
var t: Trader
var day: Day


func tests() -> Array[Callable]:
	super()
	rounds = k.get_node("Trader")
	day = k.get_node("Day")
	var all: Array[Callable] = [_no_trader_yet, _comes, _buys_from_it, _one_lays_back, _stopped_and_on, _friend_joins, _jumps, _waits_for_who_buys, _sold_out, _has_to_go, _every_few_days, _on_the_road_when_stopped, _endless, _farmers_morning, _nobody_there, _far_foods]
	var only := OS.get_environment("ONLY")
	if only:
		all = all.filter(func(c_: Callable) -> bool: return c_ in [_no_trader_yet, _comes] or Array(only.split(" ", false)).any(func(o: String) -> bool: return o in c_.get_method()))
	return [_one_after_the_other.bind(all), _clean_up]


## all in one, for between two tests everything is tidied away
func _one_after_the_other(all: Array[Callable]) -> void:
	for w in all:
		print("   -- ", w.get_method())
		await w.call()
		f.walk = Vector2.ZERO
		f.grip = false
		await wait(0.2)


func new_cart(everything: bool, journey: bool) -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(everything, journey)
	await start_again()
	g.crowd.on = false
	t = rounds.trader
	await wait(0.3)


## the clock runs from this hour of this day on
func from(hour: float, number := 0) -> void:
	day.set_to(hour, number if number else Day.number)
	day.running = true
	await wait(0.3)


## as far along the day as this second of it, and if that is far with a jump to shortly before
func second(at: float) -> void:
	if at - CartLine.secs() > 12.0:
		day.set_to(hour_at(at - 6.0), Day.number)
	await until(func() -> bool: return CartLine.secs() >= at, 20.0)


static func hour_at(secs: float) -> float:
	var h := Day.PARTS.morning[0] as float
	while CartLine.secs_at(h) < secs and h < 29.0:
		h += 0.002
	return h


## its places, free_1 to free_10
func in_boxes() -> Array:
	return m.stalls.trader.shelves.keys() if m.stalls.has("trader") else []


func _no_trader_yet() -> void:
	await new_cart(true, true)
	await from(8.0, 1)
	await wait(1.0)
	check("on the first two days nobody comes", rounds.today.camp.is_empty() and t.inside and not t.cart.visible, rounds.today.camp)
	check("no stall, and no cart in anybody's way", not m.stalls.has("trader") and not k.blocks.any(func(b: Vector3) -> bool: return t.cart._blocks.has(b)))


func _comes() -> void:
	await stand(4.0, 6.0, Vector3(8, 1, 12))
	await from(TraderWay.SETS_OFF - 0.02, TraderWay.FIRST)
	check("on the third morning it sets off", await until(func() -> bool: return not rounds.today.camp.is_empty(), 10.0), [Day.hour, rounds._is_camp()])
	var w: Dictionary = rounds.today.camp
	check("with ten full boxes", w.goods.size() == 10 and w.goods.all(func(id: String) -> bool: return m.has(id) or not Worth.ware(id).is_empty()), w)
	check("on the road, and nobody can buy yet", not t.inside and t._leads and not m.stalls.has("trader"), [t.inside, t._leads])
	var line := TraderWay.line()
	var steps := []
	while CartLine.secs() < line.plan[0].t1 + 12.0 and not rounds.is_open():
		var was := t.cart.global_position
		var seen := t.cart.visible
		await wait(0.25)
		if seen and t.cart.visible:
			steps.append([snappedf(t.cart.global_position.distance_to(was), 0.01), snappedf(t._at, 0.1)])
	check("it rolls and never jumps", steps.all(func(q: Array) -> bool: return q[0] < 0.6), steps.filter(func(q: Array) -> bool: return q[0] >= 0.6))
	check("then it stands there and sells", rounds.is_open() and m.stalls.has("trader") and await until(func() -> bool: return t.keeper != null, 1.0) and m.stalls.trader.keeper == t.keeper, [t._at, t._leads, t._sells])
	print("       it was there after %.0f seconds" % (CartLine.secs() - w.at))
	s = m.stalls.trader
	await wait(1.5)
	check("ten goods, whole kilos", s.shelves.size() == 10 and s.shelves.values().all(func(h: Shelf) -> bool: return h.left >= h.lot and h.left % h.lot == 0), s.counts())
	check("only the one behind the scale is to be seen", not t.visible and t.keeper.visible, [t.visible, t.keeper.visible])


## by hand, one of everything and two of the first
func _buys_from_it() -> void:
	s = m.stalls.trader
	has_coins(200)
	await stand(s.before().x, s.before().y, s._mid)
	await wait(1.0)
	var b: Array = m.lent().filter(func(x: Trug) -> bool: return x.worn == 0 and x.global_position.distance_to(s._basket.origin) < 0.4)
	check("its basket hangs on the peg", b.size() == 1, [s._basket.origin, m.lent().map(func(x: Trug) -> Vector3: return x.global_position)])
	if trug():
		m.takes_back(trug())
		await wait(0.2)
	if b:
		var p: Vector3 = b[0].global_position + Vector3.UP * 0.15
		var w: Array = await places(p, func() -> bool: return f.job in ["wear", "trug", "take"] and f._hit and f._hit.collider == b[0])
		check("one can reach it", w[0].size() > 0, [p, w[1], f.job])
		if w[0]:
			await stand(w[0][0].x, w[0][0].y, p)
			await click()
			await wait(1.2)
		check("a press, and it is on the arm", trug() == b[0], [trug(), f.job])
	await wear()
	var paid := 0
	for id: String in in_boxes():
		if not m.could_have_room(trug(), "ware_" + s.shelves[id].id, s.shelves[id].lot):
			var had := e.coins
			var cost := Stall.worth(s.carries(c))
			await buys(9.0)
			check("paid with one hold", e.coins == had - cost and cost > 0, [had, e.coins, cost])
			paid += cost
			trug().things.clear()
		await grab_here(id)
	var first: String = in_boxes()[0]
	if s.shelves[first].left >= s.shelves[first].lot and m.could_have_room(trug(), "ware_" + s.shelves[first].id, s.shelves[first].lot):
		await grab_here(first)
	var had := e.coins
	var cost := Stall.worth(s.carries(c))
	await at_counter()
	check("the ring says %d coins" % cost, f.job == "pay" and (f._job as EasyJob).ring().word == ("Buy for %d coins" % cost if cost > 1 else "Buy for 1 coin"), f.job)
	var took := await buys(9.0)
	check("one hold in %.1f s" % took, e.coins == had - cost and took < 5.0, [had, e.coins, cost])
	check("the basket is back on the arm", await until(func() -> bool: return trug() != null, 1.0))
	check("nothing is left on the scale", s.sum() == 0 and s.on_tray.is_empty(), s.on_tray)
	print("       from so many places a look is enough: ", ways)
	check("the word under the dot is what one sees", words.is_empty(), words)
	print("       at the slate too: %d of %d" % [by_slate.values().count(true), by_slate.size()])
	print("       it bought for %d coins" % (paid + cost))
	trug().things.clear()


func _one_lays_back() -> void:
	s = m.stalls.trader
	await wear()
	trug().things.clear()
	var id := in_boxes()[1] as String
	var was: int = s.shelves[id].left
	await grab_here(id)
	check("one more in the basket", s.shelves[id].left == was - s.shelves[id].lot, [s.shelves[id].left, was])
	await wait(0.5)
	f.back = true
	await wait(0.9)
	check("R lays it back into its box", s.shelves[id].left == was and trug().things.is_empty(), [s.shelves[id].left, was, trug().things.size()])


func said() -> Dictionary:
	return {camp = rounds.today.camp.duplicate(true), has = m.stalls.trader.counts() if m.stalls.has("trader") else {}, at = t._at, came = rounds.came}


func _stopped_and_on() -> void:
	var was := said()
	e.save()
	main.to_front()
	await wait(0.3)
	check("in the title nobody sells", not m.stalls.has("trader") or not e.open, m.stalls.keys())
	await start_again()
	g.crowd.on = false
	day.running = true
	await wait(1.0)
	var now := said()
	check("the game goes on, and it still stands there", m.stalls.has("trader") and t.keeper != null and absf(now.at - was.at) < 0.01, now)
	check("with as much in its boxes as before", now.has == was.has and now.came == was.came and now.camp.goods == was.camp.goods, [was.has, now.has])
	await stand(4.0, 6.0, Vector3(8, 1, 12))


## what a friend is told who joins now
func _friend_joins() -> void:
	var was := said()
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))
	k.become(w)
	await wait(0.6)
	var now := said()
	check("a friend who joins sees the same", now.has == was.has and now.at == was.at and t.keeper != null, [was, now])


func _jumps() -> void:
	var was := said()
	day.set_to(Day.hour + 0.7, Day.number)
	await wait(0.6)
	check("the clock jumps, it stays", said().has == was.has and t.keeper != null and m.stalls.has("trader"), said())


## it is time to go, and somebody has something in the basket
func _waits_for_who_buys() -> void:
	s = m.stalls.trader
	await wear()
	trug().things.clear()
	var id := in_boxes()[2] as String
	await grab_here(id)
	day.set_to(TraderWay.GOES + 0.02, Day.number)
	await wait(2.0)
	check("it doesn't drive off while somebody buys", rounds.is_open(), rounds.today.camp)
	f.back = true
	await wait(0.9)
	await stand(0.0, 3.0, Vector3(8, 1, 12))
	check("then it goes", await until(func() -> bool: return rounds.today.camp.left >= 0.0, 12.0), CartLine.secs())
	check("with or without the basket, as it is", rounds.today.camp.basket == t.stand._trug.visible and m.lent().size() == int(not rounds.today.camp.basket), [rounds.today.camp, m.lent().size()])
	check("nobody can buy any more", not m.stalls.has("trader"))
	var at := t._at
	var steps := []
	for i in 60:
		var q := t.cart.global_position
		await wait(0.25)
		steps.append(t.cart.global_position.distance_to(q))
	check("it goes round the shafts, lifts the cart and pulls it away", t._at > at + 5.0 and steps.max() < 0.6, [at, t._at, steps.max()])
	await second(rounds.today.camp.left + 50.0)
	await wait(5.0)
	check("and is gone", t.inside and not t.cart.visible, [t.inside, t._at, CartLine.secs() - rounds.today.camp.left])


func _sold_out() -> void:
	await from(TraderWay.SETS_OFF + 0.01, Day.number + TraderWay.EVERY)
	check("four days later it is here again", await until(func() -> bool: return not rounds.today.camp.is_empty(), 4.0), [Day.number, rounds.came])
	await second(TraderWay.line().plan[0].t1 + 1.0)
	check("and sells", await until(rounds.is_open, 15.0), t._at)
	s = m.stalls.trader
	var out := {}
	for p: String in s.shelves:
		out[p] = -s.shelves[p].left
	m.all(m.fills, ["trader", out])
	check("with empty boxes it goes home", await until(func() -> bool: return rounds.today.camp.left >= 0.0, 12.0), CartLine.secs())
	check("and its boxes are empty on the way", rounds.today.camp.has.values().all(func(n: int) -> bool: return n == 0), rounds.today.camp)


## five o'clock, and somebody is still there: half of it is paid, the rest in the basket
func _has_to_go() -> void:
	await from(TraderWay.SETS_OFF + 0.01, Day.number + TraderWay.EVERY)
	await until(func() -> bool: return not rounds.today.camp.is_empty(), 4.0)
	await second(TraderWay.line().plan[0].t1 + 1.0)
	check("there it is again", await until(rounds.is_open, 15.0), t._at)
	s = m.stalls.trader
	has_coins(50)
	await wear()
	trug().things.clear()
	var was := s.counts()
	for i in 3:
		await grab_here(in_boxes()[i])
	await at_counter()
	f.grip = true
	await until(func() -> bool: return s.inside > 0, 4.0)
	check("one coin is in the bowl", s.inside > 0 and e.coins < 50, [s.inside, e.coins])
	day.set_to(TraderWay.SURELY + 0.01, Day.number)
	await until(func() -> bool: return rounds.today.camp.left >= 0.0, 3.0)
	await wait(1.0)
	f.grip = false
	var has: Dictionary = rounds.today.camp.has
	var mine := k.items.filter(func(it: Item) -> bool: return m.strange(it))
	check("it goes, and nobody has lost or won anything", rounds.today.camp.left >= 0.0 and (e.coins == 50 and has == was or e.coins < 50 and has != was) and mine.is_empty(), [e.coins, was, has, mine])
	check("the cook has the basket, and nothing in it that isn't paid", trug() == null or trug().things.all(func(o: Dictionary) -> bool: return not (o.kind as String).begins_with("ware_")), trug().things if trug() else null)
	check("and both hands", c.hands.all(func(h: Hand) -> bool: return h.held == null), [c.hands[0].held, c.hands[1].held])


func _every_few_days() -> void:
	var came := rounds.came
	var comes := []
	for d in range(came + 1, came + 10):
		await from(TraderWay.SETS_OFF + 0.01, d)
		await wait(0.5)
		if not rounds.today.camp.is_empty():
			comes.append(d - came)
			day.set_to(TraderWay.SURELY + 0.2, d)
			await wait(1.0)
	check("every fourth day, no more", comes == [4, 8], comes)


func _on_the_road_when_stopped() -> void:
	await from(TraderWay.SETS_OFF + 0.01, rounds.came + TraderWay.EVERY)
	await wait(0.5)
	await second(rounds.today.camp.at + 30.0)
	var was := t._at
	e.save()
	main.to_front()
	await wait(0.2)
	await start_again()
	g.crowd.on = false
	await wait(0.3)
	check("stopped while it is on the road: it is there again", not t.inside and absf(t._at - was) < 2.5, [was, t._at, t.inside])
	day.running = true
	check("and arrives", await until(rounds.is_open, 60.0), t._at)


## where nothing runs out it brings only what is new
func _endless() -> void:
	await new_cart(false, false)
	await from(TraderWay.SETS_OFF + 0.01, 3)
	await wait(0.5)
	var w: Dictionary = rounds.today.camp
	check("in the endless mode it comes with what is new there", not w.is_empty() and w.goods.all(func(id: String) -> bool: return not m.gratis(id)), w)
	for id: String in Worth.for_sale("grocery"):
		if id not in y().owned and not m.has(id):
			y().owned.append(id)
	await from(TraderWay.SETS_OFF + 0.01, 9)
	await wait(0.5)
	check("nothing new: it doesn't come", rounds.today.camp.is_empty() or not rounds.today.camp.goods.any(func(id: String) -> bool: return m.gratis(id)), rounds.today.camp)


# ------------------------------------------------------------ the farmer

func shelves(shop: String) -> Array:
	return m.stalls[shop].shelves.values()


func empty() -> Array:
	var out := []
	for shop: String in FarmerWay.SHOPS:
		for h: Shelf in shelves(shop):
			if h.left < h.most:
				out.append("%s %s %d/%d" % [shop, h.place, h.left, h.most])
	return out


## somebody of the camp is there and sees all of it
func _farmers_morning() -> void:
	await new_cart(false, true)
	await from(5.6, 2)
	var before := empty()
	check("in the morning the village has eaten some of it", before.size() > 5, before.size())
	check("but there is a whole kilo of everything", FarmerWay.SHOPS.all(func(shop: String) -> bool: return shelves(shop).all(func(h: Shelf) -> bool: return h.place.begins_with("free_") or h.left >= h.lot)))
	var b: Stall = m.stalls.grocery
	await stand(b.centre.x, b.centre.y, b._mid)
	var carried := {}
	while CartLine.secs() < FarmerWay.line().plan[-1].t1 and empty():
		await wait(0.5)
		carried[rounds.farmer._carried] = true
		if OS.has_environment("LOUD"):
			print("LINE %.1f carried %d at %.1f leads %s done %s plan %s empty %d" % [CartLine.secs(), rounds.farmer._carried, rounds.farmer._at, rounds.farmer._leads, rounds.done, FarmerWay.line().now(CartLine.secs()), empty().size()])
	print("       all full at %.1f o'clock, %d boxes brought" % [Day.hour, rounds.done.size()])
	check("box after box is carried in", carried.size() > 6, carried.keys())
	check("then everything is full", empty().is_empty(), empty())


func _nobody_there() -> void:
	await stand(0.0, 3.0, Vector3(8, 1, 12))
	await from(5.6, 3)
	check("another morning: some of it is gone again", empty().size() > 5, empty().size())
	day.set_to(13.0, 3)
	await wait(4.0)
	check("nobody was there to see it, and it is full", empty().is_empty(), empty())


## the food from far away: in the free boxes of the shops, as soon as the camp has a place for it
func _far_foods() -> void:
	check("nothing from far away for a camp that can't cook it", FarmerWay.SHOPS.all(func(shop: String) -> bool: return rounds.today.free.get(shop, {}).values().all(func(id: String) -> bool: return m.has(id))), rounds.today.free)
	await new_cart(false, true)
	var given := ["aubergine", "pomegranate", "dill", "rice", "cheese_block", "shrimp", "quail", "tomahawk"]
	(k.get_node("Pantry") as Pantry).bring(given.filter(func(id: String) -> bool: return Pantry.lines().has(id)), true)
	await wait(0.3)
	var far := given.filter(m.has)
	check("travelers have brought crates for food from far away, and they are empty", far.size() > 5 and far.all(func(id: String) -> bool: return Stock.at(k).has(id) == 0.0), far)
	await from(5.6, 2)
	day.set_to(13.0, 2)
	await wait(4.0)
	var what: Dictionary = rounds.today.free
	print("       in the free boxes: ", what)
	var ids := []
	for shop: String in FarmerWay.SHOPS:
		var st: Stall = m.stalls[shop]
		ids.append_array(what[shop].values())
		for spot: String in what[shop]:
			check("the %s has %s in a free box" % [shop, what[shop][spot]], st.shelves[spot].left == st.shelves[spot].most and st._slates[spot][2] == str(Worth.ware(what[shop][spot]).price), [st.shelves[spot].left, st._slates[spot][2]])
	check("every free box is full", ids.size() == 5, what)
	check("every one of them once", ids.all(func(id: String) -> bool: return ids.count(id) == 1), ids)
	day.set_to(TraderWay.SETS_OFF, TraderWay.FIRST)
	await wait(1.0)
	check("nobody comes to a camp without a fire", rounds.today.camp.is_empty() and not Journey.warm(), rounds.today.camp)
	var goods := rounds._for_camp()
	check("the trader has some of it, too, but no meat", goods.filter(func(id: String) -> bool: return Worth.ware(id).shop == "trader").size() == Rounds.FAR and not goods.any(Worth.meat), goods)
