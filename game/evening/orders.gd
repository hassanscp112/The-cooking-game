class_name Orders
## Now and then somebody knows exactly what it wants: this pizza, that burger. Everybody else still says it in loose words (wishes.gd).
## An order is a name and a few foods, no amounts and no steps. Its slip shows the dish and every food that has to be in it.
##
##   Orders.pick(who, can, r)        an order that can be cooked here right now, or {}
##   Orders.compare(dish, order)     what of it is right, what is missing, what nobody asked for
##
## An order: {name, what, of}. what: the ways to make it, as in cooking/dish.gd, the first one is meant. of: the foods, by their names in the
## larder or a group below. Nobody orders what isn't there: each of `of` has to be in the crates, or to be made out of what is, see FROM.
## Where the way alone doesn't say that it can be made, there is a fourth list: one of these stations (by title) or things has to be there as well.
## A new one is a line in ALL, or in `var orders := {..}` of a part's own part.gd. tests/orders.tscn says whether it can be drawn, cooked and recognised. Only real meals, and Hassan's rules for
## food count for them as well: no pork, no alcohol.

const ALL := {
	# ---- soup. The first one can be made on the first day
	carrot_soup = ["Carrot soup", ["soup"], ["carrot", "onion"]],
	mushroom_soup = ["Creamy mushroom soup", ["soup"], ["mushroom", "onion", "cream"]],
	potato_soup = ["Potato soup", ["soup"], ["potato", "onion", "garlic"]],
	tomato_soup = ["Tomato soup", ["soup"], ["tomato", "onion", "garlic"]],
	pumpkin_soup = ["Creamy pumpkin soup", ["soup"], ["pumpkin", "onion", "cream"]],
	lentil_soup = ["Lentil soup", ["soup"], ["lentils", "onion", "carrot"]],
	leblebi = ["Leblebi with onion", ["soup"], ["chickpeas", "onion"]],
	beef_stew = ["Beef stew", ["soup"], ["beef", "potato", "carrot", "onion"]],
	lamb_stew = ["Lamb and tomato stew", ["soup"], ["lamb", "tomato", "onion"]],
	chicken_soup = ["Chicken soup", ["soup"], ["chicken", "carrot", "onion"]],
	beet_soup = ["Beetroot soup", ["soup"], ["beetroot", "potato", "onion"]],
	spinach_soup = ["Spinach and chickpeas", ["soup"], ["spinach", "chickpeas", "onion"]],
	shank_soup = ["Beef shank soup", ["soup"], ["beef_shank", "carrot", "onion"]],
	venison_stew = ["Venison stew", ["soup"], ["venison", "carrot", "onion"]],
	camel_stew = ["Camel stew", ["soup"], ["camel", "potato", "onion"]],
	fish_soup = ["Fish soup", ["soup"], ["carp", "tomato", "onion"]],
	# ---- a glass of tea
	tea_sweet = ["Sweet tea", ["tea"], ["tea", "sugar"]],
	tea_mint = ["Mint tea", ["tea"], ["tea", "mint"]],
	tea_cardamom = ["Cardamom tea", ["tea"], ["tea", "cardamom"]],
	tea_lime = ["Dried lime tea", ["tea"], ["dried_lime", "sugar"]],
	# ---- cold, out of the mortar or off the board
	hummus = ["Hummus", ["cold"], ["chickpeas", "tahini", "lemon"]],
	mutabbal = ["Mutabbal", ["cold"], ["aubergine", "tahini", "lemon"]],
	jajik = ["Jajik", ["cold"], ["yogurt", "cucumber"]],
	salad = ["Chopped salad", ["cold"], ["tomato", "cucumber", "onion"]],
	salad_green = ["Salad with parsley", ["cold"], ["tomato", "cucumber", "parsley"]],
	fattoush = ["Fattoush", ["cold"], ["tomato", "cucumber", "flat"]],
	# ---- out of the pan
	eggs = ["Fried eggs", ["fried"], ["egg"]],
	eggs_sujuk = ["Eggs with sujuk", ["fried"], ["egg", "sujuk"]],
	eggs_pastirma = ["Eggs with pastirma", ["fried"], ["egg", "pastirma"]],
	eggs_forest = ["Eggs with mushrooms", ["fried"], ["egg", "mushroom"]],
	shakshuka = ["Shakshuka", ["fried"], ["egg", "tomato", "onion", "pepper"]],
	eggs_tomato = ["Eggs in tomato", ["fried"], ["egg", "tomato"]],
	potatoes = ["Fried potatoes", ["fried"], ["potato"]],
	potatoes_onion = ["Potatoes and onions", ["fried"], ["potato", "onion"]],
	falafel = ["Falafel", ["fried"], ["falafel"]],
	beef_onion = ["Beef with onions", ["fried"], ["beef", "onion"]],
	beef_pepper = ["Beef with peppers", ["fried"], ["beef", "pepper"]],
	liver = ["Liver with onions", ["fried", "kebab", "grilled"], ["liver", "onion"]],
	sausages = ["Sausages", ["fried", "kebab", "grilled", "roast"], ["sausage"]],
	aubergine = ["Aubergine and tomato", ["fried"], ["aubergine", "tomato"]],
	shrimp_garlic = ["Garlic shrimp", ["fried"], ["shrimp", "garlic"]],
	# ---- in a bread
	falafel_bread = ["Falafel in bread", ["bread", "wrap", "fried"], ["falafel", "flat", "tomato"]],
	kebab_bread = ["Kebab in bread", ["kebab"], ["lamb", "flat", "onion"]],
	kebab_tomato = ["Kebab with tomato", ["kebab"], ["lamb", "flat", "tomato"]],
	liver_bread = ["Liver in bread", ["kebab"], ["liver", "flat", "onion"]],
	shawarma_meat = ["Meat shawarma", ["shawarma"], ["red_shaved", "flat", "pickles"]],
	shawarma_chicken = ["Chicken shawarma", ["shawarma"], ["white_shaved", "flat", "pickles"]],
	shawarma_onion = ["Shawarma with onion", ["shawarma"], ["shaved", "flat", "onion_sumac"]],
	# ---- over the coals
	kebab = ["Lamb kebab", ["kebab"], ["lamb"]],
	greens_iron = ["A skewer without meat", ["kebab"], ["tomato", "onion", "pepper"]],
	ribs = ["Lamb ribs", ["kebab", "roast", "fried", "ribs"], ["lamb_ribs"]],
	quail = ["Grilled quail", ["kebab", "grilled"], ["quail"]],
	shrimp_iron = ["Grilled shrimp", ["masgouf", "kebab"], ["shrimp"]],
	masgouf = ["Masgouf", ["masgouf"], ["carp"]],
	# ---- by the fire
	roast_chicken = ["Roast chicken", ["roast"], ["chicken"], ["Oven", "hen", "cut_hen"]],      # a drumstick out of the crate can't hang on the cord
	roast_turkey = ["Roast turkey", ["roast"], ["turkey"], ["Oven", "turkey"]],
	roast_lamb = ["Roast lamb", ["roast"], ["lamb"]],
	# ---- a bowl of noodles
	noodles_egg = ["Noodles with egg", ["noodles"], ["noodles", "egg"]],
	noodles_beef = ["Beef noodles", ["noodles"], ["noodles", "beef"]],
	noodles_forest = ["Mushroom noodles", ["noodles"], ["noodles", "mushroom"]],
	noodles_shrimp = ["Shrimp noodles", ["noodles"], ["noodles", "shrimp"]],
	noodles_chicken = ["Chicken noodles", ["noodles"], ["noodles", "chicken", "scallion"]],
	# ---- rice, and what is wrapped up
	rice_peas = ["Rice with peas", ["rice"], ["rice", "peas"]],
	rice_chicken = ["Rice with chicken", ["rice"], ["rice", "chicken"]],
	rice_lentils = ["Rice with lentils", ["rice"], ["rice", "lentils"]],
	rice_lamb = ["Rice with lamb", ["rice"], ["rice", "lamb"]],
	dolma_leaves = ["Stuffed vine leaves", ["dolma"], ["vine_leaf", "rice"]],
	dolma_onions = ["Stuffed onions", ["dolma"], ["onion", "rice", "lamb"]],
	dolma_peppers = ["Stuffed peppers", ["dolma"], ["pepper", "rice"]],
	dolma_aubergine = ["Stuffed aubergine", ["dolma"], ["aubergine", "rice"]],
	# ---- pizza
	margherita = ["Margherita", ["pizza"], ["tomato_sauce", "mozzarella", "basil"]],
	pizza_mushroom = ["Mushroom pizza", ["pizza"], ["cheese", "mushroom"]],
	pizza_sujuk = ["Sujuk pizza", ["pizza"], ["cheese", "sujuk"]],
	pizza_pastirma = ["Pastirma pizza", ["pizza"], ["cheese", "pastirma"]],
	pizza_olives = ["Olive pizza", ["pizza"], ["cheese", "black_olives", "green_olives"]],
	pizza_garden = ["Garden pizza", ["pizza"], ["cheese", "tomato", "pepper", "onion"]],
	pizza_shrimp = ["Shrimp pizza", ["pizza"], ["cheese", "shrimp"]],
	pizza_corn = ["Corn pizza", ["pizza"], ["cheese", "corn"]],
	pizza_cheese = ["Pizza with two cheeses", ["pizza"], ["mozzarella", "melting_cheese"]],
	# ---- burger
	burger_plain = ["Burger, only meat and bun", ["burger"], ["bread", "patty"]],
	cheeseburger = ["Cheeseburger", ["burger"], ["patty", "melting_cheese"]],
	double = ["Double cheeseburger", ["burger"], ["patty", "patty", "melting_cheese"]],
	burger_onion = ["Cheeseburger with onion", ["burger"], ["patty", "melting_cheese", "onion"]],
	burger_tomato = ["Cheeseburger with tomato", ["burger"], ["patty", "melting_cheese", "tomato"]],
	burger_mushroom = ["Mushroom burger", ["burger"], ["patty", "mushroom"]],
	burger_onion_only = ["Onion burger", ["burger"], ["patty", "onion"]],
	burger_garden = ["Garden burger", ["burger"], ["patty", "tomato", "cucumber", "onion"]],
}

