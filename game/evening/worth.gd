class_name Worth
## Every number of the evening in one place: what a meal pays, what things cost, how many come. Change them here and nowhere else.

## coins for one dish that is what they asked for and delicious. Only how it was made counts, see "what" in cooking/dish.gd
const PRICE := {tea = 3, soup = 5, bread = 5, cold = 5, noodles = 6, fried = 6, kebab = 8, rice = 8, dolma = 8, masgouf = 9, roast = 9, pizza = 10}
const USUAL := 5                          # and for what nobody has written down yet
const SIDE := 2                           # extra from everybody who takes a cup out of the pot over the campfire, if it is good; a child pays half
const SIDE_CUP := 220.0                   # millilitres in such a cup
const SIDE_LEAST := 450.0                 # grams: with less in it nobody dips
const SIDE_REST := 7.0                    # seconds a cook must have left it alone
const NEW_DISH := 3                       # extra, the first time somebody loves a dish

## travelers a day and at the fire at once, for one, two, three and four cooks
const A_DAY := [6, 8, 10, 12]
const AT_ONCE := [2, 3, 4, 5]
## share of the day's travelers who come between these hours; in the morning it is quiet
const COME := [[9.5, 16.0, 0.34], [16.0, 21.4, 0.66]]
const FIRST_DAY := 7.6                    # but on the very first day somebody comes soon, so that there is something to do

## from which day on a slip may hold so many wishes at once
const TWO_FROM := 4
const THREE_FROM := 9

## salt in grams for 100 g of food, as agreed for all food (cooking/)
const SALT := {bland = 0.4, right = 0.6, much = 1.2, too_much = 1.6}
const RAW := 0.25                         # more than this share still hard
const BURNT := 0.10                       # or black
const MUSH := 0.60                        # or fallen to pieces
const MUDDY := 0.6                        # tastes that fight each other
const COLD := 38.0                        # degrees
const HOT := 82.0
const FEW := 60.0                         # grams: that was a spoonful, not a meal

## what the words on the slips mean, measured on the soups one can cook (evening/tests/probe.gd); a bowl holds 800 grams
const THICK := [0.40, 1.0]                # two loaves in a pot
const THIN := [0.0, 0.16]
const CLEAR := [0.0, 0.52]                # few things in much water
const BRIM := [560.0, 99999.0]
const SMALL_BOWL := [0.0, 260.0]
const BIG_PIECE := [3.0, 99.0]            # centimetres
const SMALL_PIECE := [0.0, 1.8]
const SOFT_PIECE := [0.0, 2.5]
const WARM := [42.0, 200.0]               # degrees
const STEAMING := [62.0, 200.0]
const LUKEWARM := [38.0, 60.0]
const MILD := [0.0, 0.9]                  # grams of salt in 100

