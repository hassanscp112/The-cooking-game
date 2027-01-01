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
var _full := []                                              # how everything is laid: [kind, number, place], as in Kitchen._laid


## the kitchen has just been built, nobody has moved anything
func remember() -> void:
	_full = kitchen._laid.map(func(p: Array) -> Array: return p.duplicate())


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
		kitchen._laid = _full.map(func(p: Array) -> Array: return p.duplicate())
	var beds := [true, true]
	for id: String in ALL:
		if not counts(id, journey):
			continue
		var theirs := id in owned
		for number: int in things(id, journey):
			if theirs:
				_laid(number)
			else:
				kitchen._laid = kitchen._laid.filter(func(p: Array) -> bool: return p[1] != number)
				if new:
					kitchen.remove_item(number)
		for i: int in ALL[id].get("beds", []):
			beds[i] = theirs
		if ALL[id].has("table") and new and not _on(ALL[id].table, owned):
			kitchen.take_table(ALL[id].table)
	_shows(beds, journey or "second_board" in owned)
	if not _on("cutting", owned):                            # the second tray waits on that table
		kitchen._laid = kitchen._laid.filter(func(p: Array) -> bool: return p[1] != Trays.FIRST + 1)
		if new:
			kitchen.remove_item(Trays.FIRST + 1)
	if new:
		_knives()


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
	for pot: Item in kitchen.of("cauldron"):
		if soup and soup.brews.has(pot.id):
			soup.brews[pot.id] = Brew.new({water = WATER[0]}, WATER[1])
			if soup.flows.has(pot.id):
				soup.flows[pot.id].begin(soup.brews[pot.id].colour())


## Its line in Kitchen._laid, made if there is none: that is where it lies when it comes. {} for what the table isn't laid with
func _laid(number: int) -> Array:
	for p: Array in kitchen._laid:
		if p[1] == number:
			return p
	for p: Array in _full:
		if p[1] == number:
			var mine := p.duplicate()
			if Journey.on:
				mine[2] = (kitchen.get_node("Journey") as Journey).place_of(number, p[2])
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
	for i in beds.size() if soup else 0:
		soup.embers.shows(i, beds[i])
	var rest := kitchen.get_node_or_null("Tools") as ToolRest
	if rest:
		rest.has_second(second_rest)
