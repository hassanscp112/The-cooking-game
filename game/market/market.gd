class_name Market
extends Acts
## The shops of the village: what is on their shelves, what lies on the balance, what is paid. A piece of the kitchen, see core/plugs.gd.
## What a hand takes off a shelf or puts back there are small deeds, see wood/acts.gd. All else the host decides, and every device plays it by itself.
##
## Everything in a shop is there as often as one sees it. What a cook carries and hasn't paid is a thing of its own, "ware_tomato": nobody can cook with that.
## Paid, it is a tomato like any other, and a flask of oil is "bag_oil", closed until it is emptied into the cruet at the cart, see stock/README.md.
##
##   open_stall("grocery", root, keeper)     a shop is there: `root` holds its empty nodes, see stall.gd for their names. Every device calls it.
##                                           `keeper` may be null; it is told what happens, see Stall.tell()
##   close_stall("grocery")                  it is gone again
##   hours("grocery")                        0 shut, 1 open, in between while the shutters move. For shutters, lamps and chimneys
##   Worth.cost("garlic", 4)                 what so many cost. has("garlic"): the cart has a crate for it already. gratis("garlic"): it costs nothing any more
##   bought(id)                              signal, everywhere

signal bought(id: String)

const FIRST := 36200                                         # numbers of what lies on the shelves, see Numbers in README.md
const LAST := 36999
const OPENS := 6.0                                           # the hours of the shops
const SHUTS := 21.0
const MOVES := 0.35                                          # so long the shutters take, in hours
const FILLED := preload("res://market/filled.gd")
const BAG := 0.64                                            # a bag of lentils beside the sack they stand in at the cart
const WOOD := 0.038                                          # the top of a cutting board over its zero, and a hair
const TAG := preload("res://market/tag.gd")
const MODEL := "res://market/art/market.glb"
const PAINT := "res://market/art/market.png"

var stalls := {}                                             # name -> Stall
var _next := FIRST
var _told := {}                                              # what is known of shops this device hasn't opened yet
var _asked := 0                                              # coins the host hasn't answered yet
var _cut_sold := 0                                           # the day on which the last one was sold


func _init() -> void:
	_cards()


func _ready() -> void:
	_moves_in.call_deferred()


## The village stands behind the east gate: its shops open, and behind each counter is somebody. Every device does that by itself
func _moves_in() -> void:
	var v := get_tree().root.find_child("Village", true, false) as Village
	if v == null:
		return
	for shop: String in v.shops:
		v.shops[shop].set("kitchen", kitchen)                  # what hangs there swings when a cook walks past
		open_stall(shop, v.shops[shop], Keeper.for_shop(shop, v.shops[shop], kitchen))


## What lies in a shop and isn't paid has a card of its own, and a closed bag of lentils too
static func _cards() -> void:
	for id: String in Worth.WARES:
		var w: Dictionary = Worth.WARES[id]
		var kind := "ware_" + id
		if Cards.all.has(kind):
			continue
		if Worth.tagged(id):
			if w.has("tag") and not Cards.all.has(id):       # no such animal in the game
				continue
			var big: float = TAG.BIG if w.has("tag") else 1.0
			Cards.all[kind] = {called = w.get("called", w.get("tag")), model = "Tag", file = MODEL, paint = PAINT, mass = 0.12, sound = "wood", trug = true,
				solid = [{box = Vector3.ZERO, half = Vector3(0.056, 0.039, 0.008) * big}], grips = [{edge = Vector2(0.056, 0.008) * big, y = 0.0}]}
			if w.has("tag"):
				Cards.all[kind].merge({own = (TAG as Script).resource_path, sells = id})
			continue
		var thing := Worth.vessel(id)
		if thing:
			var c: Dictionary = (Plugs.lines("cards").get(thing, Cards.all.get(thing, {})) as Dictionary).duplicate()
			if c.is_empty():
				continue
			for k: String in ["dry", "holds", "filled", "grains", "refills", "spout", "most", "stocked", "box", "heap"]:      # they are closed: what is in them comes out at the cart
				c.erase(k)
			if c.has("two") or c.model == "Clay_Jug":        # a bag is a small sack, and that jug a small jug
				c.erase("two")
				c.scale = float(c.get("scale", 1.0)) * BAG
				c.mass = float(c.mass) * 0.4
			c.called = c.get("called", Names.said(id))
			if id == "honey":
				c.own = "res://market/honey.gd"
			elif FILLED.suits(c, id):                        # one sees what is in it
				c.own = "res://market/filled.gd"
				c.sells = id
			c.trug = true                                    # and all of them fit into the basket
			Cards.all[kind] = c
			Cards.all["bag_" + id] = c.duplicate()
		elif Foods.has(id):
			_as_ware(id)
		elif Cards.all.has(id):                              # an egg: no food yet for a knife
			var it: Dictionary = Cards.all[id].duplicate()
			it.erase("own")
			it.erase("goes_in")
			it.called = Names.said(id)
			it.trug = true
			Cards.all[kind] = it
	for c: Array in Worth.CUTS:
		if Cards.all.has(c[0]) and not Cards.all.has("ware_" + c[0]):
			_as_ware(c[0])


