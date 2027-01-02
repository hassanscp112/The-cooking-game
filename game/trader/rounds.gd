class_name Rounds
extends Node3D
## Who brings food into the land. Every morning the farmer comes to the village with the big cart and fills the shelves of the shops (farmer.gd), and now and then
## the trader comes by the camp with the small one and sells from it (trader.gd, stand.gd). Both go by the clock, so every device knows by itself where they are.
## Only the host says at which moment goods are on their shelves, and so it happens too when nobody is there to see it. A piece of the kitchen, see core/plugs.gd.
##   today                      what is known of this day: {day, free = {grocery = {free_1 = "aubergine"}}, camp = {...}}. The host thinks of it, all know it
##   today.camp                 {} as long as the trader doesn't come to the camp today. Otherwise {goods = ["rice", ...], at, open, left}: it set off at this second of the
##                              day, its boxes are for sale, and it went at that one (-1: not yet). Then also {has, basket}: what it takes along
##   fills(shop, stop)          the goods of one box are on their shelves now

const ASKS := 12                                             # steps of the physics from one look at the clock to the next
const BUYS := 0.45                                           # so much of a shelf the village itself buys on a day, more or less

var kitchen: Kitchen
var farmer: Farmer
var trader: Trader
var today := {day = 0, free = {}, camp = {}}
var came := 0                                                # the last day on which the trader was here
var done := {}                                               # "grocery 2" -> the day on which that box was brought the last time


func market() -> Market:
	return kitchen.get_node_or_null("Market") as Market


func _ready() -> void:
	_begins.call_deferred()


func _begins() -> void:
	if market() == null:
		return
	trader = Trader.new(530)
	trader.rounds = self
	trader.dress(Figure.build(Trader.KIND), Trader.KIND)
	trader.kitchen = kitchen
	add_child(trader)
	trader.stays_away()
	_camp_is()
	if not FarmerWay.there() or market().stalls.is_empty():
		return
	for shop: String in FarmerWay.SHOPS:
		if market().stalls.has(shop):
			FarmerWay.finds_stops(shop, market().stalls[shop].spots_of_all())
	farmer = Farmer.new(520)
	farmer.rounds = self
	farmer.dress(Figure.build(Farmer.KIND), Farmer.KIND)
	farmer.kitchen = kitchen
	add_child(farmer)
	farmer.sets_out()


func _physics_process(_dt: float) -> void:
	if trader == null or not kitchen.host() or not kitchen.knows() or Engine.get_physics_frames() % ASKS:
		return
	if today.day != Day.number:
		_ends_day()
		_all(_new_day, [_thinks()])
	_minds_trader()
	if farmer:
		_minds_farmer()


## The farmer has been here with everything of the day before, also when the clock has made a jump, or nobody has looked
func _ends_day() -> void:
	for w: Dictionary in FarmerWay.line().plan if farmer else []:
		if w.what == "fills" and done.get("%s %d" % [w.shop, w.stop], 0) != Day.number - 1:
			fills(w.shop, w.stop, Day.number - 1)


func _minds_farmer() -> void:
	var secs := CartLine.secs()
	for w: Dictionary in FarmerWay.line().plan:
		if w.what != "fills" or secs < w.fill or done.get("%s %d" % [w.shop, w.stop], 0) == Day.number:
			continue
		if secs < w.fill + 8.0 and farmer.brings(w.shop, w.stop):      # it is on its way in with that box: then when it is there
			continue
		fills(w.shop, w.stop)


## The host: this box is on the shelves
func fills(shop: String, stop: int, day := Day.number) -> void:
	_all(_was_here, [shop, stop, day])
	var s: Stall = market().stalls.get(shop)
	var list := FarmerWay.stops(shop)
	if s == null or stop >= list.size():
		return
	var n := {}
	for place: String in list[stop].places:
		var shelf: Shelf = s.at_place(place)
		if shelf and shelf.left < shelf.most:
			n[place] = shelf.most - shelf.left
	if n:
		market().all(market().fills, [shop, n, stop])


@rpc("authority", "reliable")
func _was_here(shop: String, stop: int, day: int) -> void:
	done["%s %d" % [shop, stop]] = day


# ------------------------------------------------------------ what this day is like

