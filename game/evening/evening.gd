class_name Evening
extends Node3D
## One day at the cart: who comes when, what they wish for, what they say to it and what they pay. The host decides and tells everybody,
## each device plays it by itself. A piece of the kitchen, see PARTS in core/kitchen.gd.
##
## Travelers (Guests) ask, on the host:       meant_for(n, bowl)   judge(n, bowl) -> {face, eats, coins, line}
## and on every device, when the hand opens:  slip_place(n)  paper_of(n)  lay_slip(n)      coins_place(n)  coins_in(n)  lay_coins(n)
## If nobody calls lay_slip or lay_coins, the slip lies there when they sit, and the coins when the bowl is back: right before its own slip.
## How many children somebody may bring:        may_bring()   (theirs are slips like all others, see kids.gd)
## Something big on somebody's back:           bundle(id) -> Node3D   bundle_place(id)   lay_bundle(id), see gifts.gd

signal judged(n: int, dish: Dictionary, verdict: Dictionary)      # only on the host
signal told(n: int)                                               # it has tasted, and its face shows what it thinks; everywhere
signal paid(coins: int)                                           # they are in the jar; everywhere
signal pages_changed                                              # a new page, a new name, or another cart; everywhere

const ROW := [0.574, 0.230, 0.918, -0.114, -0.458, 0.402, 0.746, 0.058, -0.286, -0.63]      # where slips stand in the rail, the best place first, the one behind the pot last, those behind the jug before it; the second half only fills the gaps
const ROW_THEN := [0.06, 0.404, -0.628, 0.748, -0.284, 0.576, -0.456, 0.232, -0.80, -0.112]      # the same on the old wide table of the checks
static var SPOTS: Array:
	get:
		return ROW if Places.other.is_empty() else ROW_THEN
static var SLIP_Z: float:                                         # the rail runs along the counter's front edge
	get:
		return Places.front("slips")
static var RAIL: Vector3:
	get:
		return Vector3(Places.front("rail"), Kitchen.TOP, SLIP_Z - 0.047)
static var SERVE_Z: float:                                        # here one puts the bowls down, in front of the slips
	get:
		return Places.front("bowls")
const BESIDE := 0.34                                              # a bowl this near to a slip is meant for whoever wrote it
static var JAR: Vector3:                                          # where it stands at first, and comes back to when it falls
	get:
		return Places.on_counter("jar").origin
const JAR_ID := 39600
const AFTER := {tea = "And now a glass of tea.", food = "And now something to eat."}
const OFTEN := 120.0                                              # seconds from one save to the next
const BURNS := 0.6                                                # a lantern one can put out
const BEFORE := ["coming", "ordering", "here", "bringing", "together", "free", "away", "leaving"]      # its slip may still be in its hand
const NOT_BY_THEMSELVES := ["free", "leaving", "away"]

var kitchen: Kitchen
var on := false                                                   # wishes, judging, pay. Off in other parts' tests: there everybody eats anything
var open := false                                                 # travelers come by the clock. Only in the real game
var slips := {}                                                   # traveler -> {say, by, spot, line, page_asked: a dish of the notebook, by its key, or "", draws: what a child has drawn, or "", order: one exact meal, see orders.gd, right: which of its foods were there, cook: who has put their sign on it}, and on the host also id, want, no, verdict, got: the dish it liked
var coins := 0                                                    # in the jar
var today := {meals = 0, coins = 0}
var last := {}                                                    # the dish the door had last time
var pages := []                                                   # the notebook: [{key, name, dish, by, day, ate}], the oldest first. ate: see Meal.ate(). notebook/ shows it
var recent: Array[String] = []                                    # wishes somebody had not long ago
var papers := Papers.new()
var purse := Purse.new()
var gifts := Gifts.new()
var cozy := Cozy.new()
var side := SidePot.new()                                         # the pot over the campfire, where everybody helps itself
var rail: Node3D                                                  # holds the slips
var _strip := Rect2()                                             # and here nothing else is laid down
var dark := false                                                 # somebody put the lanterns out, and the night flies by
var dims := 0.0                                                   # a hand is just turning the flame down; it says so in every frame
var _seen := {}                                                   # travelers whose words we listen to
var _luck := RandomNumberGenerator.new()
var _fresh := {}                                                  # the kitchen as it was before anybody cooked in it
var _save_in := OFTEN
var _clock := [Day.FIRST, 1]                                      # the start of the game has its own hour, and is quicker than we are


func _ready() -> void:
	_luck.randomize()
	_remember_fresh.call_deferred()
	papers.kitchen = kitchen
	papers.evening = self
	papers.name = "Papers"
	add_child(papers)
	rail = Paint.part(Papers.MODEL, "Rail")
	rail.name = "Rail"
	rail.material_override = Paint.mat("res://evening/art/rail.png")
	add_child(rail)
	hang_rail()
	purse.kitchen = kitchen
	purse.jar = kitchen.make("jar", JAR_ID, Places.on_counter("jar"))      # its tag towards the middle, where the cooks are
	purse.name = "Purse"
	add_child(purse)
	gifts.kitchen = kitchen
	gifts.evening = self
	gifts.kits.kitchen = kitchen
	kitchen.cooks_changed.connect(gifts._a_knife, CONNECT_DEFERRED)
	kitchen.cooks_changed.connect(_signs_again, CONNECT_DEFERRED)
	gifts.name = "Gifts"
	add_child(gifts)
	cozy.kitchen = kitchen
	cozy.evening = self
	cozy.name = "Cozy"
	add_child(cozy)
	side.kitchen = kitchen
	side.evening = self
	side.name = "SidePot"
	add_child(side)
	for i in Clearing.LAMPS.size():
		add_child(Lamp.new(i))
	var day := kitchen.get_node_or_null("Day")
	if day:
		day.dawned.connect(_on_dawn)


