class_name Judge
## Two questions for every dish, whatever it is: is it what they asked for, is it delicious?
## Both: the full price. One: half of it. Neither, or it can't be eaten: nothing. And they always say why.
##
## A dish is what Dish.of() in cooking/dish.gd says about it. What is missing there counts as fine.
## A wish is a line of wishes.gd. `who` is the traveler's kind: what it likes counts too, nobody tells the cooks.
## Children have the same two questions, but their own tastes, their own words and half the price: kids.gd.

## what they like, besides what they ask for. `loves`: a dish like that is always what they wanted. `minds`: for them this isn't delicious
const TASTES := {
	wanderer = {loves = {grams = Worth.BRIM, biggest = Worth.BIG_PIECE}, minds = {what = ["soup"], grams = Worth.SMALL_BOWL}, say = "My spoon is still hungry."},
	lantern = {loves = {what = ["soup"], cloud = Worth.CLEAR}},
	sleeper = {loves = {any = [{thick = Worth.THICK}, {has = ["cream"]}], salt = Worth.MILD, spicy = [0.0, 0.4], biggest = Worth.SOFT_PIECE}, minds = {any = [{spicy = [1.0, 99]}, {salt = [1.3, 99]}]}, say = "Too loud. I was nearly asleep."},
	nest = {loves = {any = [{what = ["bread"]}, {has = ["grain"], what = ["rice", "soup"]}]}, minds = {has = ["egg"]}, say = "Was that... an egg?"},
}

