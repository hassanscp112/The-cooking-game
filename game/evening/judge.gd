class_name Judge
## Two questions for every dish, whatever it is: is it what they asked for, is it delicious?
## Both: the full price. One: half of it. Neither, or it can't be eaten: nothing. And they always say why.
##
## A dish is what Dish.of() in cooking/dish.gd says about it. What is missing there counts as fine.
## A wish is a line of wishes.gd. `who` is the traveler's kind: what it likes counts too, nobody tells the cooks.

const FACES := {pleased = "delighted", hard = "unsure", burnt = "disgusted", asleep = "waiting"}      # until the hood knows them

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
	soft = ["I am still chewing."], cool = ["I wanted it cold."], same = ["That is not the one."],
}
## and these are for what is wrong with it, whatever they wanted
const BAD := {
	raw = ["It moved.", "That was still raw."], burnt = ["That is coal.", "Black. All of it."], salt = ["I ate the sea.", "Salt. Only salt."],
	hard = ["It fought back.", "Hard as my road."], black = ["It tastes of the fire.", "Burnt at the edges."], mush = ["What was it, before?", "It gave up."],
	water = ["This is rain.", "Water. Warm water."], bland = ["It needs salt.", "It tastes of nearly nothing."], salty = ["Too much salt.", "Now I need the whole stream."],
	cold = ["It went cold.", "Cold. Like the road."], warm = ["That should be cold."], muddy = ["Too many friends in one bowl.", "I taste everything and nothing."],
	loud = ["I only taste the %s."], little = ["That was one spoon.", "Is that all?"],
	minds = ["Not for me."],
}
const YES := ["Yes. That.", "Oh.", "I could sit here until winter.", "That is what I meant.", "Who taught you this?", "I will tell the road about you.", "Don't change anything.", "My hood is warm now."]
const LOVED := ["I didn't ask for that. I should have.", "Not what I said. Better.", "How did you know?"]
const HOT := ["Hot! Hot. Good.", "It bit me. I like it."]
const TASTE_WORDS := {sweet = "sugar", sour = "sour", bitter = "bitter", savoury = "meat", spicy = "fire", smoky = "smoke", fragrant = "flowers", fatty = "fat"}

## foods that count as the same for a wish
const GROUPS := {
	meat = ["meat", "beef", "lamb", "chicken", "marrow", "mince", "kebab", "tikka"],
	root = ["carrot", "onion", "beet", "beetroot", "potato", "garlic", "radish", "turnip"],
	green = ["spinach", "parsley", "mint", "leek", "dill", "vine_leaf", "nettle"],
	grain = ["rice", "lentil", "barley", "bulgur", "bread", "dough", "noodles", "loaf_1", "loaf_2", "flour"],
	bread = ["bread", "loaf_1", "loaf_2", "flatbread", "samoon"],
	fish = ["carp", "fish", "shrimp"],
	nut = ["walnut", "almond", "pine_nut"],
	red = ["beet", "beetroot", "tomato", "chili", "pomegranate", "red_lentil"],
	beet = ["beet", "beetroot"],
	egg = ["egg"],
	mushroom = ["mushroom", "chanterelle", "morel", "truffle"],
	lentil = ["lentil", "red_lentil", "brown_lentil"],
}


