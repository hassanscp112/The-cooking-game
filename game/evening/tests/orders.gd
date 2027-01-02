extends "res://evening/tests/cart.gd"
## Somebody orders one meal and no other (orders.gd): what can be ordered, whether it is recognised, how it is paid, what the slip says.
##   godot --headless --fixed-fps 60 res://evening/tests/orders.tscn -- [_known_foods _visit ...]

const Table := preload("res://evening/tests/table.gd")
const Rules := preload("res://evening/tests/rules.gd")
const GRAMS := {meat_rub = 3.0, bbq_sauce = 20.0, beef = 110.0, venison = 110.0, camel = 110.0, dough = 190.0, bread = 100.0, flatbread = 100.0, noodles = 250.0, rice = 250.0, tomato_sauce = 35.0, tahini = 30.0, lemon_juice = 12.0, yogurt = 120.0, cream = 30.0, basil = 0.8, mint = 3.0, parsley = 8.0, scallion = 4.0, garlic = 6.0,
	black_olives = 8.0, green_olives = 8.0, corn = 10.0, mozzarella = 40.0, melting_cheese = 30.0, pickles = 15.0, vine_leaf = 40.0, honeycomb = 30.0, vanilla = 4.0, cloudberry = 40.0}
const FOR_IT := {cheese = "mozzarella", flat = "flatbread", shaved = "marinated_chicken", red_shaved = "marinated_beef", white_shaved = "marinated_chicken", egg = "soft_egg", lemon = "lemon_juice"}


func tests() -> Array[Callable]:
	super()
	return [_known_foods, _recognised, _out_of_the_table, _who_asks, _how_often, _unlocked, _copied, _pictures_of_them, _visit, _nearly_visit, _late_friend]


## this meal as a good cook makes it, in numbers. `more`: grams of other things in it, `but`: left out
func cooked(o: Dictionary, more := {}, but := "", salt := 0.008) -> Dictionary:
	var what: String = o.what[0]
	if what == "tea":
		var b := Brew.new({water = 30.0, tea = 60.0} if "tea" in o.of and but != "tea" else {water = 90.0}, 75.0)
		for k: String in o.of:
			if k != but and k != "tea":
				if k == "mint":
					b.add({mint = 2.0}, 75.0)
				else:
					b.add({"~sweet": 2.5} if k == "sugar" else {"~fragrant": 1.0, "~cardamom": 0.3} if k == "cardamom" else {"~sour": 1.2, "~fragrant": 0.6, "~dried_lime": 0.3}, 75.0)
		return Dish.sum({what = "tea", how = "coals", brew = b})
	var all := {}
	var patties := 0
	for k: String in {pizza = ["dough", "tomato_sauce"], burger = ["bread"]}.get(what, []) + o.of:
		if k == but and not (k == "patty" and o.of.count("patty") > 1 and patties == 0):
			continue
		patties += int(k == "patty")
		var f: String = FOR_IT.get(k, k)
		all[f] = float(all.get(f, 0.0)) + float(GRAMS.get(f, 80.0))
		if k == "tomato_sauce":
			all[f] = 35.0
	all.merge(more)
	var bites := []
	var grams := 0.0
	for f: String in all:
		if Larder.line(f).flows or f == "meat_rub":
			continue
		grams += all[f]
		var m := Morsel.new()
		m.done = 0.0 if what == "cold" or Larder.line(f).secs == 0.0 else 1.1
		m.brown = 0.0 if what in ["cold", "soup", "rice", "noodles", "dolma"] else 0.4
		m.how = "" if what == "cold" else {pizza = "oven", burger = "pan", fried = "pan", kebab = "coals", shawarma = "coals", roast = "spit", masgouf = "fireside", grilled = "grill", ribs = "grill", steak = "grill", barbecue = "grill"}.get(what, "pot")
		m.set_heat(15.0 if what == "cold" else 68.0, 0.0)
		m.mix = {patty = {beef = 85.0, tail_fat = 10.0, onion = 5.0}, falafel = {chickpeas = 20.0, onion = 3.0, parsley = 1.0}}.get(f, {})
		bites.append(m.bite(f, all[f], 0.02, 0.0))
	for f: String in all:
		if Larder.line(f).flows and bites:
			bites[0].soaked = bites[0].soaked.merged({f: all[f]})
	if bites and all.has("meat_rub"):
		bites[0].rubbed = {meat_rub = all.meat_rub}
	if bites:
		bites[0].tastes = {salt = grams * salt - (0.9 * 0.01 * all.get("bread", 0.0))}
	var said := {what = what, how = bites[0].how if bites else "", cool = what == "cold", bites = bites}
	if said.how == "grill":                                  # nobody says what that is, cooking/steaks.gd has to find out
		said.erase("what")
	if what == "burger":
		said.patties = patties
	if what == "soup":                                       # the same foods have given their juice to it, and somebody has cooked a chicken in it before
		said.brew = Brew.new({water = 500.0, broth = 200.0, chicken = 20.0}, 70.0)
		said.brew.melted["~salt"] = 5.0
	return Dish.sum(said)


