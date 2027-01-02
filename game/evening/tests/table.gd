extends "res://tests/taste.gd"
## What a cook who knows how to cook gets for it: a simple dish made well earns everything, however simple it is,
## and one made badly doesn't. Out of the kitchen's own numbers, so change one and see who loses the coins.
##   godot --headless --fixed-fps 60 res://evening/tests/table.tscn

## soups in 3 litres of water, salted: {kind: [grams, mm thick, put in after so many seconds]}
const POTS := {
	onion = {onion = [760, 8, 0]}, onion_beef = {onion = [570, 8, 0], beef = [400, 20, 0]}, onion_bread = {onion = [760, 8, 0], bread = [200, 20, 60]},
	carrot = {carrot = [750, 12, 0]}, mushroom = {mushroom = [440, 10, 0], onion = [190, 8, 0]}, potato = {potato = [810, 20, 0], onion = [190, 8, 0]},
	stew = {beef = [900, 25, 0], carrot = [500, 15, 0], onion = [380, 10, 0], potato = [540, 20, 0]}, stew_plain = {beef = [900, 25, 0], carrot = [250, 15, 0], onion = [190, 10, 0]},
	tomato = {tomato = [870, 15, 0], onion = [190, 8, 0], garlic = [20, 5, 0]}, pumpkin = {pumpkin = [900, 20, 0], onion = [190, 8, 0]}, beet = {beetroot = [500, 12, 0], potato = [270, 15, 0], beef = [300, 20, 0]},
	chicken = {chicken = [740, 25, 0], carrot = [250, 12, 0], onion = [190, 8, 0]}, chicken_only = {chicken = [740, 25, 0]}, lamb = {lamb = [750, 25, 0], onion = [380, 10, 0], tomato = [290, 15, 0]},
	fish = {carp = [800, 25, 0], onion = [190, 8, 0], tomato = [290, 15, 0]}, fish_only = {carp = [800, 25, 0]}, shrimp = {shrimp = [170, 15, 0], garlic = [20, 5, 0], tomato = [290, 15, 0]}, shrimp_only = {shrimp = [340, 15, 0]},
	spinach = {spinach = [480, 3, 0], potato = [270, 15, 0]}, spinach_only = {spinach = [480, 3, 0]}, egg = {soft_egg = [162, 20, 0], spinach = [240, 3, 0]},
	leblebi = {chickpeas = [700, 12, 0], onion = [190, 8, 0]},
	zucchini = {zucchini = [500, 15, 0]}, aubergine = {aubergine = [440, 15, 0], tomato = [290, 15, 0]}, pepper = {pepper = [340, 8, 0], tomato = [290, 15, 0]}, sujuk = {sujuk = [210, 10, 0], potato = [540, 20, 0]},
}
## and everything else: [what, how, cool, {kind: [grams, done, brown]}, strewn and poured {kind: grams}]
const DISHES := {
	egg_1 = ["fried", "pan", false, {soft_egg = [54, 1.0, 0.3]}, {salt = 0.4}], egg_2 = ["fried", "pan", false, {soft_egg = [108, 1.0, 0.3]}, {salt = 0.8}],
	egg_sujuk = ["fried", "pan", false, {soft_egg = [108, 1.0, 0.3], sujuk = [60, 1.0, 0.5]}, {salt = 0.3}], egg_tomato = ["fried", "pan", false, {soft_egg = [108, 1.0, 0.2], tomato = [290, 1.3, 0.2], onion = [95, 1.6, 0.4]}, {salt = 4.0, oil = 10.0}],
	steak = ["fried", "pan", false, {beef = [220, 1.0, 0.6]}, {salt = 2.0}], steak_pepper = ["fried", "pan", false, {beef = [220, 1.0, 0.6]}, {salt = 2.0, black_pepper = 0.6}], steak_long = ["fried", "pan", false, {beef = [220, 1.4, 0.7]}, {salt = 2.0}],
	onions = ["fried", "pan", false, {onion = [380, 1.0, 0.4]}, {salt = 3.0, oil = 10.0}], onions_slow = ["fried", "pan", false, {onion = [380, 1.7, 0.6]}, {salt = 3.0, oil = 10.0}],
	potatoes = ["fried", "pan", false, {potato = [270, 1.0, 0.5]}, {salt = 2.4, oil = 15.0}], potatoes_long = ["fried", "pan", false, {potato = [270, 1.6, 0.6]}, {salt = 2.4, oil = 15.0}],
	mushrooms = ["fried", "pan", false, {mushroom = [220, 1.1, 0.5]}, {salt = 2.0, oil = 10.0}], mushrooms_long = ["fried", "pan", false, {mushroom = [220, 1.6, 0.6]}, {salt = 2.0, oil = 10.0}], mushroom_1 = ["fried", "pan", false, {mushroom = [110, 1.1, 0.5]}, {salt = 1.0, oil = 5.0}], chanterelles = ["fried", "pan", false, {chanterelle = [100, 1.1, 0.4]}, {salt = 0.9, oil = 5.0}],
	aubergine = ["fried", "pan", false, {aubergine = [220, 1.2, 0.5]}, {salt = 2.0, oil = 30.0}], aubergine_long = ["fried", "pan", false, {aubergine = [220, 1.6, 0.6]}, {salt = 2.0, oil = 30.0}], tomato_long = ["fried", "pan", false, {tomato = [290, 1.6, 0.4]}, {salt = 2.6, oil = 10.0}], peppers = ["fried", "pan", false, {pepper = [170, 1.6, 0.6]}, {salt = 1.5, oil = 8.0}],
	zucchini = ["fried", "pan", false, {zucchini = [200, 1.2, 0.5]}, {salt = 1.8, oil = 10.0}], spinach = ["fried", "pan", false, {spinach = [240, 1.2, 0.1]}, {salt = 2.0, oil = 8.0}], garlic_shrimp = ["fried", "pan", false, {shrimp = [102, 1.1, 0.4], garlic = [15, 1.2, 0.4]}, {salt = 0.6, oil = 8.0}],
	shrimp_3 = ["masgouf", "coals", false, {shrimp = [51, 1.1, 0.4]}, {salt = 0.4}], shrimp_5 = ["masgouf", "coals", false, {shrimp = [85, 1.1, 0.4]}, {salt = 0.6}], fish_small = ["fried", "pan", false, {carp = [70, 1.1, 0.5]}, {salt = 0.6, oil = 3.0}], 
	falafel_2 = ["fried", "pan", false, {falafel = [50, 1.0, 0.6]}, {salt = 0.5, oil = 3.0}], falafel_3 = ["fried", "pan", false, {falafel = [75, 1.0, 0.6]}, {salt = 0.7, oil = 4.0}], falafel_4 = ["fried", "pan", false, {falafel = [100, 1.0, 0.6]}, {salt = 0.9, oil = 5.0}],
	wing = ["kebab", "coals", false, {chicken = [70, 1.1, 0.6]}, {salt = 0.6}], chicken_leg = ["roast", "spit", false, {chicken = [300, 1.2, 0.6]}, {salt = 2.7}], 
	tikka = ["kebab", "coals", false, {lamb = [150, 1.1, 0.6], tail_fat = [30, 1.2, 0.6]}, {salt = 1.6}], ribs = ["kebab", "coals", false, {lamb_ribs = [300, 1.1, 0.7]}, {salt = 2.8}], veg_skewer = ["kebab", "coals", false, {tomato = [145, 1.6, 0.5], onion = [95, 1.6, 0.6], pepper = [85, 1.5, 0.6]}, {salt = 2.8}],
	patty = ["fried", "pan", false, {patty = [100, 1.1, 0.7]}, {salt = 0.9}], burger = ["fried", "pan", false, {patty = [100, 1.1, 0.7], bread = [100, 1.0, 0.2], melting_cheese = [30, 1.0, 0.0], onion = [20, 1.4, 0.5], tomato = [30, 0.0, 0.0]}, {salt = 0.7}],
	burger_all = ["fried", "pan", false, {patty = [100, 1.1, 0.7], bread = [100, 1.0, 0.2], melting_cheese = [30, 1.0, 0.0], onion = [20, 1.4, 0.5], tomato = [30, 0.0, 0.0], pickles = [25, 0.0, 0.0]}, {salt = 0.7, tomato_sauce = 15.0}],
	hummus = ["cold", "none", true, {chickpeas = [200, 1.0, 0.0]}, {tahini = 40.0, lemon_juice = 15.0, salt = 2.0, garlic = 4.0, oil = 10.0}], salad = ["cold", "none", true, {tomato = [145, 0.0, 0.0], cucumber = [120, 0.0, 0.0], onion = [40, 0.0, 0.0], parsley = [15, 0.0, 0.0]}, {salt = 2.4, lemon_juice = 12.0, oil = 12.0}], salad_plain = ["cold", "none", true, {tomato = [145, 0.0, 0.0], cucumber = [120, 0.0, 0.0]}, {salt = 2.0}],
	tomato_cold = ["cold", "none", true, {tomato = [290, 0.0, 0.0]}, {salt = 2.2}], cucumber_cold = ["cold", "none", true, {cucumber = [240, 0.0, 0.0]}, {salt = 2.0}], carrot_cold = ["cold", "none", true, {carrot = [250, 0.0, 0.0]}, {}], pomegranate = ["cold", "none", true, {pomegranate = [200, 0.0, 0.0]}, {}], cheese = ["cold", "none", true, {cheese = [80, 0.0, 0.0], tomato = [145, 0.0, 0.0]}, {}], 
	boiled_egg = ["cold", "pot", true, {boiled_egg = [93, 1.0, 0.0]}, {salt = 0.7}], boiled_egg_hot = ["soup", "pot", false, {boiled_egg = [93, 1.0, 0.0]}, {salt = 0.7}],
	rice = ["rice", "pot", false, {rice = [300, 1.0, 0.0]}, {salt = 2.8, dihn = 10.0}], rice_plain = ["rice", "pot", false, {rice = [300, 1.0, 0.0]}, {salt = 2.4}], noodles = ["noodles", "pot", false, {noodles = [250, 1.0, 0.0]}, {salt = 2.2, oil = 8.0}], noodles_tomato = ["noodles", "pot", false, {noodles = [250, 1.0, 0.0]}, {salt = 2.2, oil = 8.0, tomato_sauce = 100.0}],
	kebab_wrap = ["kebab", "coals", false, {lamb = [150, 1.1, 0.6], flatbread = [120, 1.0, 0.3], onion_sumac = [30, 0.0, 0.0], tomato = [40, 1.4, 0.4], parsley = [6, 0.0, 0.0]}, {salt = 1.4}], falafel_wrap = ["fried", "pan", false, {falafel = [75, 1.0, 0.6], flatbread = [100, 1.0, 0.3], tomato = [30, 0.0, 0.0], pickles = [25, 0.0, 0.0], cucumber = [30, 0.0, 0.0]}, {tahini = 15.0, salt = 0.8, amba = 8.0}],
	mutabbal = ["cold", "none", true, {aubergine_flesh = [300, 1.2, 0.0]}, {tahini = 40.0, lemon_juice = 18.0, salt = 2.6, garlic = 4.0, oil = 10.0}], tabbouleh = ["cold", "none", true, {parsley = [60, 0.0, 0.0], tomato = [110, 0.0, 0.0], bulgur = [60, 1.0, 0.0], onion = [25, 0.0, 0.0], mint = [5, 0.0, 0.0]}, {lemon_juice = 18.0, oil = 15.0, salt = 2.0}],
	fattoush = ["cold", "none", true, {tomato = [120, 0.0, 0.0], cucumber = [100, 0.0, 0.0], flatbread = [40, 1.0, 0.4], parsley = [10, 0.0, 0.0]}, {sumac = 1.5, lemon_juice = 8.0, oil = 12.0, salt = 1.5}], jajik = ["cold", "none", true, {cucumber = [120, 0.0, 0.0], mint = [3, 0.0, 0.0]}, {yogurt = 150.0, garlic = 3.0, salt = 1.8}],
	shawarma_wrap = ["shawarma", "coals", false, {flatbread = [95, 1.0, 0.3], marinated_beef = [110, 1.1, 0.7], tail_fat = [10, 1.1, 0.7], pickles = [16, 0.0, 0.0], tomato = [30, 0.0, 0.0]}, {tahini = 12.0, amba = 6.0}], pizza = ["pizza", "oven", false, {dough = [190, 1.1, 0.43], mozzarella = [45, 0.9, 0.3], mushroom = [20, 0.9, 0.3], black_olives = [6, 0.9, 0.3]}, {tomato_sauce = 35.0, salt = 1.8}],
	biryani = ["rice", "pot", false, {rice = [250, 1.0, 0.0], chicken = [120, 1.2, 0.5], onion = [40, 1.7, 0.6], peas = [20, 1.0, 0.0]}, {dihn = 15.0, salt = 3.4, cardamom = 0.2, turmeric = 0.4, black_pepper = 0.4}], stew_rice = ["rice", "pot", false, {rice = [250, 1.0, 0.0], beef = [120, 1.4, 0.2], tomato = [90, 1.6, 0.0], onion = [40, 1.7, 0.1]}, {salt = 3.6, tomato_paste = 12.0, oil = 8.0}],
	honey_bread = ["bread", "tannour", false, {flatbread = [100, 1.0, 0.3], walnut = [20, 0.0, 0.0]}, {honey = 10.0}], cheese_bread = ["bread", "tannour", false, {flatbread = [100, 1.0, 0.3], melting_cheese = [40, 1.0, 0.0]}, {}],
	carp = ["masgouf", "fireside", false, {carp = [600, 1.1, 0.5]}, {salt = 4.5, lemon_juice = 15.0}], carp_sauce = ["masgouf", "fireside", false, {carp = [600, 1.1, 0.5]}, {salt = 3.0, masgouf_sauce = 80.0}], 
}

