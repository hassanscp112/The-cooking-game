class_name Wishes
## What the travelers write on their slips, all by hand, and what the game looks for when they say it. Any dish that fits is right.
##
##   say     the words on the slip                 want    what has to be so, see Judge.misses()
##   makes   it takes one of these ways to cook    foods   and one of these foods (or groups of Judge.GROUPS)
##   by      who says it more than others          only    nobody else says it
##   from    not before this day                   no      its own answer when it isn't so
##
## Nobody asks for what the cart can't cook, that is what makes and foods are for.

const WORDS := {soup = "soup", tea = "tea", bread = "bread", cold = "cold food", noodles = "noodles", fried = "out of a pan", kebab = "kebab", rice = "rice", dolma = "dolma",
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
	no_meat = {say = "Nothing that ever ran away from somebody.", want = {none = ["meat", "fish"]}, no = "This one ran. I can taste it."},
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
	again = {say = "The same as last time.", want = {same = true}, by = ["door"], only = true},
	knock = {say = "Knock knock. You know what I eat.", want = {same = true}, by = ["door"], only = true, from = 4},
	# out of the notebook: %s is the name the cooks gave it
	book = {say = "That %s again, please.", want = {}, book = true},
	heard = {say = "Somebody on the road told me about %s.", want = {}, book = true},
	last_time = {say = "The one from last time. %s, was it?", want = {}, book = true},
	# with more foods in the crates
	wake = {say = "Wake me up.", want = {any = [{sour = [1.0, 99]}, {spicy = [1.0, 99]}]}, foods = ["sour", "hot"], by = ["sleeper"]},
	smoke = {say = "Spicy. I want smoke to come out of my hood.", want = {spicy = [1.4, 99]}, foods = ["hot"]},
	sour = {say = "So sour that my face changes.", want = {sour = [1.5, 99]}, foods = ["sour"]},
	forest = {say = "Green. The whole forest in a bowl.", want = {colour = ["green"]}, foods = ["spinach", "peas"]},
	lentil = {say = "Lentils, like on the first cold day.", want = {has = ["lentils"]}, foods = ["lentils"]},
	garlic = {say = "Garlic. I walk alone anyway.", want = {has = ["garlic"]}, foods = ["garlic"]},
	sweet = {say = "Sweet. Nobody is looking.", want = {sweet = [1.8, 99]}, foods = ["sweet"]},
	kitchen = {say = "It should smell like a kitchen you see from far away.", want = {fragrant = [0.8, 99]}, foods = ["scent"]},
	coat = {say = "Smoky, like my coat.", want = {smoky = [0.8, 99]}, makes = ["kebab", "masgouf", "roast"]},
	potato = {say = "A potato that gave up fighting.", want = {has = ["potato"], soft = true}, foods = ["potato"]},
	# with new ways to cook
	tea = {say = "Tea. Dark, and very sweet.", want = {what = ["tea"], sweet = [1.5, 99]}, makes = ["tea"]},
	tea_light = {say = "Light tea. I still have to walk.", want = {what = ["tea"], bitter = [0, 0.9]}, makes = ["tea"], by = ["lantern"]},
	tea_sour = {say = "The sour one, in a glass.", want = {what = ["tea"], sour = [0.7, 99]}, makes = ["tea"], foods = ["dried_lime", "lemon"]},
	tea_home = {say = "Tea, like at my grandmother's.", want = {what = ["tea"], fragrant = [0.5, 99]}, makes = ["tea"], foods = ["cardamom"]},
	cold = {say = "Something cold. I walked too close to the fire.", want = {cool = true}, makes = ["cold"]},
	scoop = {say = "Something I can scoop up with bread.", want = {what = ["cold", "fried"]}, makes = ["cold", "fried"], by = ["nest"]},
	kebab = {say = "Meat from the coals. Leave the smoke on it.", want = {what = ["kebab"], has = ["meat"]}, makes = ["kebab"], by = ["wanderer"]},
	eggs = {say = "Eggs. The rest I leave to you.", want = {has = ["egg"]}, makes = ["fried"], foods = ["egg"], not_by = ["nest"]},
	noodles = {say = "Something long. I like to pull.", want = {what = ["noodles"]}, makes = ["noodles"]},
	flat = {say = "Flat bread, with black spots on it.", want = {what = ["bread"]}, makes = ["bread"], by = ["nest"]},
	rice = {say = "Rice. Every grain on its own.", want = {what = ["rice"]}, makes = ["rice"], by = ["nest"]},
	wrapped = {say = "Something that is wrapped up, like me.", want = {what = ["dolma"]}, makes = ["dolma"], by = ["sleeper"]},
	fish = {say = "Fish. I came past the pond and thought of nothing else.", want = {has = ["fish"]}, foods = ["fish"]},
	turning = {say = "A slice of what is turning over there.", want = {what = ["roast"]}, makes = ["roast"], by = ["wanderer"]},
	round = {say = "Something round, with a lot on it.", want = {what = ["pizza"], least = 3}, makes = ["pizza"]},
}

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
	no_meat = {say = "without meat", about = "food", want = {none = ["meat", "fish"]}},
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


## A wish for somebody who has just come. `can`: {makes, foods, day, book: [[key, name]], last: what the door had, recent: ids nobody
## should say again so soon}. What comes back travels over the network and into the save: {id, say, want}
static func pick(who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var day: int = can.get("day", 1)
	if who == "door":
		var id := "first" if can.get("last", "") == "" else "knock" if day >= ALL.knock.from and r.randf() < 0.4 else "again"
		return {id = id, say = ALL[id].say, want = ALL[id].want}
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
		if w.get("book", false):
			weight *= 1.5
		if id in can.get("recent", []):
			weight *= 0.04
		from.append(id)
		heavy.append(weight)
	var id: String = from[r.rand_weighted(PackedFloat32Array(heavy))]
	var out := {id = id, say = every[id].say, want = every[id].want}
	if every[id].has("no"):
		out.no = every[id].no
	if every[id].get("book", false):
		var page: Array = can.book[r.randi() % can.book.size()]
		out.say = out.say % page[1]
		out.want = {same = page[0]}
	return out


static func fits(w: Dictionary, who: String, can: Dictionary) -> bool:
	if can.get("day", 1) < w.get("from", 1) or who in w.get("not_by", []) or w.get("only", false) and who not in w.get("by", []):
		return false
	if w.get("book", false) and can.get("book", []).is_empty() or w.want.has("same"):
		return false
	if w.has("makes") and not w.makes.any(func(m: String) -> bool: return m in can.get("makes", ["soup"])):
		return false
	return not w.has("foods") or w.foods.any(func(g: String) -> bool: return there(g, can.get("foods", [])))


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
