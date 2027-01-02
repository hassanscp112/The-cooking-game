extends Node
## The two questions, the wishes and the names, without a kitchen:   godot --headless res://evening/tests/rules.tscn

var good := 0
var bad := 0


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func soup(more := {}) -> Dictionary:
	var d := {what = "soup", how = "pot", grams = 420.0, heat = 65.0, cool = false, thick = 0.2, cloud = 0.6, colour = Color(0.88, 0.50, 0.12), raw = 0.0, right = 1.0, over = 0.0, burnt = 0.0,
		taste = {salt = 0.8, savoury = 1.0}, muddy = 0.1, kinds = {broth = 0.6, carrot = 0.2, onion = 0.1, beef = 0.1}, biggest = 2.0, bad = ""}
	d.merge(more, true)
	return d


## another folder with a dish of its own
class Fake:
	extends RefCounted
	var title := "Fakes"
	var dishes := {pie = {coins = 7, word = "a pie", names = ["Crust"], wishes = {lid = {say = "Something with a lid."}, sweet = {say = "Sweet, with a lid.", want = {what = ["pie"], sweet = [1.0, 99]}, from = 3}}}}


func _ready() -> void:
	Plugs.all().append(Fake.new())
	_other_folders()
	_two_questions()
	_whys()
	_faces()
	_tastes()
	_again()
	_children()
	_every_wish()
	_together()
	_names()
	_words()
	_pictures()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _other_folders() -> void:
	var pie := soup({what = "pie", how = "oven"})
	var w := Wishes.all()
	check("a dish of another folder has its price", Worth.price("pie") == 7 and Worth.price("never heard") == Worth.USUAL)
	check("its wishes", w.has("pie_lid") and w.pie_lid.makes == ["pie"] and Judge.misses(pie, w.pie_lid.want) == "" and Judge.misses(soup(), w.pie_lid.want) != "")
	check("which nobody has while it can't be cooked", not Wishes.fits(w.pie_lid, "nest", {makes = ["soup"]}) and Wishes.fits(w.pie_lid, "nest", {makes = ["soup", "pie"]}) and not Wishes.fits(w.pie_sweet, "nest", {makes = ["pie"], day = 2}))
	check("its word", Judge.judge(soup(), {want = w.pie_lid.want}).line != "" and Wishes.word("pie") == "a pie")
	check("and its names", Meal.name_for(pie).ends_with(" Crust"), Meal.name_for(pie))


func _two_questions() -> void:
	var red := {want = {colour = ["red"]}}
	var orange := {want = {colour = ["orange"]}}
	var both := Judge.judge(soup(), orange)
	check("both: full price, and it bounces", both.coins == 5 and both.eats == "bounce" and both.face == "delighted", both)
	var one := Judge.judge(soup(), red)
	check("not what they asked for, but good: half", one.coins == 3 and one.eats == "all" and one.why == "colour" and not one.asked and one.good, one)
	var other := Judge.judge(soup({heat = 25.0}), orange)
	check("what they asked for, but cold: half", other.coins == 3 and other.eats == "all" and other.why == "cold" and other.asked, other)
	var none := Judge.judge(soup({heat = 25.0}), red)
	check("neither: nothing, and half of it stays", none.coins == 0 and none.eats == "half" and none.why == "cold", none)
	for b: String in ["raw", "burnt", "salt"]:
		var v := Judge.judge(soup({bad = b}), orange)
		check("can't be eaten, %s: nothing" % b, v.coins == 0 and v.eats == "spits" and v.line != "", v)
	for what: String in Worth.PRICE:
		var d := soup({what = what})
		check("%s pays its price, and half of it rounded up" % what, Judge.judge(d, {}).coins == Worth.PRICE[what] and Judge.judge(d, red).coins == ceili(Worth.PRICE[what] * 0.5))
	check("nothing in the bowl", Judge.judge({}, orange).coins == 0)
	check("a dish nobody has described is fine", Judge.judge({what = "soup"}, {want = {heat = [42, 200]}}).coins == 5, Judge.judge({what = "soup"}, {}))
	check("very hot still pays", Judge.judge(soup({heat = 95.0}), orange).face == "hot" and Judge.judge(soup({heat = 95.0}), orange).coins == 5)
	check("the same dish always gets the same answer", Judge.judge(soup(), orange) == Judge.judge(soup(), orange))


