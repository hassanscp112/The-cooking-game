extends "res://evening/tests/save.gd"
## Somebody who has never cooked makes their first soup, and the guide says what comes next:
##   godot --headless --fixed-fps 60 res://guide/tests/lessons.tscn [-- _words _nobody _first_soup ...]
## The hands are tried elsewhere. Here things are put where a cook would have put them, and what is read is Guide.sheet

var guide: Guide


func _early() -> void:
	main.world.child_entered_tree.connect(func(_n: Node) -> void: Kitchen.loose = false)      # the table without the food that lies on it in tests
	Settings.keep = false
	Settings.now.guide = false
	Settings.now.learnt = ""


func tests() -> Array[Callable]:
	super.tests()
	guide = Guide.at(k)
	return [_words, _nobody, _first_soup, _first_dish, _other_way_round, _salt_first, _goes_wrong, _what_was_wrong, _new_foods, _in_the_book, _on_the_road]


## a new cart as it is in the real game
func anew(journey := false, all := false) -> void:
	Settings.now.guide = false
	Settings.now.learnt = ""
	main.to_front()
	await wait(0.2)
	Saved.start_new(all, journey)
	await start_again()
	guide = Guide.at(k)
	g.crowd.on = false
	g.coming = false
	g.next_kids = []
	Settings.now.guide = true
	await wait(0.5)


func says() -> String:
	return guide.sheet.get("key", "")


func shows() -> String:
	var of: Variant = guide.sheet.get("of")
	return of.kind if is_instance_valid(of) else ""


func until_says(what: String, secs := 4.0) -> bool:
	return await until(func() -> bool: return says() == what, secs)


func hold(it: Item) -> void:
	for h: Hand in [f.other(), f.hand()]:
		if h.held:
			k.release(h)
	if it:
		var h := f.hand()
		h.grip = it.easy_grip(h.side, Vector3.ZERO, Vector3.BACK)
		k.grab(h, it, h.grip)


## so many of them, cut, fall into this vessel
func into(v: Item, some: Array) -> void:
	var n := 0
	for o: Item in some:
		if o.holders:
			hold(null)
		o.shelve(false)
		o.set_boss(k.me())
		o.global_position = v.global_position + Vector3(0.04 * cos(n * 2.4), 0.10 + 0.015 * n, 0.04 * sin(n * 2.4))
		o.reset_physics_interpolation()
		o.fly(Vector3.ZERO, Vector3.ZERO)
		n += 1


func a_raw(kind: String, nth := 0) -> Food:
	for o: Item in k.of(kind):
		if o is Food and o.cuts == 0 and not o.inside and o.root == o.id:
			if nth == 0:
				return o
			nth -= 1
	return null


func on_board(o: Item) -> void:
	hold(null)
	var b := thing("board")
	o.shelve(false)
	o.set_boss(k.me())
	o.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.0), b.global_position + Vector3(0, 0.07, 0))
	o.reset_physics_interpolation()
	o.fly(Vector3.ZERO, Vector3.ZERO)


## water in it, and what floats there is done
func simmered(pot: Item, done := 1.0) -> void:
	for id in l.bits.of_things(pot.id):
		Morsels.at(k).of(k.thing(id)).done = done


# ------------------------------------------------------------ what can be read

func _words() -> void:
	var bad_ones := []
	var seen := {}
	for list: Dictionary in [Basics.STEPS, Basics.DONE, Basics.WHILE, Basics.WRONG, Basics.FIRST]:
		for key: String in list:
			var w: Array = list[key]
			var w_ := maxi(Learnt.lines(w[1], GuidePage.BIG, GuidePage.WIDE).size(), Learnt.lines(w[2], GuidePage.SMALL, GuidePage.WIDE).size())
			if key in Learnt.SOUP or not Basics.STEPS.has(key) and not Basics.DONE.has(key):
				w_ = maxi(w_, maxi(Learnt.lines(w[1], 27, Learnt.WIDE).size(), Learnt.lines(w[2], 23, Learnt.WIDE).size()))
			if w.size() != 3 or Basics.picture(w[0]) == null or w[1].split(" ").size() > 7 or w[2].split(" ").size() > 8 or seen.has(key) or w_ > 2:
				bad_ones.append([key, w_, Basics.picture(w[0]) == null])
			seen[key] = true
	check("few words, a picture with each, and it fits on the paper", bad_ones.is_empty(), bad_ones)
	var silent := []
	for word: String in ["water", "little", "black", "hard", "salty", "warm", "cold", "muddy", "bland", "dry", "mush", "raw"] + Judge.LOUD:
		if Basics.wrong(word) == "asked":
			silent.append(word)
	check("every fault has its own words", silent.is_empty(), silent)
	var all := MARKS_()
	check("every step has words", all.all(func(key: String) -> bool: return Basics.STEPS.has(key)) and all.size() + 1 == Basics.STEPS.size(), all)      # "full" belongs to no part: it can come before each
	var code := FileAccess.get_file_as_string("res://guide/guide.gd")
	var mute := Basics.WHILE.keys().filter(func(key: String) -> bool: return not "_say(\"%s\"" % key in code)
	check("everything that can go wrong is watched for", mute.is_empty(), mute)
	var lost := []
	for kind: String in Basics.KINDS.values():
		if not Basics.FIRST.has(kind):
			lost.append(kind)
	var said := {}
	for kind: String in Larder.ALL:
		said[Basics.first_of(kind)] = said.get(Basics.first_of(kind), []) + [kind]
	for key: String in said:
		print("       ", key if key else "nothing to say", ": ", " ".join(said[key]))
		if key and not Basics.FIRST.has(key):
			lost.append(key)
	check("what is said about a food is there", lost.is_empty(), lost)
	var never := Basics.FIRST.keys().filter(func(key: String) -> bool: return key not in said and key not in Basics.KINDS.values())
	check("and nothing is there that nobody ever reads", never.is_empty(), never)


