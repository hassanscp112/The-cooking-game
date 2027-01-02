extends Node
## Fame in numbers, and those who have walked very far, without a kitchen:   godot --headless res://fame/tests/rules.tscn

const Ordered := preload("res://evening/tests/orders.gd")
const RICH := {water = true, makes = ["soup", "rice", "fried", "kebab", "grilled", "roast", "steak", "noodles"]}      # a cart that has everything

var good := 0
var bad := 0


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func _ready() -> void:
	_levels()
	_worth()
	_old_notebook()
	_the_five()
	_their_meals()
	_recognised()
	_on_a_new_cart()
	_who_comes()
	_wishes()
	_rare_stays_rare()
	_bundles()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _levels() -> void:
	check("everybody begins at level 1 with an empty bar", Fame.level_at(0) == 1 and Fame.way(0) == 0.0)
	var wrong := []
	var was := 1
	for n in 1200:
		var l := Fame.level_at(n)
		if l < was or l > was + 1 or Fame.begins(l) > n or Fame.begins(l + 1) <= n or Fame.way(n) < 0.0 or Fame.way(n) >= 1.0:
			wrong.append([n, l, Fame.way(n)])
		was = l
	check("one level after the other, and it never goes back", wrong.is_empty(), wrong.slice(0, 5))
	check("and it goes on after the last step", was > Fame.STEPS.size(), was)
	check("a dozen meals or so and the first one from far away hears of it", ceili(Fame.begins(Specials.FIRST) / float(Fame.BOTH)) in range(8, 15), Fame.begins(Specials.FIRST))


func _worth() -> void:
	var v := func(asked: bool, tasty: bool, exact := false) -> Dictionary: return {asked = asked, good = tasty, exact = exact, line = "x", coins = 1}
	var all := [Fame.worth(v.call(false, false)), Fame.worth(v.call(true, false)), Fame.worth(v.call(true, true)), Fame.worth(v.call(true, true, true))]
	check("the better the meal, the more", all == [Fame.EATEN, Fame.LIKED, Fame.BOTH, Fame.TO_THE_LETTER], all)
	check("even a bad one counts a little: it only grows", all.min() > 0)
	check("what it spits out counts nothing, and costs nothing", Fame.worth({asked = false, good = false, eats = "spits", line = "Bah.", coins = 0}) == 0)
	check("a dish nobody made here before is more", Fame.worth(v.call(true, true), true) == Fame.BOTH + Fame.NEW)
	check("for somebody from far away much more", Fame.worth(v.call(true, true, true), false, true) == Fame.TO_THE_LETTER + Fame.FAR)
	check("but only if it was what they wanted, and good", Fame.worth(v.call(true, false), false, true) == Fame.LIKED and Fame.worth(v.call(false, true), false, true) == Fame.LIKED)


func _old_notebook() -> void:
	check("a new cart has none", Fame.from_book([]) == 0)
	var k := Kitchen.new()
	var f := Fame.new()
	f.kitchen = k
	f.kept_nothing({pages = []})
	check("so it starts at the beginning", f.points == 0 and f.level() == 1)
	f.kept({points = 61, met = {dune = {times = 2, meal = "lamb_truffles"}}, since = 3, last = "dune"})
	var w: Dictionary = bytes_to_var(var_to_bytes(f.keep()))
	var h := Fame.new()
	h.kitchen = k
	h.kept(w)
	check("a saved one comes back as it was", h.keep() == f.keep() and h.shown == 61 and h.level() == 4, h.keep())
	h.kept({points = 9})
	check("one from before there were guests from far away too", h.points == 9 and h.met == {} and h.last == "", h.keep())
	f.gifts.free()
	h.gifts.free()
	f.free()
	h.free()
	k.free()


func _the_five() -> void:
	var wrong := []
	var level := Specials.FIRST
	for kind: String in Specials.ALL:
		var s: Dictionary = Specials.ALL[kind]
		if not Figure.KINDS.has(kind) or s.level != level or not Larder.has(s.rare) or not Cards.all.has(s.rare) or s.meals.size() < 2 or s.yes.size() < 2:
			wrong.append(kind)
		level += 1
		if s.tells.length() > 72:
			wrong.append([kind, "too long for one line", s.tells.length()])
	check("each has a figure, a food nobody else brings, and meals. One more with every level", wrong.is_empty(), wrong)
	check("nobody from the road is one of them", ["wanderer", "door", "straw", "lantern", "sleeper"].all(func(k: String) -> bool: return not Specials.is_one(k)))