func _faces() -> void:
	var all := Judge.LOOKS.values() + ["delighted", "pleased", "hot", "unsure", "disgusted"]
	check("the hood can draw every face the judge knows", all.all(func(f: String) -> bool: return f in Face.FACES), all)
	var kinds := {}
	for g: String in Judge.GROUPS:
		for k: String in Judge.GROUPS[g]:
			if not Larder.ALL.has(k) and k != "egg":
				kinds[k] = g
	check("the larder knows every food in a group", kinds.is_empty(), kinds)
	for w: Dictionary in Wishes.all().values() + Wishes.BITS.values():
		for g: String in w.get("foods", []):
			if not (Judge.GROUPS.has(g) or Larder.ALL.has(g)):
				check("no such food", false, w)
	var animals := Larder.ALL.keys().filter(func(k: String) -> bool: return ["beef", "lamb", "chicken", "patty", "sujuk"].any(func(a: String) -> bool: return a in k))
	check("whatever they do to meat, it is meat", animals.all(func(k: String) -> bool: return Judge.share({kinds = {k: 1.0}}, "meat") == 1.0), animals)
	check("and every egg an egg", Larder.ALL.keys().filter(func(k: String) -> bool: return "egg" in k and k != "eggplant").all(func(k: String) -> bool: return Judge.share({kinds = {k: 1.0}}, "egg") == 1.0))
	var ran: Dictionary = Wishes.ALL.no_meat.want
	check("a bone in the pot ran too, but it is no meat", Judge.misses({kinds = {carrot = 0.8, bone = 0.2}}, ran) != "" and Judge.misses({kinds = {carrot = 0.8, bone = 0.2}}, Wishes.ALL.meat.want) != "")
	check("without it nothing ran", Judge.misses({kinds = {carrot = 0.8, onion = 0.2}}, ran) == "")
	var missing := []
	for g: Dictionary in Worth.gifts():
		if Gifts.there(g):
			for k: String in g.get("foods", []):
				if not Pantry.lines().has(k):
					missing.append([g.id, k])
	check("the pantry knows what is in every sack", missing.is_empty(), missing)
	var brought: Array = Pantry.MORNING.duplicate()
	for g: Dictionary in Worth.gifts():
		if Gifts.there(g):
			brought.append_array(g.get("foods", []))
	brought.append_array(Worth.WARES.keys())
	for k: String in brought.duplicate():
		brought.append_array(Pantry.lines().get(k, {}).get("also", []))
	var never := Pantry.lines().keys().filter(func(k: String) -> bool: return k not in brought)
	check("and every food in the pantry is in a shop, or brought by somebody, one day", never.is_empty(), never)
	print("       in no group: ", Larder.ALL.keys().filter(func(k: String) -> bool: return not Judge.GROUPS.values().any(func(g: Array) -> bool: return k in g)))
	for k: String in Judge.BAD:
		check("a line for %s" % k, Judge.BAD[k].size() > 0)