func MARKS_() -> Array:
	var all := []
	for m: Array in Guide.MARKS:
		all.append_array(m)
	return all


# ------------------------------------------------------------ who can cook reads nothing

func _nobody() -> void:
	await anew()
	Settings.now.guide = false
	await wait(1.0)
	check("who said no has nothing to read", guide.sheet.is_empty(), guide.sheet)
	Settings.now.guide = true
	await wait(0.8)
	check("switched on, it begins", says() == "fetch", guide.sheet)
	Settings.now.guide = false
	await wait(0.8)
	check("and off again", guide.sheet.is_empty(), guide.sheet)


# ------------------------------------------------------------ one step after the other

func _first_soup() -> void:
	await anew()
	var done := []
	var hear := func(key: String) -> void: done.append(key)
	guide.learned.connect(hear)
	var pot := guide.pot_now()
	check("the cooks' pot", pot and pot.kind == "cauldron" and pot.id != CampTripod.BIG, pot)
	check("first water, and there is the bucket", await until_says("fetch") and shows() == "bucket", guide.sheet)
	var b := thing("bucket")
	hold(b)
	var t := Places.ground("trough")
	check("with the bucket in the hand, there is the trough", await until(func() -> bool: return says() == "fetch" and guide.sheet.at.distance_to(Vector3(t.at.x, 0, t.at.y)) < 1.0, 2.0), guide.sheet)
	l.brews[b.id] = Brew.new({water = 5000.0}, 15.0)
	check("it is full: into the pot", await until_says("water") and shows() == "cauldron", guide.sheet)
	hold(null)
	check("put down, the arrow is over the bucket", await until(func() -> bool: return says() == "water" and shows() == "bucket", 2.0), guide.sheet)
	l.brews[pot.id] = Brew.new({water = 700.0}, 15.0)
	await wait(0.5)
	check("half of it is half", guide.sheet.part > 0.3 and guide.sheet.part < 0.7, guide.sheet.part)
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	l.brews[b.id] = Brew.new({}, 15.0)
	check("then something to eat", await until_says("board") and shows() in ["carrot", "onion"], guide.sheet)
	var carrot := a_raw("carrot")
	hold(carrot)
	check("onto the board with it", await until(func() -> bool: return says() == "lay" and shows() == "board", 2.0), guide.sheet)
	on_board(carrot)
	check("and there it is cut, with the knife", await until_says("cut") and shows() == "knife", guide.sheet)
	hold(thing("knife"))
	check("the knife in the hand: there lies the carrot", await until(func() -> bool: return says() == "cut" and shows() == "carrot", 2.0), guide.sheet)
	var pieces := InPan.cut(k, carrot, 0.02)
	hold(null)
	check("small enough: into the pot", await until_says("add") and shows() == "carrot", guide.sheet)
	into(pot, pieces)
	check("one is not enough", await until_says("more", 6.0) and shows() == "onion", guide.sheet)
	var two := InPan.cut(k, a_raw("carrot"), 0.08)
	on_board(two[1])
	await wait(1.0)
	check("a thick piece of another carrot is cut", not guide._small(two[1]) and Guide._cut(two[1]) and says() == "cut", guide.sheet)
	two[1].root = pieces[0].root
	await wait(1.0)
	check("but what is left of this one may lie there", says() == "more", guide.sheet)
	k.remove_item(two[1].id)
	var onion := a_raw("onion")
	on_board(onion)
	check("cut that too", await until_says("cut"), guide.sheet)
	into(pot, InPan.cut(k, onion, 0.012, 1))
	check("now salt", await until_says("salt", 6.0) and shows() == "salt_cellar", [guide.sheet, Dish.of(k, pot).get("kinds")])
	hold(thing("salt_cellar"))
	check("over the pot with it", await until(func() -> bool: return shows() == "cauldron", 2.0), guide.sheet)
	l.season(pot, {"~salt": 9.0})
	check("a little more", await until_says("salt_more", 2.0) and guide.sheet.part > 0.3, [guide.sheet, Dish.of(k, pot).taste.salt])
	l.season(pot, {"~salt": 15.0})
	check("then it takes time", await until_says("soft", 2.0), [guide.sheet, Dish.of(k, pot).taste.salt])
	hold(null)
	l.brews[pot.id].heat = 97.0
	simmered(pot, 0.5)
	await wait(0.5)
	check("one sees how far it is", guide.sheet.part > 0.3 and guide.sheet.part < 0.9, guide.sheet.part)
	simmered(pot)
	check("taste it", await until_says("taste", 3.0) and shows() == "tasting_spoon", guide.sheet)
	hold(thing("tasting_spoon"))
	check("in there", await until(func() -> bool: return shows() == "cauldron", 2.0), guide.sheet)
	guide._tasted = true                                     # the spoon itself is tried in tests/soup.gd, and with real hands in film.gd
	hold(null)
	check("nobody is there yet", await until_says("wait", 2.0), guide.sheet)
	var n := await come("wanderer", {say = "Something hot.", want = {heat = Worth.WARM}})
	check("somebody has written down what they want: a bowl", await until_says("bowl", 60.0) and shows() == "bowl", [guide.sheet, Dish.of(k, pot)])
	var bowl := thing("bowl")
	for o in k.riders(bowl):
		k.remove_item(o.id)
	hold(bowl)
	check("into the soup with it", await until(func() -> bool: return shows() == "cauldron", 2.0), guide.sheet)
	var dish := Dish.of(k, pot)
	var out: Brew = l.brews[pot.id]
	var parts := {}
	for p: String in out.parts:
		parts[p] = out.parts[p] * 330.0 / out.amount()
	parts.carrot = parts.get("carrot", 0.0) + 40.0
	parts.onion = parts.get("onion", 0.0) + 30.0
	l.brews[bowl.id] = Brew.new(parts, 70.0)
	l.brews[bowl.id].melted["~salt"] = 330.0 * dish.taste.salt / 100.0
	check("full: beside the note", await until_says("serve", 2.0) and guide.sheet.at.y > 0.9 and absf(guide.sheet.at.x - Evening.SPOTS[e.slips[n].spot]) < 0.1, guide.sheet)
	hold(null)
	bowl.set_boss(k.me())
	bowl.global_transform = Transform3D(Basis(), guide.sheet.at)
	bowl.reset_physics_interpolation()
	check("somebody has eaten it", await until(func() -> bool: return says() == "soup", 60.0), [guide.sheet, e.slips.get(n)])
	check("and it was good", e.slips.has(n) and e.slips[n].verdict.why == "" or e.slips[n].verdict.good, e.slips.get(n))
	check("now they can cook", Guide.can_cook())
	check("each of them has had its tick, in this order", done.slice(0, 5) == ["fetch", "water", "board", "lay", "cut"] and done.has("add") and done.has("salt") and done.has("soft") and done.has("taste") and done.back() == "serve", done)
	check("then it is quiet", await until(func() -> bool: return guide.sheet.is_empty(), 12.0), guide.sheet)
	guide.learned.disconnect(hear)


