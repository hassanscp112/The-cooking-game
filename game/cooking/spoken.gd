class_name Spoken
## A dish in plain words, whatever it is: "Fried rice with egg and carrot", "Lamb dumplings", "Lemon water with honey". It follows from what Dish.of() says
## about it and from nothing else: there is no list of dishes here, and no cook has to be told that theirs isn't on it. The names in the notebook
## are another thing, see Meal.name_for().

const MOST := 3                  # foods anybody would name
const FEW := 2                   # and under the dot, where one only glances
const ENOUGH := 0.035            # of the weight
const ENOUGH_LIGHT := 0.004      # of herbs and spices, when there is nothing else to say
const STEW := 0.42               # from so thick on a soup is a stew
const AROUND := {"stuffed bun": "buns", "bun": "buns", "filled pastry": "pastries", "filled roll": "rolls", "piece of dough": "dough"}
const PORRIDGE := ["rice", "bulgur", "corn"]
const CRISP := 0.35
const KEEPS := 0.5               # seconds: as long a word stands under the dot before anybody looks again

const LIGHT := ["garlic", "chili", "dried_chili", "parsley", "mint", "dill", "thyme", "basil", "scallion", "wild_garlic", "sorrel", "sesame", "lemon", "lemon_juice", "honey", "turmeric", "cumin", "coriander_seed",
	"ginger", "star_anise", "sichuan_pepper", "cardamom", "cinnamon", "sumac", "black_pepper", "saffron", "saffron_water", "dried_lime", "meat_rub", "tamarind", "pomegranate_molasses", "amba", "truffle", "sugar", "caramel"]
const NEVER := ["flour", "dough", "starch", "oil", "dihn", "sesame_oil", "tail_fat", "bone", "glaze", "mush", "old_green", "stewed", "roux", "salt", "sour_red"]      # everybody takes them for granted
const WORDS := {aubergine_flesh = "aubergine", tomato_sauce = "tomato", tomato_paste = "tomato", egg_white = "egg", egg_yolk = "egg", boiled_egg = "egg", soft_egg = "egg", fried_egg = "egg", marinated_beef = "beef", marinated_chicken = "chicken",
	lemon_juice = "lemon", dried_chili = "chili", beef_shank = "beef", lamb_shank = "lamb", short_ribs = "beef ribs", lamb_ribs = "lamb ribs", brisket = "beef", thick_cream = "cream", sugar_grains = "sugar", coriander_seed = "coriander",
	penny_bun = "mushroom", oyster_mushroom = "mushroom", chanterelle = "mushroom", patty = "meat", saffron_water = "saffron", melting_cheese = "cheese", mozzarella = "cheese", black_olives = "olives", green_olives = "olives", carp = "fish",
	onion_sumac = "onion", flatbread = "bread", meat_rub = "spices", masgouf_sauce = "tamarind", bbq_sauce = "barbecue sauce", peas = "peas", chickpeas = "chickpeas"}
const PRESSED := ["pomegranate", "lemon", "tomato", "carrot", "beetroot", "onion"]      # what runs out of these is their juice
const ALONE := 0.85              # one liquid and next to nothing else is no soup: it is honey, or cream
const MANY := {egg = "eggs", mushroom = "mushrooms", potato = "potatoes", onion = "onions", walnut = "walnuts", carrot = "carrots", tomato = "tomatoes", pepper = "peppers"}
const ONE := {lentils = "lentil", chickpeas = "chickpea", peas = "pea", olives = "olive", noodles = "noodle", eggs = "egg", pickles = "pickle"}
const ROUND := {burger = "Burger", pizza = "Pizza", dolma = "Dolma", shawarma = "Shawarma", wrap = "Wrap", kebab = "Kebab", bread = "Bread", tea = "Tea", masgouf = "Masgouf", barbecue = "Mixed grill", ribs = "Ribs"}
const GOES_WITHOUT := {burger = ["bread", "meat", "beef"], pizza = ["tomato"], dolma = ["vine leaf"], shawarma = ["bread"], wrap = ["bread"], kebab = ["bread", "lamb", "beef"], bread = ["bread"], tea = ["tea"], masgouf = ["fish"], barbecue = [], ribs = ["beef ribs", "lamb ribs"]}

static var _last := {}           # number of a thing -> [what was said, when, what was in it]