## one short line on the slip. The first ones are for a wish that wasn't met, by what was wanted
const NO := {
	heat = ["That is not warm.", "It is colder than me."], heat_much = ["Too hot for that.", "I said lukewarm."],
	thick = ["Too thin. My spoon fell over.", "That is water with ideas."], thick_much = ["Too thick. I wanted to drink it."],
	cloud = ["I can see the bottom."], cloud_much = ["I can't see the bottom."],
	grams = ["That was the first spoon.", "And where is the rest?"], grams_much = ["That is too much of it."],
	biggest = ["Such small pieces."], biggest_much = ["That piece was bigger than my mouth."],
	salt = ["More salt than that."], salt_much = ["My teeth. The salt."],
	sweet = ["That is not sweet."], sweet_much = ["Too sweet."],
	sour = ["I am still asleep."], sour_much = ["Sour. I can't open my eyes."],
	bitter = ["Not bitter at all."], bitter_much = ["Too bitter."],
	spicy = ["Nothing burns."], spicy_much = ["It bites."],
	smoky = ["Where is the smoke?"], smoky_much = ["Too much smoke."],
	fragrant = ["It smells of nothing."], fragrant_much = ["I can't smell the forest any more."],
	savoury = ["There is nothing behind it."], savoury_much = ["Too much of a good thing."],
	fatty = ["A bit dry."], fatty_much = ["It is swimming in fat."],
	colour = ["That is not the color.", "I asked for %s."], has = ["Where is the %s?", "I see no %s."], none = ["There is %s in it."],
	what = ["That is not %s."], how = ["That is not how I meant it."], most = ["I counted more things."], least = ["That is all that's in it?"],
	broth = ["That is not what I meant by broth.", "Something else was in that pot."], creamy = ["It isn't white. It never really boiled."],
	sorts = ["I counted again. Still not three."],
	core = ["Still pink. I said all the way through."], core_much = ["No pink left in it. Somebody fell asleep."],
	rub = ["Where are the spices?", "Nobody rubbed anything on that."], rub_much = ["I asked for bare ones.", "What are these specks?"],
	sauce = ["My fingers are still clean.", "Where is the sauce?"], sauce_much = ["I said no sauce.", "Somebody painted it."],
	soft = ["I am still chewing."], cool = ["I wanted it cold."], like = ["That is not the one.", "Good memories taste different."],
}
## and these are for what is wrong with it, whatever they wanted
const BAD := {
	raw = ["It moved.", "That was still raw."], burnt = ["That is coal.", "Black. All of it."], salt = ["I ate the sea.", "Salt. Only salt."],
	hard = ["It fought back.", "Hard as my road."], black = ["It tastes of the fire.", "Burnt at the edges."], mush = ["What was it, before?", "It gave up."], dry = ["It was juicy, once. So was I.", "Dry as the road in summer."],
	water = ["This is rain.", "Water. Warm water."], bland = ["It needs salt.", "It tastes of nearly nothing."], salty = ["Too much salt.", "Now I need the whole stream."],
	cold = ["It went cold.", "Cold. Like the road."], warm = ["That should be cold."], muddy = ["Too many friends in one bowl.", "I taste everything and nothing."],
	sour = ["Sour. My face went inside out."], spicy = ["It bites back.", "Fire. In my hood."], bitter = ["Bitter as this road."], sweet = ["That is only sugar."],
	fatty = ["It swims in fat."], smoky = ["I ate the chimney."], little = ["That was one spoon.", "Is that all?"],
	minds = ["Not for me."],
}
const YES := ["Yes. That.", "Oh.", "I could sit here until winter.", "That is what I meant.", "Who taught you this?", "I will tell the road about you.", "Don't change anything.", "My hood is warm now."]
const LOVED := ["I didn't ask for that. I should have.", "Not what I said. Better.", "How did you know?"]
const AGAIN := ["That is the one.", "Just like last time.", "I knew the way back here.", "Yes. I would know it in the dark."]
const RICHER := ["There is something new in it. Leave it in.", "Better than last time. How?", "You changed it. Good."]
const HOT := ["Hot! Hot. Good.", "It bit me. I like it."]
## somebody has ordered one meal and no other, see orders.gd
const EXACT := ["Exactly that.", "Every single thing I wrote.", "You can read my hand. Nobody can.", "This is the one I walked for.", "Word for word.", "I wouldn't change a crumb."]
const AND_MORE := ["That is it. And %s. Why not.", "All there. The %s came along, I see.", "There is %s in it, too. I like surprises."]
const NEARLY := ["Nearly. Where is the %s?", "So close. I miss the %s.", "Good. But I see no %s."]
const TOO_MUCH := ["Good. But I never wrote %s.", "Nearly. Who asked for %s?"]
const CUT := ["Where did you get this meat?", "Somebody went to the village for me.", "This meat. I will dream of it.", "The butcher likes you."]      # today's cut is in it
const FIRES := ["coals", "grill", "pan", "fireside", "spit", "oven", "stick"]
const LOUD := ["sour", "spicy", "bitter", "sweet", "fatty", "smoky"]
## the face for what is wrong, see travelers/face.gd
const LOOKS := {raw = "disgusted", burnt = "burnt", salt = "salty", hard = "hard", dry = "hard", black = "burnt", salty = "salty", bland = "bland", water = "bland", muddy = "muddled", sour = "sour", spicy = "spicy", bitter = "bitter"}

