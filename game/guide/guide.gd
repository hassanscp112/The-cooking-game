class_name Guide
extends Node
## Somebody who has never cooked is shown how, if they want it: the answer to "Do you want a tutorial?" when a new cart begins, and a line on the slate
## (Settings.now.guide). Every player has their own, nobody else sees it.
##
## It is no list of orders. Two or three times a second it looks at what is really in the pot, on the board and in your hands, and says the next thing that
## is missing for a soup: water, something cut in it, salt, time, a taste, somebody who eats it. Do it in another order, or something else, and it goes on
## from there. Nobody waits for it and nothing is locked.
## After the first soup it only speaks up when something goes wrong, when a traveler didn't like a dish, and when you hold a food for the first time.
##
## What it says is in basics.gd, how it looks in page.gd. `sheet` is what one may read now:
##   {key, part: 0..1 how far that is, step: which of MARKS or -1, of: a thing to point at, at: or a place}        {}: nothing

signal learned(key: String)      # done, or read: its page gets a tick

const EVERY := 0.35              # seconds between two looks
const MARKS := [["fetch", "water", "away"], ["board", "none", "lay", "cut", "add", "more"], ["salt", "salt_more"], ["soft"], ["taste"], ["bowl", "wait", "serve"]]      # the parts of the first soup
const WATER := 1500.0            # millilitres: a small soup
const SMALL := 0.030             # metres: a slice no thicker than this is soon soft
const BIG := 0.042               # and this takes very long
const CRUMBS := 30.0             # grams of it that may stay on the board
const DRY := 500.0               # and so little of it is left when it has boiled away
const ALONE := 0.16              # of one kind only it takes a good deal more
const THIN := 0.028              # less food in it than this, for all the water, and nobody can taste it
const SOFT := 0.12               # so much of it may still be hard
const FULL := 200.0              # grams in a bowl
const NEAR := 6.0
const READ := 5.0                # seconds a sheet stays that nobody has to do anything about, and more for every letter
const SLOW := 0.045
const AGAIN := 75.0              # seconds until the same thing is said again
const TIMES := 3                 # and so often in all, as long as the game runs
const BLADES := ["knife", "cleaver", "long_knife"]
const VEGETABLES := ["carrot", "onion", "potato", "pumpkin", "mushroom", "zucchini", "pepper", "beetroot", "tomato", "garlic", "cabbage"]

var kitchen: Kitchen
var sheet := {}
var unread := false              # something lies over the paper: it waits
var _t := 0.0
var _now := 0.0
var _note := {}                  # a sheet with its own time: {key, left, of}
var _next: Array[Dictionary] = []
var _said := {}                  # key -> [how often, when]
var _why := {}                   # traveler -> what was wrong with the dish, until its answer is there to be read
var _tasted := false             # this soup, when it was soft
var _was := {}                   # number of a piece -> how done it was: what gets done is on a fire
var _began := false
var _best := -1                  # so far this soup has come


func _ready() -> void:
	var e := kitchen.get_node_or_null("Evening") as Evening
	if e:
		e.judged.connect(_judged)
	else:                                                    # it comes after this one
		kitchen.child_entered_tree.connect(func(n: Node) -> void:
			if n is Evening and not n.judged.is_connected(_judged):
				n.judged.connect(_judged))


static func at(k: Kitchen) -> Guide:
	return k.get_node_or_null("Guide") as Guide


static func wanted() -> bool:
	return Settings.now.guide


static func has_learnt(key: String) -> bool:
	return key in Settings.now.learnt.split(",")


## the first soup is done
static func can_cook() -> bool:
	return has_learnt("soup")


func _learn(key: String) -> void:
	if not has_learnt(key):
		Settings.put("learnt", (Settings.now.learnt + "," + key).trim_prefix(","))


func _process(dt: float) -> void:
	if not wanted() or not kitchen.looks or kitchen.my_cook() == null or kitchen.flat == null:
		if _began:
			_began = false
			_forget()
		return
	_began = true
	_now += dt
	_t += dt
	if _note and not unread:
		_note.left -= dt
		if _note.left <= 0.0:
			_learn(_note.key)
			learned.emit(_note.key)
			_note = {}
	if _t < EVERY:
		return
	_t = 0.0
	_look()


## another cart, or switched off: nothing of it is waiting any more
func _forget() -> void:
	sheet = {}
	_note = {}
	_next.clear()
	_said.clear()
	_why.clear()
	_was.clear()
	_tasted = false
	_best = -1