static func _as_ware(food: String) -> void:
	var it: Dictionary = Cards.all[food].duplicate()
	it.own = "res://market/cut.gd"
	it.called = Names.said(food)
	it.trug = true
	it.erase("food")
	it.erase("goes_in")
	Cards.all["ware_" + food] = it


## what it is once it is paid, "" if nothing of it is left in the hand: a station waits at the cart, and where nothing runs out the flask there is full
static func paid_kind(id: String) -> String:
	return "" if Worth.tagged(id) or Worth.vessel(id) and not Stock.counts else own_kind(id)


## what it is when it is yours
static func own_kind(id: String) -> String:
	return "bag_" + id if Worth.vessel(id) else id


## is there a crate or a jar for it at the cart already, or that station?
func has(id: String) -> bool:
	var w := Worth.ware(id)
	var g := gifts()
	if w.is_empty() or g == null or w.has("cut"):
		return false
	if not w.has("gift"):
		var p := kitchen.get_node_or_null("Pantry") as Pantry
		if w.has("station"):                                 # its place is at a station. Where nothing runs out it is always full there
			return not Stock.counts or kitchen.has_node("Stock") and Stock.at(kitchen).place(id) != null
		return p != null and (p.has(id) or w.has("thing") and not Pantry.lines().has(id) and not kitchen.of(w.thing).is_empty())
	return w.gift in g.owned or g.slot_of(w.gift) >= g.BY_ROAD or g.everything and Gifts.big(Worth.gift(w.gift))


## then it costs nothing any more. On a journey that is never so
func gratis(id: String) -> bool:
	return not Stock.counts and has(id) and not Worth.ware(id).has("gift")


## is this from a shop, and not paid?
func strange(it: Item) -> bool:
	return it.kind.begins_with("ware_")


func gather() -> Gather:
	return kitchen.get_node_or_null("Gather") as Gather


## the shop this cook is in
func shop_of(c: Cook) -> Stall:
	for s: Stall in stalls.values():
		if s.is_in(c):
			return s
	return null


## Room in this basket for so many more of these? Where nothing runs out, what is bought and has a full crate at the cart by now goes out of it first
func makes_room(t: Trug, kind: String, n := 1) -> bool:
	while not t.holds(kind, n):
		var old := t.things.filter(func(e: Dictionary) -> bool: return _spare(e.kind))
		if old.is_empty():
			return false
		act("goes_out", [t.id, old[0].kind])
	return true


func could_have_room(t: Trug, kind: String, n := 1) -> bool:
	return t.holds(kind, n) or t.things.any(func(e: Dictionary) -> bool: return _spare(e.kind)) and t.holds(kind, n, _spare)


func _spare(kind: String) -> bool:
	return not kind.begins_with("ware_") and Worth.WARES.has(kind.trim_prefix("bag_")) and gratis(kind.trim_prefix("bag_"))


func _do_goes_out(_who: int, trug: int, kind: String) -> void:
	var t := kitchen.thing(trug) as Trug
	if t:
		t.pop(kind)


# ------------------------------------------------------------ off the shelf, and back on it

func shelf(shop: String, place: String) -> Shelf:
	return stalls[shop].shelves.get(place) if stalls.has(shop) else null


## so many of them, into this basket, one after the other
func _do_takes(_who: int, shop: String, place: String, trug: int, n: int) -> void:
	var s := shelf(shop, place)
	var t := kitchen.thing(trug) as Trug
	if s == null or t == null or n < 1 or n > 24:
		return
	var kind := own_kind(s.id) if gratis(s.id) else s.kind
	var from := s.tops(n)
	s.by(-n)
	stalls[shop].changed()
	for i in n:
		gather()._throw(kind, from[i], t, PackedByteArray(), 0.055 * i)


## one of them, as a thing of its own for the hand
func _do_hands(who: int, shop: String, place: String, id: int) -> void:
	var s := shelf(shop, place)
	if s == null or kitchen.thing(id):
		return
	var at := s.tops(1)[0]
	s.by(-1)
	stalls[shop].changed()
	var it := kitchen.make(own_kind(s.id) if gratis(s.id) else s.kind, id, at)
	it.set_boss(who)
	it.shelve(true)
	it.reset_physics_interpolation()