## foods that count as the same for a wish, by their names in cooking/larder.gd
const GROUPS := {
	meat = ["beef", "marinated_beef", "patty", "lamb", "lamb_ribs", "chicken", "marinated_chicken", "sujuk", "tail_fat",
		"brisket", "short_ribs", "beef_shank", "lamb_shank", "liver", "turkey", "quail", "venison", "camel", "sausage", "pastirma"],      # a bone alone is no meat, but see "none" in wishes.gd
	root = ["carrot", "onion", "beetroot", "potato", "garlic", "ginger"],
	green = ["spinach", "parsley", "mint", "dill", "sorrel", "wild_garlic", "peas", "vine_leaf", "basil", "scallion", "cabbage"],
	grain = ["rice", "lentils", "chickpeas", "bulgur", "bread", "flatbread", "dough", "noodles", "rice_noodles", "flour", "corn"],
	bread = ["bread", "flatbread"],
	fish = ["carp", "shrimp", "red_prawn"],
	nut = ["walnut", "sesame"],
	red = ["beetroot", "tomato", "tomato_paste", "tomato_sauce", "chili", "pomegranate"],
	egg = ["egg", "egg_white", "egg_yolk", "soft_egg", "fried_egg", "boiled_egg"],
	mushroom = ["mushroom", "chanterelle", "penny_bun", "oyster_mushroom", "truffle", "desert_truffle"],
	sour = ["lemon", "tamarind", "sumac", "sorrel", "pomegranate", "pomegranate_molasses", "dried_lime", "yogurt", "lemon_juice", "pickles", "onion_sumac", "amba", "cloudberry"],
	hot = ["chili", "dried_chili", "black_pepper", "sichuan_pepper"],
	sweet = ["honey", "sugar", "pumpkin", "honeycomb", "cloudberry"],
	scent = ["parsley", "mint", "dill", "thyme", "cardamom", "cumin", "truffle", "desert_truffle", "vanilla", "wild_garlic", "saffron", "cinnamon", "basil", "coriander_seed", "ginger", "star_anise", "sichuan_pepper"],
	thickens = ["bread", "flour", "lentils", "potato", "pumpkin", "rice"],
	sunny = ["carrot", "pumpkin", "turmeric", "cloudberry"],
	dark = ["walnut", "tamarind", "dried_lime"],
}


## {asked, good, face, eats, coins, line, why}. eats: spits, half, all or bounce. Somebody with an order (orders.gd) also says which of its foods were `right`
static func judge(dish: Dictionary, wish: Dictionary, who := "") -> Dictionary:
	var out := {asked = false, good = false, face = "unsure", eats = "half", coins = 0, line = "", why = ""}
	if dish.is_empty():
		return out
	var kid := Kids.is_one(who)
	var bad: Dictionary = Kids.BAD if kid else BAD
	var order: Dictionary = {} if kid else wish.get("want", {}).get("order", {})
	var is_it := Orders.compare(dish, order) if order else {}
	if order:
		out.right = is_it.right
	if dish.get("bad", ""):
		out.why = dish.bad
		out.eats = "spits"
		out.face = LOOKS.get(dish.bad, "disgusted")
		out.line = _pick(bad.get(dish.bad, bad.raw), dish)
		return out
	var miss := misses(dish, wish.get("want", {}))
	var likes: Dictionary = {loves = Kids.LOVES} if kid else TASTES.get(who, {})
	var off := Orders.off(is_it) if order else 0
	var loved: bool = miss != "" and order.is_empty() and likes.has("loves") and misses(dish, likes.loves) == ""
	var wrong := fault(dish, wish.get("want", {}))
	if order and off < 2 and wrong == "muddy":               # those who ordered it wanted all of that in it
		wrong = ""
	var minded: bool = wrong == "" and order.is_empty() and likes.has("minds") and misses(dish, likes.minds) == ""
	if kid and wrong in Kids.FINE:
		wrong = ""
	var no_kid := Kids.minds(who, dish) if kid and wrong in ["", "spicy", "bitter"] else {}      # also when they asked for it: "the same as the big one" may bite
	if minded or no_kid:
		wrong = "minds"
	out.asked = miss == "" or loved
	out.good = wrong == ""
	var full := Worth.price(dish.get("what", "")) + Worth.work(dish)
	if kid:
		full = Kids.pays(full)
	if out.asked and out.good:
		out.coins = full
		out.eats = "bounce"
		out.face = "delighted"
		var like: Dictionary = wish.get("want", {}).get("like", {})
		if kid:
			out.line = _pick(Kids.LOVED if loved else Kids.YES if like.is_empty() else Kids.SAME, dish)
		else:
			out.line = _pick(LOVED if loved else YES if like.is_empty() else RICHER if Meal.richer(dish, like) else AGAIN, dish)
		if order:
			out.exact = off == 0
			out.coins += 0 if off else Worth.ORDER_LONG if order.of.size() >= 4 else Worth.ORDER
			out.line = _pick(AND_MORE, dish) % Orders.word(is_it.extra[0]) if off else _pick(EXACT, dish)
		if wish.has("far"):                                  # that is what it has walked for, see fame/specials.gd
			out.coins += Worth.FAR
			out.line = _pick(wish.yes, dish)
		if dish.get("heat", 50.0) > Worth.HOT:
			out.face = "hot"
			out.line = _pick(Kids.HOT if kid else HOT, dish)
	elif out.asked or out.good:
		out.coins = ceili(full * (Worth.NEARLY if order and off == 2 and out.good else 0.5))
		out.eats = "all"
		out.face = "pleased"
	elif order and off == 2:
		out.coins = ceili(full * Worth.NEARLY * 0.5)
		out.eats = "all"
	if out.good and dish.get("cut", 0.0) >= Worth.CUT_SHARE:
		out.coins += ceili(Worth.CUT_PAYS * 0.5) if kid else Worth.CUT_PAYS
		out.cut = true
		if out.asked and not kid and order.is_empty() and out.face == "delighted" and wish.get("want", {}).get("like", {}).is_empty():
			out.line = _pick(CUT, dish)
	if wrong:                                                # what is wrong with it says more than what they wanted
		out.why = wrong
		out.face = no_kid.get("face", LOOKS.get(wrong, "unsure"))
		out.line = likes.say if minded and likes.has("say") else _pick(no_kid.get("say", bad[wrong]), dish)
	elif not out.asked:
		out.why = miss
		out.line = _nearly(is_it, dish) if order and off == 2 else wish.no if wish.has("no") else _said(miss, dish, wish.get("want", {}), kid)
	return out