## along the front edge of whatever is the counter now, see Places.edge
func hang_rail() -> void:
	kitchen.strips.erase(_strip)
	_strip = Rect2(RAIL.x - 0.89, RAIL.z - 0.018, 1.78, 0.075)
	kitchen.strips.append(_strip)
	rail.transform = Transform3D(Basis(), RAIL)
	rail.reset_physics_interpolation()


func guests() -> Guests:
	return kitchen.get_node_or_null("Guests")


func traveler(n: int) -> Traveler:
	var g := guests()
	return g.who.get(n) if g else null


func _all(what: Callable, args: Array) -> void:
	what.callv(args)
	if kitchen.linked() and multiplayer.get_peers():
		what.rpc.callv(args)


func _process(dt: float) -> void:
	_lamplight(dt)
	var g := guests()
	if g == null:
		return
	if open and kitchen.cooks.is_empty():                     # everybody went away: back to the start of the game
		stop()
	elif open:
		_clock = [Day.hour, Day.number]
	if kitchen.host():
		if g.coming:                                         # from now on the clock says who comes
			g.coming = false
			begin()
		if open:
			_arrivals(g, dt)
			_save_in -= dt
			if _save_in <= 0.0:
				save(true)
		for n: int in g.who if on else {}:
			if not slips.has(n):
				_wishes(n, g.who[n].kind)
		_breaks_up(g, dt)
	for n: int in g.who:
		var t: Traveler = g.who[n]
		if not _seen.has(n):
			_seen[n] = {slip = false, coins = false}
			_listen(t, n)
		var s: Dictionary = _seen[n]
		if g._meals.has(n):                                  # where its bowl goes in the end. Bread leaves nothing: then beside the slip
			if g._meals[n].has("back"):
				s.back = g._meals[n].back
			elif t.state in ["taking", "at_counter"]:
				s.erase("back")
		if slips.has(n):
			if not s.slip:
				if t.laid or t.state not in BEFORE:          # whoever fetches its food has laid it, also where a friend who has just come didn't see that
					lay_slip(n)
			elif t.state == "waiting" and kitchen.host() and slips[n].has("verdict") and not t._holding:
				_next_wish(n, s.coins)
		if not s.coins and (t.state in NOT_BY_THEMSELVES or t.state == "resting"):      # who rests has eaten and waits for its family
			lay_coins(n)
	for n: int in _seen.keys():
		if not g.who.has(n):
			_over(n)


## once for each: whoever sat here in the menu already is known when the cooking starts
func _listen(t: Traveler, n: int) -> void:
	if not t.has_meta("heard"):
		t.set_meta("heard", true)
		t.thinks.connect(func(_f: String) -> void: _says(n))
		t.helps.connect(side.on_helps.bind(n))


# ------------------------------------------------------------ who comes when

## as many as keep the cooks busy, see travelers/crowd.gd
func _arrivals(g: Guests, dt: float) -> void:
	var market := kitchen.get_node_or_null("Market") as Market
	if dark or not Journey.warm() or market and market.nobody_at_the_cart() or _all_spots_taken() or not g.crowd.comes(dt, today.meals):      # nobody comes to a dark cart, or to one without a cook
		return
	var fame := kitchen.get_node_or_null("Fame") as Fame
	var far := fame.sends() if fame else ""                  # somebody who has walked very far to this cart, see fame/
	if far:
		var was := [g.next_kind, g.next_kids]
		g.next_kind = far
		g.next_kids = []
		g.call_one()
		g.next_kind = was[0]
		g.next_kids = was[1]
		return
	var place := gifts.room()                                # and maybe it brings something. The first one only wants to eat
	var id := gifts.next_one() if place >= 0 and (today.meals > 0 or Day.number > 1) else ""
	if id:
		gifts.bring(place, id)
	g.call_one(id)


var _look_in := 0.0

## The camp is packed, or its carts change places: whoever still waits goes on. Once nobody needs the counter any more the coins on it go into the jar, as every morning,
## and the last slips are done with: then it can go
func _breaks_up(g: Guests, dt: float) -> void:
	_look_in -= dt
	if _look_in > 0.0 or not Journey.breaks_up():
		return
	_look_in = 0.25
	g.goes_on()
	if g.nobody_left() and Journey.takes_counter():
		if purse.heaps:
			_in_with(PackedInt32Array(purse.heaps.keys()))
		if slips.keys().any(papers.has):
			_all(_no_slips, [])


@rpc("authority", "reliable")
func _no_slips() -> void:
	for n: int in slips:
		takes_back(n)


## it goes on without having eaten: its slip isn't needed any more
func takes_back(n: int) -> void:
	if _seen.get(n, {}).get("slip", false):
		papers.take_away(n)


# ------------------------------------------------------------ what they wish for