func _whys() -> void:
	var t := func(more: Dictionary) -> String: return Judge.fault(soup(more))
	check("delicious", t.call({}) == "", t.call({}))
	check("hard", t.call({raw = 0.5}) == "hard")
	check("burnt at the edges", t.call({burnt = 0.2}) == "black")
	check("too long in water it is mush, over a fire it dries out", t.call({over = 0.8}) == "mush" and t.call({over = 0.8, how = "pan"}) == "dry" and t.call({over = 0.8, how = "coals"}) == "dry")
	check("no salt", t.call({taste = {salt = 0.2}, how = "pan"}) == "bland")
	check("in a pot too", t.call({taste = {salt = 0.2}}) == "bland")
	check("salt is right from 0.4 to 1.6", t.call({taste = {salt = 0.5}}) == "" and t.call({taste = {salt = 1.5}}) == "")
	check("too much salt", t.call({taste = {salt = 1.9}}) == "salty")
	check("fighting tastes", t.call({muddy = 0.7}) == "muddy")
	check("one taste shouts", t.call({word = "sour"}) == "sour", Judge.judge(soup({word = "sour"}), {}).line)
	check("unless they asked for it", Judge.judge(soup({word = "sour", taste = {salt = 0.8, sour = 1.8}}), {want = Wishes.ALL.wake.want}).coins == 5)
	check("a spoonful, but one egg is a meal", t.call({grams = 20.0}) == "little" and t.call({grams = 54.0, how = "pan"}) == "")
	check("only water", t.call({kinds = {water = 1.0}}) == "water")
	check("hummus is cold and right", t.call({what = "cold", cool = true, heat = 15.0}) == "")
	check("and warm it is not", t.call({what = "cold", cool = true, heat = 70.0}) == "warm")
	check("tea needs no salt, and may be very sweet", t.call({what = "tea", grams = 90.0, taste = {salt = 0.0, sweet = 3.0, bitter = 1.0}, word = "sweet", kinds = {tea = 1.0}}) == "")
	check("cold bread is bread", t.call({what = "bread", heat = 15.0, grams = 40.0, taste = {salt = 0.1}, kinds = {bread = 1.0}}) == "")


func _tastes() -> void:
	var red := {want = {colour = ["red"]}}
	var full := soup({grams = 620.0, biggest = 4.0})
	check("the wanderer loves a full bowl with big pieces, whatever it asked for", Judge.judge(full, red, "wanderer").coins == 5, Judge.judge(full, red, "wanderer").line)
	check("nobody else does", Judge.judge(full, red, "lantern").coins == 3)
	check("a small bowl makes the wanderer sad", Judge.judge(soup({grams = 200.0}), {}, "wanderer").why == "minds", Judge.judge(soup({grams = 200.0}), {}, "wanderer").line)
	check("the lantern loves clear soup", Judge.judge(soup({cloud = 0.1}), red, "lantern").coins == 5)
	check("the sleeper loves it soft, mild and creamy", Judge.judge(soup({thick = 0.6, biggest = 1.0, colour = Color(0.8, 0.6, 0.3)}), red, "sleeper").coins == 5)
	check("and minds it spicy", Judge.judge(soup({taste = {salt = 0.8, spicy = 1.4}}), {}, "sleeper").why == "minds")
	check("the nest loves bread", Judge.judge(soup({what = "bread", kinds = {bread = 1.0}}), red, "nest").coins == 5)
	check("never an egg for the nest", Judge.judge(soup({kinds = {broth = 0.7, egg = 0.3}}), {}, "nest").line == "Was that... an egg?")
	var same := {want = {like = soup()}}
	check("the door wants the same again", Judge.judge(soup(), same, "door").coins == 5 and Judge.judge(soup({kinds = {broth = 0.8, mushroom = 0.2}}), same, "door").coins == 3)
	check("more salt is the same dish", Judge.judge(soup({taste = {salt = 1.1}}), same, "door").coins == 5)


