class_name Names
## What a thing is called, for the small word under the dot (ui/hud.gd). Most cards are named after what they are; here are only the others.
## A part that wants another word for its own thing writes `called = "..."` on its card. "": it has no name.
## Things of one kind that differ only in what is in them are named after that, never after the vessel: nobody looks for a "spice bowl", they
## look for cumin. Their part says so on the thing itself, see Item.holds_what.

const OTHER := {
	haul = "", shift = "", pinch = "", pot_weight = "Weight", pan = "Small pan", frypan = "Frying pan", basin = "Meat basin",
	bigpot = "Copper pot", bigladle = "Big ladle", big_tray = "Big tray", wide_pot = "Wide pot", cauldron = "Cauldron",
	mortar_box = "Mortar spices", dihn = "Butter", noomi = "Dried lime", quri = "Teapot", glass = "Tea glass", brand = "Burning stick", fan = "Coal fan",
	pin = "Rolling pin", peel = "Oven peel", roll_board = "Rolling board", rolls = "Dolma", noodle_sticks = "Chopsticks",
	aubergine_flesh = "Aubergine", black_olives = "Black olives", bun_bottom = "Bun", bun_top = "Bun", carp_open = "Opened carp",
	falafel_crumb = "Crumb", loaf_1 = "Bread", loaf_2 = "Bread", loaf = "Bread", slices = "Sliced meat", shavings = "Shaved meat",
	armful = "Firewood", wood = "Firewood", trug = "Basket", veg_basket = "Vegetable basket", barrow = "Wheelbarrow",
	rod = "Fishing rod", giant_front = "Giant fish", giant_tail = "Giant fish", catch_big = "Big fish", catch_giant = "Giant fish",
	catch_grand = "Great fish", catch_middle = "Fish", catch_old = "Old fish", catch_small = "Small fish", used_cauldron = "Old cauldron",
	used_helmet = "Old helmet", used_hood = "Old hood", patty = "Patty", cheese_block = "Cheese", ribbons = "Noodles", shaped_dough = "Dough", soft_egg = "Egg",
	spit_wheel = "Spit wheel", tower_wheel = "Spit wheel", tannour_cushion = "Bread cushion", tannour_hook = "Bread hook",
	sesame_jug = "Sesame oil", sichuan_bowl = "Sichuan pepper", star_anise = "Star anise", cabbage = "Chinese cabbage", rice_noodles = "Rice noodles",
	pan_turner = "Turner", pepper_bowl = "Black pepper", turmeric_bowl = "Turmeric", sumac_bowl = "Sumac", onion_bowl = "Sumac onions", pickle_bowl = "Pickles", tamarind_bowl = "Tamarind", amba_bowl = "Amba",
	sauce_pot = "Masgouf sauce", sauce_crock = "Tomato sauce", sauce_jug = "Dolma sauce", smasher = "Press", cloth_lid = "Pot lid", dish = "Dish", tray = "Tray", mince = "Minced meat",
	pepper = "Pepper", sheep = "Lamb", falafel_mould = "Falafel mould", stone_mortar = "Mortar", stone_pestle = "Pestle", small_rice_sack = "Rice sack",
	sack_scoop = "Scoop", kebab = "Kebab", saffron_cup = "Saffron", pomegranate_rind = "Rind", meat = "Beef",
}
const FISH := ["mangar", "carp", "bunni", "shabbout"]
## what lies in the little bowls at the mortar, where the larder's own word (mortar/crush.gd) isn't the one a cook would say
const SPICES := {coriander = "Coriander seeds", sesame = "Sesame seeds", cardamom = "Cardamom pods", chickpea = "Boiled chickpeas", chickpea_raw = "Soaked chickpeas", walnut = "Walnuts"}
## and what is in a traveler's bundle, by the word of the gift (evening/worth.gd). Sacks say which foods are in them, by themselves
const GIFTS := {
	bowls = "Three bowls", bowls_2 = "Four bowls", tea = "Tea kettle", mortar = "Mortar", manqal = "Kebab grill", pan = "Frying pan", flour = "Baking table",
	cushions = "Cushions", lanterns = "Lanterns", cloths = "Cart cloth", mittens = "Mittens", tannour = "Clay bread oven", saj = "Bread iron", rice = "Rice and wide pot",
	masgouf = "Fish grill", roast = "Roasting spit", oven = "Pizza oven", bigpot = "Big copper pot", shawarma = "Shawarma spit", ramen = "Noodle bowls", burger = "Burger iron",
	sheep = "Meat cart",
	bread = "Bread", blades = "Kitchen knives", tray = "Carrying tray", jug = "Jug and two bowls", coals = "Pot with coals", baskets = "Gathering baskets", cream = "Jug of cream",
	second_board = "Table with a board", second_pot = "Table with a pot", rods = "Fishing rods", saws = "Saws", barrow = "Wheelbarrow", catdish = "Cats' dish", plates = "Six plates", saddle = "Saddle with baskets",
}


