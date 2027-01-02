class_name Wishes
## What the travelers write on their slips, all by hand, and what the game looks for when they say it. Any dish that fits is right.
##
##   say     the words on the slip                 want    what has to be so, see Judge.misses()
##   makes   it takes one of these ways to cook    foods   and one of these foods (or groups of Judge.GROUPS)
##   by      who says it more than others          only    nobody else says it
##   from    not before this day                   no      its own answer when it isn't so
##
## Nobody asks for what the cart can't cook, that is what makes and foods are for.
## Now and then somebody wants one meal and no other, a pizza with olives and corn: orders.gd

const WORDS := {soup = "soup", tea = "tea", bread = "bread", cold = "cold food", noodles = "noodles", fried = "out of a pan", kebab = "kebab", rice = "rice", dolma = "dolma",
	steamed = "out of the steam", boiled = "boiled", warm = "warm food", drink = "a drink",
	masgouf = "fish from the fire", roast = "a roast", pizza = "pizza"}

const ALL := {
	# with a pot and a knife
	warm = {say = "Something warm. Anything.", want = {heat = Worth.WARM}},
	rain = {say = "It rained on me for nine days. Something hot.", want = {heat = [55, 200]}},
	teeth = {say = "Not too salty, my teeth hurt.", want = {salt = Worth.MILD, soft = true}},
	spoon = {say = "So thick that my spoon stands up.", want = {thick = Worth.THICK}, makes = ["soup"], foods = ["thickens"], by = ["wanderer"]},
	thin = {say = "Thin as rain, please.", want = {what = ["soup"], thick = Worth.THIN}, makes = ["soup"]},
	bottom = {say = "I want to see the bottom of the bowl.", want = {what = ["soup"], cloud = Worth.CLEAR}, makes = ["soup"], by = ["lantern"]},
	light = {say = "Nothing that hides in the soup. I have looked into enough dark things.", want = {what = ["soup"], cloud = Worth.CLEAR}, makes = ["soup"], by = ["lantern"], from = 2},
	brim = {say = "Full. Full to the brim.", want = {grams = Worth.BRIM}, makes = ["soup"], by = ["wanderer"], no = "I can see the wood of the bowl."},
	big = {say = "Big pieces. I have a big spoon.", want = {biggest = Worth.BIG_PIECE}, by = ["wanderer"]},
	small = {say = "Cut it small. My mouth is far back in here.", want = {biggest = Worth.SMALL_PIECE}, by = ["sleeper", "lantern"]},
	meat = {say = "Meat. The road was long.", want = {has = ["meat"]}, foods = ["meat"], by = ["wanderer"]},
	no_meat = {say = "Nothing that ever ran away from somebody.", want = {none = ["meat", "bone", "fish"]}, no = "This one ran. I can taste it."},
	under = {say = "Something that grew under the ground. I like it there.", want = {has = ["root"]}, foods = ["root"], by = ["door"]},
	mushroom = {say = "It smelled of mushrooms all the way here.", want = {has = ["mushroom"]}, foods = ["mushroom"]},
	carrot = {say = "Carrots. They say you see better in the dark.", want = {has = ["carrot"]}, foods = ["carrot"], by = ["lantern"]},
	onion = {say = "An onion made me cry once. Today I eat one.", want = {has = ["onion"]}, foods = ["onion"]},
	two = {say = "Two things in it. I lose count after that.", want = {most = 2}},
	many = {say = "A bit of everything. I can't decide.", want = {least = 4}},
	sun = {say = "Something orange. I haven't seen the sun in days.", want = {colour = ["orange", "yellow"]}, foods = ["sunny"]},
	scarf = {say = "Red, like the scarf I lost.", want = {colour = ["red"]}, foods = ["red"]},
	quilt = {say = "White and soft, like my quilt.", want = {colour = ["white"], soft = true}, foods = ["cream"], by = ["sleeper"], only = true},
	cream = {say = "Cream. More cream than you think is right.", want = {has = ["cream"], colour = ["white", "yellow", "red"]}, foods = ["cream"], by = ["sleeper"]},
	road = {say = "Dark, like the road behind me.", want = {colour = ["dark", "brown"]}, foods = ["dark"], from = 3},
	fog = {say = "So hot that it fogs up my hood.", want = {heat = Worth.STEAMING}},
	wet_hood = {say = "Hot, please. There is rain in my hood.", want = {heat = Worth.STEAMING}, by = ["the rain"], only = true},
	wet_socks = {say = "The hotter the better. I am wet down to my socks.", want = {heat = Worth.STEAMING}, by = ["the rain"], only = true},
	tongue = {say = "Only warm. My tongue is still angry with the last soup.", want = {heat = Worth.LUKEWARM}, from = 2},
	sleep = {say = "Something soft. I am nearly asleep.", want = {soft = true, biggest = Worth.SOFT_PIECE}, by = ["sleeper"], only = true},
	dip = {say = "Soup, and something to dip in it.", want = {has = ["bread"], what = ["soup"]}, foods = ["bread"], by = ["nest"]},
	bread = {say = "Bread. Just bread, and quiet.", want = {has = ["bread"]}, foods = ["bread"], by = ["nest"]},
	nest = {say = "Something with grain in it. It isn't for me, it's for the nest.", want = {has = ["grain"]}, foods = ["grain"], by = ["nest"], only = true},
	nuts = {say = "Something with a crunch. I want to hear it in here.", want = {has = ["nut"]}, foods = ["nut"]},
	sea = {say = "Salty. I have never seen the sea.", want = {salt = [1.0, 1.6]}, foods = ["salt"], from = 2},
	mother = {say = "Like somebody has waited for me all day with it.", want = {heat = Worth.WARM, soft = true, least = 3}, from = 3},
	# the door never wants anything new
	first = {say = "Anything. I will remember it.", want = {}, by = ["door"], only = true},
	again = {say = "The same as last time.", want = {}, by = ["door"], only = true, like = true},
	knock = {say = "Knock knock. You know what I eat.", want = {}, by = ["door"], only = true, from = 4, like = true},
	# with more foods in the crates
	wake = {say = "Wake me up.", want = {any = [{sour = [1.0, 99]}, {spicy = [1.0, 99]}]}, foods = ["sour", "hot"], by = ["sleeper"]},
	smoke = {say = "Spicy. I want smoke to come out of my hood.", want = {spicy = [1.4, 99]}, foods = ["hot"]},
	sour = {say = "So sour that my face changes.", want = {sour = [1.5, 99]}, foods = ["sour"]},
	forest = {say = "Green. The whole forest in a bowl.", want = {colour = ["green"]}, foods = ["spinach", "peas"]},
	lentil = {say = "Lentils, like on the first cold day.", want = {has = ["lentils"]}, foods = ["lentils"]},
	leblebi = {say = "Leblebi. Chickpeas, whole ones, out of the pot.", want = {what = ["soup"], has = ["chickpeas"]}, makes = ["soup"], foods = ["chickpeas"]},
	leblebi_gold = {say = "Leblebi, and yellow all the way through.", want = {what = ["soup"], has = ["chickpeas"], colour = ["yellow", "orange"]}, makes = ["soup"], foods = ["chickpeas"], from = 2},
	leblebi_sour = {say = "Leblebi, with something sour in it. That is how it wakes you up.", want = {what = ["soup"], has = ["chickpeas"], sour = [1.0, 99]}, makes = ["soup"], foods = ["chickpeas"], from = 3},
	garlic = {say = "Garlic. I walk alone anyway.", want = {has = ["garlic"]}, foods = ["garlic"]},
	sweet = {say = "Sweet. Nobody is looking.", want = {sweet = [1.8, 99]}, foods = ["sweet"]},
	kitchen = {say = "It should smell like a kitchen you see from far away.", want = {fragrant = [0.8, 99]}, foods = ["scent"]},
	coat = {say = "Smoky, like my coat.", want = {smoky = [0.8, 99]}, makes = ["kebab", "masgouf", "roast", "grilled"]},
	potato = {say = "A potato that gave up fighting.", want = {has = ["potato"], soft = true}, foods = ["potato"]},
	# what the butcher's stall is for, see meats/
	liver = {say = "Liver, with onions. Nobody at home lets me.", want = {has = ["liver", "onion"]}, foods = ["liver"], no = "Liver, I said. And onions. I can count to two."},
	quail = {say = "A bird that fits into my sleeve. I measured.", want = {has = ["quail"]}, foods = ["quail"], by = ["lantern"]},
	turkey = {say = "The biggest bird you have. I am not going to share.", want = {has = ["turkey"]}, foods = ["turkey"], by = ["wanderer"]},
	venison = {say = "Something that took the same way through the forest as me.", want = {has = ["venison"]}, foods = ["venison"], by = ["door"]},
	camel = {say = "Camel. I followed one for a whole year and it never let me catch up.", want = {has = ["camel"]}, foods = ["camel"], from = 2},
	sausage = {say = "Something that comes in its own coat.", want = {has = ["sausage"]}, foods = ["sausage"]},
	wall = {say = "Something salty that hung on a wall for longer than I have been walking.", want = {any = [{has = ["pastirma"]}, {has = ["sujuk"]}]}, foods = ["pastirma"]},
	hurry = {say = "Meat that was in no hurry. It has to come off the bone by itself.", want = {any = [{has = ["beef_shank"]}, {has = ["lamb_shank"]}, {has = ["short_ribs"]}], soft = true}, foods = ["beef_shank", "lamb_shank", "short_ribs"], from = 2},
	sticky = {say = "Ribs. I want to be sticky up to the elbows.", want = {any = [{has = ["short_ribs"]}, {has = ["lamb_ribs"]}]}, foods = ["short_ribs", "lamb_ribs"]},
	brisket = {say = "The piece of beef everybody else is too impatient for.", want = {has = ["brisket"]}, foods = ["brisket"], from = 3},
	# what the stall from far away is for, see east/
	ginger = {say = "Something that bites back, but means it well. Ginger.", want = {has = ["ginger"]}, foods = ["ginger"]},
	tofu = {say = "Something soft that never walked anywhere. Tofu.", want = {has = ["tofu"]}, foods = ["tofu"], by = ["sleeper"]},
	white_road = {say = "Long and white, like a road in winter.", want = {has = ["rice_noodles"]}, foods = ["rice_noodles"], from = 2},
	tingle = {say = "The pepper that makes my tongue hum. I want to hum all the way home.", want = {has = ["sichuan_pepper"]}, foods = ["sichuan_pepper"], from = 2},
	# with new ways to cook
	tea = {say = "Tea. Dark, and very sweet.", want = {what = ["tea"], sweet = [1.5, 99]}, makes = ["tea"]},
	tea_light = {say = "Light tea. I still have to walk.", want = {what = ["tea"], bitter = [0, 0.9]}, makes = ["tea"], by = ["lantern"]},
	tea_sour = {say = "The sour one, in a glass.", want = {what = ["tea"], sour = [0.7, 99]}, makes = ["tea"], foods = ["dried_lime", "lemon"]},
	tea_home = {say = "Tea, like at my grandmother's.", want = {what = ["tea"], fragrant = [0.5, 99]}, makes = ["tea"], foods = ["cardamom"]},
	cold = {say = "Something cold. I walked too close to the fire.", want = {cool = true}, makes = ["cold"]},
	scoop = {say = "Something I can scoop up with bread.", want = {what = ["cold", "fried"]}, makes = ["cold", "fried"], by = ["nest"]},
	kebab = {say = "Meat from the coals. Leave the smoke on it.", want = {what = ["kebab"], has = ["meat"]}, makes = ["kebab", "grilled"], by = ["wanderer"]},
	eggs = {say = "Eggs. The rest I leave to you.", want = {has = ["egg"]}, makes = ["fried"], foods = ["egg"], not_by = ["nest"]},
	noodles = {say = "Something long. I like to pull.", want = {what = ["noodles"]}, makes = ["noodles"]},
	flat = {say = "Flat bread, with black spots on it.", want = {what = ["bread"]}, makes = ["bread"], by = ["nest"]},
	rice = {say = "Rice. Every grain on its own.", want = {what = ["rice"]}, makes = ["rice"], by = ["nest"]},
	wrapped = {say = "Something that is wrapped up, like me.", want = {what = ["dolma"]}, makes = ["dolma"], by = ["sleeper"]},
	fish = {say = "Fish. I came past the pond and thought of nothing else.", want = {has = ["fish"]}, foods = ["fish"]},
	turning = {say = "A slice of what is turning over there.", want = {what = ["roast"]}, makes = ["roast"], by = ["wanderer"]},
	round = {say = "Something round, with a lot on it.", want = {what = ["pizza"], least = 3}, makes = ["pizza"]},
}