func _known_foods() -> void:
	var names := []
	var strange := []
	var bare := []
	for id: String in Orders.meals():
		var o := Orders.order(id)
		if o.name in names or o.name.length() > 26 or o.of.is_empty() or o.of.size() > 4:
			names.append("WRONG " + o.name)
		names.append(o.name)
		for k: String in o.of + Orders.OWN.values().reduce(func(a: Array, w: Array) -> Array: return a + w[1] + w[2], []):
			if not Larder.has(k) and not Orders.GROUPS.has(k):
				strange.append([id, k])
			if not Sketch.FOODS.has(Larder.SAME.get(Orders.picture_of(k), Orders.picture_of(k))):
				bare.append([id, k])
		for what: String in o.what:
			if what not in Worth.PRICE and not Worth.dishes().has(what) and what != "wrap":
				strange.append([id, what])
	check("%d meals, each with its own short name and one to four foods" % Orders.meals().size(), not names.any(func(n: String) -> bool: return n.begins_with("WRONG")), names.filter(func(n: String) -> bool: return n.begins_with("WRONG")))
	check("the larder knows every food, and the game every way to cook", strange.is_empty(), strange)
	check("each food has its own picture", bare.is_empty(), bare)
	for g: String in Orders.GROUPS:
		for k: String in Orders.GROUPS[g]:
			if not Larder.has(k) and k not in ["egg"]:
				strange.append([g, k])
	for k: String in Orders.ALWAYS + Orders.WITH.values().reduce(func(a: Array, w: Array) -> Array: return a + w, []):
		if not Larder.has(k):
			strange.append(k)
	check("so are those that may be in it", strange.is_empty(), strange)
	var not_ours := []
	for id: String in Orders.meals():
		for bad: String in ["pork", "ham", "bacon", "pepperoni", "salami", "wine", "beer", "rum"]:
			if bad in Orders.meals()[id][0].to_lower().split(" ") or bad in Orders.meals()[id][2]:
				not_ours.append(id)
	check("nothing in it that isn't in this game", not_ours.is_empty(), not_ours)


