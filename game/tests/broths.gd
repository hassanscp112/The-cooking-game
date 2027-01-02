extends "res://tests/moving.gd"
## Every kind of broth: which food makes which, how it looks and tastes, what browning and hard boiling do to it.
##   godot --headless --fixed-fps 60 res://tests/broths.tscn


func tests() -> Array[Callable]:
	return [_every_food, _kinds, _mixes, _in_the_pot, _dark, _white, _travels, _wishes]


static func made_of(what: Dictionary, water := 4600.0, more := {}) -> Brew:
	var b := Brew.new({water = water}, 96.0)
	for k: String in what:
		var juice := Broths.juice(k)
		var ml := float(what[k]) * Liquids.JUICE / 1000.0
		b.add({juice: ml}, 96.0)
		b.enrich(ml * Liquids.RICH * Broths.rich(juice))
	b.add(more, 96.0)
	return b


static func apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


const EGGS := ["soft_egg", "fried_egg"]                      # they keep their juice

## no food gives a brown nothing
func _every_food() -> void:
	var none := []
	for k: String in Foods.ALL:
		if Broths.juice(k) == "food" and not k in EGGS:
			none.append(k)
	for k: String in Cards.all:
		if Cards.all[k].get("food", false) and Cards.all[k].get("goes_in", false) and Broths.juice(k) == "food" and not k in none and not k in EGGS:
			none.append(k)
	check("the soup knows the juice of every food", none.is_empty(), none)
	check("a cow's leg makes beef broth, a goat's lamb's", Broths.line(Broths.juice("veal_leg")).name == "beef" and Broths.line(Broths.juice("goat_leg")).name == "lamb")
	check("and a duck's its own", Broths.line(Broths.juice("duck_leg")).name == "duck" and Broths.line(Broths.juice("chicken_leg")).name == "chicken")
	check("the butcher's cut of the day makes the broth of its animal", Broths.line(Broths.juice("cut_duck")).name == "duck" and Broths.line(Broths.juice("cut_hen")).name == "chicken"
			and Broths.line(Broths.juice("cut_veal_shoulder")).name == "beef" and Broths.line(Broths.juice("cut_lamb_ribs")).name == "lamb" and Broths.line(Broths.juice("cut_goat_leg")).name == "lamb")
	check("the bone of a chicken is a bone", Broths.line(Broths.juice("chicken_bone")).name == "bone")
	check("every fish makes fish broth", ["carp", "carp_open", "bunni", "shabbout", "small_fish", "mangar_loin"].all(func(f: String) -> bool: return Broths.line(Broths.juice(f)).name == "fish"))
	check("and every mushroom its own", ["mushroom", "chanterelle", "penny_bun", "oyster_mushroom", "truffle"].all(func(f: String) -> bool: return Broths.line(Broths.juice(f)).name == "mushroom"))
	check("cream, oil and bread make none", ["cream", "oil", "bread", "flour", "honey", "salt", "turmeric"].all(func(f: String) -> bool: return Broths.rich(f) == 0.0))


func _kinds() -> void:
	var seen := {}
	for k: String in ["chicken", "duck_leg", "beef", "lamb", "bone", "carp", "shrimp", "mushroom", "onion"]:
		var b := made_of({k: 900.0})
		seen[k] = b
		print("     %-10s %s cloud %.2f fat %.2f thick %.2f  %s" % [k, b.colour().to_html(false), b.cloud(), b.fat(), b.thick(), b.broth().of])
	var near := []
	for a: String in seen:
		for b: String in seen:
			if a < b and apart(seen[a].colour(), seen[b].colour()) < 0.09:
				near.append([a, b, apart(seen[a].colour(), seen[b].colour())])
	check("no two of them look alike", near.is_empty(), near)
	check("a chicken's is clear, a lamb's isn't", seen.chicken.cloud() < 0.36 and seen.lamb.cloud() > 0.55)
	check("a duck's is fatter than a chicken's, an onion's has none", seen.duck_leg.fat() > seen.chicken.fat() * 1.3 and seen.onion.fat() < 0.3)
	check("bones make it thick", seen.bone.thick() > seen.chicken.thick() * 1.5)
	check("the fat on a shrimp's is red", seen.shrimp.eye().g < 0.5 and seen.chicken.eye().g > 0.7, seen.shrimp.eye())
	check("a broth that nobody made is golden as ever", apart(Brew.new({broth = 1000.0}).colour(), Broths.PLAIN.colour) < 0.01 and Brew.new({broth = 1000.0}).broth().of.is_empty())
	check("water is no broth", Brew.new({water = 1000.0}).broth().is_empty())
	for k: String in seen:
		var c: Color = seen[k].colour()
		check("no wine: %s" % k, c.g > c.r * 0.55 and c.g > c.b, c)