## what lies or stands in there, for the word under the dot. "": nothing one could eat, or only water
static func on(kitchen: Kitchen, it: Item) -> String:
	var now := Time.get_ticks_msec() * 0.001
	var was: Array = _last.get(it.id, [])
	if was and now - float(was[1]) < KEEPS:
		return was[0]
	if _last.size() > 60:
		_last.clear()
	var d := Dish.of(kitchen, it)
	var says := of(d, FEW) if d else ""
	if says == "Water":                                      # a pot with only water in it is still a pot
		says = ""
	_last[it.id] = [says, now]
	return says


## one thing made by hand: "Lamb dumpling", "Potato ball", "Bun with lamb"
static func piece(it: Item) -> String:
	var form: String = it.idea()
	if not it.get("made") is Dictionary:
		return _up(form)
	var mix: Dictionary = it.made.get("mix", {})
	var all := Brew.amount_of(mix)
	var shares := {}
	for k: String in mix:
		shares[k] = float(mix[k]) / maxf(all, 0.001)
	var foods := named({seen = shares})
	var main: String = foods[0] if foods else ""
	if form == "":                                            # a lump of mince
		return "Minced " + _and(foods.slice(0, 2), " with ") if foods else ""
	if AROUND.has(form) or form in ["omelette", "custard"]:
		foods.erase("egg")
		return _up(form) + (" with " + foods[0] if foods else "")
	if form == "meatball" or main == "egg" and foods.size() < 2:
		return _up(form)
	return _up((_one(main if main != "egg" else foods[1]) + " " if main else "") + form)


static func of(d: Dictionary, most := MOST) -> String:
	if d.is_empty():
		return ""
	var beside: Array = d.get("parts", []).duplicate()
	if beside.size() > 1:
		beside.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.grams > b.grams)
		var words := []
		for p: Dictionary in beside:
			var w := _said(p, 0 if beside.size() > 2 else 1)
			w = w if words.is_empty() else w.left(1).to_lower() + w.substr(1)
			if w and not words.any(func(had: String) -> bool: return had.to_lower() == w.to_lower()) and words.size() < 3:
				words.append(w)
		return _and(words, " and " if words.size() == 2 and " and " not in words[0] else " with ")
	return _said(d, most)