## what can be cooked here, and out of what
func can() -> Dictionary:
	var makes := ["soup"]
	var things := {}                                         # which stations stand here, and what lies about, by its own name: a whole hen is more than a drumstick
	for one: Dictionary in Worth.gifts():
		if one.has("makes") and one.get("parts", []).all(func(t: String) -> bool: return kitchen.has_node(t)):
			for m: String in one.makes:
				if m not in makes:
					makes.append(m)
	for p in Plugs.all():
		if kitchen.get_node_or_null(str(p.get("title"))):
			things[str(p.title)] = true
			for m: String in (p.get("makes") if p.get("makes") else []) + (p.dishes.keys() if p.get("dishes") else []):
				if m not in makes:
					makes.append(m)
	var foods := {}
	var pantry := kitchen.get_node_or_null("Pantry")
	var stock := kitchen.get_node_or_null("Stock") as Stock
	var there := func(kind: String) -> bool: return pantry.has(kind) and (stock == null or stock.enough(kind))      # nobody asks for what has run out
	if pantry:
		for kind: String in Pantry.lines():
			if there.call(kind):
				foods[Larder.SAME.get(kind, kind)] = true
	var market := kitchen.get_node_or_null("Market") as Market
	for it in kitchen.items:
		if market and market.strange(it):                    # it lies in a shop, and nobody has bought it
			continue
		if Foods.has(it.kind) or Larder.has(it.kind) or it.kind == "egg":      # an egg in its shell isn't in the larder: only what is in it
			foods[Larder.SAME.get(it.kind, it.kind)] = true
		if stock and Stock.runs_out(it) and not (stock.left(it) > Stock.ENOUGH * Stock.full(it) if it.card.has("stocked") else stock.enough(it.kind)):      # the sack is there, but what was in it is used up
			continue
		for of_: Variant in [it.card.get("dry", ""), it.card.get("filled", [{}])[0], it.card.get("stocked", {})]:      # a bowl of pickles, a crock of tomato sauce, and the mortar's bowls
			for k: String in of_ if of_ is Dictionary else [str(of_)]:
				if Larder.has(k) and k != "water":
					foods[k] = true
		things[it.kind] = true
	var soup := kitchen.get_node_or_null("Liquids") as Liquids
	for k: String in soup.stocked() if soup else []:
		foods[k] = true
	for p in kitchen.parts:                                  # and what hangs over the coals already
		for kind: String in p.ready_foods() if p.has_method("ready_foods") else []:
			foods[Larder.SAME.get(kind, kind)] = true
	if Stock.counts and stock:                               # a burger without buns is none
		var with := foods.keys() + Worth.WARES.keys().filter(func(id: String) -> bool: return stock.place(id) != null and stock.enough(id))
		makes = makes.filter(func(m: String) -> bool: return Worth.can_make(m, with))
	var kept_here := {}                                      # what this cart has a crate or a sack for
	for kind: String in Pantry.lines() if pantry else {}:
		if pantry.has(kind):
			kept_here[Larder.SAME.get(kind, kind)] = true
	var book := []                                           # what is in the notebook and can be cooked here today
	for p: Dictionary in pages:
		if p.dish.get("what", "soup") in makes and Array(Meal.foods(p.dish)).all(func(f: String) -> bool: return foods.has(f) or not kept_here.has(f) and not Pantry.lines().has(f) and not Specials.rare(f)):
			book.append(p)
	var asked := slips.values().any(func(s: Dictionary) -> bool: return s.get("page_asked", "") != "" and s.by != "door")
	var ordered := slips.values().filter(func(s: Dictionary) -> bool: return Orders.is_one(s) and not s.has("verdict")).size()
	return {makes = makes, foods = foods.keys(), things = things.keys(), day = Day.number, book = book, last = last, recent = recent, asked = asked, rain = JourneyRain.now > 0.5, ordered = ordered, cooks = kitchen.cooks.size()}


## who this child came with, or 0
func parent_of(n: int) -> int:
	var t := traveler(n)
	var p: Variant = t.get("parent") if t else 0
	return p if p is int else 0


## So many children fit: each needs a place for its own slip, and one cook alone can't look after more than one
func may_bring() -> int:
	var free := SPOTS.size()
	for s: Dictionary in slips.values():
		free -= int(s.has("spot"))
	return clampi(free - 1, 0, 1 if kitchen.cooks.size() < 2 else 2)


func _wishes(n: int, kind: String) -> void:
	var c := can()
	c.parent = parent_of(n)
	c.big = slips.get(c.parent, {})
	c.learns = Guide.wanted() and not Guide.can_cook()
	var fame := kitchen.get_node_or_null("Fame") as Fame
	var w := fame.wish(n, kind, c, _luck) if fame and Specials.is_one(kind) else Wishes.pick(kind, c, _luck)
	recent.append(w.id)
	if recent.size() > 14:
		recent.pop_front()
	var spot := maxi(_free_spot(), 0)
	w.by = kind
	w.spot = spot
	w.line = ""
	w.page_asked = w.get("page", "") if page_of(w.get("page", "")) else ""      # the door also comes back for what nobody would put into a book
	w.erase("page")
	w.draws = w.get("draws", "")
	w.order = w.get("want", {}).get("order", {})
	slips[n] = w
	_all(_slip, [n, w.say, kind, spot, w.page_asked, w.draws, w.order])


## a page of the notebook by its key, or {}
func page_of(key: String) -> Dictionary:
	for p: Dictionary in pages if key else []:
		if p.key == key:
			return p
	return {}


## what somebody remembers and has drawn on its slip, until it has its answer. Or the meal it has ordered
func remembers(n: int) -> Dictionary:
	var o: Dictionary = slips.get(n, {}).get("order", {})
	return Orders.drawn(o) if o else page_of(slips.get(n, {}).get("page_asked", "")).get("dish", {})


## In the middle first, but not where a bowl or a jug is in the way. Who has paid and is on the way home needs its place no more: when no other
## is left it is the next one's, and its slip goes when the new one is laid (papers.gd). Until then one can read its answer
func _free_spot() -> int:
	var all := _spots()
	var best := -1
	for i: int in all:
		if best < 0 or all[i] < all[best]:
			best = i
	return best


## Asked in every picture, so without a look at what stands there
func _all_spots_taken() -> bool:
	var taken := {}
	for n: int in slips:
		if not _goes_home(n):
			taken[slips[n].spot] = true
	return taken.size() >= SPOTS.size()


## those nobody needs, and how little each is wanted. `mine`: whose own one counts as free
func _spots(mine := -1) -> Dictionary:
	var out := {}
	var spots := SPOTS
	var z := SLIP_Z
	var near := kitchen.items.filter(func(it: Item) -> bool: return it.global_position.y > 0.9 and absf(it.global_position.z - z) < 0.07 + it.wide())
	for i in spots.size():
		var here := slips.keys().filter(func(n: int) -> bool: return slips[n].spot == i and n != mine)
		if not here.all(_goes_home):
			continue
		var cost := i * 0.5 + 1000.0 * here.size()
		for it: Item in near:
			if absf(it.global_position.x - spots[i]) < 0.10 + it.wide():
				cost += 10.0
		for id: int in purse.heaps:                          # somebody has paid there and nobody has taken it yet: those would lie before the wrong slip
			var p: Vector3 = purse.heaps[id][0]
			if absf(p.x - spots[i]) < 0.08 and p.z > SERVE_Z:
				cost += 5.0
		out[i] = cost
	return out