## somebody comes back for a dish it loved: nobody measures it, but it has to be that one
func _again() -> void:
	var had := Meal.short(soup({kinds = {broth = 0.5, water = 0.1, beetroot = 0.24, onion = 0.1, cream = 0.05, parsley = 0.03, salt = 0.004}, colour = Color(0.6, 0.1, 0.2)}))
	var near := func(kinds: Dictionary, more := {}) -> String: return Judge.misses(soup({kinds = kinds}.merged(more)), {like = had})
	check("about how much of what: a lot, some, a bit", Meal.rough(had) == [["beetroot", 3], ["onion", 2], ["cream", 1], ["parsley", 1]], Meal.rough(had))
	check("two halves of an egg are one egg", Meal.rough({kinds = {egg_white = 0.2, egg_yolk = 0.1, bread = 0.2}}) == [["egg", 3], ["bread", 2]], Meal.rough({kinds = {egg_white = 0.2, egg_yolk = 0.1, bread = 0.2}}))
	check("the same one", near.call(had.kinds) == "")
	check("twice as much onion", near.call({broth = 0.6, beetroot = 0.2, onion = 0.2, cream = 0.05, parsley = 0.03}) == "")
	check("without the parsley", near.call({broth = 0.6, beetroot = 0.24, onion = 0.1, cream = 0.05}) == "")
	check("with carrots in it too", near.call({broth = 0.6, beetroot = 0.2, onion = 0.1, cream = 0.05, carrot = 0.15}) == "")
	check("another colour, thicker, cooler", near.call(had.kinds, {colour = Color(0.9, 0.7, 0.7), thick = 0.9, heat = 47.0}) == "")
	check("not without the beetroot", near.call({broth = 0.6, onion = 0.3, cream = 0.05, parsley = 0.03}) == "has:beetroot")
	check("not without the onion", near.call({broth = 0.6, beetroot = 0.3, cream = 0.05, parsley = 0.03}) == "has:onion")
	check("not hidden under something else", near.call({broth = 0.3, beetroot = 0.04, onion = 0.04, beef = 0.6}) == "like")
	check("not out of a pan", near.call(had.kinds, {what = "fried"}) == "like")
	check("a dish of one thing", Meal.near(soup({kinds = {water = 0.8, carrot = 0.2}}), soup({kinds = {water = 0.8, carrot = 0.2}})) == "" and Meal.near(soup({kinds = {water = 0.8, onion = 0.2}}), soup({kinds = {water = 0.8, carrot = 0.2}})) == "has:carrot")
	var wish := {want = {like = had}}
	var v := Judge.judge(soup({kinds = had.kinds}), wish, "nest")
	check("then they are at home", v.coins == 5 + Worth.work(soup({kinds = had.kinds})) and v.line in Judge.AGAIN, v)
	v = Judge.judge(soup({kinds = had.kinds.merged({carrot = 0.1})}), wish, "nest")
	check("and they taste what is new", v.coins == 5 + Worth.work(soup({kinds = had.kinds.merged({carrot = 0.1})})) and v.line in Judge.RICHER, v)
	v = Judge.judge(soup({kinds = {broth = 0.8, mushroom = 0.2}}), wish, "nest")
	check("another good soup is half of it, and they say what they miss", v.coins == 3 and "beetroot" in v.line, v)
	check("salty is salty", Judge.judge(soup({kinds = had.kinds, taste = {salt = 1.8}}), wish, "nest").why == "salty")
	had.word = "spicy"
	check("who loved it hot isn't surprised that it is", Judge.judge(soup({kinds = had.kinds, word = "spicy", taste = {salt = 0.8, spicy = 1.6}}), wish, "nest").coins == 5 + Worth.work(soup({kinds = had.kinds})))

	var r := RandomNumberGenerator.new()
	r.seed = 11
	var page := {key = Meal.key(had), name = "The Best Soup Of Them All", by = "nest", day = 2, dish = had}
	var can := {makes = ["soup"], foods = ["carrot", "onion", "beetroot", "cream"], day = 5, book = [page]}
	var says := func(who: String, more := {}) -> Array:      # how often in a thousand, and what
		var out := {}
		var n := 0
		for i in 1000:
			var w := Wishes.pick(who, can.merged(more, true), r)
			if w.has("page"):
				n += 1
				out[w.say] = true
				if w.want != {like = had} or w.page != page.key or not page.name in w.say or w.say.length() > 76:
					check("a slip for a loved dish", false, w)
		return [n, out.keys()]
	var own: Array = says.call("nest")
	var others: Array = says.call("lantern")
	check("who loved it comes back for it, now and then", own[0] > 220 and own[0] < 520 and own[1].size() >= 5, own)
	check("others have heard of it, less often", others[0] > 80 and others[0] < 190 and others[1].all(func(s: String) -> bool: return Wishes.HEARD.any(func(h: String) -> bool: return s == h % page.name)), others)
	check("not before a night has passed", says.call("nest", {day = 2})[0] == 0 and says.call("lantern", {day = 2})[0] > 80)
	check("not two at once", says.call("nest", {asked = true})[0] == 0)
	check("not again so soon", says.call("nest", {recent = ["page " + page.key, "warm"]})[0] == 0)
	check("but later", says.call("nest", {recent = ["page " + page.key, "a", "b", "c", "d", "e", "f", "g", "h"]})[0] > 220)
	check("nothing in the book, nothing to come back for", says.call("nest", {book = []})[0] == 0)