## what they ask for while guide/ still shows somebody the first soup: any good one is right
const EASY := ["warm", "rain"]

## Out of the notebook: somebody comes back for a dish because it was good. %s is the name the cooks gave it. Their slip has a drawing of
## it, with what they remember of it, see Paper. The first time the cooks found it out by themselves.
const BACK := {
	any = ["%s again, please.", "The one from last time. %s, was it?", "I came all the way back for %s.", "I still think about %s."],
	wanderer = ["I walked in a circle to come back to %s."], lantern = ["I would find %s in the dark."],
	sleeper = ["I slept so well after %s."], nest = ["The nest still talks about %s."],
}
## and the others have heard of it
const HEARD := ["Somebody on the road told me about %s.", "They talk about %s at the next fire.", "Is this the cart with %s?", "I met one who hummed all the way. It said: %s."]
const COMES_BACK := 0.30                                      # so often, once somebody of its kind has loved a dish. Most of them want something else
const HAS_HEARD := 0.13
const NOT_AGAIN := 8                                         # wishes until somebody asks for the same dish again

## pieces for slips with two or three wishes at once. Two of one `about` never meet
const BITS := {
	thick = {say = "thick", about = "body", want = {thick = Worth.THICK}, foods = ["thickens"]},
	thin = {say = "thin", about = "body", want = {thick = Worth.THIN}},
	clear = {say = "clear", about = "body", want = {cloud = Worth.CLEAR}},
	red = {say = "red", about = "colour", want = {colour = ["red"]}, foods = ["red"]},
	orange = {say = "orange", about = "colour", want = {colour = ["orange", "yellow"]}, foods = ["sunny"]},
	green = {say = "green", about = "colour", want = {colour = ["green"]}, foods = ["spinach", "peas"]},
	hot = {say = "steaming hot", about = "heat", want = {heat = Worth.STEAMING}},
	sour = {say = "sour", about = "taste", want = {sour = [1.0, 99]}, foods = ["sour"]},
	spicy = {say = "spicy", about = "taste", want = {spicy = [1.0, 99]}, foods = ["hot"]},
	mild = {say = "not too salty", about = "salt", want = {salt = Worth.MILD}, foods = ["salt"]},
	small = {say = "cut small", about = "size", want = {biggest = Worth.SMALL_PIECE}},
	big = {say = "in big pieces", about = "size", want = {biggest = Worth.BIG_PIECE}},
	meat = {say = "with meat", about = "food", want = {has = ["meat"]}, foods = ["meat"]},
	no_meat = {say = "without meat", about = "food", want = {none = ["meat", "bone", "fish"]}},
	mushroom = {say = "with mushrooms", about = "food", want = {has = ["mushroom"]}, foods = ["mushroom"]},
	bread = {say = "with bread", about = "food", want = {has = ["bread"]}, foods = ["bread"]},
	full = {say = "to the brim", about = "much", want = {grams = Worth.BRIM}},
}
const ORDER := ["much", "body", "colour", "taste", "heat", "size", "salt", "food"]      # how one says it