## At the counter there is no room before the place its slip should get, and it hasn't laid it yet: another one, where there is. `fits` knows,
## of a place along the counter. Gives that, or INF. Only on the host
func other_spot(n: int, fits: Callable) -> float:
	var all := _spots(n) if slips.has(n) else {}
	var best := -1
	for i: int in all:
		if (best < 0 or all[i] < all[best]) and fits.call(SPOTS[i]):
			best = i
	if best < 0:
		return INF
	if slips[n].spot != best:
		_all(_moves, [n, best])
	return SPOTS[best]


@rpc("authority", "reliable")
func _moves(n: int, spot: int) -> void:
	if slips.has(n):
		slips[n].spot = clampi(spot, 0, SPOTS.size() - 1)


func _goes_home(n: int) -> bool:
	var t := traveler(n)
	return t != null and t.state == "leaving" and _seen.get(n, {}).get("coins", false)


@rpc("authority", "reliable")
func _slip(n: int, say: String, by: String, spot: int, page_asked := "", draws := "", order := {}) -> void:
	if not slips.has(n):
		slips[n] = {}
	slips[n].merge({say = say, by = by, spot = clampi(spot, 0, SPOTS.size() - 1), line = "", page_asked = page_asked, draws = draws, order = order}, true)
	var d := remembers(n)
	if d:
		Sketch.ahead(d)


## in the rail, its written side looks at the cooks, each a little askew
func slip_place(n: int) -> Transform3D:
	var i: int = slips.get(n, {}).get("spot", 0)
	return Transform3D(Basis(Vector3.BACK, 0.035 * sin(n * 2.7 + i)), Vector3(SPOTS[i], Kitchen.TOP + 0.008, SLIP_Z))


func paper_of(n: int) -> MeshInstance3D:
	return papers.paper(n)


## what somebody brings down the road on its back: tied up, where it sets it down, and there it stands
func bundle(id: String) -> Node3D:
	return gifts.bundle(id)


func bundle_place(id: String) -> Transform3D:
	return gifts.stands(id)


func lay_bundle(id: String) -> void:
	gifts.lay(id)


func lay_slip(n: int) -> void:
	if slips.has(n) and _seen.has(n) and not _seen[n].slip:
		_seen[n].slip = true
		papers.lay(n, slip_place(n))


# ------------------------------------------------------------ what they say to it

## may this traveler take that bowl? The one beside its own slip, or one that stands beside nobody's
func meant_for(n: int, bowl: Item) -> bool:
	if not on:
		return true
	var best := whose(bowl.global_position)
	return best < 0 or best == n


## whoever wrote the slip that this place is in front of, or -1. Not somebody who has eaten already
func whose(at: Vector3) -> int:
	var best := -1
	var least := BESIDE
	for m: int in slips:
		if not _seen.get(m, {}).get("slip", false) or slips[m].has("eats"):
			continue
		var d := Vector2(at.x - SPOTS[slips[m].spot], at.z - SERVE_Z).length()
		if d < least:
			least = d
			best = m
	return best


## a cook points at a slip with food in the hand: it goes before that slip. INF: this isn't food, or no slip
func goes_to(it: Item) -> Vector3:
	var n := papers.pointed() if on else -1
	var g := guests()
	if n < 0 or slips[n].has("eats") or g == null or not g._good(it):
		return Vector3.INF
	return Vector3(SPOTS[slips[n].spot], Kitchen.TOP, SERVE_Z)


## It has the bowl, or whatever it is: once, on the host. Empty: nobody judges here, look at the food yourself
func judge(n: int, bowl: Item) -> Dictionary:
	if not on:
		return {}
	if not slips.has(n):
		_wishes(n, traveler(n).kind if traveler(n) else "")
	var s: Dictionary = slips[n]
	var dish := Dish.of(kitchen, bowl)
	var v := Judge.judge(dish, _means(s), s.by)
	s.verdict = v
	if v.coins > 0 and Meal.real(dish):
		s.got = Meal.short(dish)
	var page := _worth_a_page(dish, v, s.by, s.get("order", {}).get("name", ""))
	if page:
		v.coins += Worth.NEW_DISH
	if dish and s.by == "door" and v.eats != "spits":
		last = Meal.short(dish)
	_all(_verdict, [n, v.line, v.coins, v.face, v.eats, page, v.get("right", [])])
	var how := LOVED if v.asked and v.good else ALL_RIGHT if v.asked or v.good else NOT_LIKED
	if not page:                                             # a new one begins with this one
		counts(dish, how)
	var again := page_of(s.get("page_asked", ""))            # they came back for that dish, and it may have been a little different this time
	if again and again.key != Meal.key(dish) and Meal.near(dish, again.dish) == "":
		_all(_counted, [again.key, how])
	judged.emit(n, dish, v)
	return v


## what somebody wants by now: a child that wants the same as the big one looks at what that one has
func _means(s: Dictionary) -> Dictionary:
	if not s.get("want", {}).has("same"):
		return s
	var out := {want = Kids.same_as(slips.get(s.want.same, {}))}
	if s.has("no"):
		out.no = s.no
	return out


@rpc("authority", "reliable")
func _verdict(n: int, line: String, pays: int, face: String, eats: String, page := {}, right := []) -> void:
	if page:
		if slips.has(n):
			slips[n].page = page                             # it goes into the book when the face shows it, see _says
		else:
			_into_book(page)
	if slips.has(n):
		slips[n].line = line
		slips[n].pays = pays
		slips[n].face = face
		slips[n].eats = eats
		slips[n].right = right
	today.meals += 1