## is that soup good? One carrot and one onion in three litres, as it says
func _first_dish() -> void:
	await anew()
	guide._tasted = true                                     # a soup is done here, and somebody begins again
	guide._best = 5
	Settings.now.learnt = "soup"
	await wait(0.6)
	await anew()
	check("a new cart knows nothing of the last soup", not guide._tasted and guide._best < 1, [guide._tasted, guide._best])
	var pot := guide.pot_now()
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	into(pot, InPan.cut(k, a_raw("carrot"), 0.02) + InPan.cut(k, a_raw("onion"), 0.012, 1))
	check("it is enough for the guide", await until_says("salt", 6.0), [guide.sheet, Dish.of(k, pot).get("kinds")])
	l.season(pot, {"~salt": 24.0})
	l.brews[pot.id].heat = 97.0
	var t := 0.0
	while says() != "taste" and t < 150.0:
		await wait(1.0)
		t += 1.0
	check("soft in less than two minutes", t < 120.0, "%d s" % t)
	var d := Dish.of(k, pot)
	check("and the travelers like it", Judge.fault(d) == "", [Judge.fault(d), d.taste, d.kinds, d.raw])
	var c := e.can()
	c.learns = true
	c.recent = []
	c.last = {what = "soup"}
	var asked := []
	for i in 12:
		var w := Wishes.pick(["wanderer", "lantern", "door", "nest"][i % 4], c, RandomNumberGenerator.new())
		c.recent.append(w.id)
		asked.append(w.id)
	c.parent = 7
	c.big = {want = Wishes.ALL.warm.want, by = "wanderer"}
	check("nor does a child", Wishes.pick("kid_pot", c, RandomNumberGenerator.new()).id == "kid same")
	c.big = {}
	check("not even one whose big one has had enough", Wishes.pick("kid_bee", c, RandomNumberGenerator.new()).want.is_empty())
	check("until then nobody asks for more than a good soup", asked.all(func(id: String) -> bool: return id in Wishes.EASY + ["first"]) and "warm" in asked and "rain" in asked, asked)