func _look() -> void:
	_answers()
	_goes_wrong()
	var step := {} if can_cook() else _with_a_hand(_soup())
	if can_cook():
		_first_time()
	if _note.is_empty() and _next:
		_note = _next.pop_front()
		if _note.has("until") and _note.until.call():        # over before anybody could read it
			_note = {}
	if _note:
		if _note.has("until") and _note.until.call() and _note.left > 0.6:
			_note.left = 0.6
		sheet = {key = _note.key, part = 0.0, step = -1, of = _note.get("of")}
		return
	if step and step.get("step", -1) < _best and step.key not in MARKS[1]:      # the soup was poured away, or somebody made it better
		_best = step.step
	if step and sheet.get("key", "") != step.key and sheet.get("step", -1) >= 0 and _after(sheet.key, step.key):
		_learn(sheet.key)
		learned.emit(sheet.key)
	_best = maxi(_best, step.get("step", -1))
	sheet = step


## is that later in the recipe? Only what one has really done gets its tick
static func _after(was: String, now: String) -> bool:
	var all := []
	for m: Array in MARKS:
		all.append_array(m)
	return all.find(now) > all.find(was)


# ------------------------------------------------------------ the first soup

## what comes next has to be taken, and both hands are full: first one of them has to be free
func _with_a_hand(step: Dictionary) -> Dictionary:
	var f := kitchen.flat
	if step.is_empty() or f.hand().held == null or f.other().held == null:
		return step
	var it := step.get("of") as Item
	if it == null or it in _held() or it == pot_now() or step.key in ["lay", "cut"] and it.kind != "knife":
		return step
	if step.key == "add" and _held().any(func(i: Item) -> bool: return i.kind in BLADES):
		return step
	return _step("full", step.step, step.part, null, f.hand().held.home.origin + Vector3.UP * 0.1)


func _soup() -> Dictionary:
	if Steps.busy():                                         # out on the road the camp comes first
		return {}
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	var pot := pot_now()
	if l == null or pot == null or Clearing.fire == Vector2.ZERO and pot is Hung:
		return {}
	var held := _held()
	var d := Dish.of(kitchen, pot)
	var b: Brew = l.brews.get(pot.id)
	var ml := b.amount() if b else 0.0
	var kinds := Meal.foods(d).size() if d else 0
	_tasted = _tasted and kinds > 0                          # another soup, another taste
	var eats := _eats(l, pot, held)                          # a full bowl, and somebody waits: whatever the rest in the pot lacks by now, that comes first
	if eats.key == "serve":
		return eats
	if ml < WATER * (1.0 if kinds == 0 else 0.3):
		return _water(l, pot, held, ml)
	if kinds == 0:                                           # with a bucket in one hand there is none left for the next things
		for it: Item in held:
			if it.kind in ["bucket", "jug"]:
				return _step("away", 0, 1.0, null, it.home.origin + Vector3.UP * 0.1)
	var food := _food_in(d)
	if _small_in(held):                                      # the last slices may be more than it needs: they are cut and in the hand
		return _step("add", 1, 1.0, pot)
	if kinds == 0 or food < THIN or kinds < 2 and food < ALONE:
		var more := _vegetables(pot, held, kinds, food)
		if more:
			return more
	var salt: float = d.taste.salt
	if Flavour.needs_salt(d.taste) or salt < Worth.SALT.bland:
		var cellar := _nearest("salt_cellar")
		return _step("salt" if salt < 0.12 else "salt_more", 2, salt / Worth.SALT.right, pot if cellar and cellar in held else cellar)
	if d.raw > SOFT:
		return _step("soft", 3, _how_soft(l, pot), pot)
	if not _tasted:
		for it: Item in held:
			if it.kind == "tasting_spoon" and Tasting.at(kitchen) and Tasting.at(kitchen).looking(it):
				_tasted = true
		var spoon := _nearest("tasting_spoon")
		if held.any(func(i: Item) -> bool: return i.kind == "bowl"):      # somebody is in a hurry
			_tasted = true
		if spoon and not _tasted:
			return _step("taste", 4, 0.0, pot if spoon in held else spoon)
	return _eats(l, pot, held)


## all pieces in it taken together: 0 raw .. 1 as soft as they should be
func _how_soft(l: Liquids, pot: Item) -> float:
	var all := Morsels.at(kitchen)
	var grams := 0.0
	var soft := 0.0
	for id in l.bits.of_things(pot.id):
		var o := kitchen.thing(id)
		if o and all and _is_vegetable(o):
			var g := all.grams(o)
			grams += g
			soft += g * clampf(all.of(o).done / Dish.DONE, 0.0, 1.0)
	return soft / grams if grams > 0.0 else 0.0