## It waits again after an answer. Either somebody took the bowl out of its hands: the old wish still stands. Or it has eaten and paid
## and stays for one more thing: then that is on its slip now
func _next_wish(n: int, has_paid: bool) -> void:
	var s: Dictionary = slips[n]
	var say: String = s.say
	if has_paid:
		var t := traveler(n)
		var tea: bool = "tea" in can().makes and not (t and "glass" in t.had)
		var after: Dictionary = Kids.AFTER if Kids.is_one(s.by) else AFTER
		s.want = {what = ["tea"]} if tea else {}
		for k: String in ["no", "far", "yes"]:
			s.erase(k)
		s.order = {}
		say = after.tea if tea else after.food
	s.erase("verdict")
	_all(_once_more, [n, say, int(s.get("dish", 0)) + int(has_paid), "" if has_paid else s.get("page_asked", ""), "" if has_paid else s.get("draws", ""), s.get("order", {})])


@rpc("authority", "reliable")
func _once_more(n: int, say: String, dish: int, page_asked := "", draws := "", order := {}) -> void:
	if not slips.has(n):
		return
	if _seen.has(n):
		if dish != slips[n].get("dish", 0) and not _seen[n].coins:      # this device is a little behind: first the coins of the last one
			lay_coins(n)
		_seen[n].erase("said")
		_seen[n].coins = false
	for k in ["pays", "face", "eats", "right", "cook"]:
		slips[n].erase(k)
	if dish != slips[n].get("dish", 0):                      # what it had out of the other pot is paid, too
		slips[n].erase("side")
	slips[n].merge({line = "", say = say, dish = dish, page_asked = page_asked, draws = draws, order = order}, true)
	papers._write(n)


## every dish has its own coins
func heap_of(n: int) -> int:
	return n * 10 + int(slips.get(n, {}).get("dish", 0))


## what stands on its slip by now: nothing before it has tasted, though the host knows it a moment earlier
func answer_of(n: int) -> String:
	return slips.get(n, {}).get("line", "") if _seen.get(n, {}).has("said") else ""


# ------------------------------------------------------------ who cooks it

## nobody has brought it anything yet
func waits(n: int) -> bool:
	return slips.has(n) and papers.has(n) and answer_of(n) == "" and not slips[n].has("eats")


## whose sign is on this slip, or 0. Whoever has gone home cooks nothing any more
func cook_of(n: int) -> int:
	var who: int = slips.get(n, {}).get("cook", 0)
	return who if kitchen.cooks.has(who) and waits(n) else 0


## that sign, for a picture of the slip: {seat, name}, or {}
func sign_of(n: int) -> Dictionary:
	var c: Cook = kitchen.cooks.get(cook_of(n))
	return {seat = c.seat % 4, name = "You" if c.local else c.title} if c else {}


## my sign onto it, whoever had it before; or off it again
func claim(n: int) -> void:
	var mine := cook_of(n) != kitchen.me()
	if kitchen.host():
		_all(_claimed, [n, kitchen.me() if mine else 0])
	elif kitchen.linked():
		_ask_claim.rpc_id(1, n, mine)


@rpc("any_peer", "reliable")
func _ask_claim(n: int, mine: bool) -> void:
	var who := multiplayer.get_remote_sender_id()
	if kitchen.host() and kitchen.cooks.has(who) and waits(n):
		_all(_claimed, [n, who if mine else 0])


@rpc("authority", "reliable")
func _claimed(n: int, who: int) -> void:
	if slips.has(n):
		slips[n].cook = who
		if papers.has(n):
			papers._write(n)
			Sfx.play("nib" if who else "page", papers.at(n), 0.5)


## somebody came or went
func _signs_again() -> void:
	for n: int in slips:
		if slips[n].get("cook", 0) != 0:
			papers._write(n)


## the face shows it first, then the line writes itself
func _says(n: int) -> void:
	if slips.get(n, {}).get("line", "") and not _seen[n].has("said"):
		_seen[n].said = true
		papers.answer(n)
		if slips[n].has("page"):
			_into_book(slips[n].page)
			slips[n].erase("page")
		told.emit(n)


# ------------------------------------------------------------ the notebook

## a dish somebody asked for and loved, for the first time: its page, or {}. Only the host asks
func _worth_a_page(dish: Dictionary, v: Dictionary, by: String, called := "") -> Dictionary:
	if not v.asked or not v.good or not Meal.real(dish):
		return {}
	var key := Meal.key(dish)
	if pages.any(func(p: Dictionary) -> bool: return p.key == key) or slips.values().any(func(s: Dictionary) -> bool: return s.get("page", {}).get("key", "") == key):
		return {}
	var taken := pages.map(func(p: Dictionary) -> String: return p.name)
	return {key = key, name = called if called and called not in taken and v.get("exact", false) else Meal.name_for(dish, taken), dish = Meal.short(dish), by = by, day = Day.number, ate = [1, 0, 0]}


func _into_book(page: Dictionary) -> void:
	if pages.any(func(p: Dictionary) -> bool: return p.key == page.key):
		return
	pages.append(page)
	_drawn_again(page.key)
	if not kitchen.host():                                   # a friend takes it home too
		Saved.bring_home(page)
	pages_changed.emit()


const LOVED := 0
const ALL_RIGHT := 1
const NOT_LIKED := 2


## Somebody has eaten this: when the book has a page of it, it is counted there, also when it went wrong this time. Only the host asks
func counts(dish: Dictionary, how: int) -> void:
	if dish and _page_or_soon(Meal.key(dish)):
		_all(_counted, [Meal.key(dish), how])


## a page of the book, or one that somebody is only just about to be happy about
func _page_or_soon(key: String) -> Dictionary:
	var p := page_of(key)
	for s: Dictionary in slips.values() if p.is_empty() else []:
		if s.get("page", {}).get("key", "") == key:
			return s.page
	return p