static func _nearly(is_it: Dictionary, d: Dictionary) -> String:
	return _pick(NEARLY, d) % Orders.word(is_it.missing[0]) if is_it.missing else _pick(TOO_MUCH, d) % Orders.word(is_it.extra[0])


## What is wrong with it, whoever eats it: the one thing to change next time. Empty: it is delicious.
## A taste that `want` asks for can't be too strong
static func fault(d: Dictionary, want := {}) -> String:
	var t: Dictionary = d.get("taste", {})
	if d.has("kinds") and Meal.foods(d).is_empty() and not (d.get("what", "") == "tea" and d.get("seen", {}).keys().any(func(k: String) -> bool: return k not in Meal.NOT_FOOD)):      # of dried limes alone one can make tea
		return "water"
	if d.get("grams", 999.0) < Worth.FEW and d.get("what", "") not in ["tea", "drink", "bread"]:
		return "little"
	if d.get("burnt", 0.0) > Worth.BURNT:
		return "black"
	if d.get("raw", 0.0) > Worth.RAW and not d.get("cool", false):
		return "hard"
	if t.get("salt", 1.0) > Worth.SALT.too_much:
		return "salty"
	if d.get("cool", false):
		if d.get("heat", 15.0) > 45.0:
			return "warm"
	elif d.get("heat", 60.0) < Worth.COLD and d.get("what", "") != "bread":
		return "cold"
	if d.get("muddy", 0.0) > Worth.MUDDY:
		return "muddy"
	if t.has("salt") and Flavour.needs_salt(t) and d.get("what", "") not in ["tea", "drink", "bread"]:
		return "bland"
	if d.get("over", 0.0) > Worth.MUSH:                      # too long in water, or too long over a fire
		return "dry" if d.get("how", "pot") in FIRES else "mush"
	var word: String = d.get("word", "good")                 # one taste shouts everything else down
	if word in LOUD and not (d.get("what", "") in ["tea", "drink"] and word in ["sweet", "bitter"]) and _find(want, word) == ["that"] and want.get("like", {}).get("word", "") != word and not (want.has("order") and Orders.brings(want.order, word)):
		return word
	return ""