static func of(it: Item) -> String:
	if it == null:
		return ""
	if it.holds_what:
		return it.holds_what
	if it.kind == "jug":                                     # two that look alike, and one can pour anything into them
		return _jug(it)
	if it is Dough and Pizzas.word(it):
		return Pizzas.word(it)
	if it.has_method("idea"):                                # made by hand out of anything, see Spoken
		var made := Spoken.piece(it)
		if made:
			return made
	var own: Variant = it.card.get("called")
	return own if own is String else said(it.kind)


## The same when nothing is done to it, one only looks: a plate is called after the food on it, a pot after the soup in it. See Spoken
static func served(it: Item) -> String:
	if it and it.holds_what == "" and it.kitchen and not it.card.get("food", false) and OneDish.holds(it) and not (it.kind == "jug" and of(it) != "Jug"):
		var says := Spoken.on(it.kitchen, it)
		if says:
			return says
	return of(it)


## how far meat and fish are inside, as soon as a fire has seen them: "raw inside", "pink inside", "done" ... Else nobody can know before the first cut.
## Of a whole animal that hasn't been taken apart: the part that needs longest
static func inside(it: Item) -> String:
	if it and it.kitchen:                                    # rice in its pot, and what one smells through a lid: Grains and DolmaStation know
		for p in it.kitchen.parts:
			var t: String = p.tells(it) if p.has_method("tells") else ""
			if t:
				return t
	var m := Morsels.at(it.kitchen) if it and it.kitchen else null
	if m == null:
		return ""
	if it is Animal:
		var least: Limb = null
		for l in (it as Animal).here():
			if least == null or m.of(l).done < m.of(least).done:
				least = l
		return inside(least) if least else ""
	if it is Patty:
		return (it as Patty).word()
	if it is not Food or not Steaks.has_inside(it.kind):
		return ""
	var o := m.of(it)
	return Steaks.word(it.kind, o.done, o.brown, o.black) if o.done >= 0.04 or o.brown >= 0.05 else ""


static func said(kind: String) -> String:
	if OTHER.has(kind):
		return OTHER[kind]
	if kind.begins_with("bundle_"):
		return "Bundle"
	var t := kind.trim_prefix("cut_").trim_suffix("_b")
	for f: String in FISH:
		if t.begins_with(f):
			t = f
	t = t.replace("_", " ")
	return t.left(1).to_upper() + t.substr(1)


## what is in a bowl of whole spices, `kind` as in Crush.KINDS
static func spice(kind: String) -> String:
	return SPICES[kind] if SPICES.has(kind) else said(Crush.larder(kind))


## what one gets out of this bundle
static func gift(id: String) -> String:
	if GIFTS.has(id):
		return GIFTS[id]
	var foods: Array = Worth.gift(id).get("foods", [])
	if foods.is_empty():
		return "Bundle"
	var all := ", ".join(foods.map(func(f: String) -> String: return said(f).to_lower()))
	return all.left(1).to_upper() + all.substr(1)


static func _jug(it: Item) -> String:
	var l := it.kitchen.get_node_or_null("Liquids") as Liquids if it.kitchen else null
	var what := l.mostly(it) if l else ""
	return said(what) + " jug" if what else "Jug"