## Somebody puts its own together: what is always on it, and two or three of these
const OWN := {
	pizza = ["A pizza, like this.", ["cheese"], ["mushroom", "black_olives", "green_olives", "corn", "tomato", "pepper", "onion", "sujuk", "pastirma", "basil", "aubergine"]],
	burger = ["A burger, like this.", ["patty"], ["melting_cheese", "onion", "tomato", "cucumber", "mushroom", "pepper", "beetroot"]],
}
const OWN_SHARE := 0.45                   # so many of all pizzas and burgers

## foods that are one and the same for an order
const GROUPS := {
	cheese = ["mozzarella", "melting_cheese", "cheese"],
	flat = ["flatbread", "bread"],
	shaved = ["marinated_beef", "beef", "lamb", "marinated_chicken", "chicken"],
	red_shaved = ["marinated_beef", "beef", "lamb"],         # from the cone nobody can tell one from the other, see shawarma/shavings.gd
	white_shaved = ["marinated_chicken", "chicken"],
	egg = ["egg", "egg_white", "egg_yolk", "soft_egg", "fried_egg", "boiled_egg"],
	onion = ["onion", "onion_sumac"],
	lemon = ["lemon", "lemon_juice"],
	tomato = ["tomato", "tomato_paste"],
	tomato_sauce = ["tomato_sauce", "tomato", "tomato_paste"],
	aubergine = ["aubergine", "aubergine_flesh"],
	mushroom = ["mushroom", "chanterelle", "penny_bun", "oyster_mushroom", "truffle", "desert_truffle"],
	shrimp = ["shrimp", "red_prawn"],
	beef = ["beef", "beef_shank", "brisket", "short_ribs"],
	lamb = ["lamb", "lamb_ribs", "lamb_shank"],
	chicken = ["chicken", "marinated_chicken"],
	patty = ["patty"],
	noodles = ["noodles", "rice_noodles"],
	tea = ["tea", "stewed"],
}
## how a group is drawn and written, when it isn't by its own name
const SHOWN := {cheese = "melting_cheese", flat = "flatbread", shaved = "beef", red_shaved = "beef", white_shaved = "chicken"}
const WORDS := {cheese = "cheese", melting_cheese = "cheese", flat = "bread", shaved = "meat", patty = "meat", red_shaved = "meat", white_shaved = "chicken", onion_sumac = "onion", carp = "fish", cloudberry = "cloudberries",
	falafel = "falafel", bbq_sauce = "barbecue sauce", meat_rub = "spice rub", lamb_ribs = "ribs"}

