class_name Kits
extends RefCounted
## What a new cart hasn't got yet. It begins with one pot over the fire, one board, one knife, three bowls, salt, carrots and onions, in the endless game and on
## a journey (Hassan, 2027-01-01: "there are too many stuff unlocked at the beginning. I want it minimal so the player feel every step, even the endless mode").
## All the rest of the first kitchen is here, in small kits. Each is a gift like the others, with the same id in Worth.GIFTS: a traveler brings it, it costs a
## few coins, and where its flag stands it is set up. An older save and a full cart have them all.
##
##   things    their numbers, as the table is laid (core/kitchen.gd, counter/, tools/, gather/, wood/)
##   beds      coals on the cart, by their number in liquid/embers.gd
##   table     the table they stand on. Another gift may have brought it already, see ON
##   endless   only in the endless game: on a journey this comes with the kitchen cart, or the open cart has no room for it
##   journey   only on a journey. With a list: these instead of `things`, the others come with the kitchen cart
## A whole piece of the kitchen (the fishing rods, the trays) needs no line here: it has `parts` like any other gift.

const ALL := {
	bread = {things = [8, 9, 10, 7], endless = true},        # the basket, two loaves and a bowl
	blades = {things = [6001, 6002, 6003], journey = [6001, 6002, 6003, 6004, 6005]},      # cleaver, long knife and a second kitchen knife: now the rest on the cart is full. The open cart has one rest for all
	coals = {things = [1, 6013], beds = [0], endless = true},
	cream = {things = [2], endless = true},
	second_board = {things = [6011, 6004, 6005, 6006, 6007, 4, 6, 12, 13, 14, 15, 16, 17, 18, 19], table = "cutting", endless = true},      # with the second rest and its knives, the lid and the nuts
	second_pot = {things = [6012, 6014, 3], beds = [1], table = "stoves", endless = true},
	jug = {things = [3, 6, 7], journey = true},              # with two bowls
	baskets = {things = [39511, 39512, 39513], journey = [39511]},
	saws = {things = [Woods.SAW, Woods.LONG_SAW]},
	barrow = {things = [Woods.BARROW]},
	saddle = {things = Gather.SADDLE, journey = true},       # its two baskets. Without it one rides on the blanket, see ride/ride.gd
}
const PARTS := ["beef", "tray", "rods"]                      # these begin to come with them, but are like other gifts
const ON := {pan = "stoves", burger = "stoves", ramen = "stoves", masgouf = "stoves", flour = "cutting"}      # what other gifts stand on, see COUNTER in core/places.gd
const KNIVES := [11, 6003, 6004, 6005]                       # every cook has one: whoever comes to help brings the next of these
const WATER := [9000.0, 86.0]                                # in the pot over the fire on the first morning, hot already. The first soup is the cooks' own

var kitchen: Kitchen
var _full := []                                              # how everything is laid: [kind, number, place, table], as in Kitchen._laid. With a table: its place as seen from that


## the kitchen has just been built, nobody has moved anything
func remember() -> void:
	_full = kitchen._laid.map(func(p: Array) -> Array:
		var at: Transform3D = p[2]
		for t in kitchen.tables:
			if t.spot in Places.TALL and t.gap(Vector2(at.origin.x, at.origin.z)) <= 0.0 and at.origin.y > 0.5:
				return [p[0], p[1], _stands(t.spot).affine_inverse() * at, t.spot]
		return [p[0], p[1], at, ""])


static func _stands(table: String) -> Transform3D:
	return Moves.flat(Places.line(table)[0], Places.line(table)[1])


## A line of _full as it is now: a player may have put the table somewhere else, also before this came. See moves/
static func _today(p: Array) -> Transform3D:
	return _stands(p[3]) * p[2] if p[3] else p[2]


static func ids() -> Array:
	return ALL.keys() + PARTS


## is this one of this game at all?
static func counts(id: String, journey: bool) -> bool:
	return not ALL[id].has("endless" if journey else "journey") or ALL[id].get("journey") is Array


static func things(id: String, journey: bool) -> Array:
	return ALL[id].journey if journey and ALL[id].get("journey") is Array else ALL[id].things