## so many out of this basket, where they lay
func _do_puts_back(_who: int, shop: String, place: String, trug: int, n: int) -> void:
	var s := shelf(shop, place)
	var t := kitchen.thing(trug) as Trug
	if s == null or t == null or n < 1 or n > 24:
		return
	var to := s.spots(n)
	for i in n:
		var e := t.pop(s.kind)
		if e.is_empty():
			break
		s.coming += 1
		s.by(1)
		Toss.at(kitchen).go(s.kind, t.global_transform * t.place(e), func() -> Transform3D: return to[i], 0.055 * i, func() -> void:
			s.coming -= 1
			s.show_it()
			Sfx.play("soft", to[i].origin, 0.35, randf_range(0.9, 1.15)))
	stalls[shop].changed()


## and one out of the hand, that has it there already
func _do_lays_back(_who: int, shop: String, place: String, id: int) -> void:
	var s := shelf(shop, place)
	var it := kitchen.thing(id)
	if s == null or it == null:
		return
	kitchen.remove_item(id)
	s.by(1)
	stalls[shop].changed()


## A basket of this shop's stands by its door, for whoever has none
@rpc("authority", "reliable")
func lends(id: int, at: Transform3D) -> void:
	if kitchen.thing(id) == null:
		var t := kitchen.make("trug", id, at) as Trug
		t.lay(at, false)
		t._t = 9.0


## the baskets the shops have lent
func lent() -> Array:
	return gather().trugs().filter(func(t: Trug) -> bool: return t.id >= FIRST and t.id <= LAST) if gather() else []


## Somebody left an empty one lying about: it is gone, and the next one stands by the door. Today's cut in it goes to the cart
func takes_back(t: Trug) -> void:
	for e: Dictionary in t.things:
		if (e.kind as String).begins_with("cut_"):
			all(hands_over, [e.kind, kitchen.new_id(), cut_home(e.kind)])
	kitchen.vanish(t)


## What the butcher has today and nobody has bought yet, "" if it is gone
func cut() -> String:
	return Worth.cut_of(Day.number) if _cut_sold != Day.number else ""


func evening() -> Evening:
	return kitchen.get_node_or_null("Evening") as Evening


func gifts() -> Gifts:
	return evening().gifts if evening() else null


func open_stall(shop: String, root: Node3D, keeper: Object = null) -> Stall:
	close_stall(shop)
	var s := Stall.new()
	s.name = "Stall_" + shop
	s.market = self
	s.kitchen = kitchen
	s.shop = shop
	s.root = root
	s.keeper = keeper
	stalls[shop] = s
	add_child(s)
	if _told.has(shop):                                      # somebody has already said how it is there
		s.unpack(_told[shop])
		_told.erase(shop)
	return s


func close_stall(shop: String) -> void:
	if stalls.has(shop):
		stalls[shop].leave()
		stalls[shop].name = "Old"
		stalls[shop].queue_free()
		stalls.erase(shop)


func hours(shop: String) -> float:
	return stalls[shop].open if stalls.has(shop) else hours_at(Day.hour)


static func hours_at(h: float) -> float:
	return smoothstep(OPENS - MOVES, OPENS, h) * (1.0 - smoothstep(SHUTS, SHUTS + MOVES, h))


## All cooks are in the village: then nobody new sets off for the cart, and a trip never costs a customer
func nobody_at_the_cart() -> bool:
	return stalls.values().any(func(s: Stall) -> bool: return not s.by_cart) and not kitchen.cooks.is_empty() and kitchen.cooks.values().all(func(c: Cook) -> bool:
		return stalls.values().any(func(s: Stall) -> bool: return not s.by_cart and s.centre.distance_to(c.place) < c.place.length()))


func number() -> int:
	for i in LAST - FIRST + 1:
		_next = _next + 1 if _next < LAST else FIRST
		if not kitchen.by_id.has(_next):
			break
	return _next


func all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


# ------------------------------------------------------------ what the host says to everybody. A shop somebody hasn't loaded yet hears it later, see pack()

## So many more (or less) lie on each of these places: the farmer has been here with the box for this `stop`, the village has bought something, a tag hangs
## there again. Steps, and not how many there are: somebody may take one in the same moment
@rpc("authority", "reliable")
func fills(shop: String, n: Dictionary, stop := -1) -> void:
	if stalls.has(shop):
		stalls[shop].on_filled(n, stop)