# ------------------------------------------------------------ nobody has to follow

func _other_way_round() -> void:
	await anew()
	var pot := guide.pot_now()
	var some := InPan.cut(k, a_raw("carrot"), 0.02) + InPan.cut(k, a_raw("onion"), 0.012, 1)
	into(pot, some)
	await wait(1.5)
	check("vegetables first: only the water is missing", says() == "fetch", guide.sheet)
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	check("and then the salt", await until_says("salt", 3.0), guide.sheet)
	l.brews[pot.id] = Brew.new({}, 20.0)
	for id in l.bits.of_things(pot.id):
		k.vanish(k.thing(id))
	check("poured away: from the beginning", await until_says("fetch", 3.0), guide.sheet)


func _salt_first() -> void:
	await anew()
	var pot := guide.pot_now()
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	l.season(pot, {"~salt": 24.0})
	check("salted water is no soup", await until_says("board", 2.0), [guide.sheet, k.riders(thing("board"))])
	into(pot, InPan.cut(k, a_raw("carrot"), 0.02) + InPan.cut(k, a_raw("onion"), 0.012, 1))
	check("nobody is told to salt it again", await until_says("soft", 6.0), guide.sheet)


# ------------------------------------------------------------ what goes wrong

func _goes_wrong() -> void:
	await anew()
	var pot := guide.pot_now()
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	await stand(pot.global_position.x, pot.global_position.z + 1.2, pot.global_position)
	into(pot, [a_raw("carrot")])
	check("a whole carrot takes long", await until_says("whole", 5.0), guide.sheet)
	check("it is said once, then it goes on", await until(func() -> bool: return guide.sheet.get("step", -1) >= 0, 10.0), guide.sheet)
	l.season(pot, {"~salt": 60.0})
	check("too much salt", await until_says("salty", 3.0), guide.sheet)
	l.brews[pot.id] = Brew.new({water = 420.0, carrot = 30.0}, 99.0)
	check("more water, and it is quiet about the salt", await until(func() -> bool: return says() != "salty", 3.0), guide.sheet)
	check("but it boils away", await until_says("boils", 12.0), guide.sheet)
	l.brews[pot.id] = Brew.new({water = 3000.0, carrot = 30.0}, 60.0)
	await wait(1.5)
	l.stew.stuck[pot.id] = 0.3
	check("it sticks: stir", await until_says("stuck", 2.0) and shows() == "cauldron", guide.sheet)
	l.stew.stuck[pot.id] = 0.0
	check("stirred, and it is quiet", await until(func() -> bool: return says() != "stuck", 2.5), guide.sheet)


## what a traveler says is the truth, and the guide says what to do about it
func _what_was_wrong() -> void:
	await anew()
	Settings.now.learnt = "soup"
	var way := {bland = {"~salt": 0.0}, salty = {"~salt": 9.0}, cold = {_heat = 20.0}}
	for why: String in way:
		fresh()
		var n := await come("wanderer", {say = "Something hot.", want = {heat = Worth.WARM}})
		await until(sits.bind(n), 60.0)
		var b := bowl_at(0, Evening.SPOTS[e.slips[n].spot], Places.front("bowls"))
		soup(b, {broth = 0.0, water = 390.0, carrot = 20.0, onion = 60.0})      # less sweet: very sweet soup needs no salt
		if way[why].has("~salt"):
			l.brews[b.id].melted["~salt"] = way[why]["~salt"]
		else:
			l.brews[b.id].heat = 20.0
		print("       ", Dish.of(k, b).taste)
		check(why + ": it says what to do", await until_says(Basics.wrong(why), 60.0), [guide.sheet, e.slips[n].get("verdict"), e.answer_of(n)])
		check("after the traveler has said it", e.answer_of(n) != "", e.slips.get(n))
		for o in k.riders(b):
			k.remove_item(o.id)
		l.brews[b.id] = Brew.new({}, 15.0)