## who comes along with somebody big: their own wishes, tastes and words, and half the price
func _children() -> void:
	var red := {want = {colour = ["red"]}}
	var v := Judge.judge(soup(), {want = {has = ["carrot"]}}, "kid_pot")
	check("a child pays half of it", v.coins == 3 and v.eats == "bounce" and v.line in Kids.YES, v)
	v = Judge.judge(soup(), red, "kid_pot")
	check("and half of that for something else", v.coins == 2 and not v.asked and v.line in ["That is another color.", "I wanted red!"], v)
	check("nothing for what can't be eaten", Judge.judge(soup({bad = "raw"}), {}, "kid_bee").coins == 0 and Judge.judge(soup({bad = "raw"}), {}, "kid_bee").line in Kids.BAD.raw)
	for t: String in ["spicy", "bitter"]:
		var strong := soup({taste = {"salt": 0.8, "savoury": 1.0, t: 1.0}})
		v = Judge.judge(strong, {}, "kid_egg")
		check("nothing %s, though a big one wouldn't mind" % t, v.why == "minds" and v.face == t and v.coins == 2 and Judge.judge(strong, {}, "lantern").coins == 5, v)
	v = Judge.judge(soup({word = "spicy", taste = {salt = 0.8, spicy = 2.0}}), {}, "kid_egg")
	check("very spicy: the same", v.why == "minds" and v.face == "spicy", v)
	v = Judge.judge(soup({biggest = 4.0}), {}, "kid_spoon")
	check("big pieces don't fit in", v.why == "minds" and v.coins == 2, v)
	check("but one bites off a kebab", Judge.judge(soup({what = "kebab", biggest = 9.0}), {}, "kid_spoon").coins == 4)
	v = Judge.judge(soup({word = "sweet", taste = {salt = 0.8, sweet = 2.0}}), red, "kid_light")
	check("sweet is always right", v.coins == 3 and v.line in Kids.LOVED, v)
	check("not for a big one", Judge.judge(soup({word = "sweet", taste = {salt = 0.8, sweet = 2.0}}), {}, "lantern").coins == 3)
	check("nobody small minds mush", Judge.judge(soup({over = 0.9}), {}, "kid_pillow").coins == 3 and Judge.judge(soup({over = 0.9}), {}, "door").coins == 3)
	v = Judge.judge(soup({kinds = {broth = 0.7, egg = 0.3}}), {}, "kid_egg")
	check("the one out of the egg knows who that is", v.why == "minds" and v.line in Kids.OWN.kid_egg[0].say, v)
	check("the others eat him", Judge.judge(soup({kinds = {broth = 0.7, egg = 0.3}}), {}, "kid_pot").coins == 3)
	for k: String in Judge.BAD:
		if not Kids.BAD.has(k):
			check("a child has no word for %s" % k, false)
	for id: String in Kids.ALL:
		var w: Dictionary = Kids.ALL[id]
		check("child: %s" % w.get("say", "draws " + w.get("draws", "?")), w.has("say") != w.has("draws") and (not w.has("draws") or w.draws in Kids.DRAWS) and Judge.misses(_fitting(w.want), w.want) == "", Judge.misses(_fitting(w.want), w.want))
	check("every drawing is used", Kids.DRAWS.all(func(d: String) -> bool: return Kids.ALL.values().any(func(w: Dictionary) -> bool: return w.get("draws", "") == d)))

	var r := RandomNumberGenerator.new()
	r.seed = 3
	var had := Meal.short(soup())
	var page := {key = Meal.key(had), name = "Moon", by = "kid_egg", day = 1, dish = had}
	var morning := {makes = ["soup"], foods = ["carrot", "onion", "mushroom", "beef", "salt", "bread", "walnut", "cream"], day = 12, book = [page], recent = [], parent = 7, big = {by = "nest", want = {has = ["grain"]}}}
	var says := func(who: String, more := {}) -> Dictionary:
		var out := {}
		for i in 1500:
			var w := Wishes.pick(who, morning.merged(more, true), r)
			out[w.id] = out.get(w.id, 0) + 1
			if not w.id.begins_with("kid ") or w.has("page") or (w.say == "") == (w.get("draws", "") == ""):
				check("a child's slip", false, w)
		return out
	for kind: String in Kids.KINDS:
		var a: Dictionary = says.call(kind)
		check("%s wants many things, none of them grown-up" % kind, a.size() >= 13 and a.values().max() < 330, a)
	var a: Dictionary = says.call("kid_egg")
	check("an egg never asks for one", not says.call("kid_egg", {foods = ["egg"]}).has("kid egg") and says.call("kid_pot", {foods = ["egg"]}).has("kid egg"))
	check("often the same as the big one", a["kid same"] + a["kid us"] > 150 and a["kid same"] + a["kid us"] < 700, a)
	check("not when nobody big has a wish", not says.call("kid_egg", {big = {}}).has("kid same"))
	for id: String in ["smoke", "sour", "sea", "big", "wake", "tea"]:
		if Kids.copies({by = "nest", want = Wishes.ALL[id].want}):
			check("nobody small wants to copy that", false, id)
	check("but the simple things", ["warm", "teeth", "meat", "scarf", "small", "bread", "first"].all(func(id: String) -> bool: return Kids.copies({by = "nest", want = Wishes.ALL[id].want})))
	check("the same: what it has had", Kids.same_as({want = {colour = ["red"]}, got = had}) == {like = had} and Kids.same_as({want = {colour = ["red"]}}) == {colour = ["red"]} and Kids.same_as({}) == {})
	v = Judge.judge(soup(), {want = Kids.same_as({got = had})}, "kid_spoon")
	check("now they match", v.coins == 3 and v.line in Kids.SAME, v)
	v = Judge.judge(soup({kinds = {broth = 0.8, mushroom = 0.2}}), {want = Kids.same_as({got = had}), no = Kids.ALL.same.no}, "kid_spoon")
	check("another one is not the same", v.coins == 2 and v.line == Kids.ALL.same.no, v)
	var pic := (load("res://evening/art/kid_drawings.png") as Texture2D)
	check("a place for every drawing", Vector2i(pic.get_size()) == Vector2i(Kids.PICTURE.x * Kids.DRAWS.size(), Kids.PICTURE.y), pic.get_size())
	check("the notebook knows their hoods", Notebook.HOODS == Paper.KINDS + ["other"] + Kids.KINDS)