func _water(l: Liquids, pot: Item, held: Array, ml: float) -> Dictionary:
	var with: Item = null                                    # something with water in it
	for it: Item in held + kitchen.of("bucket") + kitchen.of("jug"):
		if with == null and it != pot and l.brews.has(it.id) and float(l.brews[it.id].parts.get("water", 0.0)) > 300.0:
			with = it
	var part := ml / WATER
	if with:
		return _step("water", 0, part, pot if with in held else with)
	for it: Item in held:
		if it.kind in ["bucket", "jug"]:
			var t := Places.ground("trough")
			var p: Vector2 = t.at
			return _step("fetch", 0, part, null, Vector3(p.x, Clearing.high(p) + 0.45, p.y))
	return _step("fetch", 0, part, _nearest("bucket"))


func _vegetables(pot: Item, held: Array, kinds: int, food: float) -> Dictionary:
	var part := clampf(maxf(food / ALONE, minf(kinds * 0.5, food / THIN)), 0.0, 1.0)
	var board := _nearest("board")
	var big: Item = null
	var small: Item = null
	for it: Item in held:
		if it.kind != "board" and not it.kind in BLADES and ([it] + it.cargo).any(func(o: Item) -> bool: return _is_vegetable(o) and not _small(o)):
			big = it
	if big:
		return _step("lay", 1, part, board)
	var heavy := Vector2.ZERO                                # what is small on it, and what isn't
	var left := 0.0                                          # and what is only the rest of the carrot in the soup
	for o in kitchen.riders(board) if board else []:
		if _is_vegetable(o):
			var g := Morsels.at(kitchen).grams(o)
			var rest := _cut(o) and _is_in(pot, o.root)
			if _small(o):
				small = o
				heavy.x += g
				left += g if rest else 0.0
			elif not rest:
				big = o
				heavy.y += g
	if heavy.y < heavy.x * 0.5:                              # a stump may stay as it is
		big = null
	if heavy.x < CRUMBS and left == heavy.x:
		small = null
	if big:
		var blade := _nearest("knife")
		return _step("cut", 1, part, big if blade == null or held.any(func(i: Item) -> bool: return i.kind in BLADES) else blade)
	if small:
		return _step("add", 1, part, small)
	for o in kitchen.every(Food):                            # cut, and it lies beside the board
		if _is_vegetable(o) and not o.inside and _small(o) and board and o.global_position.distance_to(board.global_position) < 0.9:
			return _step("add", 1, part, o)
	var next := _vegetable()
	if next == null:                                         # on a journey everything runs out: then one kind has to do
		return _step("none", 1, part, null) if food < THIN else {}
	return _step("board" if kinds == 0 else "more", 1, part, next)


## an uncut one, and best of all one that isn't in the soup yet
func _vegetable() -> Item:
	var pot := pot_now()
	var d := Dish.of(kitchen, pot) if pot else {}
	var has: Dictionary = d.get("kinds", {})
	var me := kitchen.my_cook().head
	var best: Item = null
	var least := INF
	for o: Item in kitchen.every(Food):
		if not _is_vegetable(o) or o.inside or o.holders or o.afloat:
			continue
		var far := o.global_position.distance_to(me) + (8.0 if has.get(o.kind, 0.0) > 0.004 else 0.0) + 0.4 * VEGETABLES.find(o.kind)
		if far < least:
			least = far
			best = o
	return best


## in the hand: a heap of pieces, or a board full of them
func _small_in(held: Array) -> bool:
	for it: Item in held:
		if it.kind in BLADES and it.cargo.size() < 3:        # one slice that clings to the blade is not on its way to the pot
			continue
		if ([it] + it.cargo).any(func(o: Item) -> bool: return _is_vegetable(o) and _small(o)):
			return true
	return false


func _is_in(pot: Item, root: int) -> bool:
	var l: Liquids = kitchen.get_node("Liquids")
	return Array(l.bits.of_things(pot.id)).any(func(id: int) -> bool: return kitchen.thing(id) != null and kitchen.thing(id).root == root)


static func _is_vegetable(o: Item) -> bool:
	return o is Food and o.kind in VEGETABLES


func _small(o: Item) -> bool:
	return _cut(o) and Morsels.at(kitchen) != null and Morsels.at(kitchen).thickness(o) <= SMALL


static func _cut(o: Item) -> bool:
	return o.cuts > 0 or o.root != o.id


## what part of it is no water
static func _food_in(d: Dictionary) -> float:
	var all := 0.0
	for k: String in d.get("kinds", {}):
		if k not in ["water", "broth", "oil", "sesame_oil", "glaze", "salt"]:
			all += float(d.kinds[k])
	return all