@rpc("authority", "reliable")
func _counted(key: String, how: int) -> void:
	var p := _page_or_soon(key)
	if p.is_empty() or how not in [LOVED, ALL_RIGHT, NOT_LIKED]:
		return
	p.ate = Meal.ate(p).duplicate()
	p.ate[how] += 1
	if page_of(key):
		if not kitchen.host():
			Saved.bring_home(p, true)
		pages_changed.emit()


## any cook may give a dish another name
func rename(key: String, name_: String) -> void:
	name_ = name_.strip_edges().replace("\n", " ").left(32)
	if name_ == "":
		return
	if kitchen.host():
		_all(_named, [key, name_])
	elif kitchen.linked():
		_ask_name.rpc_id(1, key, name_)


@rpc("any_peer", "reliable")
func _ask_name(key: String, name_: String) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		rename(key, name_)


@rpc("authority", "reliable")
func _named(key: String, name_: String) -> void:
	for p: Dictionary in pages:
		if p.key == key and p.name != name_:
			for s: Dictionary in slips.values():             # whoever is just asking for it has heard the new name already
				if s.get("page_asked", "") == key:
					s.say = s.say.replace(p.name, name_)
			p.name = name_
			_drawn_again(key)
			if not kitchen.host():
				Saved.bring_home(p)
			pages_changed.emit()


## the slips that ask for this dish
func _drawn_again(key: String) -> void:
	for n: int in slips:
		if slips[n].get("page_asked", "") == key and papers.has(n):
			papers._write(n)


# ------------------------------------------------------------ what they pay

func coins_in(n: int) -> int:
	return slips.get(n, {}).get("pays", 0) + slips.get(n, {}).get("side", 0)


## It has had a cup out of the pot over the fire, see side_pot.gd. The coins come with those for its own order; none: it wasn't good
@rpc("authority", "reliable")
func _had_some(n: int, extra: int) -> void:
	if slips.has(n) and not _seen.get(n, {}).get("coins", false):
		slips[n].side = extra
		papers._write(n)


const COINS := [-0.100, -0.155, -0.210, -0.265]                    # so far before the slip: right at its foot, and a step nearer when coins lie there already or something stands in the way

## At the foot of its own slip (Hassan: "pay in front of their card"): one sees whose they are, who hasn't paid yet, and no bowl hides them from a cook
func coins_place(n: int) -> Vector3:
	var at := Vector3(SPOTS[slips.get(n, {}).get("spot", 0)], Kitchen.TOP, SLIP_Z)
	var best := at
	var least := INF
	for i in COINS.size():
		var p := at + Vector3(0, 0, COINS[i])
		var cost := i * 0.1
		for it in kitchen.items:
			var q := it.global_position
			if q.y > 0.9 and it.holders.is_empty() and Vector2(q.x - p.x, q.z - p.z).length() < 0.045 + it.wide():
				cost += 1.0
		for id: int in purse.heaps:
			cost += 1.0 if p.distance_to(purse.heaps[id][0]) < 0.05 else 0.0
		if cost < least:
			least = cost
			best = p
	return best


func lay_coins(n: int) -> void:
	if not _seen.has(n) or _seen[n].coins:
		return
	_seen[n].coins = true
	if coins_in(n) > 0 and not _taken.has(heap_of(n)):
		purse.lay(heap_of(n), coins_place(n), coins_in(n))


var _taken := {}                                                  # heaps that are in the jar already, though some device hasn't seen them yet


## a cook's hand went over the counter: this heap and what lay on the way
func sweep(id: int) -> void:
	if not purse.heaps.has(id):
		return
	var ids := purse.along(id)
	if kitchen.host():
		_in_with(ids)
	elif kitchen.linked():
		_ask_sweep.rpc_id(1, ids)


@rpc("any_peer", "reliable")
func _ask_sweep(ids: PackedInt32Array) -> void:
	if kitchen.host() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		_in_with(ids)


func _in_with(ids: PackedInt32Array) -> void:
	var good := PackedInt32Array()
	var n := 0
	for id in ids:
		var n_ := id / 10                                    # a friend may see coins that this device hasn't come to yet
		var worth: int = purse.heaps[id][1] if purse.heaps.has(id) else coins_in(n_) if slips.has(n_) and heap_of(n_) == id and not _seen.get(n_, {}).get("coins", true) else 0
		if worth > 0 and not _taken.has(id):
			good.append(id)
			n += worth
	if n > 0:
		_all(_into_jar, [good, coins + n, n])


@rpc("authority", "reliable")
func _into_jar(ids: PackedInt32Array, all: int, more: int) -> void:
	for id in ids:
		_taken[id] = true
	coins = all
	today.coins += more
	_chalk()
	purse.sweep(ids, all)
	paid.emit(more)


# ------------------------------------------------------------ it goes, the day goes

func _over(n: int) -> void:
	if not _seen[n].coins:
		lay_coins(n)
	if slips.get(n, {}).has("page"):
		_into_book(slips[n].page)
	_seen.erase(n)
	slips.erase(n)
	papers.take_away(n)


## a new morning: what lay about is in the jar, and the slate is clean
func _on_dawn(_number: int) -> void:
	if kitchen.host():                                       # a friend's clock is a moment early or late: it hears of it from here
		if purse.heaps:
			_in_with(PackedInt32Array(purse.heaps.keys()))
		_all(_new_day, [])
		save.call_deferred()


@rpc("authority", "reliable")
func _new_day() -> void:
	today = {meals = 0, coins = 0}
	_chalk(true)


## the slate on the counter is for today only
func _chalk(wiped := false) -> void:
	var s: Slate = kitchen.get_node_or_null("Slate")
	if s:
		s.day_is(today.coins, wiped)


# ------------------------------------------------------------ the end of the day