## the first thing of `want` that isn't so. Empty: all of it is
static func misses(d: Dictionary, want: Dictionary) -> String:
	var t: Dictionary = d.get("taste", {})
	for k: String in want:
		var w: Variant = want[k]
		match k:
			"any":                                           # one of these is enough
				var first := ""
				var ok := false
				for one: Dictionary in w:
					var m := misses(d, one)
					ok = ok or m == ""
					first = first if first else m
				if not ok:
					return first
			"what":
				if d.has("what") and not Dish.is_a(d, w) and not (d.get("how", "") == "grill" and "kebab" in w):      # meat over coals is meat over coals
					return k
			"how":
				if d.has("how") and d.how not in w:
					return k
			"has":
				for g: String in w:
					if share(d, g) < 0.03:
						return "has:" + g
			"none":
				for g: String in w:
					if share(d, g) > 0.01:
						return "none:" + g
			"colour":
				if d.has("colour") and shade(d.colour) not in (w if w is Array else [w]):
					return k
			"most":
				if Meal.foods(d).size() > w:
					return k
			"least":
				if Meal.foods(d).size() < w:
					return k
			"broth":                                         # what the water was made into: most of it one of these, see liquid/broths.gd
				if d.has("broth"):
					var of := 0.0
					for kind: String in w:
						of += float(d.broth.get(kind, 0.0))
					if of < 0.55:
						return k
			"soft":
				if d.get("raw", 0.0) > 0.08:
					return k
			"cool":
				if d.has("cool") and not d.cool:
					return k
			"order":                                         # one meal and no other
				var m := Orders.misses(d, w)
				if m:
					return m
			"like":                                          # a dish somebody remembers: that one, but nobody measures it
				var m := Meal.near(d, w)
				if m:
					return m
			_:
				var v: Variant = d.get(k, t.get(k))
				if v == null and k in Flavour.ALL and d.has("taste"):
					v = 0.0
				if v != null and (v < w[0] or v > w[1]):
					return k if v < w[0] else k + "_much"
	return ""


static func share(d: Dictionary, group: String) -> float:
	var s := 0.0
	for k: String in d.get("kinds", {}):
		if k == group or k in GROUPS.get(group, []) or Larder.SAME.get(k, k) in GROUPS.get(group, [group]):
			s += d.kinds[k]
	return s


## what somebody would call this colour who sees it by the fire
static func shade(c: Color) -> String:
	if c.v < 0.36:
		return "dark"
	if c.s < 0.30 or c.s < 0.46 and c.v > 0.84:
		return "white" if c.v > 0.62 else "gray"
	var h := c.h * 360.0
	if h < 16.0 or h > 318.0:
		return "red"
	if h < 65.0 and c.v < 0.60:
		return "brown"
	if h < 40.0:
		return "orange"
	if h < 66.0:
		return "yellow"
	return "green" if h < 170.0 else "blue"


static func _said(miss: String, d: Dictionary, want: Dictionary, kid := false) -> String:
	var what := miss.get_slice(":", 0)
	var line := _pick(Kids.NO.get(what, Kids.NO.any) if kid else NO.get(what, NO.how), d)
	if not "%s" in line:
		return line
	match what:
		"has", "none":
			return line % Orders.word(miss.get_slice(":", 1))
		"colour":
			var c: Variant = _find(want, "colour")
			return line % (c[0] if c is Array else c)
	return line % Wishes.word(want.order.what[0] if want.has("order") else _find(want, "what")[0])


## a wish may keep it inside "any"
static func _find(want: Dictionary, k: String) -> Variant:
	if want.has(k):
		return want[k]
	for one: Dictionary in want.get("any", []):
		if one.has(k):
			return one[k]
	return ["that"]


## the same dish says the same line: nothing about it is thrown like a die
static func _pick(lines: Array, d: Dictionary) -> String:
	return lines[absi(hash([d.get("kinds", {}).keys(), roundi(d.get("grams", 0.0) * 0.1)])) % lines.size()]