## What no crate holds, because a cook makes it: out of these foods, where one can cook like this
const FROM := {
	falafel = {foods = ["chickpeas"], makes = ["cold", "fried"]}, patty = {foods = ["beef", "lamb"], makes = ["burger"]}, noodles = {foods = ["flour"], makes = ["noodles"]}, tea = {foods = [], makes = ["tea"]},
}
const SWEET := [1.2, 99.0]                # sugar in a glass is gone, one only tastes it

## What may be in it though nobody has written it down: this is always fine, and this with such a dish
const ALWAYS := ["water", "broth", "glaze", "mush", "starch", "salt", "sugar", "oil", "sesame_oil", "ginger", "star_anise", "sichuan_pepper", "dihn", "burnt", "food", "garlic", "flour", "bone", "lemon", "lemon_juice", "old_green", "tahini", "scallion",
	"parsley", "mint", "dill", "thyme", "basil", "wild_garlic", "sorrel", "sesame", "black_pepper", "turmeric", "sumac", "cumin", "coriander_seed", "cardamom", "cinnamon", "saffron", "saffron_water", "dried_lime", "dried_chili"]
const ON_A_BOARD := ["tail_fat", "flatbread", "bread", "pickles", "onion_sumac", "onion", "pepper", "tomato", "meat_rub"]
const WITH := {
	pizza = ["dough", "tomato_sauce", "tomato_paste"], burger = ["bread", "patty", "pickles", "tomato_sauce"], shawarma = ["flatbread", "tail_fat", "amba", "pickles", "onion_sumac"], kebab = ["tail_fat", "flatbread", "onion_sumac", "onion", "pickles", "amba"],
	noodles = ["noodles", "dough"], rice = ["rice", "onion", "tomato_paste"], dolma = ["vine_leaf", "rice", "onion", "tomato", "sour_red", "tamarind", "pomegranate_molasses", "tail_fat"], masgouf = ["masgouf_sauce", "tamarind", "onion_sumac", "onion", "tomato", "flatbread"],
	roast = ["tail_fat", "onion"], bread = ["flatbread", "bread", "pickles", "amba", "onion_sumac"], wrap = ["flatbread", "pickles", "amba", "onion_sumac"], tea = ["tea", "stewed"], fried = ["tail_fat"],
	grilled = ON_A_BOARD, steak = ON_A_BOARD, ribs = ON_A_BOARD, barbecue = ON_A_BOARD, cold = ["pomegranate"], soup = [],
}
const LIGHT := ["basil", "parsley", "mint", "dill", "thyme", "scallion", "turmeric", "cumin", "cardamom", "cinnamon", "sumac", "black_pepper", "saffron_water", "dried_lime", "meat_rub", "vanilla"]
const THERE := 0.004                      # so much of a food, by weight, and it is in there. Of a leaf or a spice much less
const THERE_LIGHT := 0.0004
const EXTRA := 0.03                       # and so much of something else, and one notices it