## made badly: the same, and what they say about it
const BAD := {
	egg_forgotten = ["dry", "fried", "pan", {soft_egg = [54, 1.7, 0.5]}, {salt = 0.4}], egg_running = ["raw", "fried", "pan", {soft_egg = [54, 0.4, 0.0]}, {salt = 0.4}], egg_black = ["burnt", "fried", "pan", {soft_egg = [54, 1.9, 1.0, 0.8]}, {salt = 0.4}],
	steak_dry = ["dry", "fried", "pan", {beef = [220, 1.7, 0.8]}, {salt = 2.0}], steak_raw = ["raw", "fried", "pan", {beef = [220, 0.3, 0.1]}, {salt = 2.0}], steak_plain = ["bland", "fried", "pan", {beef = [220, 1.0, 0.6]}, {}], steak_salt = ["salty", "fried", "pan", {beef = [220, 1.0, 0.6]}, {salt = 5.0}],
	leg_dry = ["dry", "roast", "spit", {chicken = [300, 1.6, 0.7]}, {salt = 2.7}], leg_raw = ["raw", "roast", "spit", {chicken = [300, 0.4, 0.3]}, {salt = 2.7}], fish_dry = ["dry", "masgouf", "fireside", {carp = [600, 1.6, 0.6]}, {salt = 4.5}],
	tikka_dry = ["dry", "kebab", "coals", {lamb = [150, 1.7, 0.8], tail_fat = [30, 1.8, 0.8]}, {salt = 1.6}], tikka_black = ["burnt", "kebab", "coals", {lamb = [150, 1.6, 1.0, 0.7]}, {salt = 1.6}],
	noodles_forgotten = ["mush", "noodles", "pot", {noodles = [250, 1.7, 0.0]}, {salt = 2.2, oil = 8.0}], onion_black = ["burnt", "fried", "pan", {onion = [380, 1.9, 1.0, 0.7]}, {salt = 3.0, oil = 10.0}], potatoes_hard = ["hard", "fried", "pan", {potato = [270, 0.4, 0.3]}, {salt = 2.4, oil = 15.0}],
	one_slice = ["little", "cold", "none", {carrot = [15, 0.0, 0.0]}, {}],
}