func _recognised() -> void:
	var wrong := []
	var tongue := []
	for id: String in Orders.meals():
		var o := Orders.order(id)
		var d := cooked(o)
		var c := Orders.compare(d, o)
		if Orders.off(c) != 0:
			wrong.append([id, c, d.seen])
		var v := Judge.judge(d, {want = {order = o}}, "other")
		if not v.asked or not v.get("exact", false) and v.good:
			tongue.append([id, v.why, v.line])
	check("whoever cooks what was ordered has cooked what was ordered", wrong.is_empty(), wrong)
	check("and is told so", tongue.is_empty(), tongue)
	wrong.clear()
	for id: String in Orders.meals():
		var o := Orders.order(id)
		for k: String in o.of:
			if o.of.size() == 1 or k in ["tea", "noodles", "rice"] or o.what[0] == "burger" and k == "bread" or o.what[0] == "rice" and k == "rice" or id in ["hummus", "mutabbal"] and k == o.of[0] or id == "jajik" and k == "cucumber" or o.of.all(func(q: String) -> bool: return q == k or q in ["bbq_sauce", "meat_rub"]) or o.what[0] == "barbecue" and o.of.size() == 2 or o.what[0] == "steak" and k == o.of[0]:      # then nothing is left that one could eat
				continue
			var c := Orders.compare(cooked(o, {}, k), o)
			if Orders.off(c) != 2 or c.missing != [k]:
				wrong.append([id, k, c])
	check("without one of them it is nearly that, and it knows which", wrong.is_empty(), wrong)
	wrong.clear()
	for id: String in Orders.meals():
		var o := Orders.order(id)
		if o.what[0] == "tea":
			continue
		var c := Orders.compare(cooked(o, {shrimp = 60.0} if "shrimp" not in o.of else {beetroot = 60.0}), o)
		if Orders.off(c) != 1:
			wrong.append([id, c])
	check("with one thing more it is that, and one thing more", wrong.is_empty(), wrong)
	var burger := Orders.order("cheeseburger")
	var pizza := Orders.order("pizza_mushroom")
	check("a pizza is no burger", Orders.off(Orders.compare(cooked(pizza), burger)) == 3 and Judge.judge(cooked(pizza), {want = {order = burger}}).line == "That is not a burger.", Judge.judge(cooked(pizza), {want = {order = burger}}))
	var double := Orders.order("double")
	var single := Orders.compare(cooked(double, {}, "patty"), double)
	check("one patty is not two", single.right == [true, false, true] and Orders.off(single) == 2, single)
	check("onion in the meat is no onion on it", "onion" in Orders.compare(cooked(burger), Orders.order("burger_onion")).missing)
	var basil := cooked(Orders.order("margherita"))
	check("a few leaves of basil are enough", basil.seen.basil < 0.004 and basil.seen.basil > Orders.THERE_LIGHT, basil.seen)
	# what it pays
	var pay := func(d: Dictionary, id: String) -> Dictionary: return Judge.judge(d, {want = {order = Orders.order(id)}}, "other")
	var v: Dictionary = pay.call(cooked(pizza), "pizza_mushroom")
	check("exactly that: the price and two more", v.good and v.coins == Worth.PRICE.pizza + Worth.ORDER and v.face == "delighted" and v.line in Judge.EXACT, v)
	v = pay.call(cooked(Orders.order("pizza_garden")), "pizza_garden")
	check("four foods: three more", v.good and v.coins == Worth.PRICE.pizza + Worth.ORDER_LONG, v)
	v = pay.call(cooked(pizza, {beetroot = 60.0}), "pizza_mushroom")
	check("and something more on it: the price, and it says so", v.good and v.asked and v.coins == Worth.PRICE.pizza and "beetroot" in v.line, v)
	v = pay.call(cooked(Orders.order("pizza_garden"), {}, "onion"), "pizza_garden")
	check("nearly: three quarters", v.good and not v.asked and v.coins == 8 and "onion" in v.line and v.face == "pleased" and v.right == [true, true, true, false], v)
	v = pay.call(cooked(pizza), "pizza_garden")
	check("another pizza, but good: half", v.good and not v.asked and v.coins == 5, v)
	v = pay.call(cooked(pizza, {}, "", 0.0), "pizza_mushroom")
	check("that, but without salt: half", not v.good and v.asked and v.coins == 5 and v.why == "bland", v)