## how often
const EVERY := 0.34                       # of everybody who is grown up, once the last order is two wishes ago
const SELDOM := 0.14                      # as long as only a few things can be ordered
const FEW := 4
const AT_LEAST := 6                       # after so many loose wishes the next one is an order
const ONE_FIRE := {ribs = "grilled", steak = "grilled", barbecue = "grilled"}      # four words for what comes off one grill: they take turns as one
const NOT_BEFORE := 3                     # wishes on the first morning


static var _all := {}


## every meal there is: those above, and `orders` of each part.gd, written the same way
static func meals() -> Dictionary:
	if _all.is_empty():
		_all = ALL.merged(Plugs.lines("orders"))
	return _all


static func is_one(wish: Dictionary) -> bool:
	return wish.get("want", {}).has("order")


# ------------------------------------------------------------ who asks for what

## `can` as in Wishes.pick. ordered: how many wait for an order just now, cooks: how many there are
static func pick(who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if who == "door" or Kids.is_one(who) or can.get("ordered", 0) >= maxi(1, int(can.get("cooks", 1))):
		return {}
	var recent: Array = can.get("recent", []).filter(func(id: String) -> bool: return not id.begins_with("kid "))
	if can.get("day", 1) <= 1 and recent.size() < NOT_BEFORE:
		return {}
	var since := 0
	while since < recent.size() and not str(recent[-1 - since]).begins_with("order "):
		since += 1
	if since == 0 and not recent.is_empty():                 # never two of them one after the other
		return {}
	var x := r.randf()
	if since < AT_LEAST and x > EVERY:
		return {}
	var all := open(who, can)
	if all.is_empty() or all.size() < FEW and x > SELDOM:
		return {}
	var ways := {}                                           # first how, then what: otherwise everybody would want soup, there are so many of them
	for id: String in all:
		ways.get_or_add(ONE_FIRE.get(meals()[id][1][0], meals()[id][1][0]), []).append(id)
	var heavy := PackedFloat32Array(ways.keys().map(func(w: String) -> float: return 1.0 if w == "soup" else 1.8))
	var way: String = ways.keys()[r.rand_weighted(heavy)]
	if OWN.has(way) and r.randf() < OWN_SHARE:
		var own := _own(way, who, can, r)
		if own:
			return own
	var id: String = ways[way][r.randi() % ways[way].size()]
	return wish("order " + id, order(id), ["%s.", "%s, please.", "One thing. %s.", "%s. I dreamed of it."][r.randi() % (4 if meals()[id][0].length() < 16 else 2)] % meals()[id][0])


static func wish(id: String, o: Dictionary, say: String) -> Dictionary:
	return {id = id, say = say, want = {order = o}}


static func order(id: String) -> Dictionary:
	return {name = meals()[id][0], what = meals()[id][1], of = meals()[id][2]}


## what `who` may order here and now
static func open(who: String, can: Dictionary) -> Array:
	return meals().keys().filter(func(id: String) -> bool:
		var m: Array = meals()[id]
		return "order " + id not in can.get("recent", []) and m[1][0] in can.get("makes", ["soup"]) and m[2].all(there.bind(can)) and likes(who, m[2]) and (m.size() < 4 or m[3].any(func(t: String) -> bool: return t in can.get("things", []))))


## is this food in the crates, or can it be made here?
static func there(food: String, can: Dictionary) -> bool:
	var foods: Array = can.get("foods", [])
	if FROM.has(food):
		var f: Dictionary = FROM[food]
		return f.makes.all(func(m: String) -> bool: return m in can.get("makes", [])) and (f.foods.is_empty() or f.foods.any(func(k: String) -> bool: return k in foods))
	return food in foods or GROUPS.get(food, []).any(func(k: String) -> bool: return k in foods)


## nobody orders what it can't stand, see Judge.TASTES: no egg for the nest, nothing that bites for who is nearly asleep
static func likes(who: String, of: Array) -> bool:
	if who == "nest":
		return "egg" not in of
	if who == "sleeper":
		return not of.any(func(k: String) -> bool: return k in Judge.GROUPS.hot or k in ["sujuk", "sausage", "pastirma", "falafel"])
	return true


## two or three things on a pizza, chosen by nobody else
static func _own(way: String, who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var of: Array = OWN[way][1].duplicate()
	var left: Array = OWN[way][2].filter(func(k: String) -> bool: return there(k, can) and likes(who, [k]))
	if not of.all(there.bind(can)) or left.size() < 3:
		return {}
	for i in r.randi_range(2, 3):
		var k: String = left[r.randi() % left.size()]
		left.erase(k)
		of.append(k)
	var id := "order %s:%s" % [way, "+".join(of)]
	return {} if id in can.get("recent", []) else wish(id, {name = "", what = [way], of = of}, OWN[way][0])


# ------------------------------------------------------------ is it that?

## {what: made the right way, right: one true or false for each of its foods, missing: [..], extra: [..] what nobody has asked for}
static func compare(d: Dictionary, o: Dictionary) -> Dictionary:
	var out := {what = Dish.is_a(d, o.what), right = [], missing = [], extra = []}
	var seen: Dictionary = d.get("seen", d.get("kinds", {}))
	var had := {}
	for k: String in o.of:
		had[k] = int(had.get(k, 0)) + 1
		var ok := has(d, seen, k)
		if ok and had[k] > 1:                                # a second patty
			ok = int(d.get("patties", 1)) >= had[k]
		out.right.append(ok)
		if not ok and k not in out.missing:
			out.missing.append(k)
	var juice: Dictionary = d.get("juice", {})               # of that nobody says it is in there: a broth was made of something, after all
	var fine := ALWAYS.duplicate()
	for w: String in o.what:
		fine.append_array(WITH.get(w, []))
	for k: String in o.of:
		fine.append_array(GROUPS.get(k, [k]))
	if "flat" not in o.of and "bread" not in o.of and "kebab" in o.what and "lamb" in o.of:
		fine.append("flatbread")
	var more := {}
	for k: String in seen:
		var name_: String = Larder.SAME.get(k, k)
		name_ = "egg" if name_ in GROUPS.egg else name_
		if name_ not in fine and k not in fine and not k.begins_with("~"):
			more[name_] = float(more.get(name_, 0.0)) + float(seen[k]) - float(juice.get(k, 0.0))
	for k: String in more:
		if more[k] >= EXTRA:
			out.extra.append(k)
	out.extra.sort_custom(func(a: String, b: String) -> bool: return more[a] > more[b] if more[a] != more[b] else a < b)
	return out


static func has(d: Dictionary, seen: Dictionary, k: String) -> bool:
	if k == "sugar":
		return Judge.misses(d, {sweet = SWEET}) == ""
	var solid: bool = k in Judge.GROUPS.meat + Judge.GROUPS.fish + ["egg", "shaved", "red_shaved", "white_shaved", "patty"]      # a broth made of a chicken is no chicken
	var s := 0.0
	for o: String in seen:
		if o == k or Larder.SAME.get(o, o) in GROUPS.get(k, [k]):
			s += float(seen[o]) - (float(d.get("juice", {}).get(o, 0.0)) if solid else 0.0)
	return s >= (THERE_LIGHT if k in LIGHT else THERE)


## 0 all of it, 1 all of it and something more, 2 nearly, 3 no
static func off(c: Dictionary) -> int:
	if not c.what:
		return 3
	if c.missing.is_empty():
		return mini(c.extra.size(), 2)
	return 2 if c.missing.size() == 1 and c.right.count(true) >= 1 and c.extra.size() <= 1 else 3


## in the words of Judge.misses(): "" when nothing of it is missing
static func misses(d: Dictionary, o: Dictionary) -> String:
	var c := compare(d, o)
	return "" if off(c) < 2 else "what" if not c.what else "has:" + c.missing[0] if c.missing else "none:" + c.extra[0]


## a food it asked for is as strong as this: then nobody can complain about it
static func brings(o: Dictionary, taste: String) -> bool:
	if taste == "smoky":
		return o.what.any(func(w: String) -> bool: return w in ["kebab", "masgouf", "roast", "shawarma", "grilled", "steak", "ribs", "barbecue"])
	return o.of.any(func(k: String) -> bool: return GROUPS.get(k, [k]).any(func(f: String) -> bool: return Larder.has(f) and float(Larder.line(f).tastes.get(taste, 0.0)) >= 8.0))


# ------------------------------------------------------------ what the slip shows

static func word(k: String, o := {}) -> String:
	if k == "melting_cheese" and "mozzarella" in o.get("of", []):      # there are two of them
		return "yellow cheese"
	if k == "bread" and "burger" in o.get("what", []):
		return "bun"
	return WORDS.get(k, k.replace("_", " "))


static func picture_of(k: String) -> String:
	return SHOWN.get(k, k)


## the dish as one would draw it who has never cooked it, for Sketch.of()
static func drawn(o: Dictionary) -> Dictionary:
	var what: String = o.what[0]
	var base: Dictionary = {pizza = {dough = 0.5}, burger = {bread = 0.3, patty = 0.3}, shawarma = {flatbread = 0.3}, noodles = {noodles = 0.4}, rice = {rice = 0.5}, dolma = {rice = 0.3}, masgouf = {carp = 0.5}}.get(what, {})
	if what == "masgouf" and "carp" not in o.of:
		base = {}
	var kinds := base.duplicate()
	var c := Vector3.ZERO
	var all := 0.0
	for k: String in o.of:
		var f := picture_of(k)
		kinds[f] = float(kinds.get(f, 0.0)) + 0.15
		var in_it: Dictionary = Brew.KINDS.get(f, {}) if what == "soup" else {}      # a soup looks like what comes out of its foods
		var l: Color = in_it.colour if in_it else Sketch.look_of(f)[1]
		var much: float = in_it.get("tint", 3.0)
		c += Vector3(l.r, l.g, l.b) * much
		all += much
	c /= maxf(all, 0.001)
	if what in ["pizza", "tea"]:
		c = Vector3(0.80, 0.42, 0.20) if what == "pizza" else Vector3(0.56, 0.26, 0.12)
	return {what = "wrap" if "flat" in o.of and what in ["kebab", "bread"] else "noodles" if what == "noodles" else what, patties = o.of.count("patty"), how = {fried = "pan", kebab = "coals", roast = "spit", grilled = "grill", steak = "grill", ribs = "grill", barbecue = "grill", pizza = "oven", masgouf = "fireside"}.get(what, "pot"), colour = Color(c.x, c.y, c.z), kinds = kinds}
