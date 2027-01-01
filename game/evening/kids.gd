class_name Kids
## Children come along with somebody big. Each has its own slip: a word or two, written with a finger, or only a drawing. What they want is
## simple, what they don't like they say at once, and they pay half, because half is what fits in.
##
## Their wishes are lines like in wishes.gd, and only children have them. Besides `say` or instead of it:
##   draws   the drawing on the slip, one of DRAWS              same   what the big one has, whatever that is

const KINDS := ["kid_egg", "kid_bee", "kid_pot", "kid_pillow", "kid_spoon", "kid_light"]
const DRAWS := ["carrot", "sun", "mushroom", "bread", "egg", "fish", "steam", "noodles", "bee", "red", "same", "round"]      # their places in kid_drawings.png
const PICTURE := Vector2i(84, 60)
const PAYS := 0.5                                            # of the price, rounded up

const ALL := {
	soup = {say = "Soup.", want = {what = ["soup"]}, makes = ["soup"], by = ["kid_pot", "kid_spoon"]},
	soups = {say = "Soup soup soup!", want = {what = ["soup"], heat = Worth.WARM}, makes = ["soup"]},
	steam = {draws = "steam", want = {what = ["soup"], heat = Worth.WARM}, makes = ["soup"], no = "Mine had smoke on it."},
	not_green = {say = "Not green.", want = {none = ["green"]}, foods = ["green"], no = "I found something green."},
	no_onion = {say = "No onion!", want = {none = ["onion"]}, foods = ["onion"], no = "Onion. I found it."},
	small = {say = "Small bits. Small mouth.", want = {biggest = Worth.SMALL_PIECE}},
	one = {say = "One thing. Only one.", want = {most = 1}, no = "That is more than one."},
	three = {say = "Three things! I can count.", want = {least = 3, most = 3}, no = "I counted. No."},
	soft = {say = "Soft.", want = {soft = true}, by = ["kid_pillow"]},
	warm = {say = "Not hot hot.", want = {heat = Worth.LUKEWARM}},
	mud = {say = "Like mud, please.", want = {colour = ["brown", "dark"]}, foods = ["dark"], by = ["kid_pot"], no = "Mud is brown."},
	dunno = {say = "I don't know.", want = {}},
	carrot = {draws = "carrot", want = {has = ["carrot"]}, foods = ["carrot"], by = ["kid_light"]},
	mushroom = {draws = "mushroom", want = {has = ["mushroom"]}, foods = ["mushroom"]},
	bread = {draws = "bread", want = {has = ["bread"]}, foods = ["bread"], by = ["kid_egg"]},
	sun = {draws = "sun", want = {colour = ["orange", "yellow"]}, foods = ["sunny"], by = ["kid_light"], no = "My sun looks different."},
	red = {draws = "red", want = {colour = ["red"]}, foods = ["red"], no = "I drew it red."},
	white = {say = "White, like my pillow.", want = {colour = ["white"]}, foods = ["cream"], by = ["kid_pillow"], only = true},
	# the same as the big one, whatever that is
	same = {say = "The same as the big one.", want = {}, same = true, no = "That is not the same."},
	us = {draws = "same", want = {}, same = true, by = ["kid_spoon"], no = "That is not the same."},
	# with more in the crates, and new ways to cook
	sweet = {say = "Sweet!", want = {sweet = [1.2, 99]}, foods = ["sweet"]},
	bee = {draws = "bee", want = {sweet = [1.2, 99]}, foods = ["sweet"], by = ["kid_bee"], no = "I drew a bee. Bees are sweet."},
	egg = {draws = "egg", want = {has = ["egg"]}, foods = ["egg"], not_by = ["kid_egg"]},
	fish = {draws = "fish", want = {has = ["fish"]}, foods = ["fish"]},
	noodles = {draws = "noodles", want = {what = ["noodles"]}, makes = ["noodles"]},
	stick = {say = "Something on a stick!", want = {what = ["kebab"]}, makes = ["kebab"], by = ["kid_pot"], no = "Where is the stick?"},
	round = {draws = "round", want = {what = ["pizza"]}, makes = ["pizza"], no = "Mine was round."},
	tea = {say = "Tea, like a big one.", want = {what = ["tea"], sweet = [1.2, 99]}, makes = ["tea"]},
}

## what no child likes: it still eats half of it. Nobody tells the cooks, but it says so at once
const MINDS := [
	{want = {spicy = [0.8, 99]}, face = "spicy", say = ["It bit me!", "Ow. Ow. Ow."]},
	{want = {bitter = [0.9, 99]}, face = "bitter", say = ["Bleh.", "That is medicine."]},
	{want = {what = ["soup", "fried", "rice", "noodles"], biggest = Worth.BIG_PIECE}, face = "hard", say = ["Too big. Doesn't fit in.", "This one is bigger than me."]},
]
## and what only one of them minds, besides
const OWN := {
	kid_egg = [{want = {has = ["egg"]}, face = "unsure", say = ["I know him!", "That could be my brother."]}],
}
## sweet is always right, even if they wanted something else
const LOVES := {sweet = [1.2, 99]}
## what is wrong with it for everybody else, but not for them
const FINE := ["mush", "sweet"]