static func _said(d: Dictionary, most: int) -> String:
	var foods := named(d)
	var what: String = d.get("what", "soup")
	var also: Array = d.get("also", [])
	var form: String = d.get("form", "")
	var head := ""
	var main: String = foods[0] if foods else ""
	if main in LIGHT and _floury(d) > 0.3 and form == "" and not ROUND.has(what):      # dough with honey over it, not honey
		foods.push_front("dough")
		main = "dough"
	var gone := [main]                                       # what the first word has said already
	var fried: bool = d.get("tossed", false)
	var crisp: bool = d.get("crisp", 0.0) > CRISP
	if ROUND.has(what):
		head = ROUND[what]
		gone = GOES_WITHOUT[what]
	elif what == "drink":
		head = _drink(d, main)
	elif what == "steak":
		head = _up(main) + " steak" if main and main != "beef" else "Steak"
	elif what == "noodles" or what == "soup" and "noodles" in also:
		var of_rice := "rice noodles" in foods and not "noodles" in foods
		head = "noodle soup" if what == "soup" or "soup" in also and d.get("solid", 1.0) < 0.6 else "noodles"
		if of_rice:
			head = "rice " + head
		head = "Fried " + head if fried and head.ends_with("noodles") else _up(head)
		gone = ["noodles", "rice noodles"]
	elif what == "rice":
		var grain: String = foods.filter(func(f: String) -> bool: return f in ["rice", "bulgur", "lentils", "chickpeas"]).front() if foods.any(func(f: String) -> bool: return f in ["rice", "bulgur", "lentils", "chickpeas"]) else "rice"
		head = "Fried " + grain if fried else _up(grain)
		gone = [grain]
	elif form:
		head = _form(form, main, d, foods, gone)
	elif what == "soup" or "soup" in also and what == "cold":
		var much: float = d.get("solid", 0.0)
		var body := "soup" if what == "cold" else "porridge" if main in PORRIDGE and (much > 0.3 or d.get("thick", 0.0) > STEW) else "stew" if much > 0.45 or d.get("thick", 0.0) > STEW and much > 0.15 else "soup"
		var broth: Dictionary = d.get("broth", {})
		if d.get("solid", 0.0) < 0.1 and main and float(_liquid(d).get(main, 0.0)) > ALONE:
			return _up(("" if what == "cold" else "warm ") + main + (" juice" if main in PRESSED else ""))
		if _floury(d) > 0.2 and main in ["", "egg", "cream", "yogurt", "sugar", "honey"] and d.get("raw", 0.0) + float(what == "cold") > 0.5:
			return "Batter"
		if main in LIGHT and broth and float(_share(d, main)) < ENOUGH and d.get("taste", {}).get("savoury", 0.0) > 0.5:      # a broth with ginger in it is no ginger soup
			main = ""
		if main == "" and broth:
			var of_ := broth.keys()
			of_.sort_custom(func(a: String, b: String) -> bool: return broth[a] > broth[b])
			main = of_[0]
			body = "broth"
			gone = [main]
		head = ("Cold " if what == "cold" else "Sweet " if main and _dessert(d) else "") + (_one(main) + " " if main else "") + body if main else "Water" if not foods and d.get("taste", {}).get("savoury", 0.0) < 0.1 else "Broth"
	elif what == "cold" or what == "warm":
		if d.get("fine", 0.0) > 0.55 and main:
			head = ("Warm " if what == "warm" else "") + ("mashed " if _solid(main) else "") + main
		elif foods.size() >= 2 and _raw(main) and what == "cold":
			head = _one(main) + " salad"
		else:
			head = main
	elif main and d.get("raw", 0.0) > 0.5:                    # it only just went in
		head = main
	elif main:
		var how: String = {fried = "Fried", steamed = "Steamed", boiled = "Boiled", roast = "Roasted", grilled = "Grilled"}.get(what, "")
		if what == "roast" and d.get("how", "") == "oven":
			how = "Baked"
		if crisp and what == "fried":
			how = "Crispy"
		if what == "boiled" and ("soup" in also or d.get("solid", 1.0) < 0.9):
			how = "Braised"
		head = how + " " + _many(main) if how else main
	elif _floury(d) > 0.3:                                    # dough and nothing in it
		head = {fried = "Fried dough", steamed = "Steamed dough", boiled = "Boiled dough", roast = "Baked dough", grilled = "Grilled dough"}.get(what, "Dough")
		if d.get("raw", 0.0) > 0.5:
			head = "Dough"
	if head == "":
		return ""
	if d.get("burnt", 0.0) > 0.4:
		head = "burnt " + head.left(1).to_lower() + head.substr(1)
	var rest := foods.filter(func(f: String) -> bool: return f not in gone)
	if form in ["meatball", "patty", "dumpling"] and what in ["rice", "noodles"]:      # with meatballs, not with lamb
		rest = rest.filter(func(f: String) -> bool: return f not in ["lamb", "beef", "meat", "egg", "bread"])
		rest.push_front({meatball = "meatballs", patty = "patties", dumpling = "dumplings"}[form])
	if most < rest.size():
		rest = rest.slice(0, most)
	return _up(head) + (" with " + _and(rest) if rest and most > 0 else "")


## "Lamb dumplings", "Fried carrot cake", "Steamed stuffed buns"
static func _form(form: String, main: String, d: Dictionary, foods: Array, gone: Array) -> String:
	var how: String = {fried = "fried ", steamed = "steamed ", grilled = "grilled "}.get(d.get("what", ""), "")
	if form in ["pancake", "omelette", "cake", "custard", "loaf", "meatball", "patty"]:      # the word says already how it came to be
		how = "steamed " if how == "steamed " and form in ["cake", "loaf"] else ""
	if form == "flatbread":
		main = ""
		gone.clear()
		return ("baked " if d.get("how", "") == "oven" else how) + form
	if form in ["pie", "bake"]:
		return (_one(main) + " " if main else "") + form
	if form in AROUND:                                       # what is in it comes after it: "Steamed buns with lamb"
		main = ""
		gone.clear()
		form = AROUND[form]
		how = "baked " if d.get("how", "") == "oven" and form != "rolls" else how
		return how + form + (" in soup" if d.get("what", "") == "soup" else "")
	if form == "custard" and main == "egg":
		gone.assign(["egg"])
		return how + "egg custard"
	if form == "meatball":
		gone.assign(["meat", "beef", "lamb"])
		main = ""
	elif form in ["pancake", "omelette", "custard"]:
		main = ""
		gone.assign(["egg"])
	elif form == "cake" and main == "egg":
		main = foods[1] if foods.size() > 1 else ""
		gone.assign(["egg", main])
	var body := (_one(main) + " " if main else "") + form
	if form not in ["omelette", "custard", "cake", "loaf", "piece of dough"]:
		body += "es" if form.ends_with("sh") else "s"
		body = body.replace("pattys", "patties").replace("pastrys", "pastries")
	if d.get("what", "") == "soup" and d.get("solid", 1.0) < 0.55:
		return (_one(main) + " " if main else "") + form + " soup"
	return how + body