## what a hand finds of a lantern on the cart
class Lamp extends StaticBody3D:
	var i := 0
	func _init(i_: int) -> void:
		i = i_ % 2
		position = Clearing.LAMPS[i_]
		collision_layer = 1
		collision_mask = 0
		var c := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.17, 0.28, 0.17)
		c.shape = b
		add_child(c)


## the lanterns burn, so somebody can put them out
func burns() -> bool:
	return on and not dark and Night.lamp(1, Day.hour) > BURNS


## A cook has put the lantern out: the day is over, and the night takes a few seconds. Who still sits there sleeps on the log
func douse(first: int) -> void:
	if kitchen.host():
		_all(_doused, [first])
		var day := kitchen.get_node_or_null("Day") as Day
		if day:
			await get_tree().create_timer(1.1).timeout
			if dark:
				day.to_morning()
	elif kitchen.linked():
		_ask_douse.rpc_id(1, first)


@rpc("any_peer", "reliable")
func _ask_douse(first: int) -> void:
	if kitchen.host() and burns() and kitchen.cooks.has(multiplayer.get_remote_sender_id()):
		douse(first)


@rpc("authority", "reliable")
func _doused(first: int) -> void:
	if dark:
		return
	dark = true
	Night.first = first
	for i in Clearing.LANTERNS.size():
		get_tree().create_timer(0.0 if i == first else 0.4).timeout.connect(func() -> void: Sfx.play("puff", Clearing.LANTERNS[i], 0.6))
	var g := guests()
	for t: Traveler in g.who.values() if g else []:
		t.waited = maxf(t.waited, 9999.0)


func _lamplight(dt: float) -> void:
	if dark and Day.part() == "day":                         # by then they would be out anyway
		dark = false
		Night.out = 0.0
	Night.out = move_toward(Night.out, 1.0 if dark else dims, dt * (1.6 if dark else 4.0))
	dims = 0.0


# ------------------------------------------------------------ the save

func _remember_fresh() -> void:
	_fresh = kitchen.whole()
	if _fresh.parts.has("Guests"):                           # the two in the menu sit there already; who stays says title.gd
		_fresh.parts.Guests = _fresh.parts.Guests.duplicate()
		_fresh.parts.Guests.who = []
	gifts.kits.remember()


## The real game begins, on the host: with the cart as it was left, or with a new one
func begin() -> void:
	open = true
	if guests():
		guests().crowd.begin()
	_save_in = OFTEN
	var w := Saved.read()
	var c: Dictionary = w.get("cart", Journey.with_both_carts() if Saved.journey and Saved.both_carts else {})
	Saved.called = str(c.get("name", ""))
	var same: bool = w.get("game", "") == Saved.game() and w.get("whole", {})
	if same:
		_become(_with_early(w.whole))
	else:
		_become(_with_early(_fresh))
	on = true
	dark = false
	var journey := kitchen.get_node_or_null("Journey") as Journey
	var on_road: bool = journey != null and (c.get("parts", {}).has("Journey") if c else Saved.journey)
	gifts.begin(c.get("gifts", {older = true} if c else {}), same, on_road)
	if on_road and not same:
		journey.sets_out(c.get("parts", {}).get("Journey", {}))
	if journey:
		journey.first_look()
	coins = c.get("coins", 0) + (0 if purse.heaps else c.get("lying", 0)) + (0 if same else gifts.back)
	var market := kitchen.get_node_or_null("Market") as Market
	if market:                                               # those in the bowl of a shop count as the cooks', and here they lie in it again
		coins -= market.inside()
	today = c.get("today", {meals = 0, coins = 0}).duplicate()
	_chalk()
	recent.assign(c.get("recent", []))
	pages = c.get("pages", []).duplicate(true)
	for p: Dictionary in Saved.from_friends():               # dishes this cook helped with at another cart
		_save_in = 4.0
		if not pages.any(func(q: Dictionary) -> bool: return q.key == p.key):
			pages.append(p)
	var had: Variant = c.get("last", {})                     # older saves only knew its key
	last = had if had is Dictionary else page_of(had).get("dish", {})
	pages_changed.emit()
	purse.tell(coins)
	var day := kitchen.get_node_or_null("Day")
	if day:
		day.set_to(c.get("hour", Day.FIRST), c.get("day", 1))
		day.running = true
	_clock = [Day.hour, Day.number]
	for p in kitchen.parts:                                  # what a piece of the kitchen wants to remember by itself
		if p != self and p.has_method("kept") and c.get("parts", {}).has(str(p.name)):
			p.kept(c.parts[str(p.name)])
		elif p.has_method("kept_nothing"):
			p.kept_nothing(c)


## Whoever sat by the fire in the menu stays there when the cooking starts, and is the first to be served. In a saved game somebody may be on the way to that seat:
## then that one takes another
func _with_early(whole: Dictionary) -> Dictionary:
	var g := guests()
	if g == null or g.early.is_empty() or not whole.get("parts", {}).has("Guests"):
		return whole
	var w := whole.duplicate()
	w.parts = w.parts.duplicate()
	w.parts.Guests = w.parts.Guests.duplicate()
	var there: Array = w.parts.Guests.who.duplicate(true)
	var has := func(n: int) -> bool: return there.any(func(o: Array) -> bool: return o[0] == n)
	for l: Array in g.pack().who:
		if not g.early.has(l[0]) or has.call(l[0]) or l[17] and not has.call(l[17][0]):
			continue
		for o: Array in there:
			if not l[17] and o[1] == l[1] and not o[5] and o[2] not in NOT_BY_THEMSELVES:
				var free := range(g.seats.size()).filter(func(i: int) -> bool: return not there.any(func(p: Array) -> bool: return p[1] == i) and not g.who.values().any(func(t: Traveler) -> bool: return t.seat_no == i))
				o[1] = free[0] if free else o[1]
		l[12] = true                                         # its slip is at the counter
		l[13] = 0.0
		there.append(l)
	w.parts.Guests.who = there
	return w