## So is the cart from now on, with these gifts and not the others. `new`: the whole first kitchen is there, and what isn't theirs goes away.
## Otherwise the things come and go by themselves, with the saved game or the friend's who tells us of it
func begin(owned: Array, journey: bool, new: bool) -> void:
	if new:
		kitchen._laid = _full.map(func(p: Array) -> Array: return [p[0], p[1], _today(p)])
	for id: String in ALL:
		if not counts(id, journey):
			continue
		var theirs := id in owned
		for number: int in things(id, journey):
			if theirs:
				_laid(number)
				if new and kitchen.thing(number) == null:    # not among what the kitchen is built with: the saddle's baskets
					lay(number)
			else:
				kitchen._laid = kitchen._laid.filter(func(p: Array) -> bool: return p[1] != number)
				if new:
					kitchen.remove_item(number)
		if ALL[id].has("table") and new and not _on(ALL[id].table, owned):
			kitchen.take_table(ALL[id].table)
	shows(owned, journey)
	if not _on("cutting", owned):                            # the second tray waits on that table
		kitchen._laid = kitchen._laid.filter(func(p: Array) -> bool: return p[1] != Trays.FIRST + 1)
		if new:
			kitchen.remove_item(Trays.FIRST + 1)
	if new:
		_knives()


## which coals and which rests are there. For a friend and a saved game this comes before all else: what isn't there can't be moved to its place
func shows(owned: Array, journey: bool) -> void:
	var beds := [true, true]
	for id: String in ALL:
		for i: int in ALL[id].get("beds", []) if counts(id, journey) else []:
			beds[i] = id in owned
	_shows(beds, journey or "second_board" in owned)


## a pan or an iron needs something to stand on. On a journey they ride on the carts
func table_for(id: String) -> void:
	if ON.has(id) and not Journey.on:
		kitchen.bring_table(ON[id])
		var trays := kitchen.get_node_or_null("Trays") as Trays
		if trays:
			trays.lay()


## somebody has just set it up: everybody does this
func give(id: String) -> void:
	if not ALL.has(id) or not counts(id, Journey.on):
		if id == "tray" and Journey.on:
			(kitchen.get_node("Journey") as Journey).has_tray()
		return
	if ALL[id].has("table"):
		kitchen.bring_table(ALL[id].table)
	var beds := _beds()
	for i: int in ALL[id].get("beds", []):
		beds[i] = true
	_shows(beds, Journey.on or not ToolRest.alone or id == "second_board")
	for number: int in things(id, Journey.on):
		lay(number)
	var trays := kitchen.get_node_or_null("Trays") as Trays
	if trays and ALL[id].has("table") and not Journey.on:
		trays.lay()
	for it: Item in kitchen.of("knife"):                     # a friend's knife lay in the first rest as long as there was no other
		if ToolRest.belongs(it) and it.shelved:
			_in_rest(it)


## one thing comes, at its place
func lay(number: int) -> void:
	match number:
		39511, 39512, 39513, 39514, 39515:
			(kitchen.get_node("Gather") as Gather).hang(number)
			return
		Woods.SAW, Woods.LONG_SAW, Woods.BARROW:
			(kitchen.get_node("Woods") as Woods).lay(number)
			return
	var p := _laid(number)
	if p.is_empty() or kitchen.thing(number):
		return
	var it := kitchen.make(p[0], number, p[2])
	if ToolRest.belongs(it):
		_in_rest(it)
		p[2] = it.home


## so many knives are missing that every cook has one: [] most of the time. The host asks when somebody has come
func knives() -> Array:
	var there: int = kitchen.of("knife").filter(func(it: Item) -> bool: return ToolRest.belongs(it)).size()
	return KNIVES.filter(func(n: int) -> bool: return kitchen.thing(n) == null).slice(0, maxi(0, kitchen.cooks.size() - there))


func _knives() -> void:
	for number: int in knives():
		lay(number)


## the pot over the fire, when nobody has cooked in it yet
func plain_water() -> void:
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	var pot := Tripod.POT
	if soup and soup.brews.has(pot):
		soup.brews[pot] = Brew.new({water = WATER[0]}, WATER[1])
		if soup.flows.has(pot):
			soup.flows[pot].begin(soup.brews[pot].colour())


## Its line in Kitchen._laid, made if there is none: that is where it lies when it comes. {} for what the table isn't laid with
func _laid(number: int) -> Array:
	for p: Array in kitchen._laid:
		if p[1] == number:
			return p
	for p: Array in _full:
		if p[1] == number:
			var mine := [p[0], p[1], _today(p)]
			if Journey.on:
				mine[2] = (kitchen.get_node("Journey") as Journey).place_of(number, mine[2])
			kitchen._laid.append(mine)
			return mine
	return []


func _in_rest(it: Item) -> void:
	it.home = ToolRest.home_of(it)
	it.global_transform = it.home
	it._goal = it.home
	it.reset_physics_interpolation()
	it.shelve(true)


## does one of these gifts stand on this table?
static func _on(table: String, owned: Array) -> bool:
	return owned.any(func(id: String) -> bool: return ON.get(id, "") == table or ALL.get(id, {}).get("table", "") == table)


func _beds() -> Array:
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	return soup.embers.beds.map(func(b: Node3D) -> bool: return b.visible) if soup else [true, true]