func tests() -> Array[Callable]:
	return [_soups_good, _soups_bad, _dishes_good, _dishes_bad, _cold, _one_egg, _onion_soup]


static func why(d: Dictionary) -> String:
	return Judge.judge(d, {want = {}}).why


## this soup after so many seconds on a good fire
static func after(secs: int, what: Dictionary, salt := 0.009) -> Dictionary:
	var parts := {water = 3000.0}
	var bites := []
	var all := 3000.0
	for k: String in what:
		var x: Array = what[k]
		var m := Morsel.new()
		for t in maxi(0, secs - x[2]):
			m.done = Larder.cook(k, m.done, x[1] / 1000.0, 1.0, 1.0)
		m.gave = float(Larder.line(k).gives) * minf(m.done, 1.0)
		m.how = "pot"
		m.set_heat(80.0, 0.0)
		bites.append(m.bite(k, x[0], x[1] / 1000.0, 0.0))
		parts[k] = float(x[0]) * Liquids.JUICE / 1000.0 * minf(m.done, 1.0)
		all += x[0]
	parts["~salt"] = all * salt
	return eat({parts = parts, bites = bites})


static func made(what: String, how: String, cool: bool, foods: Dictionary, more: Dictionary, heat := 70.0) -> Dictionary:
	var bites := []
	for k: String in foods:
		var x: Array = foods[k]
		var m := Morsel.new()
		m.done = x[1]
		m.brown = x[2]
		m.black = x[3] if x.size() > 3 else 0.0
		m.how = how if x[1] > 0.0 else ""
		m.set_heat(15.0 if cool else heat, 0.0)
		if bites.is_empty():
			for s: String in more:
				if Larder.line(s).flows:
					m.soaked[s] = more[s]
				else:
					Flavour.add(m.tastes, Flavour.of(s, more[s]))
		bites.append(m.bite(k, x[0], 0.03, 0.0))
	return Dish.sum({what = what, how = how, cool = cool, bites = bites})