## What comes from far away and the camp has a place for: in the free boxes of the shops lies some of it, first what the camp has the least of
func _thinks() -> Dictionary:
	var out := {day = Day.number, free = {}, camp = {}, buys = {}}
	var far := by_need(Worth.for_sale("trader"))
	var rest := far.duplicate()
	for shop: String in FarmerWay.SHOPS:
		var s: Stall = market().stalls.get(shop)
		if s == null:
			continue
		var on := {}
		for spot: String in s.free_spots():
			var now: Shelf = s.at_place(spot)
			if now and now.left > 0:                         # nobody has bought it: it stays
				on[spot] = now.id
				rest.erase(now.id)
				continue
			for id: String in rest:
				if s.suits(id):
					on[spot] = id
					rest.erase(id)
					break
		out.free[shop] = on
		out.buys[shop] = _village_buys(s)
	return out


## These, of which the camp has a place for, what it is short of first. Every day another one is first among equals
func by_need(list: Array) -> Array:
	var st := Stock.at(kitchen)
	var out := list.filter(func(id: String) -> bool: return market().has(id) and (not Worth.tagged(id) or Worth.ware(id).has("gift") or st.room(id) >= float(Worth.ware(id).lot)))      # no tag of a sheep while one still lies there
	var need := {}
	for i in out.size():
		need[out[i]] = (st.has(out[i]) / maxf(1.0, st.most(out[i])) if Stock.counts else 0.5) + 0.002 * ((i + Day.number * 5) % out.size())
	out.sort_custom(func(a: String, b: String) -> bool: return need[a] < need[b])
	return out


## The people of the village eat, too. Whole kilos of everything, and one always stays
func _village_buys(s: Stall) -> Dictionary:
	var out := {}
	var n := s.counts()
	for place: String in n:
		var shelf: Shelf = s.at_place(place)
		if place.begins_with("free_"):
			continue
		var lots: int = n[place] / shelf.lot
		var some := mini(roundi(shelf.most / shelf.lot * BUYS * (0.5 + fposmod(hash(place) * 0.37 + Day.number * 0.618, 1.0))), lots - 1)
		if some > 0:
			out[place] = -some * shelf.lot
	return out


@rpc("authority", "reliable")
func _new_day(w: Dictionary) -> void:
	_knows(w)
	for shop: String in w.buys:
		if w.buys[shop] and market() and market().stalls.has(shop):
			market().stalls[shop].on_filled(w.buys[shop])


func _knows(w: Dictionary) -> void:
	today = w
	if not w.has("camp"):
		w.camp = {}
	_camp_is()
	for shop: String in w.get("free", {}):
		if market() and market().stalls.has(shop):
			market().stalls[shop].will_have(w.free[shop])


# ------------------------------------------------------------ the trader at the camp

const BOXES := 10
const FAR := 4                                               # of these so many at most are for what comes from far away,
const BAGS := 3                                              # and so many for what stands in bags and pots


## Does it come today, does it open, does it go on? The host says so
func _minds_trader() -> void:
	var secs := CartLine.secs()
	var c: Dictionary = today.camp
	if c.is_empty():
		if Day.number >= (came + TraderWay.EVERY if came else TraderWay.FIRST) and Day.hour >= TraderWay.SETS_OFF and Day.hour < TraderWay.LATE and _is_camp():
			var goods := _for_camp()
			if goods:
				_all(_trader_comes, [goods, secs, Day.number])
	elif c.left >= 0.0:
		return
	elif not c.open:
		if trader.is_there():
			_all(_trader_opens, [])
	elif Day.hour >= TraderWay.GOES or Day.hour < Day.PARTS.morning[0] or _sold_out():
		var s: Stall = market().stalls.get("trader")
		if s == null or s._in.is_empty() and s.sum() == 0 or Day.hour >= TraderWay.SURELY:
			if s:
				s.gives_up()
			_all(_trader_goes, [secs, s.counts() if s else {}, s != null and s.basket_back()])


## somebody lives here: nobody sells to a cold fireplace. And no kitchen cart is for sale there, that stands at the same place
func _is_camp() -> bool:
	var j := kitchen.get_node_or_null("Journey") as Journey
	return Journey.warm() and not kitchen.cooks.is_empty() and not (Journey.on and j and j.kitchen_cart.stage in [KitchenComes.COMES, KitchenComes.WAITS])


