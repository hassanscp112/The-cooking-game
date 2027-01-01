class_name Rounds
extends Node3D
## Who fills the shelves of the village. Every morning the trader comes with the handcart and carries it all in (trader.gd); the host says at which moment the
## goods of a box are on their shelves, by the clock, and so it happens too when nobody is there to see it. A piece of the kitchen, see core/plugs.gd.
##   today                      what is known of this day: {day, free = {grocery = {free_1 = "aubergine"}}, stand = ["rice", ...]}. The host thinks of it, all know it
##   fills(shop, stop)          the goods of one box are on their shelves now

const ASKS := 12                                             # steps of the physics from one look at the clock to the next
const BOXES := 8

var kitchen: Kitchen
var trader: Trader
var stand: Stand
var today := {day = 0, free = {}, stand = []}
var done := {}                                               # "grocery 2" -> the day on which that box was brought the last time
var _after := {}                                             # a box in the hands of the one everybody sees: its goods wait for that


func market() -> Market:
	return kitchen.get_node_or_null("Market") as Market


func _ready() -> void:
	_begins.call_deferred()


func _begins() -> void:
	if not TraderWay.there() or market() == null or market().stalls.is_empty():
		return
	for shop: String in TraderWay.SHOPS:
		if market().stalls.has(shop):
			TraderWay.finds_stops(shop, market().stalls[shop].spots_of_all())
	trader = Trader.new(520)
	trader.rounds = self
	trader.dress(Figure.build(Trader.KIND), Trader.KIND)
	trader.kitchen = kitchen
	add_child(trader)
	trader.sets_out()


## with the cart to the camp today?
func camp() -> bool:
	return TraderWay.to_camp(Day.number) and not today.stand.is_empty()


func plan() -> Array:
	return TraderWay.plan(camp())


func _physics_process(_dt: float) -> void:
	if trader == null or not kitchen.host() or not kitchen.knows() or Engine.get_physics_frames() % ASKS:
		return
	if today.day != Day.number:
		_all(_new_day, [_thinks()])
	var secs := TraderWay.secs()
	for w: Dictionary in TraderWay.plan(false):              # the shops come before the camp: their times are the same on every day
		if w.what != "fills":
			continue
		var key := "%s %d" % [w.shop, w.stop]
		var was := int(done.get(key, 0))
		if was >= Day.number or was == Day.number - 1 and secs < w.fill:
			continue
		if secs >= w.fill and secs < w.fill + 6.0 and trader.brings(w.shop, w.stop):      # it is on its way in with that box: then when it is there
			continue
		fills(w.shop, w.stop)


## The host: this box is on the shelves
func fills(shop: String, stop: int) -> void:
	done["%s %d" % [shop, stop]] = Day.number
	var s: Stall = market().stalls.get(shop)
	var list := TraderWay.stops(shop)
	if s == null or stop >= list.size():
		return
	var n := {}
	for place: String in list[stop].places:
		var shelf: Shelf = s.at_place(place)
		if shelf and shelf.left < shelf.most and not Worth.ware(shelf.id).has("gift") and not Worth.ware(shelf.id).has("cut"):
			n[shelf.place] = shelf.most - shelf.left
	if n:
		market().all(market().fills, [shop, n, stop])
	_all(_was_here, [shop, stop, Day.number])


@rpc("authority", "reliable")
func _was_here(shop: String, stop: int, day: int) -> void:
	done["%s %d" % [shop, stop]] = day


# ------------------------------------------------------------ what it has from far away

## What only travelers have brought so far and the camp has a place for: of that the trader has more, first what is the least there. On an empty place in a
## shop lies one of these, and on the cart at the camp as many as there are
func _thinks() -> Dictionary:
	var far := Worth.for_sale("trader").filter(func(id: String) -> bool: return market().has(id))
	var share := func(id: String) -> float:
		var st := Stock.at(kitchen)
		return st.has(id) / maxf(1.0, st.most(id)) if Stock.counts else 0.5
	var order := {}
	for i in far.size():
		order[far[i]] = share.call(far[i]) + 0.001 * ((i + Day.number * 5) % far.size())      # as little of several: every day another one is first
	far.sort_custom(func(a: String, b: String) -> bool: return order[a] < order[b])
	var out := {day = Day.number, free = {}, stand = []}
	var rest := far.duplicate()
	for shop: String in market().stalls:
		var s: Stall = market().stalls[shop]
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
	if TraderWay.to_camp(Day.number):
		out.stand = _for_camp(far)
	return out


## Eight boxes: four of what comes from far away, or as many as there are, and the rest of what the camp is short of
func _for_camp(far: Array) -> Array:
	var near := Worth.for_sale("grocery").filter(func(id: String) -> bool: return not market().gratis(id))
	if not Stock.counts:
		far = []                                             # there nothing runs out: it comes as long as it has something new
	var st := Stock.at(kitchen)
	var key := {}
	for i in near.size():
		key[near[i]] = (st.has(near[i]) / maxf(1.0, st.most(near[i])) if market().has(near[i]) else 0.6) + 0.002 * ((i + Day.number * 7) % near.size())
	near.sort_custom(func(a: String, b: String) -> bool: return key[a] < key[b])
	var out := far.slice(0, 4)
	out.append_array(near.slice(0, BOXES - out.size()))
	return out


@rpc("authority", "reliable")
func _new_day(w: Dictionary) -> void:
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
	if w.get("today", {}).has("day"):
		_new_day(w.today)


func pack() -> Dictionary:
	return keep()


func unpack(w: Dictionary) -> void:
	done = {}
	today = {day = 0, free = {}, stand = []}
	kept(w)
	if trader:
		trader.sets_out()


## what lies in this box on the way to the camp, and there
func goods(box: int) -> Array:
	return ["ware_" + today.stand[box]] if box < today.stand.size() else []
