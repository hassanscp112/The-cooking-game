class_name Names
## What a thing is called, for the small word under the dot (ui/hud.gd). Most cards are named after what they are; here are only the others.
## A part that wants another word for its own thing writes `called = "..."` on its card. "": it has no name.

const OTHER := {
	haul = "", shift = "", pinch = "", pot_weight = "Weight", pan = "Small pan", frypan = "Frying pan", basin = "Meat basin",
	bigpot = "Copper pot", bigladle = "Big ladle", big_tray = "Big tray", wide_pot = "Wide pot", cauldron = "Cauldron",
	dihn = "Butter", noomi = "Dried lime", quri = "Teapot", glass = "Tea glass", brand = "Burning stick", fan = "Coal fan",
	pin = "Rolling pin", peel = "Oven peel", roll_board = "Rolling board", rolls = "Dolma", noodle_sticks = "Chopsticks",
	aubergine_flesh = "Aubergine", black_olives = "Black olives", bun_bottom = "Bun", bun_top = "Bun", carp_open = "Opened carp",
	falafel_crumb = "Crumb", loaf_1 = "Bread", loaf_2 = "Bread", loaf = "Bread", slices = "Sliced meat", shavings = "Shaved meat",
	armful = "Firewood", wood = "Firewood", trug = "Basket", veg_basket = "Vegetable basket", barrow = "Wheelbarrow",
	rod = "Fishing rod", giant_front = "Giant fish", giant_tail = "Giant fish", catch_big = "Big fish", catch_giant = "Giant fish",
	catch_grand = "Great fish", catch_middle = "Fish", catch_old = "Old fish", catch_small = "Small fish", used_cauldron = "Old cauldron",
	used_helmet = "Old helmet", used_hood = "Old hood", patty = "Burger", ribbons = "Noodles", shaped_dough = "Dough", soft_egg = "Egg",
	spit_wheel = "Spit wheel", tower_wheel = "Spit wheel", tannour_cushion = "Bread cushion", tannour_hook = "Bread hook",
	pan_turner = "Turner", smasher = "Press", cloth_lid = "Cloth", dish = "Dish", tray = "Tray", mince = "Minced meat",
	pepper = "Pepper", falafel_mould = "Falafel mould", stone_mortar = "Mortar", stone_pestle = "Pestle", small_rice_sack = "Rice sack",
	sack_scoop = "Scoop", kebab = "Kebab", saffron_cup = "Saffron", pomegranate_rind = "Rind", meat = "Beef",
}
const FISH := ["mangar", "carp", "bunni", "shabbout"]


static func of(it: Item) -> String:
	if it == null:
		return ""
	var own: Variant = it.card.get("called")
	return own if own is String else said(it.kind)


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