func _shows(beds: Array, second_rest: bool) -> void:
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	for i in mini(beds.size(), soup.embers.beds.size()) if soup else 0:       # the old table of some checks has one
		if beds[i] and not soup.embers.beds[i].visible:
			var table := Places.table_of(["pot", "pot_2"][i])
			var turned := (_stands(table) * Moves.flat(Places.TABLES[table][0], Places.TABLES[table][1]).affine_inverse()).basis if table else Basis()
			soup.embers.stands(i, Transform3D(turned, Places.on_counter(["pot", "pot_2"][i]).origin))
			_comes(["pot", "pot_2"][i])
		soup.embers.shows(i, beds[i])
	var rest := kitchen.get_node_or_null("Tools") as ToolRest
	if rest:
		if second_rest and ToolRest.alone and rest.bodies.size() > 1:
			rest.counter_piece_at("rest_2", Places.on_counter("rest_2"))
			_comes("rest_2")
		rest.has_second(second_rest)


func _comes(piece: String) -> void:
	var moves := Moves.at(kitchen)
	if moves and moves.cart:
		moves.cart.comes(piece)


# ------------------------------------------------------------ where it belongs something else stands by now

## what is there before something new comes, for finds_room()
func there() -> Dictionary:
	var moves := Moves.at(kitchen)
	var out := {things = {}, pieces = OnCart.ALL.filter(moves.cart.here) if moves else []}
	for it in kitchen.items:
		out.things[it.id] = true
	return out


## The host, right after somebody set it up. A small cart is so empty that players put things where a later one belongs (`had`: what was there before).
## Coals with their pot, or a rest, go to the nearest free place then and small things step aside for them; a jug or a basket is laid beside it
func finds_room(had: Dictionary) -> void:
	var moves := Moves.at(kitchen)
	if moves == null:
		return
	var cart := moves.cart
	var on := {}                                             # what stands on a piece goes where that goes
	for piece: String in OnCart.ALL:
		if piece in had.pieces or not cart.here(piece):
			continue
		var l := cart.line(piece)
		var own := kitchen.items.filter(func(it: Item) -> bool: return (not had.things.has(it.id) or piece == "rest_2" and it.shelved) and not it is Haul and OnCart.on(l, l.at, it.home.origin))      # a friend's knife has just gone over there
		for it: Item in own:
			on[it] = true
		cart.finds_room(piece, own)
	var new := kitchen.items.filter(func(it: Item) -> bool:
		return not had.things.has(it.id) and not on.has(it) and not it is Haul and not it is Trug and not it.shelved and it.holders.is_empty() and it.inside == null \
				and absf(it.home.origin.y - Kitchen.TOP) < 0.3 and it.global_position.distance_to(it.home.origin) < 0.02 and cart.on_wood(Vector2(it.home.origin.x, it.home.origin.z), 0.1))
	new.sort_custom(func(a: Item, b: Item) -> bool: return a.home.origin.y < b.home.origin.y)
	var some: Array = OnCart.ALL.filter(cart.here)
	var taken: Array[Vector3] = []
	while new and some:
		var it: Item = new.pop_front()
		var with: Array[Item] = []                           # the loaves in their basket, a bowl in the other
		with.assign(new.filter(func(o: Item) -> bool: return Vector2(o.home.origin.x - it.home.origin.x, o.home.origin.z - it.home.origin.z).length() < it.wide() * 0.8))
		new = new.filter(func(o: Item) -> bool: return not o in with)
		if not _taken(it, with):
			continue
		var free := cart.free_place(it, it.home, some[0], cart.line(some[0]).at, taken, with)
		if free == Vector3.INF:                              # no room anywhere: it comes down on top of it all
			free = it.home.origin + Vector3.UP * 0.25
		taken.append(Vector3(free.x, free.z, it.wide()))
		for o: Item in [it] + with:
			o.global_transform = Transform3D(Basis(), free - it.home.origin) * o.global_transform
			o._goal = o.global_transform
			o.reset_physics_interpolation()
			o.settle()


## Does something stand in its place that doesn't belong there? Its old neighbours made room for it before
func _taken(it: Item, with: Array[Item]) -> bool:
	var cart := Moves.at(kitchen).cart
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1 | Item.LAYER
	q.exclude = [it.get_rid()] + with.map(func(o: Item) -> RID: return o.get_rid())
	for n in it.get_children():
		if n is CollisionShape3D and n.shape:
			q.shape = n.shape
			q.transform = it.home.translated(Vector3.UP * 0.006) * n.transform
			for hit in it.get_world_3d().direct_space_state.intersect_shape(q, 32):
				var o := hit.collider as Item
				if o and not o.shelved and o.holders.is_empty() and o.global_position.distance_to(o.home.origin) > 0.04 or o == null and cart.of(hit.collider) != "":
					return true
	return false