@rpc("authority", "reliable")
func lies(shop: String, ids: Dictionary) -> void:
	if stalls.has(shop):
		stalls[shop].on_lies(ids)


@rpc("authority", "reliable")
func paid(shop: String, n: int, all_in: int, left: int) -> void:
	if evening():
		evening().coins = left
		evening().purse.tell(left)
	if stalls.has(shop):
		stalls[shop].on_paid(n, all_in)


## `first`: those the cart has no crate for yet. The host says which, for the others may have the crate before they hear of this
@rpc("authority", "reliable")
func sold(shop: String, ids: Dictionary, first: Array) -> void:
	var g := gifts()
	for id: String in ids:
		if Worth.ware(id).has("cut"):
			_cut_sold = Day.number
		elif g and not Worth.ware(id).has("gift"):
			if id in first:                                  # a crate for it at the cart
				if Worth.BOUGHT + id not in g.owned:
					g.owned.append(Worth.BOUGHT + id)
				g.give(Worth.gift(Worth.BOUGHT + id), PackedInt32Array())
		bought.emit(id)
	if stalls.has(shop):
		stalls[shop].on_sold(ids)


## The keeper hands it over: from now on it is food like any other. In the basket it is that by itself, see Stall.on_sold()
@rpc("authority", "reliable")
func hands_over(kind: String, id: int, at: Transform3D) -> void:
	if kitchen.thing(id) == null:
		var it := kitchen.make(kind, id, at)
		if kind.begins_with("cut_"):
			it.home = cut_home(kind)


## Where one goes that somebody forgot, in the shop or on the way: onto the second cutting board, wherever that is, along it and right on the wood, for a
## round hen that falls rolls off. If another one lies there, onto the first board, and a new cart, which has only that one, has room beside the bowls. Nobody
## loses what is paid
func cut_home(kind: String) -> Transform3D:
	var spots: Array[Transform3D] = []
	for it in kitchen.items:
		if it.kind == "board" and it.holders.is_empty():
			spots.push_front(Transform3D(Basis(Vector3.UP, it.global_rotation.y + PI * 0.5), it.global_position + Vector3.UP * WOOD))
	spots.append(Transform3D(Basis(), Vector3(0.62, Kitchen.TOP + 0.004, Places.front("bowls"))))
	var free := spots.filter(func(t: Transform3D) -> bool: return not _taken(t.origin))
	return (free[0] if free else spots[0].translated(Vector3.UP * 0.2)) * Stall.lying(kind)


func _taken(p: Vector3) -> bool:
	return kitchen.items.any(func(it: Item) -> bool: return it is Food and it.kind.begins_with("cut_") and it.global_position.distance_to(p) < 0.24)


## whoever has it: it lies there and doesn't roll
func brings_home(it: Item) -> void:
	it.home = cut_home(it.kind)
	it.global_transform = it.home
	it.linear_velocity = Vector3.ZERO
	it.angular_velocity = Vector3.ZERO
	it.reset_physics_interpolation()
	it.sleeping = true
	Sfx.play("soft", it.home.origin, 0.5)


## What is unpaid and leaves the shop is back on its shelf: out of a basket, or a thing by itself. `n`: so many more on each place
@rpc("authority", "reliable")
func back(shop: String, trug: int, kinds: Array, n: Dictionary) -> void:
	var t := kitchen.thing(trug) as Trug
	for k: String in kinds if t else []:
		while t.pop(k):
			pass
	if stalls.has(shop):
		stalls[shop].on_back(t.global_position if t else Vector3.INF, n)


## It is paid, and somebody has forgotten it: it is brought to the cart, into its crate. Only the host does that
func carried_home(it: Item) -> void:
	var id := it.kind.trim_prefix("bag_")
	if it.kind.begins_with("cut_"):
		brings_home(it)
		return
	Stock.at(kitchen).gets(id, float(Worth.ware(id).get("lot", 1)) if it.kind.begins_with("bag_") else 1.0)
	kitchen.vanish(it, true)


# ------------------------------------------------------------ paying

## `n` coins out of the purse into the bowl
func pay(s: Stall, n: int) -> void:
	if kitchen.host():
		s.take(n)
	elif kitchen.linked():
		_asked += n
		_ask_pay.rpc_id(1, s.shop, n)