## these, and those that other folders bring with their dishes, see Worth.dishes()
static func all() -> Dictionary:
	if _all.is_empty():
		_all = ALL.duplicate()
		var more := Worth.dishes()
		for what: String in more:
			for id: String in more[what].get("wishes", {}):
				_all["%s_%s" % [what, id]] = more[what].wishes[id].merged({want = {what = [what]}, makes = [what]})
	return _all


static var _all := {}


static func word(what: String) -> String:
	return WORDS.get(what, Worth.dishes().get(what, {}).get("word", "it"))


## A wish for somebody who has just come. `can`: {makes, foods, day, book: pages of the notebook that can be cooked, last: the dish the
## door had, recent: ids nobody should say again so soon, asked: somebody is just waiting for a dish out of the book, ordered: how many wait for an order, cooks}.
## What comes back: {id, say, want, no?, page?: key of the dish it asks for}
static func pick(who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if Kids.is_one(who):                                     # they have their own, and none of these
		return Kids.pick(who, can, r)
	var day: int = can.get("day", 1)
	if can.get("learns", false) and who != "door":           # no riddles for somebody's first soup
		var id: String = EASY[0] if can.get("recent", []).rfind(EASY[0]) <= can.get("recent", []).rfind(EASY[1]) else EASY[1]
		return {id = id, say = ALL[id].say, want = ALL[id].want}
	if who == "door":
		var had: Dictionary = {} if can.get("learns", false) else can.get("last", {})
		if had.is_empty():
			return {id = "first", say = ALL.first.say, want = {}}
		var id := "knock" if day >= ALL.knock.from and r.randf() < 0.4 else "again"
		return {id = id, say = ALL[id].say, want = {like = had}, page = Meal.key(had)}
	var known := _known(who, can, r)
	if known:
		return known
	var order := Orders.pick(who, can, r)
	if order:
		return order
	if can.get("rain", false) and r.randf() < 0.6:           # everybody wants the same in the rain
		var wet: String = ["wet_hood", "wet_socks", "fog"][r.randi() % 3]
		return {id = wet, say = ALL[wet].say, want = ALL[wet].want}
	var many := 1
	if day >= Worth.TWO_FROM and r.randf() < 0.45:
		many = 3 if day >= Worth.THREE_FROM and r.randf() < 0.4 else 2
	if many > 1 and "soup" in can.get("makes", ["soup"]):
		return _together(many, can, r)
	var from := []
	var heavy := []
	var every := all()
	for id: String in every:
		var w: Dictionary = every[id]
		if not fits(w, who, can):
			continue
		var weight := 4.0 if who in w.get("by", []) else 1.0
		if w.has("makes") and w.makes != ["soup"]:                 # what is new on the cart is on everybody's mind
			weight *= 1.8
		if id in can.get("recent", []):
			weight *= 0.04
		from.append(id)
		heavy.append(weight)
	var id: String = from[r.rand_weighted(PackedFloat32Array(heavy))]
	var out := {id = id, say = every[id].say, want = every[id].want}
	if every[id].has("no"):
		out.no = every[id].no
	return out


## A dish they had here and loved, or one the road talks about: {} most of the time. Whoever loved it needs a night to come back
static func _known(who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if can.get("asked", false):
		return {}
	var recent: Array = can.get("recent", []).slice(-NOT_AGAIN)
	var had := []
	var heard := []
	for p: Dictionary in can.get("book", []):
		if "page " + p.key in recent:
			continue
		if p.get("by", "") != who:
			heard.append(p)
		elif p.get("day", 1) < can.get("day", 1):
			had.append(p)
	var x := r.randf()
	var mine := not had.is_empty() and x < COMES_BACK
	if not mine and (heard.is_empty() or x > (COMES_BACK if had else 0.0) + HAS_HEARD):
		return {}
	var from := had if mine else heard
	var page: Dictionary = from[r.randi() % from.size()]
	var lines: Array = BACK.any + BACK.get(who, []) + BACK.get(who, []) if mine else HEARD
	return {id = "page " + page.key, say = lines[r.randi() % lines.size()] % page.name, want = {like = page.dish}, page = page.key}


static func fits(w: Dictionary, who: String, can: Dictionary) -> bool:
	if can.get("day", 1) < w.get("from", 1) or who in w.get("not_by", []) or w.get("only", false) and who not in w.get("by", []):
		return false
	if w.get("like", false):
		return false
	if w.has("makes") and not w.makes.any(func(m: String) -> bool: return m in can.get("makes", ["soup"])):
		return false
	if w.get("want", {}).get("least", 0) > 0 and can.has("foods") and _many(can.foods) < w.want.least:      # "a bit of everything", and the cart has carrots and onions
		return false
	if can.has("foods") and w.get("foods", []) and not w.get("want", {}).get("has", []).all(func(g: String) -> bool: return there(g, can.foods)):      # liver, with onions
		return false
	return not w.has("foods") or w.foods.any(func(g: String) -> bool: return there(g, can.get("foods", [])))


## so many different foods could be in one dish, counted as a dish is counted (Meal.foods)
static func _many(foods: Array) -> int:
	return foods.filter(func(k: String) -> bool: return Larder.has(k) and k not in Meal.NOT_FOOD).size()


static func there(group: String, foods: Array) -> bool:
	return group in foods or foods.any(func(k: String) -> bool: return k in Judge.GROUPS.get(group, []))


static func _together(many: int, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var left := BITS.keys().filter(func(k: String) -> bool: return not BITS[k].has("foods") or BITS[k].foods.any(func(g: String) -> bool: return there(g, can.get("foods", []))))
	var some := []
	while some.size() < many and left:
		var k: String = left[r.randi() % left.size()]
		some.append(k)
		left = left.filter(func(o: String) -> bool: return BITS[o].about != BITS[k].about)
	some.sort_custom(func(a: String, b: String) -> bool: return ORDER.find(BITS[a].about) < ORDER.find(BITS[b].about))
	var want := {}
	var words := PackedStringArray()
	for k: String in some:
		want.merge(BITS[k].want)
		words.append(BITS[k].say)
	var say := words[0].substr(0, 1).to_upper() + words[0].substr(1)
	for i in range(1, words.size()):
		say += (", and " if i == words.size() - 1 else ", ") + words[i]
	return {id = "+".join(some), say = say + ".", want = want}