## things in a hand were in the hand of somebody who isn't here now
func _become(whole: Dictionary) -> void:
	var w := whole.duplicate()
	var held := {}
	for h: Array in w.get("holds", []):
		held[h[2]] = true
	w.cooks = []
	w.holds = []
	w.items = w.items.map(func(i: Array) -> Array:
		return [i[0], i[5], 1, i[3], i[4], i[5]] if held.has(i[0]) else [i[0], i[1], i[2] if i[2] == Guests.NOBODY else 1, i[3], i[4], i[5]])
	for i: Array in _fresh.get("items", []) if not w.get("parts", {}).get(str(name), {}).get("gifts", {}).has("kits") else []:      # saved before the pantry had baskets of its own: they hang there all the same
		if i[0] in Gather.TRUGS and not w.items.any(func(o: Array) -> bool: return o[0] == i[0]):
			w.items.append(i)
	kitchen.become(w)


func _send_home() -> void:
	var g := guests()
	if g:
		g.tidy()
		for n: int in g.who.keys():
			g._on_gone(n)
	for n: int in _seen.keys():
		_over(n)
	slips.clear()


func to_keep() -> Dictionary:
	var c := {day = _clock[1], hour = _clock[0], coins = coins, today = today.duplicate(), last = last, recent = Array(recent.duplicate()), pages = _all_pages(), gifts = gifts.keep(), parts = {}}
	var market := kitchen.get_node_or_null("Market") as Market
	if market:
		c.coins += market.inside()
	for id: int in purse.heaps:                              # with another version of the game the table is a new one: these are in the jar then
		c.lying = c.get("lying", 0) + purse.heaps[id][1]
	for p in kitchen.parts:
		if p != self and p.has_method("keep") and not (p is Journey and not Journey.on):
			c.parts[str(p.name)] = p.keep()
	return c


## also those that somebody is only just about to be happy about
func _all_pages() -> Array:
	var out := pages.duplicate(true)
	for s: Dictionary in slips.values():
		if s.has("page"):
			out.append(s.page.duplicate(true))
	return out


## only the real game, and only the cook whose cart it is
func save(by_the_way := false) -> void:
	_save_in = OFTEN
	if open and kitchen.host():
		var w := {game = Saved.game(), cart = to_keep(), whole = kitchen.whole()}
		if by_the_way:
			Saved.write_soon(w)
		else:
			Saved.write(w)


func stop() -> void:
	save()
	open = false
	on = false
	dark = false
	_send_home()
	purse.clear()
	gifts.clear()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_GO_BACK_REQUEST:
			save()


# ------------------------------------------------------------ for the kitchen

func pack() -> Dictionary:
	var out := []
	for n: int in slips:
		var s: Dictionary = slips[n]
		var here: Dictionary = _seen.get(n, {})
		out.append([n, s.say, s.by, s.spot, s.get("line", ""), s.get("pays", 0), s.get("face", ""), s.get("eats", ""), here.get("slip", false), here.has("said"), here.get("coins", false), s.get("dish", 0), here.get("back", INF), s.get("page_asked", ""), s.get("want", {}), s.get("no", ""), s.get("draws", ""), s.get("side", -1), s.get("order", {}), s.get("right", []), s.get("cook", 0), s.get("far", "")])
	return {on = on, dark = dark, slips = out, heaps = purse.heaps.duplicate(true), coins = coins, today = today.duplicate(), taken = _taken.keys(), gifts = gifts.pack(), pages = _all_pages(), side = side.pack()}


func unpack_first(w: Dictionary) -> void:
	if w.has("gifts"):
		gifts.unpack_first(w.gifts)


func unpack(w: Dictionary) -> void:
	on = w.get("on", on)
	dark = w.get("dark", false)
	if not kitchen.host():                                   # somebody else's cart
		open = false
	papers.clear()
	purse.clear()
	slips.clear()
	_seen.clear()
	_taken.clear()
	for id: int in w.taken:
		_taken[id] = true
	coins = w.coins
	purse.tell(coins)
	for id: int in w.heaps:
		purse.lay(id, w.heaps[id][0], w.heaps[id][1])
	pages = w.get("pages", []).duplicate(true)
	for s: Array in w.slips:
		_slip(s[0], s[1], s[2], s[3], s[13], s[16] if s.size() > 16 else "", s[18] if s.size() > 18 else {})
		slips[s[0]].want = s[14]                             # for a cart that goes on: they still want what they wanted
		if s[15]:
			slips[s[0]].no = s[15]
		slips[s[0]].dish = s[11]
		if s.size() > 17 and s[17] >= 0:
			slips[s[0]].side = s[17]
		if s.size() > 20:
			slips[s[0]].cook = s[20]
		if s.size() > 21 and s[21] and Specials.is_one(s[2]):      # it has walked very far, and still pays for that
			slips[s[0]].far = s[21]
			slips[s[0]].yes = Specials.ALL[s[2]].yes
		if s[7]:
			_verdict(s[0], s[4], s[5], s[6], s[7], {}, s[19] if s.size() > 19 else [])
	today = w.today                                          # the answers above have been counted already
	_chalk()
	gifts.unpack(w.gifts)
	side.unpack(w.get("side", {}))
	pages_changed.emit()
	_after.call_deferred(w.slips, w.get("side", {}))                            # the travelers are there after all pieces are unpacked


func _after(list: Array, cups := {}) -> void:
	side.hand_out.call_deferred(cups)                        # one moment later: first they sit down
	for s: Array in list:
		var n: int = s[0]
		var t := traveler(n)
		if t == null:                                        # only its back is left to see: no slip for that
			slips.erase(n)
			continue
		if not _seen.has(n):
			_seen[n] = {slip = false, coins = s[10]}
			if s[12] != INF:
				_seen[n].back = s[12]
			_listen(t, n)
		if s[9]:
			_seen[n].said = true
		if s[8]:
			lay_slip(n)