func _soups_good() -> void:
	for n: String in POTS:
		var from := 0
		var row := []
		for secs: int in [40, 60, 80, 100, 120, 150, 180, 240, 300, 360, 480, 600]:
			var w := why(after(secs, POTS[n]))
			from = secs if w == "" and from == 0 else from
			row.append("%d %s" % [secs, w if w else "good"])
			if from == 0 and w not in ["hard", "raw"] or from > 0 and w != "":
				from = -1
		check("soup %s: good once it is done, and it stays good" % n, from > 0 and from <= 180, ", ".join(row) if from <= 0 else "after %d s" % from)


func _soups_bad() -> void:
	var one: Dictionary = POTS.onion_beef
	check("raw beef in the soup", why(after(15, one)) == "raw", why(after(15, one)))
	check("no salt", why(after(150, one, 0.0)) == "bland", why(after(150, one, 0.0)))
	check("too much salt", why(after(150, one, 0.03)) in ["salty", "salt"], why(after(150, one, 0.03)))
	check("warm water", why(after(150, {onion = [20, 8, 0]})) in ["water", "bland"], why(after(150, {onion = [20, 8, 0]})))
	var late := {dumpling = [280, 20, 0]}
	check("dumplings are good after a minute", why(after(60, late)) == "", why(after(60, late)))
	check("and mush after five", why(after(300, late)) == "mush", why(after(300, late)))