const YES := ["More!", "Yum.", "Again! Again!", "I licked the bowl.", "All gone.", "My belly is warm.", "I want to live here."]
const SAME := ["Same! Same!", "Now we are the same.", "Just like the big one."]
const LOVED := ["Sweet! Sweet!", "It tastes like a holiday.", "Don't tell the big one."]
const HOT := ["Hot! Blow on it!", "Hoo. Hoo. Yum."]
const NO := {
	colour = ["That is another color.", "I wanted %s!"], has = ["No %s?", "Where is my %s?"], none = ["There is %s in it."], what = ["That is not it.", "No. The other one."], heat = ["It isn't warm.", "It doesn't smoke."],
	heat_much = ["Too hot hot."], biggest_much = ["Bits too big."], soft = ["I can't bite that."], sweet = ["Not sweet."], any = ["That is not it.", "No. The other one."],
}
const BAD := {
	raw = ["It moved!", "It is still alive."], burnt = ["It is all black."], salt = ["Bah! Sea!"],
	hard = ["Too hard. I have six teeth.", "It bit back."], black = ["Black bits. No."], mush = ["Mush."], dry = ["Chewy. Chewy. Chewy."], water = ["That is water."], bland = ["It tastes of nothing."],
	salty = ["Too salty.", "Water! Water!"], cold = ["Cold. Bah.", "It is cold."], warm = ["I wanted it cold."], muddy = ["It tastes of everything."],
	sour = ["Sour! Sour!"], spicy = ["It bit me!"], bitter = ["Bleh."], sweet = ["Sweet."], fatty = ["Slippery."], smoky = ["It tastes of fire."], little = ["Where is the rest?"], minds = ["No."],
}
const AFTER := {tea = "Tea too!", food = "Still hungry."}


static func is_one(kind: String) -> bool:
	return kind.begins_with("kid_")


## A wish for a child. `can` as in Wishes.pick, and also big: the slip of whoever it came with, or {}, and parent: that one's number.
## What comes back: {id, say, want, draws?, no?}
static func pick(who: String, can: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	if can.get("learns", false):                             # the big one wants something easy then, see Wishes.EASY
		if copies(can.get("big", {})):
			return {id = "kid same", say = ALL.same.say, want = {same = can.parent}, no = ALL.same.no}
		return {id = "kid dunno", say = ALL.dunno.say, want = ALL.dunno.want}
	var from := []
	var heavy := []
	for id: String in ALL:
		var w: Dictionary = ALL[id]
		if not Wishes.fits(w, who, can) or w.get("same", false) and not copies(can.get("big", {})):
			continue
		var weight := 3.0 if who in w.get("by", []) else 2.0 if w.get("same", false) else 1.0
		if w.has("makes") and w.makes != ["soup"]:
			weight *= 1.8
		if "kid " + id in can.get("recent", []):
			weight *= 0.04
		from.append(id)
		heavy.append(weight)
	var id: String = from[r.rand_weighted(PackedFloat32Array(heavy))]
	var w: Dictionary = ALL[id]
	var out := {id = "kid " + id, say = w.get("say", ""), want = w.want}
	if w.get("same", false):
		out.want = {same = can.parent}
	for k: String in ["draws", "no"]:
		if w.has(k):
			out[k] = w[k]
	return out


## Would a child like what the big one wants? Never the same as somebody who asks for smoke out of its hood
static func copies(big: Dictionary) -> bool:
	return not big.is_empty() and not is_one(big.get("by", "")) and _harmless(big.get("want", {}))


static func _harmless(want: Dictionary) -> bool:
	for k: String in want:
		match k:
			"spicy", "bitter", "sour", "salt", "smoky":
				if want[k][1] > 1.0:
					return false
			"biggest":
				if want[k][1] > Worth.BIG_PIECE[0]:
					return false
			"what":
				if "tea" in want[k]:                         # what it likes in there is only the sugar
					return false
			"any":
				if not want[k].all(func(one: Dictionary) -> bool: return _harmless(one)):
					return false
			"order":                                         # an exact meal, as long as nothing in it bites
				if "tea" in want[k].what or want[k].of.any(func(f: String) -> bool: return f in Judge.GROUPS.hot or f in ["sujuk", "shaved", "red_shaved", "white_shaved"]):
					return false
			"like":
				if want[k].get("word", "") in ["spicy", "bitter", "sour"] or want[k].get("biggest", 0.0) >= Worth.BIG_PIECE[0] or want[k].get("what", "") == "tea":
					return false
	return true


## "the same as the big one" is the dish it has had. Before that, whatever would be right for it
static func same_as(big: Dictionary) -> Dictionary:
	return {like = big.got} if big.has("got") else big.get("want", {})


## the first thing about this dish that this child minds, a line of MINDS, or {}
static func minds(who: String, dish: Dictionary) -> Dictionary:
	for m: Dictionary in OWN.get(who, []) + MINDS:
		if Judge.misses(dish, m.want) == "":
			return m
	return {}


static func pays(full: int) -> int:
	return ceili(full * PAYS)