## {asked, good, face, eats, coins, line, why}. eats: spits, half, all or bounce. `again` is the dish the door had last time, by its key
static func judge(dish: Dictionary, wish: Dictionary, who := "", again := "") -> Dictionary:
	var out := {asked = false, good = false, face = "unsure", eats = "half", coins = 0, line = "", why = ""}
	if dish.is_empty():
		return out
	if dish.get("bad", ""):
		out.why = dish.bad
		out.eats = "spits"
		out.face = {raw = "disgusted", burnt = "burnt", salt = "salty"}.get(dish.bad, "disgusted")
		out.line = _pick(BAD.get(dish.bad, BAD.raw), dish)
		return out
	var miss := misses(dish, wish.get("want", {}), again)
	var likes: Dictionary = TASTES.get(who, {})
	var loved: bool = miss != "" and likes.has("loves") and misses(dish, likes.loves) == ""
	var wrong := fault(dish)
	var minded: bool = wrong == "" and likes.has("minds") and misses(dish, likes.minds) == ""
	if minded:
		wrong = "minds"
	out.asked = miss == "" or loved
	out.good = wrong == ""
	var full := Worth.price(dish.get("what", ""))
	if out.asked and out.good:
		out.coins = full
		out.eats = "bounce"
		out.face = "delighted"
		out.line = _pick(LOVED if loved else YES, dish)
		if dish.get("heat", 50.0) > Worth.HOT:
			out.face = "hot"
			out.line = _pick(HOT, dish)
	elif out.asked or out.good:
		out.coins = ceili(full * 0.5)
		out.eats = "all"
		out.face = "pleased"
	if wrong:                                                # what is wrong with it says more than what they wanted
		out.why = wrong
		out.face = {hard = "hard", black = "burnt", salty = "salty"}.get(wrong, "unsure")
		out.line = likes.say if minded and likes.has("say") else _pick(BAD[wrong], dish)
		if wrong == "loud":
			out.line = out.line % TASTE_WORDS.get(loudest(dish), "one thing")
	elif not out.asked:
		out.why = miss
		out.line = wish.no if wish.has("no") else _said(miss, dish, wish.get("want", {}))
	return out


## what is wrong with it, whoever eats it: the one thing to change next time. Empty: it is delicious
static func fault(d: Dictionary) -> String:
	var t: Dictionary = d.get("taste", {})
	if d.has("kinds") and Meal.foods(d).is_empty():
		return "water"
	if d.get("grams", 999.0) < Worth.FEW and d.get("what", "") not in ["tea", "bread"]:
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
	if t.has("salt") and t.salt < Worth.SALT.bland and d.get("what", "") not in ["tea", "bread"] and t.get("sweet", 0.0) < 1.0:
		return "bland"
	if d.get("over", 0.0) > Worth.MUSH:
		return "mush"
	if loudest(d):
		return "loud"
	return ""


static func loudest(d: Dictionary) -> String:
	var t: Dictionary = d.get("taste", {})
	for k: String in TASTE_WORDS:
		if k in ["sweet", "bitter"] and d.get("what", "") == "tea":
			continue
		if t.get(k, 0.0) > Worth.LOUD:
			return k
	return ""


## the first thing of `want` that isn't so. Empty: all of it is
static func misses(d: Dictionary, want: Dictionary, again := "") -> String:
	var t: Dictionary = d.get("taste", {})
	for k: String in want:
		var w: Variant = want[k]
		match k:
			"any":                                           # one of these is enough
				var first := ""
				var ok := false
				for one: Dictionary in w:
					var m := misses(d, one, again)
					ok = ok or m == ""
					first = first if first else m
				if not ok:
					return first
			"what":
				if d.has("what") and d.what not in w:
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
			"soft":
				if d.get("raw", 0.0) > 0.08:
					return k
			"cool":
				if d.has("cool") and not d.cool:
					return k
			"same":                                          # the dish of last time, or one out of the notebook
				if Meal.key(d) != (again if w is bool else w):
					return k
			_:
				var v: Variant = d.get(k, t.get(k))
				if v == null and k in TASTE_WORDS and d.has("taste"):
					v = 0.0
				if v != null and (v < w[0] or v > w[1]):
					return k if v < w[0] else k + "_much"
	return ""


static func share(d: Dictionary, group: String) -> float:
	var s := 0.0
	for k: String in d.get("kinds", {}):
		if k == group or k in GROUPS.get(group, []):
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


static func _said(miss: String, d: Dictionary, want: Dictionary) -> String:
	var what := miss.get_slice(":", 0)
	var line := _pick(NO.get(what, NO.how), d)
	if not "%s" in line:
		return line
	match what:
		"has", "none":
			return line % miss.get_slice(":", 1).replace("_", " ")
		"colour":
			var c: Variant = _find(want, "colour")
			return line % (c[0] if c is Array else c)
	return line % Wishes.WORDS.get(_find(want, "what")[0], "it")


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


## the face that the hood can already draw
static func drawn(face: String, faces: Array) -> String:
	return face if face in faces else FACES.get(face, "unsure")