func _their_meals() -> void:
	var wrong := []
	var names := []
	for kind: String in Specials.ALL:
		var s: Dictionary = Specials.ALL[kind]
		for id: String in s.meals:
			var m: Array = s.meals[id]
			if m[0].length() > 26 or m[0] in names or m[2].size() < 2 or m[2].size() > 4 or not s.rare in m[2] or not m[3].has(s.rare):
				wrong.append([id, "name or foods"])
			names.append(m[0])
			for food: String in m[2] + m[3].keys():
				if not Larder.has(food) and not Orders.GROUPS.has(food):
					wrong.append([id, "unknown", food])
				var p := Orders.picture_of(food)
				if not Sketch.FOODS.has(Larder.SAME.get(p, p)):
					wrong.append([id, "no picture", food])
				for no: String in ["pork", "ham", "bacon", "pepperoni", "salami", "wine", "beer", "rum"]:
					if no in food.split("_") or no in m[0].to_lower().split(" "):
						wrong.append([id, "never", no])
			for food: String in m[3]:
				if food not in m[2] or not Cards.all.has(food):
					wrong.append([id, "carries what it doesn't want", food])
			for way: String in m[1]:
				if way not in Worth.PRICE and not Worth.dishes().has(way):
					wrong.append([id, "no such way", way])
			if Orders.ALL.values().any(func(o: Array) -> bool: return o[0] == m[0]):
				wrong.append([id, "others order that too"])
	check("%d meals: short names, known foods with a picture, and each with what only this one brings" % names.size(), wrong.is_empty(), wrong)


## as a good cook makes it
func _recognised() -> void:
	var cook := Ordered.new()
	var wrong := []
	var told := []
	for kind: String in Specials.ALL:
		for id: String in Specials.ALL[kind].meals:
			var w := Specials.wish(kind, RICH.merged({foods = []}), {}, RandomNumberGenerator.new(), id)
			for way: String in Specials.ALL[kind].meals[id][1]:
				var o: Dictionary = w.want.order.duplicate(true)
				o.what = [way]
				var d := cook.cooked(o)
				var c := Orders.compare(d, w.want.order)
				if Orders.off(c) != 0:
					wrong.append([id, way, c, d.get("seen")])
				var v := Judge.judge(d, w, kind)
				if not v.asked or not v.get("exact", false) or not v.good:
					told.append([id, way, v.get("why"), v.line, v.coins])
				elif v.line not in w.yes:
					told.append([id, way, "says something else", v.line])
				var usual := w.duplicate(true)
				usual.erase("far")
				usual.erase("yes")
				if v.coins != Judge.judge(d, usual, kind).coins + Worth.FAR:
					told.append([id, way, "pays", v.coins, Judge.judge(d, usual, kind).coins])
			var without: Dictionary = w.want.order.duplicate(true)
			var c2 := Orders.compare(cook.cooked(without, {}, Specials.rare_of(kind)), w.want.order)
			if Orders.off(c2) == 0:
				wrong.append([id, "without what it brought", c2])
	check("whoever cooks it has cooked it, whatever way", wrong.is_empty(), wrong)
	check("they say so in their own words and pay %d coins more" % Worth.FAR, told.is_empty(), told)
	cook.main.free()
	cook.free()


## nothing there but a pot, carrots and onions: each of them still has something to ask for
func _on_a_new_cart() -> void:
	var can := {makes = ["soup"], foods = ["carrot", "onion"]}
	var none := Specials.ALL.keys().filter(func(k: String) -> bool: return Specials.open(k, can).is_empty())
	check("a pot, carrots and onions are enough for every one of them", none.is_empty(), none)
	check("and nobody asks for rice where there is none", "rice_truffles" not in Specials.open("dune", can) and "garlic_prawns" not in Specials.open("diver", can), [Specials.open("dune", can), Specials.open("diver", can)])