## every slip can be done, and is not done by just anything
func _every_wish() -> void:
	var easy := []
	for id: String in Wishes.all():
		var w: Dictionary = Wishes.all()[id]
		var d := _fitting(w.want)
		var m := Judge.misses(d, w.want)
		check("\"%s\"" % w.say, m == "", m)
		if w.want and Judge.misses(soup({kinds = {broth = 0.8, potatoe = 0.2}, colour = Color(0.6, 0.4, 0.2)}), w.want) == "":
			easy.append(id)
		check("   its slip is short enough", w.say.length() <= 76, w.say.length())
	print("       a plain soup already does: ", easy)
	check("about sixty of them", Wishes.ALL.size() >= 55, Wishes.ALL.size())


func _fitting(want: Dictionary) -> Dictionary:
	var d := soup()
	for k: String in want:
		var v: Variant = want[k]
		match k:
			"any": d.merge(_fitting(v[0]), true)
			"what": d.what = v[0]
			"how": d.how = v[0]
			"has": for g: String in v: d.kinds[Judge.GROUPS.get(g, [g])[0]] = 0.2
			"none": d.kinds = {broth = 0.8, carrot = 0.2}
			"most" when not want.has("least"): d.kinds = {broth = 0.8, carrot = 0.2}
			"most": pass
			"least" when want.has("most"): d.kinds = {broth = 0.4, carrot = 0.3, onion = 0.2, beef = 0.1}
			"least": d.kinds = {broth = 0.4, carrot = 0.1, onion = 0.1, beef = 0.1, mushroom = 0.1, bread = 0.1}
			"colour": d.colour = {yellow = Color(0.9, 0.74, 0.15), orange = Color(0.9, 0.5, 0.1), red = Color(0.7, 0.1, 0.15), white = Color(0.95, 0.9, 0.8), dark = Color(0.2, 0.1, 0.05), brown = Color(0.5, 0.3, 0.12), green = Color(0.3, 0.5, 0.15)}[v[0]]
			"soft": pass
			"broth": d.broth = {v[0]: 1.0}
			"cool": d.cool = true
			_: 
				var mid: float = (v[0] + minf(v[1], v[0] + 1.0)) * 0.5 if v[1] < 100 else v[0] + 5.0
				if d.has(k):
					d[k] = mid
				else:
					d.taste[k] = mid
	return d