## What travelers bring, one after the other; two are always waiting by the road. What isn't in the game yet is left out.
##   id      its word in the save: never change one that is out there
##   look    its bundle (tools/art/gifts.py)            say     what is on the note, by hand
##   parts   the pieces of the kitchen it is, by title  makes   what one can cook with it, as in cooking/dish.gd
##   foods   sacks: what lies in the crates from then on (pantry/pantry.gd)
##   things  [kind, x, z, degrees] on the counter       cozy    only nice to look at, see cozy.gd
##   at      where it is set up: see PLACES in gifts.gd
##   after   not before that one, or those
##   gone    nobody brings it any more, but older saves know it. Its line stays: the numbers of all things in crates are counted from here
## A cook earns about 60 coins on the first day and 150 to 250 later on: something small every few meals, something big about once a day.
const GIFTS := [
	{id = "sack_1", price = 5, look = "Sack", foods = ["black_pepper", "garlic", "potato", "oil"], at = "pantry", say = "Garlic, pepper, potatoes, oil. My eyes are still wet."},
	{id = "tea", price = 20, look = "Kettle", parts = ["Tea"], makes = ["tea"], at = "tea", say = "A kettle and glasses. Too quiet for me alone."},
	{id = "bowls", price = 8, look = "Crate", things = [["bowl", 0.86, 0.22, 40], ["bowl", 1.06, 0.24, 100], ["bowl", 1.26, 0.22, 200]], at = "bowls", say = "Three more bowls. One of them wobbles."},
	{id = "mortar", price = 40, look = "Mortar", parts = ["Mortars"], makes = ["cold"], at = "mortar", say = "A mortar. It is heavier than I am."},
	{id = "sack_2", price = 12, look = "Sack", foods = ["spinach", "parsley", "lemon"], at = "pantry", say = "Something green, and lemons. I ate one like an apple."},
	{id = "cushions", price = 15, look = "Crate", cozy = true, at = "logs", say = "Cushions. The log is hard."},
	{id = "manqal", price = 70, look = "Manqal", parts = ["Manqal"], makes = ["kebab"], foods = ["lamb", "tail_fat"], at = "manqal", say = "A manqal, for kebab. You need to fan it."},
	{id = "pan", price = 80, look = "Pan", parts = ["Frying"], makes = ["fried"], at = "pan", say = "A pan, and eggs. None of them hatched."},
	{id = "sack_3", price = 18, look = "Sack", foods = ["lentils", "rice", "peas", "turmeric"], at = "pantry", say = "Lentils, rice, peas. I counted them on the way."},
	{id = "lanterns", price = 25, look = "Crate", cozy = true, at = "lanterns", say = "Two lanterns. The third one is mine."},
	{id = "flour", price = 110, look = "Flour", parts = ["Bakery"], makes = ["bread"], foods = ["flour"], at = "flour", say = "Flour. Do not sneeze."},
	{id = "board", price = 12, gone = true, things = [["board", 0.05, 0.20, 90], ["knife", -0.32, 0.30, 180]]},
	{id = "bowls_2", price = 20, look = "Crate", things = [["bowl", 0.96, 0.385, 70], ["bowl", 1.16, 0.385, 10], ["bowl", 0.96, 0.05, 130], ["bowl", 1.16, 0.05, 250]], at = "bowls", say = "Four more bowls. The rain washed them."},
	{id = "sack_4", price = 22, look = "Sack", foods = ["tomato", "beetroot", "chili", "pepper"], at = "pantry", say = "Everything red I could find."},
	{id = "sack_7", price = 24, look = "Sack", foods = ["cucumber", "aubergine", "dill", "pomegranate"], at = "pantry", say = "Cucumbers, and a purple one. Knock on the red ones, they rattle."},
	{id = "tannour", price = 150, look = "Oven", parts = ["Tannour"], makes = ["bread"], at = "tannour", after = "flour", say = "A clay oven. Bread sticks to its wall. So did I."},
	{id = "saj", price = 180, look = "Saj", parts = ["Saj"], makes = ["bread"], at = "saj", after = "flour", say = "A bread iron. I wore it as a hat."},
	{id = "rice", price = 190, look = "Rice", parts = ["Dolma"], makes = ["rice", "dolma"], at = "rice", say = "Rice, and the widest pot I ever carried."},
	{id = "cloths", price = 30, look = "Crate", cozy = true, at = "cloth", say = "A cloth for your cart. It was my curtain."},
	{id = "masgouf", price = 220, look = "Masgouf", parts = ["Seafood"], makes = ["masgouf"], foods = ["carp", "shrimp"], at = "masgouf", say = "An iron ring and a tray, for a whole big fish."},
	{id = "sack_5", price = 30, look = "Sack", foods = ["chicken", "bone"], at = "pantry", say = "Chicken, and bones. A cat followed me the whole way."},
	{id = "roast", price = 250, look = "Spit", parts = ["Roast"], makes = ["roast"], at = "roast", say = "A pole, a cord and a leg of lamb. Give it a spin."},
	{id = "mittens", price = 35, look = "Crate", cozy = true, at = "mittens", say = "Mittens, a colour for each of you. I only have one hand left."},
	{id = "sack_6", price = 35, look = "Sack", foods = ["pumpkin", "honey", "flour"], at = "pantry", say = "A pumpkin and honey. The bees know where I live."},
	{id = "oven", price = 360, look = "Oven", parts = ["Oven", "Pizzas"], makes = ["pizza", "bread"], foods = ["sujuk"], at = "oven", after = "flour", say = "An oven. My back wants to talk to you."},
]


static func gift(id: String) -> Dictionary:
	for g: Dictionary in gifts():
		if g.id == id:
			return g
	return {}


## these, and what other folders bring by themselves: `var gift := {id = "saw", price = 10, look = "Crate", ...}` in their part.gd
static func gifts() -> Array:
	if _gifts.is_empty():
		_gifts = GIFTS.duplicate()
		for p in Plugs.all():
			var g: Variant = p.get("gift")
			if g is Dictionary and g.has("id") and g.has("price"):
				var more: Dictionary = g.merged({parts = [p.title], look = "Crate", say = ""})
				var i := 0
				while i < _gifts.size() and _gifts[i].price <= more.price:
					i += 1
				_gifts.insert(i, more)
	return _gifts


static var _gifts := []


static func price(what: String) -> int:
	return PRICE.get(what, dishes().get(what, {}).get("coins", USUAL))


## What other folders can cook that isn't in here, in their part.gd. `what` is the word their eats() gives:
##   var dishes := {burger = {coins = 8, word = "a burger", names = ["Stack", "Bun"], wishes = {
##       smash = {say = "Something flat that was round before."}, high = {say = "...", want = {what = ["burger"], least = 4}, from = 3}}}}
## `names`: the second half of the names the notebook thinks of. `wishes`: as in wishes.gd; without `want` any of these will do
static func dishes() -> Dictionary:
	if _dishes.is_empty():
		_dishes = {"": {}}                                   # asked once
		_dishes.merge(Plugs.lines("dishes"))
	return _dishes


static var _dishes := {}


static func cooks(n: int, table: Array) -> int:
	return table[clampi(n, 1, table.size()) - 1]