func _mixes() -> void:
	var a := made_of({chicken = 900.0})
	var b := made_of({mushroom = 900.0})
	var both := made_of({chicken = 450.0, mushroom = 450.0})
	check("half and half lies between them", both.colour().v < a.colour().v and both.colour().v > b.colour().v and absf(both.broth().of.chicken - 0.5) < 0.05, [both.colour(), both.broth().of])
	var one := Brew.new({}, 90.0)
	one.add(a.take(500.0), 90.0)
	check("a ladle of it is the same broth", apart(one.colour(), a.colour()) < 0.005 and absf(one.cloud() - a.cloud()) < 0.01)
	one.add(b.take(500.0), 90.0)
	check("poured together they mix", one.colour().v < a.colour().v and one.colour().v > b.colour().v)
	check("chili makes the fat red", made_of({chicken = 900.0, chili = 20.0}).eye().g < 0.62, made_of({chicken = 900.0, chili = 20.0}).eye())
	check("cream doesn't change what it is", made_of({chicken = 900.0}, 4600.0, {cream = 300.0}).broth().of == {chicken = 1.0})


func thing(kind: String, nth := 0) -> Item:
	for it in k.items:
		if it.kind == kind:
			if nth == 0:
				return it
			nth -= 1
	return null


func pot() -> Item:
	return thing("pot")


func put(v: Item, kinds: Array) -> Array[Food]:
	var there: Array[Food] = []
	for kind: String in kinds:
		var f: Food = k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0.0, 1.7, 0.0)))
		there.append(f)
		f.global_position = v.global_position + Vector3(0.03, 0.22, 0.02)
		f.linear_velocity = Vector3.ZERO
		f.sleeping = false
		await wait(0.7)
	await wait(1.0)
	return there


func cook(v: Item, secs: int, rolls := 1.0) -> void:
	var l: Liquids = k.get_node("Liquids")
	var all := Morsels.at(k)
	for s in secs:
		l.brews[v.id].heat = 99.5
		for i in 4:
			l._rolls[v.id] = rolls
			l.stew.step(0.25)
			all.now += 0.25
			all._in_pots(0.25)
		if s % 5 == 0:
			await get_tree().physics_frame


## real food in a real pot of water
func _in_the_pot() -> void:
	var l: Liquids = k.get_node("Liquids")
	var steams := l.stew.steams
	l.stew.steams = false
	var v := pot()
	for one: Array in [["chicken", "chicken"], ["bone", "bone"], ["mushroom", "mushroom"], ["shrimp", "shrimp"]]:
		l.brews[v.id] = Brew.new({water = 2500.0}, 99.0)
		var some := []
		some.resize(6 if one[0] == "shrimp" else 2)
		some.fill(one[0])
		var there := await put(v, some)
		await cook(v, 60, 0.2)
		var b: Brew = l.brews[v.id]
		check("%s makes %s broth" % one, b.broth().get("of", {}).get(one[1], 0.0) > 0.95 and b.parts.get("broth", 0.0) > 300.0, [b.parts, b.broth()])
		var d := Dish.of(k, v)
		check("and whoever tastes it knows that", d.get("broth", {}).get(one[1], 0.0) > 0.9, d.get("broth"))
		for f in there:
			k.vanish(f)
		await wait(0.1)
	l.stew.steams = steams


## what was fried first makes it dark
func _dark() -> void:
	var l: Liquids = k.get_node("Liquids")
	var steams := l.stew.steams
	l.stew.steams = false
	var v := pot()
	var got := []
	for brown: float in [0.0, 0.6]:
		l.brews[v.id] = Brew.new({water = 2500.0}, 99.0)
		var there := await put(v, ["bone", "chicken"])
		for f in there:
			Morsels.at(k).tell(f, {brown = brown})
		await cook(v, 90, 0.2)
		got.append([l.brews[v.id].colour(), Flavour.feel(Flavour.of_liquid(l.brews[v.id].parts), l.brews[v.id].amount()).savoury])
		for f in there:
			k.vanish(f)
		await wait(0.1)
	check("browned bones make a darker broth", got[1][0].v < got[0][0].v - 0.04, got)
	check("and a stronger one", got[1][1] > got[0][1] * 1.05, got)
	l.stew.steams = steams


