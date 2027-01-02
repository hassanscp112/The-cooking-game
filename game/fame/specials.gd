class_name Specials
## The five who walk very far, one after the other as the cart's fame grows: what each of them carries, and what it wants made of that.
## What they bring grows, hides or swims where hardly anybody gets to (rare/part.gd): no crate holds it and no shop sells it.
##
##   Specials.comes(level, can, met, last)     who could come now: kinds, those who were never here first
##   Specials.wish(kind, can, met, r)          what it writes on its slip, for Evening
##
## level  from this fame on it comes          cloth  the colour of what its gift is tied up in
## rare   what only it brings                 tells  one line, when that lies open on the counter
## yes    what it says when it has what it wanted
## meals  name -> [what the slip says, [ways to make it], [what has to be in it], {what it carries for it, and how many}]. The first one needs nothing but a
##        pot and what it brings, so that it can be made on every cart. The rest need what stands in their third list and isn't in the fourth.
## Only real meals. Two words that never come in here: pork, and anything with alcohol. A new one goes through fame/tests/rules.tscn by itself.

const ALL := {
	dune = {level = 3, rare = "desert_truffle", cloth = Color(0.34, 0.44, 0.86), tells = "Desert truffles. They hide under hot sand, and only after good rain.",
		yes = ["Forty days of sand. This was worth it.", "I dug them up with my hands. You knew what to do with them.", "Now I can walk back."],
		meals = {
			lamb_truffles = ["Lamb with desert truffles", ["soup"], ["lamb", "desert_truffle"], {desert_truffle = 2, lamb = 1}],
			rice_truffles = ["Rice with desert truffles", ["rice"], ["rice", "desert_truffle"], {desert_truffle = 2}],
			eggs_truffles = ["Eggs with desert truffles", ["fried"], ["egg", "desert_truffle"], {desert_truffle = 2}],
		}},
	cliff = {level = 4, rare = "honeycomb", cloth = Color(0.84, 0.56, 0.20), tells = "Wild honeycomb. One climbs down a cliff on a rope to get it.",
		yes = ["The bees would forgive me for this.", "I hung on a rope for that. I would do it again.", "Sweet. And nobody stings me."],
		meals = {
			honey_lamb = ["Lamb in wild honey", ["soup"], ["lamb", "honeycomb"], {honeycomb = 2, lamb = 1}],
			honey_quail = ["Quail with wild honey", ["fried", "kebab", "grilled", "roast"], ["quail", "honeycomb"], {honeycomb = 2, quail = 1}],
		}},
	diver = {level = 5, rare = "red_prawn", cloth = Color(0.30, 0.62, 0.60), tells = "Red prawns. They live so deep that no light ever gets there.",
		yes = ["It is dark down there, and cold. This is neither.", "I held my breath for this.", "The sea never cooked them like that."],
		meals = {
			prawn_soup = ["Red prawn soup", ["soup"], ["red_prawn", "onion"], {red_prawn = 4}],
			garlic_prawns = ["Red prawns in garlic", ["fried"], ["red_prawn", "garlic"], {red_prawn = 4}],
			prawn_rice = ["Rice with red prawns", ["rice"], ["rice", "red_prawn"], {red_prawn = 4}],
		}},
	frost = {level = 6, rare = "cloudberry", cloth = Color(0.56, 0.18, 0.16), tells = "Cloudberries. One on each stalk, far up in the frozen north.",
		yes = ["I can feel my fingers again.", "There was ice in my sleeves. Now it is only water.", "So that is what summer tastes like."],
		meals = {
			berry_venison = ["Venison and cloudberries", ["soup"], ["venison", "cloudberry"], {cloudberry = 2, venison = 1}],
			pan_venison = ["Venison with cloudberries", ["fried", "grilled", "steak"], ["venison", "cloudberry"], {cloudberry = 2, venison = 1}],
		}},
	leaf = {level = 7, rare = "vanilla", cloth = Color(0.33, 0.50, 0.24), tells = "Vanilla. Its flower opens for one morning only, high in the trees.",
		yes = ["It smells like the morning I found it.", "It rains where I live. Always. Here it is warm.", "I will plant one for you."],
		meals = {
			pumpkin_vanilla = ["Pumpkin soup with vanilla", ["soup"], ["pumpkin", "vanilla"], {vanilla = 3, pumpkin = 1}],
			vanilla_rice = ["Vanilla rice with cream", ["soup", "rice"], ["rice", "vanilla", "cream"], {vanilla = 3}],
		}},
}
const FIRST := 3                             # fame: before that nobody has heard of this cart who lives so far away
const GAP := [13, 8]                         # so many meals lie between two of them, at first and when everybody knows the cart
const SOON := 4                              # but somebody who was never here doesn't wait so long


static func is_one(kind: String) -> bool:
	return ALL.has(kind)


## nobody asks for that who hasn't got it or sees it lie there
static func rare(food: String) -> bool:
	return ALL.values().any(func(s: Dictionary) -> bool: return s.rare == food)


static func rare_of(kind: String) -> String:
	return ALL[kind].rare


## so many meals until the next one comes
static func gap(level: int) -> int:
	return maxi(GAP[0] - maxi(0, level - FIRST), GAP[1])


static func unlocked(level: int) -> Array:
	return ALL.keys().filter(func(k: String) -> bool: return ALL[k].level <= level)


## what it could ask for here and now: all that it doesn't carry itself has to be there. `can` is Evening.can()
static func open(kind: String, can: Dictionary) -> Array:
	return ALL[kind].meals.keys().filter(func(id: String) -> bool:
		var m: Array = ALL[kind].meals[id]
		return m[1].any(func(way: String) -> bool: return way in can.get("makes", ["soup"])) and m[2].all(func(food: String) -> bool: return m[3].has(food) or Orders.there(food, can)))


## `met`: kind -> {times, meal: the last one}. `since`: meals since somebody like that was here
static func comes(level: int, can: Dictionary, met: Dictionary, last: String, since: int) -> Array:
	var all := unlocked(level).filter(func(k: String) -> bool: return not open(k, can).is_empty())
	var new := all.filter(func(k: String) -> bool: return not met.has(k))
	if new:
		return [new[0]] if since >= SOON else []
	if since < gap(level):
		return []
	var others := all.filter(func(k: String) -> bool: return k != last)
	return others if others else all


static func order(kind: String, id: String) -> Dictionary:
	var m: Array = ALL[kind].meals[id]
	return {name = m[0], what = m[1], of = m[2]}


static func wish(kind: String, can: Dictionary, met: Dictionary, r: RandomNumberGenerator, this := "") -> Dictionary:
	var all := open(kind, can)
	if all.is_empty():                                       # nobody would have sent it: a test, or a friend's older cart
		all = [ALL[kind].meals.keys()[0]]
	var others := all.filter(func(id: String) -> bool: return id != met.get(kind, {}).get("meal", ""))
	if others:
		all = others
	var id: String = this if ALL[kind].meals.has(this) else all[r.randi() % all.size()]
	var o := order(kind, id)
	var ways: Array = o.what.filter(func(w: String) -> bool: return w in can.get("makes", ["soup"]))      # the slip draws the first one: not a grill where there is none
	o.what = ways + o.what.filter(func(w: String) -> bool: return w not in ways)
	return {id = "far " + id, say = o.name + ".", want = {order = o}, far = id, yes = ALL[kind].yes}