## the good dishes of table.gd, as they really are
func _out_of_the_table() -> void:
	for w: Array in [["pizza", "pizza_mushroom", 0], ["burger", "cheeseburger", 2], ["burger", "burger_onion", 0], ["burger_all", "burger_tomato", 0], ["kebab_wrap", "kebab_bread", 0], ["hummus", "hummus", 0], ["mutabbal", "mutabbal", 0], ["salad", "salad", 0],
			["fattoush", "fattoush", 0], ["jajik", "jajik", 0], ["egg_sujuk", "eggs_sujuk", 0], ["egg_tomato", "shakshuka", 2], ["falafel_3", "falafel", 0], ["garlic_shrimp", "shrimp_garlic", 0], ["biryani", "rice_chicken", 0], ["carp_sauce", "masgouf", 0], ["tikka", "kebab", 0],
			["veg_skewer", "greens_iron", 0], ["chicken_leg", "roast_chicken", 0], ["shawarma_wrap", "shawarma_meat", 0], ["steak", "beef_onion", 2], ["steak", "cheeseburger", 3]]:
		var p: Array = Table.DISHES[w[0]]
		var d := Table.made("burger" if w[0].begins_with("burger") else p[0], p[1], p[2], p[3], p[4])
		var c := Orders.compare(d, Orders.order(w[1]))
		var v := Judge.judge(d, {want = {order = Orders.order(w[1])}}, "other")
		check("%s for somebody who wants %s: %s" % [w[0], w[1], ["exactly", "and more", "nearly", "no"][w[2]]], Orders.off(c) == w[2] or w[2] == 0 and Orders.off(c) == 1 and w[0] in ["burger", "burger_all", "biryani", "kebab_wrap", "shawarma_wrap"], [c, v.line, v.coins])
		check("    and it is good", v.good, v.why)
	for w: Array in [["onion_beef", "beef_stew", 3], ["stew", "beef_stew", 0], ["chicken", "chicken_soup", 0], ["tomato", "tomato_soup", 0], ["lamb", "lamb_stew", 0], ["fish", "fish_soup", 0], ["leblebi", "leblebi", 0]]:
		var d := Table.after(150, Table.POTS[w[0]])
		var v := Judge.judge(d, {want = {order = Orders.order(w[1])}}, "other")
		check("a pot of %s for somebody who wants %s" % [w[0], w[1]], Orders.off(Orders.compare(d, Orders.order(w[1]))) == w[2], [Orders.compare(d, Orders.order(w[1])), v.line, v.coins, v.why])


## nobody orders what it can't stand
func _who_asks() -> void:
	var c := e.can()
	var wrong := []
	for who: String in Judge.TASTES:
		for id in Orders.open(who, c):
			var v := Judge.judge(cooked(Orders.order(id)), {want = {order = Orders.order(id)}}, who)
			if v.why == "minds":
				wrong.append([who, id])
	check("nobody orders what it can't stand", wrong.is_empty(), wrong)
	check("no egg for the nest", not Orders.open("nest", c).any(func(id: String) -> bool: return "egg" in Orders.meals()[id][2]))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	c.day = 5
	for i in 200:
		for who: String in ["door"] + Kids.KINDS:
			if Orders.pick(who, c, r):
				wrong.append(who)
	check("not the door, and no child", wrong.is_empty(), wrong)
	c.ordered = 1
	c.cooks = 1
	check("one cook has one of them at a time", range(100).all(func(_i: int) -> bool: return Orders.pick("other", c, r).is_empty()))


func _how_often() -> void:
	var c := e.can()
	c.day = 4
	c.book = []
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var recent := []
	var said := {}
	var ways := {}
	var orders := 0
	var own := 0
	var longest := 0
	var loose := 0
	var twice := 0
	for i in 1200:
		c.recent = recent
		var w := Wishes.pick(["wanderer", "other", "lantern", "sleeper", "nest"][i % 5], c, r)
		recent = (recent + [w.id]).slice(-14)
		if Orders.is_one(w):
			orders += 1
			twice += int(loose == 0 and i > 0)
			loose = 0
			said[w.say] = true
			own += int(w.want.order.name == "")
			var way: String = Orders.ONE_FIRE.get(w.want.order.what[0], w.want.order.what[0])
			ways[way] = int(ways.get(way, 0)) + 1
		else:
			loose += 1
			longest = maxi(longest, loose)
	print("       of 1200: %d orders, %d of them put together by themselves, %d different slips, %s, at most %d loose ones between two" % [orders, own, said.size(), ways, longest])
	check("about every fourth or fifth orders, the others say it as always", orders > 1200 * 0.17 and orders < 1200 * 0.30, orders)
	check("never two one after the other", twice == 0, twice)
	check("one never waits long for the next", longest <= Orders.AT_LEAST + 3, longest)
	check("every way to cook gets its turn", c.makes.all(func(m: String) -> bool: return m == "bread" or Orders.ONE_FIRE.has(m) or ways.get(m, 0) >= 6), [ways, c.makes])
	check("nobody gets tired of it", said.size() > 90, said.size())
	c.day = 1
	c.recent = []
	check("but not before the first meals of the first day", range(200).all(func(_i: int) -> bool: return not Orders.is_one(Wishes.pick("other", c, r))))