func _who_comes() -> void:
	var can := {makes = ["soup"], foods = ["carrot", "onion"]}
	check("nobody before level %d" % Specials.FIRST, Specials.comes(Specials.FIRST - 1, can, {}, "", 99).is_empty())
	check("then the desert walker, and only that one", str(Specials.comes(Specials.FIRST, can, {}, "", 99)) == str([&"dune"]))
	check("nobody right after the last one", Specials.comes(9, can, {}, "", 0).is_empty())
	var met := {}
	var last := ""
	var since := 99
	var row := []
	var long := []
	for meal in 400:
		var level := mini(Specials.FIRST + meal / 20, 12)
		var all := Specials.comes(level, can, met, last, since)
		if all:
			var who: String = all[meal % all.size()]
			if who == last and level > Specials.FIRST:               # at first there is only one
				long.append(["twice in a row", meal, who])
			if row and since < Specials.SOON:
				long.append(["too soon", meal, since])
			met[who] = {times = 1, meal = "x"}
			row.append(who)
			last = who
			since = 0
		since += 1
		if level > Specials.FIRST + 1 and since > Specials.GAP[0] + 1:
			long.append(["nobody for too long", meal, since])
	check("each new one comes in its turn", str(_firsts(row)) == str(Specials.ALL.keys().map(func(q: StringName) -> String: return q)), _firsts(row))
	check("never the same twice in a row, never too soon, never nobody for long (%d in 400 meals)" % row.size(), long.is_empty(), long.slice(0, 5))
	check("they stay something special: fewer than one in seven", row.size() < 400 / 7, row.size())


func _firsts(row: Array) -> Array:
	var all := []
	for who: String in row:
		if who not in all:
			all.append(who)
	return all


func _wishes() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var can := RICH.merged({foods = ["carrot", "onion", "rice", "egg", "garlic", "cream", "lamb"]})
	var wrong := []
	for kind: String in Specials.ALL:
		var met := {}
		var seen := {}
		for i in 30:
			var w := Specials.wish(kind, can, met, r)
			if w.far == met.get(kind, {}).get("meal", ""):
				wrong.append([kind, "the same again", w.far])
			if not w.want.order.what[0] in can.makes:
				wrong.append([kind, "drawn as what nobody can make here", w.want.order.what])
			met[kind] = {times = i, meal = w.far}
			seen[w.far] = true
		if seen.size() != Specials.open(kind, can).size():
			wrong.append([kind, "not all of them", seen.keys()])
	check("every time another of its meals, and in the end all", wrong.is_empty(), wrong)


## no crate, no gift, no shop, and nobody else asks for it
func _rare_stays_rare() -> void:
	var wrong := []
	for kind: String in Specials.ALL:
		var food: String = Specials.ALL[kind].rare
		if food in Pantry.MORNING:
			wrong.append([food, "there from the start"])
		for id: String in Orders.meals():
			if food in Orders.meals()[id][2]:
				wrong.append([food, "ordered by others", id])
		if Worth.gifts().any(func(g: Dictionary) -> bool: return food in str(g)):
			wrong.append([food, "a crate of it can be bought"])
	check("what they bring is found nowhere else", wrong.is_empty(), wrong)
	check("and everybody knows it is rare", Specials.ALL.keys().all(func(k: String) -> bool: return Specials.rare(Specials.ALL[k].rare)) and not Specials.rare("carrot"))


## all of it lies on the cloth, and nothing on anything else
func _bundles() -> void:
	var wrong := []
	for kind: String in Specials.ALL:
		for id: String in Specials.ALL[kind].meals:
			var carries: Dictionary = Specials.ALL[kind].meals[id][3]
			var at := []
			var i := 0
			for food: String in carries:
				for n: int in carries[food]:
					at.append(Bundles.LIES[kind][i if food == Specials.ALL[kind].rare else -1])
					i += 1
			for a: int in at.size():
				if absf(at[a][0]) > Bundles.HALF.x - 0.03 or absf(at[a][1]) > Bundles.HALF.y - 0.03:
					wrong.append([id, "beside the cloth", at[a]])
				for b: int in a:
					if Vector2(at[a][0] - at[b][0], at[a][1] - at[b][1]).length() < 0.02:
						wrong.append([id, "one in the other", at[a], at[b]])
	check("everything has its own place on the cloth", wrong.is_empty(), wrong)
