class_name Market
extends Node3D
## The shops of the village: what is on their shelves, what lies on the balance, what is paid. A piece of the kitchen, see core/plugs.gd.
## The host decides, every device plays it by itself.
##
##   open_stall("grocery", root, keeper)     a shop is there: `root` holds its empty nodes, see stall.gd for their names. Every device calls it.
##                                           `keeper` may be null; it is told what happens, see Stall.tell()
##   close_stall("grocery")                  it is gone again
##   hours("grocery")                        0 shut, 1 open, in between while the shutters move. For shutters, lamps and chimneys
##   Market.price("garlic")                  what it costs. has("garlic"): the cooks have it already
##   bought(id)                              signal, everywhere

signal bought(id: String)

const FIRST := 36200                                         # numbers of what lies on the shelves, see Numbers in README.md
const LAST := 36999
const OPENS := 6.0                                           # the hours of the shops
const SHUTS := 21.0
const MOVES := 0.35                                          # so long the shutters take, in hours
const WOOD := 0.038                                          # the top of a cutting board over its zero, and a hair
const MODEL := "res://market/art/market.glb"
const PAINT := "res://market/art/market.png"

var kitchen: Kitchen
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


## Goods that aren't simply a food have cards of their own: a sealed cruet of oil is not the one on the pantry's rack, and a station is a wooden tag
static func _cards() -> void:
	for id: String in Worth.WARES:
		var w: Dictionary = Worth.WARES[id]
		var kind := "ware_" + id
		if Cards.all.has(kind):
			continue
		if w.has("gift"):
			Cards.all[kind] = {called = w.called, model = "Tag", file = MODEL, paint = PAINT, mass = 0.12, sound = "wood", trug = true,
				solid = [{box = Vector3.ZERO, half = Vector3(0.056, 0.039, 0.008)}], grips = [{edge = Vector2(0.056, 0.008), y = 0.0}]}
			continue
		var line: Dictionary = Pantry.lines().get(id, {})
		if line.has("thing"):
			var c: Dictionary = Cards.all[line.thing].duplicate()
			for k: String in ["dry", "holds", "filled", "refills", "spout", "most"]:      # they are closed: what is in them comes out at the cart
				c.erase(k)
			c.called = Names.said(id)
			if id == "honey":
				c.own = "res://market/honey.gd"
			c.trug = true                                    # and all of them fit into the basket, the small sacks too
			Cards.all[kind] = c
	for c: Array in Worth.CUTS:
		if Cards.all.has(c[0]) and not Cards.all.has("ware_" + c[0]):
			var it: Dictionary = Cards.all[c[0]].duplicate()
			it.own = "res://market/cut.gd"
			it.called = Names.said(c[0])
			it.trug = true
			it.erase("food")
			it.erase("goes_in")
			Cards.all["ware_" + c[0]] = it


## how this one lies on the shelf: a food as itself, everything else as its own thing
static func kind_of(id: String) -> String:
	return "ware_" + id if Cards.all.has("ware_" + id) else id


static func price(id: String) -> int:
	return Worth.ware(id).get("price", 0)


## do the cooks have it already? Then it costs nothing any more
func has(id: String) -> bool:
	var w := Worth.ware(id)
	var g := gifts()
	if w.has("start"):                                       # every cart has it from the first morning
		return true
	if w.is_empty() or g == null or w.has("cut"):            # that one is bought again and again
		return false
	if not w.has("gift"):
		var p := kitchen.get_node_or_null("Pantry") as Pantry
		return p != null and p.has(id)
	return w.gift in g.owned or g.slot_of(w.gift) >= g.BY_ROAD or g.everything and Gifts.big(Worth.gift(w.gift))


## is this from a shop, and not paid?
func strange(it: Item) -> bool:
	return it.id >= FIRST and it.id <= LAST and not it is Trug and not has(it.kind.trim_prefix("ware_"))


func gather() -> Gather:
	return kitchen.get_node_or_null("Gather") as Gather


## the shop this cook is in
func shop_of(c: Cook) -> Stall:
	for s: Stall in stalls.values():
		if s.is_in(c):
			return s
	return null


## Room in this basket for one more of these: what is bought and has a full crate at the cart by now goes out of it first
func makes_room(t: Trug, kind: String) -> bool:
	while not t.room(kind):
		var old := t.things.filter(func(e: Dictionary) -> bool: return Worth.WARES.has(e.kind) and has(e.kind))
		if old.is_empty():
			return false
		_goes_out(t.id, old[0].kind)
		if kitchen.linked() and multiplayer.get_peers():
			_goes_out.rpc(t.id, old[0].kind)
	return true


@rpc("any_peer", "reliable")
func _goes_out(trug: int, kind: String) -> void:
	var t := kitchen.thing(trug) as Trug
	if t:
		t.pop(kind)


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
	return not stalls.is_empty() and not kitchen.cooks.is_empty() and kitchen.cooks.values().all(func(c: Cook) -> bool:
		return stalls.values().any(func(s: Stall) -> bool: return s.centre.distance_to(c.place) < c.place.length()))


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

@rpc("authority", "reliable")
func puts(shop: String, ware: String, id: int) -> void:
	if stalls.has(shop):
		stalls[shop].on_put(ware, id)


@rpc("authority", "reliable")
func lies(shop: String, ids: Array) -> void:
	if stalls.has(shop):
		stalls[shop].on_lies(ids)


@rpc("authority", "reliable")
func paid(shop: String, n: int, all_in: int, left: int) -> void:
	if evening():
		evening().coins = left
		evening().purse.tell(left)
	if stalls.has(shop):
		stalls[shop].on_paid(n, all_in)


@rpc("authority", "reliable")
func sold(shop: String, ids: Array) -> void:
	var g := gifts()
	for id: String in ids:
		if Worth.ware(id).has("cut"):
			_cut_sold = Day.number
		elif g and not Worth.ware(id).has("gift"):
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
		kitchen.make(kind, id, at).home = cut_home(kind)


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


## what is unpaid and leaves the shop hops back: out of a basket, or a thing by itself
@rpc("authority", "reliable")
func back(shop: String, trug: int, kinds: Array) -> void:
	var t := kitchen.thing(trug) as Trug
	for k: String in kinds if t else []:
		while t.pop(k):
			pass
	if stalls.has(shop):
		stalls[shop].on_back(t.global_position if t else Vector3.INF)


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
	for it in kitchen.items:
		if it is Food and it.kind.begins_with("cut_") and it.cuts == 0 and it.root == it.id:
			cuts.append(it.kind)
		elif it is Trug:
			for e: Dictionary in it.things:
				if (e.kind as String).begins_with("cut_"):
					cuts.append(e.kind)
	return {sold = _cut_sold, cuts = cuts}


func kept(w: Dictionary) -> void:
	_cut_sold = int(w.get("sold", 0))
	var here: Array = keep().cuts
	for kind: String in w.get("cuts", []):
		if kind in here:
			here.erase(kind)
		elif Cards.all.has(kind):
			hands_over(kind, kitchen.new_id(), cut_home(kind))


# ------------------------------------------------------------ friends who come later. What lies on the shelves are things like all others

func pack() -> Dictionary:
	var out := {"" = _cut_sold}
	for shop: String in stalls:
		out[shop] = stalls[shop].pack()
	return out


func unpack(w: Dictionary) -> void:
	_asked = 0
	_told = {}
	_cut_sold = w.get("", 0)
	for shop: String in w:
		if shop == "":
			continue
		if stalls.has(shop):
			stalls[shop].unpack(w[shop])
		else:
			_told[shop] = w[shop]