## only what is there
func _unlocked() -> void:
	var start := {makes = ["soup"], foods = ["carrot", "onion", "salt", "water"], day = 1}
	check("a new cart has carrots and onions: one soup, and nothing else", Orders.open("other", start).size() == 1 and "carrot_soup" in Orders.open("other", start), Orders.open("other", start))
	check("meat comes, and a stew could be made with potatoes", "beef_stew" not in Orders.open("other", {makes = ["soup"], foods = ["carrot", "onion", "beef"]}) and "beef_stew" in Orders.open("other", {makes = ["soup"], foods = ["carrot", "onion", "beef", "potato"]}))
	check("no pizza without an oven", not Orders.open("other", {makes = ["soup"], foods = ["mozzarella", "mushroom", "tomato_sauce", "basil"]}).any(func(id: String) -> bool: return Orders.meals()[id][1][0] == "pizza"))
	check("and no mushroom pizza without mushrooms", "pizza_mushroom" not in Orders.open("other", {makes = ["pizza"], foods = ["mozzarella", "corn"]}) and "pizza_corn" in Orders.open("other", {makes = ["pizza"], foods = ["mozzarella", "corn"]}))
	check("no falafel without a mortar", "falafel" not in Orders.open("other", {makes = ["fried"], foods = ["chickpeas"]}) and "falafel" in Orders.open("other", {makes = ["fried", "cold"], foods = ["chickpeas"]}))
	check("on a cord hangs a whole hen, no drumstick. An oven takes both", "roast_chicken" not in Orders.open("other", {makes = ["roast"], foods = ["chicken"], things = ["Roast", "chicken"]}) and "roast_chicken" in Orders.open("other", {makes = ["roast"], foods = ["chicken"], things = ["Roast", "hen"]})
		and "roast_chicken" in Orders.open("other", {makes = ["roast"], foods = ["chicken"], things = ["Roast", "Oven"]}))
	check("a shank is beef in a stew, and a stew of shank is none of any beef", Orders.there("beef", {foods = ["beef_shank"]}) and not Orders.there("beef_shank", {foods = ["beef"]}))
	check("no burger without meat", Orders.open("other", {makes = ["burger"], foods = ["bread", "melting_cheese", "onion"]}).is_empty())
	var c := e.can()
	var open := Orders.open("other", c)
	var shut := Orders.meals().keys().filter(func(id: String) -> bool: return id not in open)
	print("       on a full cart %d of %d, not: %s" % [open.size(), Orders.meals().size(), shut])
	check("a full cart can do nearly all of it", shut.all(func(id: String) -> bool: return id in ["tea_mint", "dolma_leaves"]), shut)
	c.foods.append("mint")
	check("mint is in the forest: then there is mint tea", "tea_mint" in Orders.open("other", c))
	var r := RandomNumberGenerator.new()
	r.seed = 2
	var wrong := []
	for i in 300:
		var few := {makes = ["pizza", "burger"], foods = ["mozzarella", "corn", "mushroom", "basil", "beef", "onion", "tomato"], day = 3, recent = ["warm", "sun", "rain"]}
		var w := Orders.pick("other", few, r)
		for k: String in w.get("want", {}).get("order", {}).get("of", []):
			if not Orders.there(k, few):
				wrong.append([w.id, k])
		if w and w.want.order.of.size() != _once(w.want.order.of).size() and w.id != "order double":
			wrong.append(w.id)
	check("what somebody puts together is there, too, and everything once", wrong.is_empty(), wrong)


func _once(a: Array) -> Dictionary:
	var out := {}
	for k: Variant in a:
		out[k] = true
	return out


## a child that wants the same as the big one
func _copied() -> void:
	var big := func(id: String) -> Dictionary: return {by = "wanderer", want = {order = Orders.order(id)}}
	check("a child may want the same pizza", Kids.copies(big.call("margherita")))
	check("but no tea, and nothing that bites", not Kids.copies(big.call("tea_sweet")) and not Kids.copies(big.call("eggs_sujuk")))
	var v := Judge.judge(cooked(Orders.order("margherita")), {want = Kids.same_as(big.call("margherita"))}, Kids.KINDS[0])
	check("it gets it and is happy, for half the price", v.asked and v.good and v.coins == Kids.pays(Worth.PRICE.pizza) and v.line in Kids.YES + Kids.HOT, v)
	v = Judge.judge(cooked(Orders.order("cheeseburger")), {want = Kids.same_as(big.call("margherita"))}, Kids.KINDS[0])
	check("or not", not v.asked and v.line != "" and "%" not in v.line, v)