func _dishes_good() -> void:
	for n: String in DISHES:
		var p: Array = DISHES[n]
		var d := made(p[0], p[1], p[2], p[3], p[4])
		var v := Judge.judge(d, {want = {}})
		check("%s: everything" % n, v.why == "" and v.coins == Worth.price(p[0]) + Worth.work(d), "%s %d coins, %d g, %s" % [v.why, v.coins, d.grams, told(d)])


func _dishes_bad() -> void:
	for n: String in BAD:
		var p: Array = BAD[n]
		var v := Judge.judge(made(p[1], p[2], p[1] == "cold", p[3], p[4]), {want = {}})
		check("%s: not everything" % n, v.why == p[0] and v.coins < Worth.price(p[1]), "%s, %d of %d coins" % [v.why, v.coins, Worth.price(p[1])])


func _cold() -> void:
	var p: Array = DISHES.steak
	check("a good steak gone cold", why(made(p[0], p[1], false, p[3], p[4], 25.0)) == "cold")


## and in the kitchen itself: one egg, opened into the hot pan and left there. A cook has time to take it out
func _one_egg() -> void:
	var fry: Frying = k.get_node("Frying")
	var pan := InPan.pan(k)
	var i: Skillet = fry.irons[pan.id]
	i.heat = 0.62
	k.get_node("Liquids").fill(pan, {oil = 6.0}, 20.0)
	var id := k.new_id()
	fry._open_now(-1, pan.id, id, pan.global_position + Vector3(0, 0.09, 0), 0.0, false, k.me())
	await wait(1.0)
	Flavour.add(Morsels.at(k).of(k.thing(id)).tastes, {salt = 0.4})
	var at := {}
	var row := []
	for secs in range(2, 90):
		for n in 20:
			fry._run_eggs(pan, i, i.t.speed, 0.05)
			i.heat = 0.62
			i.cook(0.05, fry.sears, k, fry._show)
		await wait(0.02)
		var e := k.thing(id)
		if e == null:
			break
		var d := Dish.of(k, e)
		var w := why(d)
		if row.is_empty() or row[-1][1] != w:
			row.append([secs, w])
		if w == "":
			at[secs] = true
	check("one fried egg earns everything, from a quarter of a minute on", at.size() > 0 and at.keys()[0] <= 20, row)
	check("and there is time to take it out", at.size() >= 15, "%d s" % at.size())
	check("forgotten it is no good any more", row[-1][1] != "", row[-1])