func _eats(l: Liquids, pot: Item, held: Array) -> Dictionary:
	var full: Item = null
	var empty: Item = null
	for b: Item in held + _by_distance(kitchen.of("bowl")):
		if b.kind != "bowl":
			continue
		var much: float = l.brews[b.id].amount() if l.brews.has(b.id) and not _only_water(l.brews[b.id]) else 0.0
		if much >= FULL and full == null:
			full = b
		elif much < FULL and (empty == null or b in held) and not (b.holders and b not in held):
			empty = b
	var e := kitchen.get_node_or_null("Evening") as Evening
	var g := kitchen.get_node_or_null("Guests") as Guests
	var place := Vector3.INF
	for n: int in e.slips if e and e.on else {}:
		if e.slips[n].has("eats") and e.answer_of(n) == "":   # somebody has it, and now one waits for their face
			return _step("serve", 5, 1.0, null)
		if place == Vector3.INF and e._seen.get(n, {}).get("slip", false) and not e.slips[n].has("eats") and (g == null or g.who.has(n)):
			place = Vector3(Evening.SPOTS[e.slips[n].spot], Kitchen.TOP + 0.02, Evening.SERVE_Z)
	if full and full not in held and e and e.whose(full.global_position) >= 0:      # it stands there, and they are about to take it
		return _step("serve", 5, 0.9, null)
	if full and place != Vector3.INF:
		return _step("serve", 5, 0.66, null if full in held else full, place if full in held else Vector3.INF)
	if place == Vector3.INF:
		return _step("wait", 5, 0.0, null)
	var filled: float = l.brews[empty.id].amount() / FULL if empty and l.brews.has(empty.id) else 0.0
	return _step("bowl", 5, 0.33 * filled, pot if empty in held else empty)


## nobody has put soup in there
static func _only_water(b: Brew) -> bool:
	for k: String in b.parts:
		if k != "water" and b.parts[k] > 1.0:
			return false
	return true


func _step(key: String, step: int, part: float, of: Variant, at_ := Vector3.INF) -> Dictionary:
	return {key = key, step = step, part = clampf(part, 0.0, 1.0), of = of, at = at_}


## The pot one cooks in: what has most food in it, else the one over the cooks' fire, else the one on the cart. Not the travelers' own
func pot_now() -> Item:
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	var best: Item = null
	var most := -1.0
	for v: Item in kitchen.of("cauldron") + kitchen.of("pot"):
		if v.id == CampTripod.BIG or l == null or not l.brews.has(v.id):
			continue
		var b: Brew = l.brews[v.id]
		var much := (2.0 if v.kind == "cauldron" else 0.0) + minf(b.amount() / 1000.0, 1.0)
		for id in l.bits.of_things(v.id):
			much += 4.0
		for k: String in b.parts:
			much += 4.0 if k not in ["water", "broth"] and not k.begins_with("~") and float(b.parts[k]) > 20.0 else 0.0
		if much > most:
			most = much
			best = v
	return best


func _held() -> Array:
	var out := []
	for h: Hand in [kitchen.flat.hand(), kitchen.flat.other()]:
		if is_instance_valid(h.held) and h.held not in out:
			out.append(h.held)
	return out


func _by_distance(all: Array) -> Array:
	var me := kitchen.my_cook().head
	var out := all.filter(func(i: Item) -> bool: return i.global_position.y > -5.0)
	out.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.distance_squared_to(me) < b.global_position.distance_squared_to(me))
	return out


func _nearest(kind: String) -> Item:
	for it: Item in _held():
		if it.kind == kind:
			return it
	var all := _by_distance(kitchen.of(kind).filter(func(i: Item) -> bool: return i.holders.is_empty()))
	return all[0] if all else null


# ------------------------------------------------------------ what a traveler thought of it

## only the host knows why: it tells everybody
func _judged(n: int, _dish: Dictionary, v: Dictionary) -> void:
	_hear_why(n, v.why, v.good or v.asked)
	if kitchen.linked() and multiplayer.get_peers():
		_hear_why.rpc(n, v.why, v.good or v.asked)


@rpc("authority", "reliable", "call_remote")
func _hear_why(n: int, why: String, ate: bool) -> void:
	_why[n] = [why.get_slice(":", 0), ate, _now]


## their face first, then what they say, and then what to do about it
func _answers() -> void:
	var e := kitchen.get_node_or_null("Evening") as Evening
	for n: int in _why.keys():
		var w: Array = _why[n]
		if _now - w[2] < 1.5 or e and e.slips.has(n) and e.answer_of(n) == "" and _now - w[2] < 15.0:
			continue
		_why.erase(n)
		if w[1] and not can_cook() and sheet.get("step", -1) >= 0:
			for m: Array in MARKS:
				for key: String in m:
					_learn(key)
			_learn("soup")
			learned.emit(sheet.key)
			_say("soup", {}, true)
		if w[0] and w[0] != "minds":
			_say(Basics.wrong(w[0]), {}, true)