@rpc("any_peer", "reliable")
func _ask_pay(shop: String, n: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if kitchen.host() and kitchen.cooks.has(who):
		if stalls.has(shop) and n > 0:
			stalls[shop].take(n)
		_heard.rpc_id(who, n)


@rpc("authority", "reliable")
func _heard(n: int) -> void:
	_asked = maxi(0, _asked - n)


## coins this device may still give away, and those a shop still wants from it
func purse() -> int:
	return maxi(0, evening().coins - _asked) if evening() else 0


func owing(s: Stall) -> int:
	return maxi(0, s.left() - _asked)


## This cook takes the purse off the counter, or puts it back. `empty`: there was nothing in it
func lift(s: Stall, up: bool, empty := false) -> void:
	_lifted(s.shop, kitchen.me() if up else 0, empty)
	if kitchen.host():
		if multiplayer.get_peers() and kitchen.linked():
			_lifted.rpc(s.shop, kitchen.me() if up else 0, empty)
	elif kitchen.linked():
		_ask_lift.rpc_id(1, s.shop, up, empty)


@rpc("any_peer", "reliable")
func _ask_lift(shop: String, up: bool, empty: bool) -> void:
	var who := multiplayer.get_remote_sender_id()
	if kitchen.host() and kitchen.cooks.has(who) and stalls.has(shop) and (up or stalls[shop].payer == who):
		_lifted(shop, who if up else 0, empty)
		_lifted.rpc(shop, who if up else 0, empty)


@rpc("authority", "reliable")
func _lifted(shop: String, who: int, empty: bool) -> void:
	if stalls.has(shop):
		stalls[shop].on_lifted(who, empty)


## coins in all bowls: they still belong to the cooks
func inside() -> int:
	return stalls.values().reduce(func(n: int, s: Stall) -> int: return n + s.inside, 0)


# ------------------------------------------------------------ the save: a piece one didn't cook keeps until one does, also with another version of the game

func keep() -> Dictionary:
	var cuts := []
	var goods := {}                                          # paid and still on the way home
	if Stock.counts and kitchen.has_node("Stock"):           # and on the last half metre of it
		goods = Stock.at(kitchen).under_way()
	for it in kitchen.items:
		if it is Food and it.kind.begins_with("cut_") and it.cuts == 0 and it.root == it.id:
			cuts.append(it.kind)
		elif it.kind.begins_with("bag_") and not Stock.is_open(it):
			goods[it.kind] = goods.get(it.kind, 0) + 1
		elif it is Trug:
			for e: Dictionary in it.things:
				if (e.kind as String).begins_with("cut_"):
					cuts.append(e.kind)
				elif Stock.counts and not (e.kind as String).begins_with("ware_"):
					goods[e.kind] = goods.get(e.kind, 0) + 1
	var on := {}
	for shop: String in stalls:
		on[shop] = stalls[shop].counts()
	return {sold = _cut_sold, cuts = cuts, goods = goods, shelves = on}


func kept(w: Dictionary) -> void:
	_cut_sold = int(w.get("sold", 0))
	for shop: String in w.get("shelves", {}):
		if stalls.has(shop):
			stalls[shop].sets(w.shelves[shop])
		if not stalls.has(shop) or stalls[shop].by_cart:
			_told[shop] = [w.shelves[shop], {}, 0]
	var now := keep()
	var here: Array = now.cuts
	for kind: String in w.get("cuts", []):
		if kind in here:
			here.erase(kind)
		elif Cards.all.has(kind):
			hands_over(kind, kitchen.new_id(), cut_home(kind))
	var goods := {}
	for kind: String in w.get("goods", {}):                  # the same version has the baskets just as they were, and all of it in them
		goods[kind] = int(w.goods[kind]) - int(now.goods.get(kind, 0))
	_unloads.call_deferred(goods)


## what was in the baskets is in its crates: the baskets hang at the cart again
func _unloads(goods: Dictionary) -> void:
	for kind: String in goods if Stock.counts and kitchen.host() and kitchen.has_node("Stock") else {}:
		var id := kind.trim_prefix("bag_")
		Stock.at(kitchen).gets(id, maxi(0, goods[kind]) * (float(Worth.ware(id).get("lot", 1)) if kind.begins_with("bag_") else 1.0))


# ------------------------------------------------------------ friends who come later

func pack() -> Dictionary:
	var out := {"" = [_cut_sold]}
	for shop: String in stalls:
		out[shop] = stalls[shop].pack()
	return out


func unpack(w: Dictionary) -> void:
	_asked = 0
	_told = {}
	_cut_sold = w.get("", [0])[0]
	for shop: String in stalls:
		if not w.has(shop):                                  # a new cart: its shops are full
			stalls[shop].unpack([{}, {}, 0])
	for shop: String in w:
		if shop == "":
			continue
		if stalls.has(shop):
			stalls[shop].unpack(w[shop])
		if not stalls.has(shop) or stalls[shop].by_cart:     # the trader comes after this, and may open anew
			_told[shop] = w[shop]