## onions that cook slowly for four minutes in the pot on the counter
func _onion_soup() -> void:
	var l: Liquids = k.get_node("Liquids")
	var all := Morsels.at(k)
	var v := pot()
	l.stew.steams = false
	l.brews[v.id] = Brew.new({water = 2500.0, "~salt" = 28.0}, 97.0)
	var pieces: Array[Food] = []
	for o in InPan.whole(k, "onion").slice(0, 4):
		pieces.append_array(InPan.cut(k, o, 0.012, 1))
	for o: Food in pieces:
		await put_in_fast(o, v)
	await wait(3.0)
	var row := []
	var good_for := 0
	for n in 24:
		await wait(10.0)
		l.brews[v.id].heat = 97.0
		var w := why(Dish.of(k, v))
		if row.is_empty() or row[-1][1] != w:
			row.append([(n + 1) * 10, w])
		good_for += 10 * int(w == "")
	print("       %s" % told(Dish.of(k, v)), "  ", Dish.of(k, v).kinds)
	check("slowly cooked onion soup earns everything", row[-1][1] == "" and good_for >= 150, row)
	l.stew.steams = true


func put_in_fast(it: Item, v: Item) -> void:
	it.set_boss(k.me())
	it.global_position = v.global_position + Vector3(randf_range(-0.05, 0.05), 0.20, randf_range(-0.05, 0.05))
	it.linear_velocity = Vector3.ZERO
	it.sleeping = false
	await wait(0.12)