# ------------------------------------------------------------ what goes wrong before your eyes

func _goes_wrong() -> void:
	var me := kitchen.my_cook().head
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	for id: int in l.stew.stuck if l else {}:
		var v := kitchen.thing(id)
		if v and l.stew.stuck[id] > 0.12 and v.global_position.distance_to(me) < NEAR:
			_say("stuck", {of = v, until = func() -> bool: return float(l.stew.stuck.get(id, 0.0)) < 0.06})
	var cooks := pot_now() if l else null
	if cooks:
		var d := Dish.of(kitchen, cooks)
		if d and Meal.foods(d):
			var b: Brew = l.brews[cooks.id]
			if d.taste.salt > Worth.SALT.too_much:
				_say("salty", {of = cooks, until = func() -> bool: return Dish.of(kitchen, cooks).get("taste", {}).get("salt", 0.0) < Worth.SALT.too_much})
			if b.heat > 92.0 and b.amount() < DRY:
				_say("boils", {of = cooks, until = func() -> bool: return not l.brews.has(cooks.id) or l.brews[cooks.id].amount() > DRY * 1.2})
	if l and not can_cook():
		var pot := cooks
		if pot:
			for id in l.bits.of_things(pot.id):
				var o := kitchen.thing(id)
				if o and _is_vegetable(o) and Morsels.at(kitchen).thickness(o) > BIG and Morsels.at(kitchen).of(o).done < 0.3:
					_say("whole")
					break
			if pot is Hung and Clearing.fire != Vector2.ZERO and Clearing.fire_power() < 0.42 and l.brews[pot.id].amount() > WATER:
				_say("low", {at = Clearing.FIRE})
	_over_the_fire(me)


## What lies over coals or in a pan: golden below, done, or too dark. Only what gets more done since the last look is on a fire
func _over_the_fire(me: Vector3) -> void:
	var all := Morsels.at(kitchen)
	var now := {}
	var golden: Item
	var ready: Item
	var black: Item
	for id: int in all.all if all else {}:
		var m: Morsel = all.all[id]
		var was: Vector2 = _was.get(id, Vector2(m.done, m.brown))
		now[id] = Vector2(m.done, m.brown)
		if m.how in ["pot", ""] or m.done - was.x < 0.0004 and m.brown - was.y < 0.0004:
			continue
		var it := kitchen.thing(id)
		if it == null or it.global_position.distance_to(me) > NEAR * 0.6:
			continue
		if m.brown > 0.80:
			black = it
		elif m.done >= 1.0 and m.brown > 0.3 and Larder.line(it.kind).risky:
			ready = it
		elif m.brown > Browning.GOLDEN and m.brown < 0.6 and m.done < 0.8:
			golden = it
	_was = now
	if black:
		_say("black", {of = black})
	elif ready:
		_say("ready", {of = ready})
	elif golden:
		_say("golden", {of = golden})


# ------------------------------------------------------------ for the first time in your hand

func _first_time() -> void:
	if _note or _next:
		return
	for it: Item in _held():
		var key := first(it)
		if key and not has_learnt(key):
			_say(key, {until = func() -> bool: return false})
			return


func first(it: Item) -> String:
	if it.holds_what and it.card.has("dry"):
		return Basics.first_of(it.card.dry)
	var l := kitchen.get_node_or_null("Liquids") as Liquids
	if it.kind in Basics.KINDS or it is Food:
		return Basics.first_of(it.kind)
	if it.card.has("dry"):
		return Basics.first_of(it.card.dry)
	if it.card.has("grains") and it.card.grains is String:
		return Basics.first_of(it.card.grains)
	return Basics.first_of(l.mostly(it)) if l and l.brews.has(it.id) else ""


## one more sheet. `must`: also when it was said a moment ago
func _say(key: String, more := {}, must := false) -> void:
	var had: Array = _said.get(key, [0, -INF])
	if _note.get("key", "") == key or _next.any(func(n: Dictionary) -> bool: return n.key == key):
		return
	if not must and (had[0] >= TIMES or _now - had[1] < AGAIN) or _next.size() >= 2:
		return
	_said[key] = [had[0] + 1, _now]
	var words := Basics.of(key)
	_next.append({key = key, left = READ + SLOW * (words[1].length() + words[2].length())}.merged(more))