## what share of all that isn't water each food has, by its ordinary name
static func _liquid(d: Dictionary) -> Dictionary:
	var out := {}
	var seen: Dictionary = d.get("seen", {})
	for k: String in seen:
		if k not in Meal.NOT_FOOD and not k.begins_with("~"):
			out[word(k)] = float(out.get(word(k), 0.0)) + float(seen[k])
	return out


## how much of all there is that is, under its ordinary name
static func _share(d: Dictionary, name_: String) -> float:
	var much := 0.0
	for k: String in d.get("seen", {}):
		if not k.begins_with("~") and word(k) == name_:
			much += float(d.seen[k])
	return much


static func _floury(d: Dictionary) -> float:
	var seen: Dictionary = d.get("seen", {})
	var much := 0.0
	for k: String in ["flour", "dough", "starch"]:
		much += float(seen.get(k, 0.0))
	return much


static func _dessert(d: Dictionary) -> bool:
	var t: Dictionary = d.get("taste", {})
	return t.get("sweet", 0.0) > 1.6 and t.get("savoury", 0.0) < 0.8 and t.get("salt", 0.0) < 0.4


static func _drink(d: Dictionary, main: String) -> String:
	if main == "":
		return "Sweet water" if d.get("taste", {}).get("sweet", 0.0) > 0.5 else "Salt water" if d.get("taste", {}).get("salt", 0.0) > 0.2 else "Water"
	var share := 0.0
	for k: String in d.get("seen", {}):
		share += float(d.seen[k]) / (1.0 if Larder.line(k).flows else Liquids.JUICE * 0.001) if k not in Meal.NOT_FOOD else 0.0      # the juice of a tomato has its own water, see Liquids
	if main in ["cream", "yogurt"]:
		return main + (" drink" if share < 0.85 else "")
	return main + (" juice" if share > 0.6 and main != "honey" else " water")


## The foods somebody would name, in ordinary words, the most of it first. Herbs and spices come last, and only as long as few other things are in it
static func named(d: Dictionary) -> Array:
	var big := {}
	var light := {}
	for k: String in d.get("seen", d.get("kinds", {})):
		if k in Meal.NOT_FOOD or k in NEVER or k.begins_with("~"):
			continue
		var share := float(d.get("seen", d.get("kinds", {}))[k]) - float(d.get("coat", {}).get(k, 0.0))      # flour and crumbs round it are how it was made
		var is_light := k in LIGHT
		var w := word(k)
		if is_light:
			light[w] = float(light.get(w, 0.0)) + share
		else:
			big[w] = float(big.get(w, 0.0)) + share
	var out := []
	for of_: Array in [[big, ENOUGH], [light, ENOUGH_LIGHT]]:
		var some: Array = of_[0].keys().filter(func(w: String) -> bool: return of_[0][w] >= of_[1] and w not in out)
		some.sort_custom(func(a: String, b: String) -> bool: return of_[0][a] > of_[0][b] if of_[0][a] != of_[0][b] else a < b)
		out.append_array(some)
	return out


static func word(k: String) -> String:
	k = Larder.SAME.get(k, k)
	k = Larder.CALLED.get(k, k)
	return WORDS.get(k, k.replace("_", " "))


static func _and(words: Array, last := " and ") -> String:
	if words.size() < 2:
		return words[0] if words else ""
	return ", ".join(words.slice(0, -1)) + last + str(words[-1])


static func _one(w: String) -> String:
	return "rice noodle" if w == "rice noodles" else ONE.get(w, w)


static func _many(w: String) -> String:
	return MANY.get(w, w)


static func _up(w: String) -> String:
	return w.left(1).to_upper() + w.substr(1)


static func _raw(w: String) -> bool:
	return Larder.has(w) and bool(Larder.line(w).fresh) or w in ["olives", "cheese", "yogurt"]


static func _solid(w: String) -> bool:
	return w not in ["yogurt", "cream", "tahini", "tomato", "honey", "cheese", "sesame"]