## is its cart in the camp, or on the road just before or behind it?
func near_camp() -> bool:
	var c: Dictionary = today.camp
	return not c.is_empty() and (c.left < 0.0 or CartLine.secs() < c.left + 40.0)


func _sold_out() -> bool:
	var s: Stall = market().stalls.get("trader")
	return s != null and s.counts().values().all(func(n: int) -> bool: return n == 0)


## Ten boxes, most of them full of vegetables: a few of what comes from far away, if the camp has a place for it, and the rest of what it is short of. Bags and pots
## stand in the row behind. Where nothing runs out it has only what is new there, and if there is nothing new it doesn't come. Meat it leaves to the butcher
func _for_camp() -> Array:
	var near := Worth.for_sale("grocery").filter(func(id: String) -> bool: return not market().gratis(id) and Cards.all.has("ware_" + id) and (not Worth.ware(id).has("station") or market().has(id)))
	var far := by_need(Worth.for_sale("trader")).filter(func(id: String) -> bool: return not Worth.meat(id)) if Stock.counts else []
	var st := Stock.at(kitchen)
	var need := {}
	for i in near.size():
		need[near[i]] = (st.has(near[i]) / maxf(1.0, st.most(near[i])) if Stock.counts and market().has(near[i]) else 0.6) + 0.002 * ((i + Day.number * 7) % near.size())
	near.sort_custom(func(a: String, b: String) -> bool: return need[a] < need[b])
	var loose := []
	var stand := []
	for id: String in far.slice(0, FAR) + near:
		var into := loose if Foods.has(id) else stand
		if loose.size() + stand.size() < BOXES and (into == loose or stand.size() < BAGS):
			into.append(id)
	return loose + stand


func is_open() -> bool:
	return today.camp.get("open", false) and today.camp.left < 0.0


@rpc("authority", "reliable")
func _trader_comes(goods: Array, at: float, day: int) -> void:
	came = day
	today.camp = {goods = goods, at = at, open = false, left = -1.0, lent = -1}      # lent: the number of its basket, as the host knows it
	_camp_is()


@rpc("authority", "reliable")
func _trader_opens() -> void:
	today.camp.open = true
	market()._told.erase("trader")
	_camp_is()


@rpc("authority", "reliable")
func _trader_goes(at: float, n: Dictionary, basket: bool) -> void:
	today.camp.left = at
	today.camp.has = n
	today.camp.basket = basket                               # somebody may have it at the camp
	_camp_is()


var _was := {}

## Everything at the camp as `today.camp` says it
func _camp_is() -> void:
	if trader == null:
		return
	var c: Dictionary = today.camp
	var m := market()
	if c.is_empty():
		m.close_stall("trader")
		_was = {}
		trader.stays_away()
		return
	TraderWay.sells(c.at, c.left)
	if _was.is_empty() or _was.goods != c.goods or _was.at != c.at:
		m.close_stall("trader")
		trader.comes_with(c.goods)
	_was = {goods = c.goods.duplicate(), at = c.at}
	var s := trader.stand
	if is_open() and not m.stalls.has("trader"):
		trader.has_to_be_there()
		s.stands(true)
		s.shows(false)
		m.open_stall("trader", s, trader.keeper)
	elif not is_open():
		m.close_stall("trader")
		s.stands(false, c.get("basket", true))
		s.shows(true, c.get("has", {}))


## it stands behind its scale now, and is told what happens
func has_keeper(k: KeeperTrader) -> void:
	if market().stalls.has("trader"):
		market().stalls.trader.keeper = k


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


# ------------------------------------------------------------ the save, and friends who come later

func keep() -> Dictionary:
	return {done = done, today = today, came = came}


func kept(w: Dictionary) -> void:
	done = (w.get("done", {}) as Dictionary).duplicate()
	for k: String in done:
		done[k] = int(done[k])
	came = int(w.get("came", 0))
	if w.get("today", {}).has("day"):
		w.today.day = int(w.today.day)
		_knows((w.today as Dictionary).duplicate(true))


func pack() -> Dictionary:
	return keep()


func unpack(w: Dictionary) -> void:
	done = {}
	_knows({day = 0, free = {grocery = {}, butcher = {}}, camp = {}})      # nothing of another cart's day is left
	kept(w)
	if farmer:
		farmer.sets_out()
