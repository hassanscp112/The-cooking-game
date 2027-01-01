class_name Rounds
extends Node3D
## Who brings food into the land. Every morning the farmer comes to the village with the big cart and fills the shelves of the shops (farmer.gd), and now and then
## the trader comes by the camp with the small one and sells from it (trader.gd, stand.gd). Both go by the clock, so every device knows by itself where they are.
## Only the host says at which moment goods are on their shelves, and so it happens too when nobody is there to see it. A piece of the kitchen, see core/plugs.gd.
##   today                      what is known of this day: {day, free = {grocery = {free_1 = "aubergine"}}, stand = ["rice", ...]}. The host thinks of it, all know it
##   fills(shop, stop)          the goods of one box are on their shelves now

const ASKS := 12                                             # steps of the physics from one look at the clock to the next
const BUYS := 0.45                                           # so much of a shelf the village itself buys on a day, more or less

var kitchen: Kitchen
var farmer: Farmer
var today := {day = 0, free = {}, stand = []}
var done := {}                                               # "grocery 2" -> the day on which that box was brought the last time


func market() -> Market:
	return kitchen.get_node_or_null("Market") as Market


func _ready() -> void:
	_begins.call_deferred()


func _begins() -> void:
	if not FarmerWay.there() or market() == null or market().stalls.is_empty():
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
	if farmer == null or not kitchen.host() or not kitchen.knows() or Engine.get_physics_frames() % ASKS:
		return
	if today.day != Day.number:
		_all(_new_day, [_thinks()])
	var secs := CartLine.secs()
	for w: Dictionary in FarmerWay.line().plan:
		if w.what != "fills":
			continue
		var was := int(done.get("%s %d" % [w.shop, w.stop], 0))
		if was >= Day.number or was == Day.number - 1 and secs < w.fill:
			continue
		if secs >= w.fill and secs < w.fill + 8.0 and farmer.brings(w.shop, w.stop):      # it is on its way in with that box: then when it is there
			continue
		fills(w.shop, w.stop)


## The host: this box is on the shelves
func fills(shop: String, stop: int) -> void:
	done["%s %d" % [shop, stop]] = Day.number
	_all(_was_here, [shop, stop, Day.number])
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
	var out := {day = Day.number, free = {}, stand = [], buys = {}}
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
	var out := list.filter(func(id: String) -> bool: return market().has(id))
	var st := Stock.at(kitchen)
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
	for shop: String in w.get("free", {}):
		if market() and market().stalls.has(shop):
			market().stalls[shop].will_have(w.free[shop])


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


# ------------------------------------------------------------ the save, and friends who come later

func keep() -> Dictionary:
	return {done = done, today = today}


func kept(w: Dictionary) -> void:
	done = (w.get("done", {}) as Dictionary).duplicate()
	for k: String in done:
		done[k] = int(done[k])
	if w.get("today", {}).has("day"):
		w.today.day = int(w.today.day)
		_knows(w.today)


func pack() -> Dictionary:
	return keep()


func unpack(w: Dictionary) -> void:
	done = {}
	_knows({day = 0, free = {}, stand = []})
	kept(w)
	if farmer:
		farmer.sets_out()