## boiled hard for long it goes white, over a gentle fire it doesn't
func _white() -> void:
	var l: Liquids = k.get_node("Liquids")
	var steams := l.stew.steams
	l.stew.steams = false
	var v := pot()
	l.brews[v.id] = made_of({bone = 600.0}, 3000.0)
	l.brews[v.id].heat = 99.5
	var before: Color = l.brews[v.id].colour()
	await cook(v, 120, 0.25)
	check("it simmers and stays clear", l.brews[v.id].creaminess() == 0.0 and l.brews[v.id].cloud() < 0.6, l.brews[v.id].everything())
	await cook(v, 15)
	check("a short boil does nothing", l.brews[v.id].creaminess() == 0.0)
	await cook(v, 80)
	var b: Brew = l.brews[v.id]
	check("a long one makes it creamy", b.creaminess() > 0.9 and b.cloud() > 0.9 and b.colour().v > 0.78 and b.colour().s < 0.45 and b.colour().v > before.v + 0.1, [b.creaminess(), b.cloud(), b.colour()])
	check("nobody tastes anything odd in it", not Flavour.feel(Flavour.of_liquid(b.everything()), b.amount()).has("creamy"))
	l.brews[v.id] = made_of({mushroom = 900.0}, 3000.0)
	await cook(v, 120)
	check("mushrooms never get white", l.brews[v.id].creaminess() < 0.05)
	l.stew.steams = steams


## what a friend gets of it
func _travels() -> void:
	var b := made_of({bone = 600.0})
	b.turn("", Brew.CREAM, 2000.0)
	var c := Brew.new({}, 90.0)
	c.add(b.everything(), 90.0)
	check("all of it is in what is sent", apart(b.colour(), c.colour()) < 0.001 and absf(b.creaminess() - c.creaminess()) < 0.001)
	var l: Liquids = k.get_node("Liquids")
	check("and nobody refuses it", l._fair(b.everything()))
	var half := b.take(b.amount() * 0.5)
	c = Brew.new({}, 90.0)
	c.add(half, 90.0)
	check("half of it is as white", absf(b.creaminess() - c.creaminess()) < 0.001 and apart(b.colour(), c.colour()) < 0.002)


## a cup of it, ladled out of the pot: nobody who asks for a broth gets rain, and they know which one it is
func _wishes() -> void:
	var all: Dictionary = Wishes.all()
	var cup := func(b: Brew) -> Dictionary: return Dish.sum({bites = [], brew = b, how = "pot"})
	var good := {chicken = made_of({chicken = 900.0}, 4600.0, {"~salt" = 42.0}), bones = made_of({bone = 900.0}, 4600.0, {"~salt" = 42.0}), pond = made_of({carp = 900.0}, 4600.0, {"~salt" = 42.0}),
		forest = made_of({mushroom = 900.0}, 4600.0, {"~salt" = 42.0}), garden = made_of({onion = 400.0, carrot = 300.0, parsley = 20.0}, 4600.0, {"~salt" = 42.0})}
	for id: String in good:
		var d: Dictionary = cup.call(good[id])
		var v := Judge.judge(d, all["soup_" + id], "wanderer")
		check("\"%s\"" % all["soup_" + id].say, v.asked and v.why not in ["water", "bland"], [v, d.taste, d.kinds])
		check("   and it does to only drink it", Judge.misses(d, all.soup_sip.want) == "", Judge.misses(d, all.soup_sip.want))
		for other: String in good:
			if other != id:
				check("   not when they wanted %s" % other, Judge.misses(d, all["soup_" + other].want) != "")
	var white := made_of({bone = 900.0}, 4600.0, {"~salt" = 42.0})
	check("not white yet", Judge.misses(cup.call(white), all.soup_white.want) == "creamy")
	white.turn("", Brew.CREAM, 5000.0)
	check("\"%s\"" % all.soup_white.say, Judge.judge(cup.call(white), all.soup_white).asked, Judge.judge(cup.call(white), all.soup_white))
	check("   and it looks white", Judge.shade(white.colour()) == "white", white.colour())
	var dark := made_of({bone = 500.0, meat = 500.0}, 3000.0, {"~salt" = 30.0})
	dark.turn("broth", "glaze", dark.parts.broth * 0.8)
	check("\"%s\"" % all.soup_boots.say, Judge.judge(cup.call(dark), all.soup_boots).asked, [Judge.judge(cup.call(dark), all.soup_boots), dark.colour()])
	check("plain hot water is still rain", Judge.judge(cup.call(Brew.new({water = 300.0}, 80.0)), {}).why == "water")
	check("whoever eats no meat tastes the broth", Judge.misses(cup.call(good.chicken), Wishes.ALL.no_meat.want).begins_with("none"))
