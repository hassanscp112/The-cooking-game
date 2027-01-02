extends Node
## Real dishes from all over the world, in the amounts a cook from there would take for one or two: nobody may be told that what they know from home is a
## mess. Nothing in the game knows these lists, they stand only here. Each is summed up, named and judged like anything that is served.
##   godot --headless res://tests/anywhere.tscn        (-- list   prints what each of them is called and how it tastes)

## kind = grams (what flows: millilitres). `how`: what it was done in. `wet`: a broth, sauce or dressing it lies in, in the liquids' own names.
## `salt` in grams, `oil` what was taken up, `form`: shaped by hand, `brown`, `is`: what it has to be called after, `cold`: nobody warmed it
const ALL := {
	fried_rice = {how = "pan", brown = 0.2, food = {rice = 260, fried_egg = 55, carrot = 30, peas = 25, scallion = 12, garlic = 4}, oil = 12, salt = 2.2, says = "Fried rice"},
	tomato_egg = {how = "pan", food = {fried_egg = 150, tomato = 220, scallion = 8}, wet = {tomato = 40}, sugar = 4, oil = 12, salt = 2.2},
	pepper_beef = {how = "pan", food = {beef = 180, pepper = 140, onion = 50, garlic = 6, chili = 6}, oil = 14, salt = 2.4, brown = 0.5},
	cumin_lamb = {how = "pan", food = {lamb = 200, onion = 70, chili = 8, garlic = 6, cumin = 3, coriander_seed = 2}, oil = 14, salt = 2.4, brown = 0.6},
	di_san_xian = {how = "pan", food = {potato = 160, aubergine = 160, pepper = 90, garlic = 8, scallion = 8}, oil = 30, salt = 2.6, brown = 0.5},
	sweet_and_sour = {how = "pan", food = {chicken = 180, pepper = 60, onion = 40}, crust = {flour = 30, egg_white = 15}, wet = {tomato_sauce = 40, water = 30, lemon_juice = 10}, sugar = 16, oil = 20, salt = 2.2, brown = 0.5},
	sugar_lemon_chicken = {how = "pan", food = {chicken = 200}, crust = {flour = 30}, wet = {lemon_juice = 20, water = 40, honey = 20}, oil = 16, salt = 2.0, brown = 0.5},
	dumplings = {how = "pot", food = {flour = 90, lamb = 90, onion = 30, scallion = 10, garlic = 3}, form = "dumpling", salt = 1.8, says = "dumplings"},
	potstickers = {how = "pan", food = {flour = 90, beef = 80, scallion = 25, garlic = 3}, form = "dumpling", oil = 10, salt = 1.8, brown = 0.4},
	steamed_buns = {how = "steam", food = {flour = 110, lamb = 70, onion = 30, black_pepper = 0.5}, form = "stuffed bun", salt = 1.8},
	plain_mantou = {how = "steam", food = {flour = 160}, form = "bun", salt = 1.0},
	steamed_fish = {how = "steam", food = {carp = 300, scallion = 15, garlic = 4}, oil = 10, salt = 2.2},
	egg_custard = {how = "steam", food = {egg_white = 70, egg_yolk = 36}, form = "custard", salt = 1.2},
	egg_drop_soup = {how = "pot", food = {egg_white = 45, scallion = 6}, wet = {broth = 450}, salt = 3.2},
	congee = {how = "pot", food = {rice = 120, chicken = 50, scallion = 6}, wet = {water = 320, broth = 60}, salt = 3.0},
	beef_noodle_soup = {how = "pot", food = {noodles = 200, beef = 90, scallion = 8, chili = 3, garlic = 3}, wet = {broth = 460}, salt = 4.4, says = "Noodle soup"},
	chow_mein = {how = "pan", brown = 0.2, food = {noodles = 220, chicken = 80, carrot = 40, onion = 40, scallion = 10}, oil = 14, salt = 2.6, says = "Fried noodles"},
	red_braised_beef = {how = "pot", food = {beef = 260, potato = 120, scallion = 8, garlic = 6, cinnamon = 1}, wet = {broth = 120, glaze = 10}, sugar = 10, salt = 3.2},
	smashed_cucumber = {cold = true, food = {cucumber = 260, garlic = 6, chili = 4, sesame = 4}, wet = {lemon_juice = 8}, sugar = 4, oil = 6, salt = 1.8, says = "Cucumber"},
	kung_pao = {how = "pan", food = {chicken = 200, walnut = 30, chili = 8, scallion = 20, garlic = 6}, wet = {water = 20, lemon_juice = 8}, sugar = 10, oil = 14, salt = 2.4, brown = 0.4},
	onigiri = {how = "pot", food = {rice = 220, carp = 30, sesame = 3}, salt = 1.6},
	omurice = {how = "pan", food = {rice = 220, chicken = 60, onion = 30, fried_egg = 110}, wet = {tomato_sauce = 50}, oil = 14, salt = 2.6},
	tempura = {how = "pan", food = {shrimp = 120, pumpkin = 60, aubergine = 50}, crust = {flour = 45, egg_yolk = 8}, oil = 24, salt = 1.8, brown = 0.35},
	katsu = {how = "pan", food = {chicken = 200}, crust = {flour = 12, egg_white = 15, bread = 30}, oil = 24, salt = 2.0, brown = 0.55, says = "Crispy chicken"},
	dal = {how = "pot", food = {onion = 40, garlic = 6, chili = 4}, swims = {lentils = 110}, wet = {water = 240, tomato = 30}, spice = {turmeric = 1.5, cumin = 2.5}, oil = 14, salt = 3.2, says = "Lentil"},
	biryani = {how = "pot", dry = true, food = {rice = 260, lamb = 120, onion = 50, yogurt = 30, cardamom = 0.8, cinnamon = 0.8, saffron = 0.1, mint = 4}, oil = 16, salt = 3.0},
	chana_masala = {how = "pan", food = {chickpeas = 220, onion = 70, garlic = 8, chili = 6, cumin = 3, coriander_seed = 3, turmeric = 1.5}, wet = {tomato = 120}, oil = 16, salt = 3.2},
	palak = {how = "pan", food = {spinach = 200, cheese = 90, garlic = 6, onion = 40, cumin = 2}, wet = {cream = 30}, oil = 12, salt = 1.6},
	samosa = {how = "pan", food = {flour = 80, potato = 90, peas = 25, cumin = 1.5, chili = 3}, form = "dumpling", oil = 20, salt = 1.8, brown = 0.5},
	paratha = {how = "pan", food = {flour = 110, potato = 70, dill = 4}, form = "filled pastry", oil = 12, salt = 1.6, brown = 0.4},
	plov = {how = "pan", food = {rice = 260, lamb = 110, carrot = 90, onion = 50, garlic = 10, cumin = 2}, oil = 26, salt = 3.4},
	manti = {how = "steam", food = {flour = 90, lamb = 90, onion = 60, black_pepper = 0.6}, form = "dumpling", salt = 2.0, wet = {yogurt = 40}},
	borscht = {how = "pot", food = {beef = 60, potato = 50, carrot = 30, onion = 20, dill = 2}, wet = {broth = 320, beetroot = 60, tomato = 20, lemon_juice = 5}, salt = 4.0, says = "beetroot|Beetroot|Beef|beef"},
	pelmeni = {how = "pot", food = {flour = 90, beef = 90, onion = 25}, form = "dumpling", salt = 1.8, wet = {cream = 30}},
	blini = {how = "pan", food = {fried_egg = 180}, mix = {flour = 60, egg_white = 30, cream = 60}, form = "pancake", oil = 8, salt = 1.0, brown = 0.4},
	goulash = {how = "pot", food = {beef = 180, onion = 90, pepper = 60, potato = 90, garlic = 5}, wet = {broth = 200, tomato_paste = 15}, salt = 4.0},
	schnitzel = {how = "pan", food = {beef = 190}, crust = {flour = 10, egg_white = 15, bread = 28}, oil = 26, salt = 2.0, brown = 0.5},
	onion_soup = {how = "pot", food = {onion = 120, bread = 40, cheese = 30}, wet = {broth = 300, onion = 40}, oil = 10, salt = 2.6},
	ratatouille = {how = "pan", food = {aubergine = 110, zucchini = 110, pepper = 80, onion = 50, garlic = 6, thyme = 1}, wet = {tomato = 120}, oil = 22, salt = 3.0},
	omelette = {how = "pan", food = {fried_egg = 160, cheese = 20}, form = "omelette", oil = 8, salt = 1.2, says = "Omelette"},
	crepe_honey = {how = "pan", food = {fried_egg = 140}, mix = {flour = 45, egg_white = 25, cream = 60}, form = "pancake", wet = {honey = 20}, oil = 6, salt = 0.4, brown = 0.4},
	tortilla = {how = "pan", food = {fried_egg = 160, potato = 180, onion = 50}, form = "omelette", oil = 24, salt = 2.6},
	paella = {how = "pan", food = {rice = 280, shrimp = 70, chicken = 70, pepper = 40, tomato = 30, peas = 20, garlic = 5, saffron = 0.1}, oil = 18, salt = 3.4},
	gazpacho = {cold = true, food = {cucumber = 30, pepper = 20}, wet = {tomato = 320, lemon_juice = 8, water = 40}, oil = 14, salt = 2.6},
	pasta_tomato = {how = "pan", food = {noodles = 240, garlic = 5, basil = 4, cheese = 20}, wet = {tomato_sauce = 110}, oil = 14, salt = 2.2},
	aglio_olio = {how = "pan", food = {noodles = 260, garlic = 9, chili = 4, parsley = 5}, oil = 24, salt = 2.2, says = "garlic"},
	bolognese = {how = "pan", food = {noodles = 220, beef = 90, onion = 30, carrot = 20, garlic = 4}, wet = {tomato_sauce = 90}, oil = 14, salt = 3.0},
	risotto = {how = "pot", dry = true, food = {rice = 280, mushroom = 70, cheese = 25, onion = 25}, oil = 16, salt = 2.2},
	gnocchi = {how = "pot", food = {potato = 200, flour = 50, egg_yolk = 12}, form = "ball", wet = {tomato_sauce = 70}, oil = 8, salt = 2.2},
	caprese = {cold = true, food = {tomato = 180, mozzarella = 110, basil = 5}, oil = 12, salt = 1.6, says = "Tomato salad"},
	moussaka = {how = "oven", food = {aubergine = 180, lamb = 110, onion = 40, tomato = 60, cinnamon = 0.6, cheese = 20}, wet = {cream = 30}, oil = 24, salt = 2.6, brown = 0.4},
	horiatiki = {cold = true, food = {tomato = 130, cucumber = 90, onion = 30, black_olives = 25, cheese = 45, pepper = 30}, oil = 16, salt = 0.4, says = "salad"},
	menemen = {how = "pan", food = {fried_egg = 120, tomato = 160, pepper = 60, onion = 30}, oil = 14, salt = 2.4},
	shakshuka = {how = "pan", food = {fried_egg = 110, pepper = 60, onion = 50, garlic = 6, cumin = 2, chili = 4}, wet = {tomato = 220}, oil = 16, salt = 2.8},
	mujaddara = {how = "pot", dry = true, food = {lentils = 130, rice = 110, onion = 70, cumin = 2}, oil = 18, salt = 2.4, brown = 0.2},
	tabbouleh = {cold = true, food = {parsley = 60, bulgur = 60, tomato = 90, onion = 15, mint = 10}, wet = {lemon_juice = 14}, oil = 16, salt = 1.6},
	maqluba = {how = "pot", dry = true, food = {rice = 260, aubergine = 90, chicken = 90, cardamom = 0.6, cinnamon = 0.6, walnut = 8}, oil = 18, salt = 3.2},
	tashreeb = {how = "pot", food = {bread = 90, lamb = 120, chickpeas = 40, onion = 30, dried_lime = 1.5}, wet = {broth = 260}, salt = 3.8},
	kubba_soup = {how = "pot", food = {bulgur = 70, beef = 70, onion = 20}, form = "ball", wet = {broth = 260, beetroot = 60, lemon_juice = 8}, salt = 3.4},
	bamia_like = {how = "pot", food = {lamb = 110, garlic = 9, zucchini = 120}, wet = {tomato = 150, broth = 120, lemon_juice = 6}, oil = 10, salt = 3.4},
	kabsa = {how = "pot", dry = true, food = {rice = 280, chicken = 130, carrot = 30, tomato = 30, cardamom = 0.8, cinnamon = 0.8, cumin = 1.5, black_pepper = 1, dried_lime = 1}, oil = 18, salt = 3.4},
	tagine = {how = "pot", food = {lamb = 170, carrot = 80, onion = 60, chickpeas = 40, cinnamon = 1, cumin = 2, saffron = 0.1}, wet = {broth = 90, honey = 12}, oil = 12, salt = 3.2},
	falafel_plate = {how = "pan", food = {chickpeas = 120, parsley = 10, garlic = 5, cumin = 2, coriander_seed = 2}, form = "ball", oil = 18, salt = 1.8, brown = 0.5, wet = {tahini = 20}},
	kuku = {how = "pan", food = {egg_white = 70, egg_yolk = 35, parsley = 40, dill = 15, walnut = 15}, form = "omelette", oil = 14, salt = 1.6},
	ghormeh = {how = "pot", food = {lamb = 130, parsley = 50, scallion = 15, chickpeas = 60, dried_lime = 2}, wet = {broth = 140}, oil = 12, salt = 3.4},
	tacos = {how = "pan", food = {flatbread = 90, beef = 120, onion = 20, tomato = 40, chili = 5, parsley = 4, cumin = 1.5}, wet = {lemon_juice = 5}, oil = 10, salt = 2.2, brown = 0.4},
	quesadilla = {how = "pan", food = {flatbread = 120, melting_cheese = 90, pepper = 20}, oil = 6, salt = 0.4, brown = 0.3},
	chili_con_carne = {how = "pot", food = {beef = 140, chickpeas = 90, onion = 50, chili = 8, cumin = 3, garlic = 5}, wet = {tomato = 160, broth = 60}, oil = 10, salt = 3.6},
	feijoada_like = {how = "pot", food = {beef = 90, sausage = 60, lentils = 140, onion = 30, garlic = 6}, wet = {broth = 120}, oil = 8, salt = 2.2},
	fish_and_chips = {how = "pan", food = {carp = 170, potato = 180}, crust = {flour = 35}, oil = 34, salt = 2.6, brown = 0.45},
	shepherds_pie = {how = "oven", food = {lamb = 130, potato = 180, carrot = 30, onion = 30, peas = 20}, oil = 14, salt = 2.6, brown = 0.35},
	mash_and_sausage = {how = "pan", food = {sausage = 140, potato = 180, onion = 40}, wet = {broth = 40, cream = 20}, oil = 10, salt = 1.4, brown = 0.3},
	meatballs = {how = "pan", food = {beef = 150, bread = 20, onion = 20, egg_white = 12}, form = "meatball", wet = {cream = 50, broth = 40}, oil = 10, salt = 2.2, brown = 0.4},
	pumpkin_soup = {how = "pot", food = {}, wet = {pumpkin = 240, water = 140, cream = 30}, oil = 5, salt = 2.4, says = "Pumpkin"},
	lamb_stew = {how = "pot", food = {lamb = 160, potato = 120, carrot = 60, onion = 40, parsley = 3}, wet = {broth = 240}, salt = 3.8},
	peanutless_stew = {how = "pot", food = {chicken = 130, pumpkin = 90, onion = 30, chili = 5, garlic = 5}, wet = {tomato = 100, tahini = 40, broth = 110}, oil = 8, salt = 3.2},
	shiro_like = {how = "pot", food = {onion = 30, garlic = 6, chili = 5}, wet = {water = 220, chickpeas = 60}, spice = {cumin = 2, coriander_seed = 2}, oil = 14, salt = 2.2},
	jollof = {how = "pot", dry = true, food = {rice = 280, chicken = 90, pepper = 40, onion = 30, chili = 6, thyme = 1}, wet = {tomato = 60}, oil = 20, salt = 3.2},
	rice_pudding = {how = "pot", food = {cinnamon = 0.5}, swims = {rice = 60}, wet = {cream = 120, water = 120}, sugar = 24, says = "Rice|rice|Cream"},
	baklava = {how = "oven", food = {flour = 60, walnut = 70}, form = "filled pastry", oil = 30, wet = {honey = 35}, brown = 0.4},
	honey_dough = {how = "pan", food = {flour = 110}, form = "piece of dough", oil = 18, wet = {honey = 35}, brown = 0.4},
	date_pancake = {how = "pan", food = {fried_egg = 150}, mix = {flour = 60, egg_white = 30, cream = 40, sugar = 15}, form = "pancake", oil = 8, brown = 0.4},
	lemonade = {glass = true, wet = {water = 110, lemon_juice = 12}, sugar = 12, says = "Lemon water"},
	ayran = {glass = true, wet = {water = 60, yogurt = 70}, salt = 0.6, says = "Yogurt drink"},
	pomegranate_juice = {glass = true, wet = {pomegranate = 220}, says = "Pomegranate juice"},
	honey_water = {glass = true, wet = {water = 110, honey = 15}, says = "Honey water"},
	golden_milk = {glass = true, warm = true, wet = {cream = 90, water = 30, honey = 8}, spice = {turmeric = 0.6, cinnamon = 0.3}},
}