func _together() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	var can := {makes = ["soup"], foods = ["carrot", "onion", "mushroom", "beef", "beetroot", "cream", "bread", "salt"], day = 12, recent = [], book = [{key = "x", name = "Red Sunset", by = "nest", day = 1, dish = soup()}]}
	var seen := {}
	var many := 0
	for i in 600:
		for who: String in ["wanderer", "lantern", "sleeper", "door", "nest"]:
			var w := Wishes.pick(who, can, r)
			seen[w.say] = true
			many += int("+" in w.id)
			if "+" in w.id and Judge.misses(_fitting(w.want), w.want) != "":
				check("this one can't be done", false, w)
			if w.say.length() > 76 or "%" in w.say or w.say == "":
				check("this one is no slip", false, w)
			if who == "nest" and "egg" in w.say.to_lower():
				check("the nest never asks for eggs", false, w)
	check("many different slips from the same few foods", seen.size() > 120, seen.size())
	check("some with two or three wishes", many > 300, many)
	print("       for example: ", seen.keys().filter(func(s: String) -> bool: return ", and " in s).slice(0, 8))
	can.day = 1
	for i in 200:
		var w := Wishes.pick("lantern", can, r)
		if "+" in w.id or w.id in ["tea", "lentil", "fish", "eggs", "road"]:
			check("too early for this", false, w)
	check("the first visit of the door", Wishes.pick("door", can, r).id == "first")
	can.last = soup()
	check("and the next", Wishes.pick("door", can, r).id == "again")
	can.recent = ["warm"]
	var again := 0
	for i in 300:
		again += int(Wishes.pick("lantern", can, r).id == "warm")
	check("not the same slip again and again", again < 5, again)


func _names() -> void:
	var a := soup()
	check("salt doesn't make a new dish", Meal.key(a) == Meal.key(soup({taste = {salt = 1.4}, heat = 40.0})), Meal.key(a))
	check("another food does", Meal.key(a) != Meal.key(soup({kinds = {broth = 0.6, carrot = 0.2, onion = 0.2}})))
	check("and another way to cook it", Meal.key(a) != Meal.key(soup({what = "kebab", how = "coals"})))
	check("a loaf is bread", Meal.foods(soup({kinds = {loaf_1 = 0.2, loaf_2 = 0.2}})) == PackedStringArray(["bread"]))
	var names := []
	for i in 40:
		names.append(Meal.name_for(soup({kinds = {"broth": 0.5, "carrot": 0.1, "food_%d" % i: 0.3}}), names))
	var different := {}
	for n: String in names:
		different[n] = true
	check("every page gets its own name", different.size() == names.size(), names.slice(0, 12))