func _pictures_of_them() -> void:
	var rules := Rules.new()
	var wrong := []
	var same := {}
	for id: String in Orders.meals():
		var d := Orders.drawn(Orders.order(id))
		if rules._crossed(Sketch.of(d).get_image()):
			wrong.append(id)
		var k := Sketch._which(d)
		same[k] = same.get(k, []) + [id]
	rules.free()
	check("no cross in any of their drawings", wrong.is_empty(), wrong)
	check("two patties are drawn as two", Sketch.of(Orders.drawn(Orders.order("double"))).get_image().get_data() != Sketch.of(Orders.drawn(Orders.order("cheeseburger"))).get_image().get_data())
	check("and all look different", same.values().all(func(a: Array) -> bool: return a.size() == 1 or a.all(func(id: String) -> bool: return id.begins_with("shawarma"))), same.values().filter(func(a: Array) -> bool: return a.size() > 1))


func _orders(n: int, id: String) -> void:
	var o := Orders.order(id)
	e.slips[n].merge({want = {order = o}, order = o, say = o.name + "."}, true)
	e._slip(n, o.name + ".", e.slips[n].by, e.slips[n].spot, "", "", o)


func _visit() -> void:
	fresh()
	e.pages = []
	var n := await come("wanderer")
	_orders(n, "carrot_soup")
	check("it is drawn on the slip", e.remembers(n).get("what") == "soup" and e.remembers(n).kinds.has("carrot"), e.remembers(n))
	check("and counts as one that waits", e.can().ordered == 1)
	await until(sits.bind(n), 60.0)
	soup(bowl_at(2, Evening.SPOTS[e.slips[n].spot] + 0.02, Places.front("bowls")))
	check("it gets it", await until(func() -> bool: return _seen_said(n), 50.0), e.slips.get(n))
	var v: Dictionary = e.slips[n].verdict
	check("exactly that", v.get("exact", false) and v.good and e.slips[n].right == [true, true], v)
	check("five, two for the order and three for a new dish", e.coins_in(n) == 5 + Worth.ORDER + Worth.NEW_DISH, e.coins_in(n))
	check("the notebook calls it what it is called", e.pages.size() == 1 and e.pages[0].name == "Carrot soup", e.pages)
	check("nobody waits for an order any more", e.can().ordered == 0)
	e._next_wish(n, true)
	check("what it has afterwards is no order", e.slips[n].order.is_empty() and not Orders.is_one(e.slips[n]) and e.slips[n].get("right", []).is_empty(), e.slips[n])


func _nearly_visit() -> void:
	fresh()
	var n := await come("lantern")
	_orders(n, "lentil_soup")
	await until(sits.bind(n), 60.0)
	soup(bowl_at(2, Evening.SPOTS[e.slips[n].spot] + 0.02, Places.front("bowls")))
	check("carrots and onions, but no lentils", await until(func() -> bool: return _seen_said(n), 50.0) and e.slips[n].right == [false, true, true] and "lentils" in e.slips[n].line, e.slips.get(n))
	check("most of the price", e.coins_in(n) == ceili(5 * Worth.NEARLY), e.coins_in(n))


## a friend who comes in later, and a cart that goes on tomorrow
func _late_friend() -> void:
	fresh()
	var n := await come("wanderer")
	var m := await come("lantern")
	_orders(n, "double")
	_orders(m, "margherita")
	await until(func() -> bool: return sits(n) and sits(m), 60.0)
	e._verdict(m, "Nearly. Where is the basil?", 8, "pleased", "all", {}, [true, true, false])
	var w: Dictionary = bytes_to_var(var_to_bytes(e.pack()))
	e.slips.clear()
	e.unpack(w)
	check("the order is still on it", e.slips[n].order == Orders.order("double") and e.slips[n].want.order == Orders.order("double") and e.slips[n].get("right", []).is_empty(), e.slips[n])
	check("and what was right", e.slips[m].right == [true, true, false] and e.slips[m].line != "", e.slips[m])
	fresh()