var good := 0
var bad_ := 0


func _ready() -> void:
	_all_of_them()
	print("%d checks fine, %d wrong" % [good, bad_])
	get_tree().quit(1 if bad_ else 0)


func check(what: String, is_so: bool, got: Variant = "") -> void:
	good += int(is_so)
	bad_ += int(not is_so)
	if not is_so:
		print("  WRONG  ", what, "   ", got)


## the same as it stands on a plate or in a bowl
static func served(r: Dictionary) -> Dictionary:
	var how: String = r.get("how", "")
	var bites := []
	var hot: float = 20.0 if r.get("cold", false) or r.get("glass", false) else 66.0
	var b := Brew.new({}, 20.0 if r.get("cold", false) or r.get("glass", false) and not r.get("warm", false) else 66.0)
	for k: String in r.get("wet", {}):                       # of a tomato that fell apart the liquids hold its taste, its pulp and its water
		var ml := float(r.wet[k])
		b.add({k: ml} if Larder.line(k).flows else {k: ml * Liquids.JUICE / 1000.0, "water": ml * 0.6, "mush": ml * 0.14}, b.heat)
	var all := 0.0
	for k: String in r.get("food", {}):
		all += float(r.food[k])
	var mixed: Dictionary = r.get("mix", r.food if r.has("form") and how and r.form != "omelette" and not r.has("mix") else {})
	var tastes := {}
	if r.has("salt"):
		tastes.salt = float(r.salt)
	for k: String in r.get("spice", {}):
		Flavour.add(tastes, Flavour.of(k, r.spice[k]))
	if r.has("sugar"):
		Flavour.add(tastes, Flavour.of("sugar", r.sugar))
	if all <= 0.0 or r.get("glass", false):
		for k: String in tastes:
			b.add({"~" + k: tastes[k]}, b.heat)
	for k: String in (r.food if mixed.is_empty() or r.has("mix") else {clump = all}) if r.has("food") else {}:
		var g := float(r.food[k]) if r.food.has(k) else all
		var m := Morsel.new()
		m.done = 0.0 if r.get("cold", false) and bool(Larder.line(k).fresh) else 1.0
		m.how = how
		m.brown = float(r.get("brown", 0.0))
		m.gave = float(Larder.line(k).gives) * 0.6 if how == "pot" and not r.get("dry", false) else 0.0
		m.mix = mixed.duplicate()
		m.set_heat(hot, 0.0)
		for t: String in tastes:
			m.tastes[t] = float(tastes[t]) * g / all
		if r.has("oil"):
			m.soaked = {oil = float(r.oil) * g / all}
		if r.has("crust") and k in [(r.food as Dictionary).keys()[0], "shrimp", "pumpkin", "aubergine"]:
			m.crust = r.crust.duplicate()
			m.crust_set = 1.0
			r = r.duplicate()
			r.erase("crust")
		var pieces := 1 if r.has("form") or r.has("whole") else maxi(1, ceili(g / 25.0))
		for i in pieces:
			var one := m.bite(k, g / pieces, 0.02, 0.0)
			for of_: String in ["tastes", "soaked", "crust"]:
				one[of_] = one[of_].duplicate()
				for t: String in one[of_]:
					one[of_][t] = float(one[of_][t]) / pieces
			if r.has("form"):
				one.form = r.form
			bites.append(one)
	for k: String in r.get("swims", {}):
		b.add({"%" + k: float(r.swims[k]), "%" + k + ".w": float(r.swims[k]) * 1.4, "%" + k + ".d": float(r.swims[k])}, b.heat)
	if all > 0.0 and not b.empty() and r.get("salt", 0.0) > 0.0 and how == "pot" and b.amount() > 100.0:      # the soup has its share of the salt
		var share := b.amount() / (b.amount() + all)
		for o: Dictionary in bites:
			for t: String in o.tastes:
				o.tastes[t] *= 1.0 - share
		for t: String in tastes:
			b.add({"~" + t: float(tastes[t]) * share}, b.heat)
	if b.heat > 50.0 and not b.empty():
		b.turn("", Brew.COOKED, b.amount())
	var said := {bites = bites, how = how if how else "none"}
	if not b.empty():
		said.brew = b
	OneDish._name(said, "", r.get("glass", false))
	return Dish.sum(said)


func _all_of_them() -> void:
	var list := "list" in OS.get_cmdline_user_args()
	var wrong := 0
	for id: String in ALL:
		var r: Dictionary = ALL[id]
		var d := served(r)
		var name_ := Spoken.of(d)
		var bad: String = d.bad if d.bad else Judge.fault(d)
		if list:
			var t := ""
			for k: String in d.taste:
				if d.taste[k] > 0.25:
					t += "%s %.1f  " % [k, d.taste[k]]
			print("%-20s %-52s %-8s %-8s %-7s mud %.2f  %s" % [id, name_, d.what, bad, "%d g" % d.grams, d.muddy, t])
		check("%s is good food: %s" % [id.replace("_", " "), name_], bad == "" and name_ != "", [bad, d.what, d.how, d.taste])
		if r.has("says"):
			check("  and one hears what it is", Array(r.says.split("|")).any(func(w: String) -> bool: return w in name_), name_)
		wrong += int(bad != "")
	check("all of them together", wrong == 0, "%d of %d" % [wrong, ALL.size()])