## the rules for what is in the game count for every word
func _words() -> void:
	var no := RegEx.create_from_string("(?i)\\b(pork|bacon|ham|wine|beer|ale|mead|rum|magic|witch|spell|curse|devil|demon|hell|god|church|cross|crusad\\w*|pray\\w*|bet|gambl\\w*|dice|luck\\w*|loan|interest|debt|holy|angel|soul|ghost)\\b")
	var all := []
	for w: Dictionary in Wishes.all().values() + Wishes.BITS.values():
		all.append(w.say)
		all.append(w.get("no", ""))
	for d: Dictionary in Worth.dishes().values():
		all.append(d.get("word", ""))
		all.append_array(d.get("names", []))
	for table: Dictionary in [Judge.NO, Judge.BAD, Kids.NO, Kids.BAD, Meal.FIRST, Meal.SECOND]:
		for list: Array in table.values():
			all.append_array(list)
	for w: Dictionary in Kids.ALL.values():
		all.append(w.get("say", ""))
		all.append(w.get("no", ""))
	for m: Dictionary in Kids.MINDS + Kids.OWN.kid_egg:
		all.append_array(m.say)
	all.append_array(Kids.YES + Kids.SAME + Kids.LOVED + Kids.HOT + Kids.AFTER.values())
	all.append_array(Judge.YES + Judge.CUT + Judge.LOVED + Judge.HOT + Judge.AGAIN + Judge.RICHER + Wishes.HEARD)
	for lines: Array in Wishes.BACK.values():
		all.append_array(lines)
	for k: String in Judge.TASTES:
		all.append(Judge.TASTES[k].get("say", ""))
	var wrong := all.filter(func(s: String) -> bool: return no.search(s) != null)
	check("no word that doesn't belong here, in %d lines" % all.size(), wrong.is_empty(), wrong)
	var long := all.filter(func(s: String) -> bool: return s.length() > 76)
	check("and none too long for a slip", long.is_empty(), long)


## three pictures of a food half over each other, as on a slip: no cross where their lines meet
func _pictures() -> void:
	var bad_ones := []
	for k: String in Sketch.FOODS:
		var one := Sketch.draw_food(k)
		one.convert(Image.FORMAT_RGBA8)
		var all := Image.create(Sketch.FOOD + Paper.STEP * 2, Sketch.FOOD + 1, false, Image.FORMAT_RGBA8)
		for i in 3:
			all.blend_rect(one, Rect2i(0, 0, Sketch.FOOD, Sketch.FOOD), Vector2i(Paper.STEP * i, i % 2))
			if _crossed(all):
				bad_ones.append([k, i + 1])
				break
	check("no cross in three of any food", bad_ones.is_empty(), bad_ones)
	var hoods := (load("res://evening/art/hoods.png") as Texture2D).get_image()
	hoods.decompress()
	check("and none in whose slip it is", not _crossed(hoods, func(c: Color) -> bool: return c.a > 0.5))
	var drawn := (load("res://evening/art/kid_drawings.png") as Texture2D).get_image()
	drawn.decompress()
	check("and none in what children draw", not _crossed(drawn, func(c: Color) -> bool: return c.a > 0.5 and c.v < 0.25))


## two thin lines across each other, upright or slanting, anywhere in it
func _crossed(i: Image, is_ink := func(c: Color) -> bool: return c.a > 0.93 and absf(c.r - Sketch.INK.r) + absf(c.g - Sketch.INK.g) + absf(c.b - Sketch.INK.b) < 0.02) -> bool:
	var on := func(x: int, y: int) -> int:
		return int(x >= 0 and y >= 0 and x < i.get_width() and y < i.get_height() and is_ink.call(i.get_pixel(x, y)))
	for y in i.get_height():
		for x in i.get_width():
			if on.call(x, y):
				var straight: int = on.call(x - 1, y) + on.call(x + 1, y) + on.call(x, y - 1) + on.call(x, y + 1)
				var slanting: int = on.call(x - 1, y - 1) + on.call(x + 1, y - 1) + on.call(x - 1, y + 1) + on.call(x + 1, y + 1)
				if straight == 4 and slanting == 0 or straight == 0 and slanting == 4:
					return true
	return false