func _new_foods() -> void:
	await anew(false, true)
	var said := []
	for kind: String in ["carrot", "potato", "parsley", "beef", "carp", "tomato", Frying.PAN, "bone"]:
		Settings.now.learnt = "soup"
		var it := thing(kind)
		if it == null:
			said.append(kind + ": not there")
			continue
		var want := guide.first(it)
		guide._said.clear()
		hold(it)
		await wait(1.0)
		said.append("%s: %s" % [kind, says()])
		check("%s in the hand for the first time" % kind, says() == want, [want, guide.sheet])
		hold(null)
		guide._note = {}
		guide._next.clear()
		await wait(0.5)
	print("       ", said)
	Settings.now.learnt = ""
	hold(thing("potato"))
	await wait(1.0)
	check("but not before the first soup", says() != "potato", guide.sheet)
	hold(null)
	Settings.now.learnt = "soup,potato"
	guide._note = {}
	guide._next.clear()
	hold(thing("potato"))
	await wait(1.0)
	check("and only once", says() == "", guide.sheet)


func _in_the_book() -> void:
	await anew()
	check("an empty book at first", Learnt.pages().is_empty(), Learnt.pages())
	Settings.now.learnt = "salt,fetch,water,cut,soup,potato,salty,more,taste,soft,fish"
	var p := Learnt.pages()
	check("the soup in its order, then the rest", p.size() == 2 and p[0].tips == ["fetch", "cut", "more", "salt", "soft", "taste"] and p[1].tips == ["potato", "salty", "fish"], p)
	e.pages = [{key = "soup:pot:beef", name = "Old Coat", dish = {what = "soup"}, by = "door", day = 2}]
	main.hud.board.show_page("book", c.camera)
	await wait(0.5)
	var b: Notebook = main.hud.board.book
	check("the dishes lie behind it", b.pages().size() == 3 and b.at == 2 and b.line() != null, [b.at, b.pages().size()])
	b.turn(-1)
	await wait(0.8)
	check("what was learnt has no name to write", b.at == 1 and b.line() == null and not b._name.visible, b.at)
	b.turn(-1)
	await wait(0.8)
	b.turn(-1)
	await wait(0.8)
	check("and there it begins", b.at == 0, b.at)
	Settings.now.guide = false
	check("who can cook has only the dishes", b.pages().size() == 1, b.pages().size())
	main.hud.board.put_away()
	e.pages = []
	await wait(0.3)


func _on_the_road() -> void:
	await anew(true)
	check("a journey: first the camp", Journey.on and guide.sheet.is_empty() and Steps.busy(), [guide.sheet, Steps.busy()])
	await anew(true, true)
	await wait(1.0)
	check("with the full cart there, water", says() in ["fetch", "water"], [guide.sheet, Steps.busy()])
	await anew(true)
	var c := e.can()
	check("the first morning: what a soup takes is there, and it is counted", Stock.counts and Stock.at(k).has("carrot") > 0 and Stock.at(k).has("onion") > 0, [Stock.counts, Stock.at(k).has("carrot"), Stock.at(k).has("onion"), c.foods])
	await anew(true, true)
	var pot := guide.pot_now()
	l.brews[pot.id] = Brew.new({water = 3000.0}, 15.0)
	check("water in it: a carrot", await until_says("board"), guide.sheet)
	var pa := Stock.at(k).pantry()
	for kind: String in Guide.VEGETABLES:
		if pa.crate(kind):
			pa.gets(kind, -pa.crate(kind).left)
	await wait(1.5)
	check("the crates are empty: it says so, or shows one in the forest", says() == "none" or says() == "board" and shows() in Guide.VEGETABLES, guide.sheet)
	for o: Item in k.every(Food):
		if o.kind in Guide.VEGETABLES:
			k.remove_item(o.id)
	check("nothing anywhere", await until_says("none"), guide.sheet)
	l.brews[pot.id] = Brew.new({water = 2000.0, carrot = 90.0}, 60.0)
	check("but one kind is soup enough then", await until_says("salt"), [guide.sheet, Dish.of(k, pot).get("kinds")])

