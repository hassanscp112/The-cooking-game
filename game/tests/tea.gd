extends "res://tests/run.gd"
## Checks the tea corner and the strewing without a screen:
##   godot --headless --fixed-fps 60 res://tests/tea.tscn

var l: Liquids
var t: Tea


func _ready() -> void:
	OnTable.wide()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	l = k.get_node("Liquids")
	t = k.get_node("Tea")
	await wait(0.3)
	var only := OS.get_cmdline_user_args()
	for f: Callable in [_steeping, _too_strong, _on_the_kettle, _boils_over, _wet_coals, _strewing, _on_food, _the_lid, _long_pour, _sugar_melts, _the_kettle_takes_the_pot, _in_the_hand, _a_cook_drinks, _the_tray, _what_it_is, _a_guest, _mint, _back_again, _in_a_bundle]:
		if only and String(f.get_method()) not in only:
			continue
		await f.call()
		if held():
			k.release(k.flat.hand())
		k.tidy()
		await wait(0.5)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func brew(it: Item) -> Brew:
	return l.brews[it.id]


func fill(it: Item, what: Dictionary, degrees: float) -> void:
	l.brews[it.id] = Brew.new(what, degrees)


func part(it: Item, kind: String) -> float:
	return float(brew(it).parts.get(kind, 0.0)) / maxf(brew(it).amount(), 0.01)


func glass(n: int) -> Item:
	return k.thing(Tea.FIRST + 1 + n)


## so many seconds of steeping at this heat
func steep(secs: float, degrees: float) -> void:
	for i in int(secs * 2.0):
		brew(thing("quri")).heat = degrees
		t._steep(0.5)


func _steeping() -> void:
	var q := thing("quri")
	fill(q, {water = 380.0}, 93.0)
	t._take(q.id, "tea_leaves", 11.0)
	steep(10, 93)
	var soon := part(q, "tea")
	steep(50, 93)
	var later := part(q, "tea")
	check("after ten seconds it is weak", soon > 0.08 and soon < 0.35, soon)
	check("after a minute it is strong", later > 0.60 and later < 0.85, later)
	check("and not harsh", part(q, "stewed") < 0.02, part(q, "stewed"))
	fill(q, {water = 380.0}, 93.0)
	steep(60, 93)
	check("the same leaves give much less the second time", part(q, "tea") < later * 0.4, part(q, "tea"))
	t._take(q.id, "tea_leaves", 11.0)
	steep(60, 93)
	check("fresh ones make it strong again", part(q, "tea") > 0.60, part(q, "tea"))
	t.steeps.clear()
	fill(q, {water = 380.0}, 20.0)
	t._take(q.id, "tea_leaves", 11.0)
	for i in 120:
		t._steep(0.5)
	check("cold water draws nothing", part(q, "tea") < 0.01, part(q, "tea"))


func _too_strong() -> void:
	var q := thing("quri")
	fill(q, {water = 380.0}, 93.0)
	t._take(q.id, "tea_leaves", 11.0)
	steep(300, 94)
	var gentle := part(q, "stewed")
	steep(60, 100)
	check("five minutes on the kettle do it little harm", gentle < 0.25, gentle)
	check("a minute of boiling makes it harsh", part(q, "stewed") > gentle + 0.35, part(q, "stewed"))


func _on_the_kettle() -> void:
	var q := thing("quri")
	check("the small pot closes the kettle", thing("kettle").has_meta("shut"))
	fill(q, {water = 300.0}, 40.0)
	for i in 1200:
		l._warm(q, brew(q), 0.05)
	check("on the kettle it gets hot and doesn't boil", brew(q).heat > 88.0 and brew(q).heat < 97.0, brew(q).heat)
	q.global_position = Tea.coals.origin + Vector3(Tea.MILD.x, Tea.HIGH, Tea.MILD.y)
	for i in 1200:
		l._warm(q, brew(q), 0.05)
	check("nor at the gentle end of the coals", brew(q).heat > 90.0 and brew(q).heat < 97.0, brew(q).heat)
	thing("kettle").global_position = Vector3(-0.3, Kitchen.TOP, 0.1)
	q.global_position = Tea.coals.origin + Vector3(Tea.HOT.x, Tea.HIGH, Tea.HOT.y)
	for i in 1200:
		l._warm(q, brew(q), 0.05)
	check("right over the coals it does", brew(q).heat > 99.0, brew(q).heat)


func _boils_over() -> void:
	var q := thing("quri")
	thing("kettle").global_position = Vector3(-0.95, Kitchen.TOP + 0.002, 0.35)
	q.empty_out()
	q.global_transform = Transform3D(Basis.IDENTITY, Tea.coals.origin + Vector3(Tea.HOT.x, Tea.HIGH + 0.002, Tea.HOT.y))
	q.reset_physics_interpolation()
	fill(q, {tea = 260.0, water = 100.0}, 98.0)
	var wettest := 0.0
	var froth := 0.0
	for i in 40:
		await wait(0.25)
		wettest = maxf(wettest, t._damp)
		froth = maxf(froth, float(t._froth.get(q.id, 0.0)))
	check("foam comes out under the lid", froth > 0.5, froth)
	check("and takes tea with it, but not all of it", brew(q).amount() < 345.0 and brew(q).amount() > 200.0, brew(q).amount())
	check("the coals get damp from it", wettest > 0.25, wettest)
	fill(q, {tea = 90.0, water = 10.0}, 99.9)
	await wait(4.0)
	check("a small pot that is nearly empty doesn't boil over", brew(q).amount() > 99.0, brew(q).amount())


func _wet_coals() -> void:
	var v := thing("kettle")
	await stand(-2.05, -0.25)
	thing("quri").global_position = Vector3(-0.95, Kitchen.TOP + 0.002, 0.35)
	await pick(v, Vector3(0, 0.05, 0))
	t.wetted(Tea.coals.origin + Vector3(0.05, 0.045, 0.0), 60.0)
	check("water on the coals makes them damp", t._damp > 0.8, t._damp)
	check("beside them it does nothing", not t.wetted(Tea.coals.origin + Vector3(0.0, 0.0, 0.2), 60.0))
	await wait(Tea.DRIES + 1.0)
	check("after a while they glow again", t._damp == 0.0, t._damp)


func _strewing() -> void:
	await stand(-2.05, -0.15)
	await pick(thing("sugar_bowl"), Vector3(0, 0.03, 0))
	check("the sugar bowl is in the hand", held() == thing("sugar_bowl"))
	await look(glass(2), Vector3(0, 0.05, 0))
	check("over a glass it strews", k.flat.job == "strew", k.flat.job)
	k.flat.grip = true
	await wait(1.5)
	var one: float = t.sugar.get(glass(2).id, 0.0)
	check("a second of it is a sweet glass", one > 3.0 and one < 9.0, one)
	for i in 5:
		await drag(Vector2(0.17, 0), 0.2)
		await wait(1.2)
	k.flat.grip = false
	await wait(0.6)
	var got := range(6).map(func(n: int) -> float: return snappedf(t.sugar.get(glass(n).id, 0.0), 0.1))
	check("one motion sugars all six", got.min() > 2.0, got)
	var was: float = got.reduce(func(a: float, b: float) -> float: return a + b)
	await click()
	await wait(0.8)
	var more: float = -was
	for g: float in t.sugar.values():
		more += g
	check("a click is one pinch", more > 0.5 and more < 3.0, more)
	check("and the bowl is upright again", held().global_basis.y.y > 0.9, held().global_basis.y.y)


func _on_food() -> void:
	var m := thing("meat")
	await stand(-1.8, -0.7)
	await pick(thing("sugar_bowl"), Vector3(0, 0.03, 0))
	await stand(-0.75, -0.95)
	await look(m, Vector3(0, 0.03, 0))
	check("over food too", k.flat.job == "strew", k.flat.job)
	k.flat.grip = true
	await wait(1.2)
	k.flat.grip = false
	await wait(0.6)
	var tastes: Dictionary = Morsels.at(k).of(m).tastes
	check("the meat has it", float(tastes.get("sweet", 0.0)) > 1.0, tastes)
	var pot := thing("pot")
	await look(pot, Vector3(0, 0.1, 0))
	k.flat.grip = true
	await wait(1.2)
	k.flat.grip = false
	await wait(0.6)
	check("and so has the soup", float(brew(pot).melted.get("~sweet", 0.0)) > 1.0, brew(pot).melted)


func _the_lid() -> void:
	var q := thing("quri")
	await stand(-2.05, -0.25)
	await pick(thing("tea_tin"), Vector3(0, 0.03, 0))
	check("the lid is on", t.lids[q.id].transform.basis.y.y > 0.99)
	await look(q, Vector3(0, 0.08, 0))
	k.flat.grip = true
	await wait(1.6)
	check("it opens for the leaves", t.lids[q.id].transform.basis.y.y < 0.2, t.lids[q.id].transform.basis.y.y)
	k.flat.grip = false
	await wait(1.2)
	check("and closes again", t.lids[q.id].transform.basis.y.y > 0.98, t.lids[q.id].transform.basis.y.y)
	check("the leaves are in the pot", t.steeps.has(q.id) and t.steeps[q.id].tea_leaves[0] > 3.0, t.steeps)
	check("nearly all of them", t.steeps.size() == 1, t.steeps)


func _long_pour() -> void:
	var q := thing("quri")
	await stand(-2.05, -0.05)
	fill(q, {tea = 330.0, water = 60.0}, 90.0)
	await pick(q, Vector3(0, 0.05, 0))
	await look(glass(2), Vector3(0, 0.05, 0))
	check("the teapot pours high", k.flat.job == "raise", k.flat.job)
	k.flat.grip = true
	await wait(0.5)
	await drag(Vector2(0, -0.40), 0.6)
	for i in 5:
		await drag(Vector2(0.167, 0), 0.25)
		await wait(0.7)
	k.flat.grip = false
	await wait(0.8)
	var got := range(6).map(func(n: int) -> float: return snappedf(brew(glass(n)).amount(), 0.1))
	check("all six get some", got.min() > 12.0, got)
	var foams := range(6).map(func(n: int) -> float: return snappedf(t.glasses[glass(n).id].foam, 0.01))
	check("the stream foams", foams.max() > 0.15, [foams, l.fell])
	var all := brew(q).amount()
	for g: float in got:
		all += g
	check("next to nothing goes beside them", all > 350.0, all)


func _sugar_melts() -> void:
	var g := glass(0)
	t._take(g.id, "sugar", 6.0)
	for i in 20:
		t._melt(0.5)
	check("dry sugar stays where it is", absf(t.sugar[g.id] - 6.0) < 0.01, t.sugar)
	fill(g, {tea = 60.0, water = 40.0}, 80.0)
	await wait(0.1)
	for i in 240:
		brew(g).heat = 80.0
		t._melt(0.5)
	check("in hot tea it melts", not t.sugar.has(g.id), t.sugar)
	check("and nothing of it is lost", absf(float(brew(g).melted.get("~sweet", 0.0)) - 3.0) < 0.15, brew(g).melted)


func _the_kettle_takes_the_pot() -> void:
	var v := thing("kettle")
	var q := thing("quri")
	fill(q, {tea = 300.0, water = 60.0}, 90.0)
	await stand(-2.05, -0.25)
	await pick(v, Vector3(0, 0.05, 0))
	check("the small pot comes along", held() == v and q in v.cargo)
	await look(glass(2), Vector3(0, 0.05, 0))
	k.flat.grip = true
	await wait(1.6)
	k.flat.grip = false
	await wait(0.8)
	check("hot water runs into the glass", brew(glass(2)).amount() > 20.0 and part(glass(2), "tea") < 0.02, brew(glass(2)).everything())
	check("the small pot stays on and spills nothing", q in v.cargo and brew(q).amount() > 359.0, brew(q).amount())
	await look_at_spot(Vector3(-1.433, 1.068, -0.29))
	await click()
	await wait(1.2)
	check("back on the coals, both of them", held() == null and absf(v.global_position.x - (Tea.coals.origin.x + Tea.HOT.x)) < 0.01 and t._on_kettle(q, v), [v.global_position, q.global_position])


## a glass in the left hand counts like one on the tray: sugar, tea and what a judge reads
func _in_the_hand() -> void:
	var g := glass(1)
	var bowl := thing("sugar_bowl")
	var q := thing("quri")
	var flat := k.flat
	var c := k.my_cook()
	k.flat = null                                            # both hands are led from here
	var at := Vector3(-0.60, 1.25, -1.10)
	c.hands[1].aim = Transform3D(Basis(), at)
	k._hold(k.me(), 1, g.id, Transform3D())
	await wait(0.5)
	check("the left hand has the glass", g.holders.size() == 1 and g.global_position.distance_to(at) < 0.02, g.global_position)
	t.sugar.erase(g.id)
	await _tipped(bowl, 1.25, 0.10, g)
	var sweet := float(t.sugar.get(g.id, 0.0))
	check("sugar falls into a glass in the hand", sweet > 1.0, sweet)
	fill(q, {tea = 330.0, water = 60.0}, 90.0)
	l.brews[g.id] = Brew.new({}, 20.0)
	await _tipped(q, 0.95, 0.28, g)
	check("and tea", brew(g).amount() > 15.0, [brew(g).amount(), brew(q).amount()])
	check("little goes beside it, and only while this test takes aim", brew(g).amount() + brew(q).amount() > 370.0, brew(g).amount() + brew(q).amount())
	await wait(3.0)
	check("the sugar melts in the hand", float(brew(g).melted.get("~sweet", 0.0)) > 0.1, brew(g).melted)
	var d := Dish.of(k, g)
	check("and it is tea for whoever judges it", d.get("what", "") == "tea" and float(d.get("strength", 0.0)) > 0.4, d)
	k._unhold(k.me(), 1)
	k.flat = flat


## a cook takes a glass, looks up from the table and drinks it
func _a_cook_drinks() -> void:
	var g := glass(2)
	var c := k.my_cook()
	var f: FlatHands = k.flat
	fill(g, {tea = 55.0, water = 30.0}, 80.0)
	brew(g).melted = {"~sweet": 3.0}
	c.place = Vector2(-1.2, 1.9)
	c.yaw = PI
	c.pitch = 0.0
	k._hold(k.me(), 0, g.id, g.easy_grip(1.0, Vector3(0, 0.07, 0), Vector3(0, 0, 1)))
	await wait(0.8)
	var job: HandJob = load("res://input/jobs/tea_drink.gd").new()
	job.f = f
	check("nothing in reach: the hand would drink", job.fits(g, {}) == g)
	check("over the table it would not", job.fits(g, {position = c.head + c.gaze() * Vector3(0, -0.2, -0.6)}) == null)
	f.grip = true
	await wait(2.2)
	check("that is what it does", f.job == "drink", f.job)
	var some := brew(g).amount()
	check("sip by sip", some < 75.0 and some > 15.0, some)
	var rim := g.global_transform * Vector3(0, 0.0975, 0)
	check("the glass is at the mouth", rim.distance_to(c.head) < 0.19, rim.distance_to(c.head))
	check("the saucer stays on the left hand", g.skin.global_position.distance_to(c.hands[1].global_position) < 0.10 and g.skin.global_position.distance_to(g.global_position) > 0.08, g.skin.global_position - g.global_position)
	var steps := {}
	for i in 420:
		await get_tree().process_frame
		steps[snappedf(brew(g).amount(), 0.1)] = true
	check("until it is empty", brew(g).amount() < 0.5, brew(g).amount())
	check("only in sips, nothing runs out beside them", steps.size() <= 7, steps.keys())
	f.grip = false
	await wait(0.8)
	check("then it is in the hand again as before", rim.distance_to(g.global_position) > 0.2 and g.skin.global_position.distance_to(g.global_position) < 0.002, g.global_position)
	check("empty, there is nothing to drink", job.fits(g, {}) == null)
	var drink: Script = load("res://input/jobs/tea_drink.gd")
	var d := {what = "tea", strength = 0.7, harsh = 0.0, strange = 0.0, taste = {sweet = 1.4}}
	var faces := [drink.face_for(d), drink.face_for(d.merged({harsh = 0.6}, true)), drink.face_for(d.merged({strength = 0.1}, true)), drink.face_for(d.merged({what = "soup"}, true)), drink.face_for(d.merged({taste = {}}, true))]
	check("the face says how it was", faces == ["delighted", "bitter", "bland", "unsure", "pleased"], faces)
	k._unhold(k.me(), 0)


## held over the glass by the right hand and tipped so far for a while
func _tipped(it: Item, far: float, up: float, over: Item) -> void:
	var h := k.my_cook().hands[0]
	h.aim = Transform3D(Basis(), over.global_position + Vector3(0.3, 0.3, 0))
	k._hold(k.me(), 0, it.id, Transform3D())
	await wait(0.4)
	var turn := Basis(Vector3.BACK, far)                     # to -x
	if it.card.has("spout"):                                 # the spout is at -x: the end of it goes over the glass, a little back for the way it shoots out
		h.aim = Transform3D(turn, over.global_position + Vector3(0.0, 0.10 + up, 0) - turn * Hollow.of(it).spout)
		await wait(0.25)
		var out: Vector3 = l.lip_of(it, 0.95)[1]
		var secs := (out.y + sqrt(maxf(out.y * out.y + 19.6 * (up + 0.05), 0.0))) / 9.8
		h.aim.origin -= Vector3(out.x, 0, out.z) * secs
		await wait(1.6)
	else:
		h.aim = Transform3D(turn, Vector3.ZERO)
		var s: Dictionary = it.card.solid[0]
		h.aim.origin = over.global_position + Vector3(0.022, 0.09 + up, 0) - turn * Vector3(-float(s.r) * 0.92, float(s.to_y), 0)
		await wait(1.2)
	h.aim = Transform3D(Basis(), over.global_position + Vector3(0.3, 0.3, 0))
	await wait(0.3)
	k._unhold(k.me(), 0)


func look_at_spot(p: Vector3) -> void:
	await look_at_place(func() -> Vector3: return p)


func _the_tray() -> void:
	for n in 6:
		fill(glass(n), {tea = 50.0, water = 50.0}, 85.0)
	await stand(-2.05, 0.0)
	await look_at_spot(Vector3(-1.672, 1.014, 0.075))
	await click()
	await wait(1.0)
	var tray := thing("tray")
	check("the tray with all six in both hands", held() == tray and tray.holders.size() == 2 and tray.cargo.size() == 6, tray.cargo.size())
	k.flat.walk = Vector2(0, 1)
	await wait(1.0)
	k.flat.walk = Vector2.ZERO
	await wait(0.6)
	var left := range(6).map(func(n: int) -> float: return snappedf(brew(glass(n)).amount(), 0.1))
	check("walking spills nothing", left.min() > 98.0 and tray.cargo.size() == 6, left)


func _what_it_is() -> void:
	var g := glass(1)
	check("an empty glass is nothing to drink", Dish.of(k, g).is_empty(), Dish.of(k, g))
	fill(g, {"tea": 45.0, "water": 55.0, "~sweet": 3.5}, 78.0)
	await wait(0.1)
	var d := Dish.of(k, g)
	check("a good glass of tea", d.get("what") == "tea" and d.get("word") == "good", d)
	fill(g, {"stewed": 60.0, "tea": 20.0, "water": 20.0}, 78.0)
	d = Dish.of(k, g)
	check("a harsh one is bitter", d.get("word") == "bitter", d)
	fill(g, {tea = 2.0, water = 98.0}, 78.0)
	d = Dish.of(k, g)
	check("hardly any tea in it is bland", d.get("word") == "bland", d)


## the travelers' own checks look at how it drinks (travelers/tests/run.gd). Here: does it take what was really brewed?
func _a_guest() -> void:
	var guests: Node = k.get_node("Guests")
	guests.coming = false
	var g := glass(3)
	fill(g, {tea = 45.0, water = 45.0}, 78.0)
	t._take(g.id, "sugar", 6.0)
	g.empty_out()
	g.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.3, 1.012, 0.47))
	g.reset_physics_interpolation()
	var who: Traveler = guests.who[guests.call_one()]
	var secs := 0.0
	while not who._holding and secs < 40.0:
		await wait(0.25)
		secs += 0.25
		for t2: Traveler in guests.who.values():            # some come in a group, and it may be a friend of theirs who fetches it
			if t2._holding and t2.bowl == g:
				who = t2
	check("a traveler takes the glass", who._holding and who.bowl == g, [who.kind, who.state])
	var faces := {}
	secs = 0.0
	while who.state != "leaving" and secs < 130.0:
		await wait(0.5)
		secs += 0.5
		faces[who.face.shown] = true
	check("likes it", faces.has("delighted") or faces.has("pleased"), faces)
	check("drinks it up", brew(g).amount() < 8.0, brew(g).everything())
	check("stirred the sugar in", t.sugar.get(g.id, 0.0) < 1.5, t.sugar)
	check("and brings the glass back", absf(g.global_position.y - 1.012) < 0.03 and g.global_basis.y.y > 0.98, g.global_position)


func _back_again() -> void:
	t._take(glass(0).id, "sugar", 6.0)
	t._take(thing("quri").id, "tea_leaves", 6.0)
	k.tidy()
	await wait(0.3)
	check("starting over clears it all", t.sugar.is_empty() and t.steeps.is_empty() and brew(thing("kettle")).amount() > 1700.0, [t.sugar, t.steeps])
	t._take(thing("quri").id, "tea_leaves", 6.0)
	t._take(glass(0).id, "sugar", 6.0)
	var kept: Dictionary = bytes_to_var(var_to_bytes(t.pack()))
	k.tidy()
	t.unpack(kept)
	check("the leaves and the sugar can be kept for another evening", t.steeps.get(thing("quri").id, {}).has("tea_leaves") and t.sugar.get(glass(0).id, 0.0) > 5.0, kept)


## a bunch from the forest: a few leaves in the glass, or many in the pot
func _mint() -> void:
	if not Brew.KINDS.has("mint"):
		return
	var g := glass(0)
	var q := thing("quri")
	check("mint is welcome in a glass and in the pot, thyme only in the pot", t.strewn(g, "mint", 0.0, Vector3.ZERO) and t.strewn(q, "mint", 0.0, Vector3.ZERO) and t.strewn(q, "thyme", 0.0, Vector3.ZERO) and not t.strewn(g, "thyme", 0.0, Vector3.ZERO))
	fill(g, {tea = 60.0, water = 25.0}, 82.0)
	t.strewn(g, "mint", 2.4, g.global_position)
	await wait(0.2)
	var look: GlassLook = t.glasses[g.id]
	check("the leaves swim in it", look._green != null and look._green.visible and look._green.multimesh.visible_instance_count == 6, look.mint)
	for i in 80:
		brew(g).heat = 82.0
		t._steep(0.5)
	check("it gives its taste to the tea, and the glass gets no fuller", part(g, "mint") > 0.03 and absf(brew(g).amount() - 85.0) < 0.5, brew(g).parts)
	var d := Dish.of(k, g)
	check("one smells it, and nothing about it is strange", float(d.taste.get("fragrant", 0.0)) > 0.5 and d.strange < 0.01 and d.what == "tea", [d.taste, d.strange])
	var wish: Dictionary = load("res://tea/part.gd").new().dishes.tea.wishes.mint
	check("that is what somebody asks for who wants something green in it", Judge.misses(d, wish.want) == "", Judge.misses(d, wish.want))
	fill(g, {tea = 60.0, water = 25.0}, 82.0)
	check("and not a glass without", Judge.misses(Dish.of(k, g), wish.want) == "has:mint", Judge.misses(Dish.of(k, g), wish.want))
	check("mint tea was ordered, and there is no mint in it", Orders.compare(Dish.of(k, g), Orders.order("tea_mint")).missing == ["mint"] and Orders.off(Orders.compare(d, Orders.order("tea_mint"))) == 0, [Orders.compare(d, Orders.order("tea_mint")), d.seen])
	fill(g, {}, 20.0)
	await wait(0.2)
	check("drunk up, they lie on the bottom", look._green.visible and look._green.multimesh.get_instance_transform(0).origin.y < 0.025, look._green.multimesh.get_instance_transform(0).origin)
	t.strewn(g, "mint", 5.0, g.global_position)
	check("fresh ones take the place of the old", t.steeps[g.id].mint[0] <= 5.01 and t.steeps[g.id].mint[1] < 0.1, t.steeps[g.id].mint)
	var at := g.global_transform
	g.freeze = true
	g.global_transform = Transform3D(Basis(Vector3.RIGHT, PI), at.origin + Vector3.UP * 0.4)
	await wait(0.7)
	check("turned over, they fall out", not t.steeps.has(g.id) and not look._green.visible, t.steeps)
	g.global_transform = at
	g.freeze = false
	q.linear_velocity = Vector3.ZERO                         # the glass above may have knocked it over
	q.angular_velocity = Vector3.ZERO
	q.global_transform = q.home
	await wait(0.2)
	fill(q, {water = 350.0}, 93.0)
	t.strewn(q, "mint", 9.0, q.global_position)
	t.strewn(q, "tea_leaves", 11.0, q.global_position)
	steep(60, 93)
	check("a whole pot of mint tea", part(q, "mint") > 0.03 and part(q, "tea") > 0.6, brew(q).parts)
	fill(q, {water = 350.0}, 93.0)
	t.strewn(q, "cardamom", 3.0, q.global_position)
	t.strewn(q, "tea_leaves", 11.0, q.global_position)
	steep(60, 93)
	fill(g, {}, 20.0)
	brew(g).add(brew(q).take(85.0), 82.0)
	var spiced := Dish.of(k, g)
	check("a glass out of a pot with cardamom is the cardamom tea somebody has ordered", Orders.off(Orders.compare(spiced, Orders.order("tea_cardamom"))) == 0, [Orders.compare(spiced, Orders.order("tea_cardamom")), spiced.seen, brew(g).melted])


## it comes in a bundle on a traveler's back, and a cart can be without it
func _in_a_bundle() -> void:
	if not k.has_method("drop_part"):
		return
	fill(thing("quri"), {tea = 200.0, water = 100.0}, 95.0)
	fill(glass(1), {tea = 60.0}, 80.0)
	t._take(glass(1).id, "sugar", 6.0)
	t._take(thing("quri").id, "tea_leaves", 6.0)
	k._hold(k.me(), 0, glass(1).id, Transform3D())
	await wait(0.4)
	k.drop_part("Tea")
	await wait(0.6)
	check("it is gone, all of it", thing("quri") == null and k.get_node_or_null("Tea") == null and k.items.all(func(i: Item) -> bool: return i.id < Tea.FIRST or i.id > Tea.FIRST + 20))
	check("also out of the hand", not held())
	k.bring_part("Tea")
	await wait(0.6)
	t = k.get_node("Tea")
	check("and there again: a full kettle, an empty pot, six glasses", brew(thing("kettle")).amount() > 1700.0 and brew(thing("quri")).amount() < 1.0 and range(6).all(func(i: int) -> bool: return glass(i) != null and brew(glass(i)).amount() < 0.5))
	check("no sugar and no leaves of before", t.sugar.is_empty() and t.steeps.is_empty(), [t.sugar, t.steeps])
	fill(thing("quri"), {water = 380.0}, 93.0)
	t._take(thing("quri").id, "tea_leaves", 11.0)
	steep(60, 93)
	check("and it makes tea", part(thing("quri"), "tea") > 0.6, part(thing("quri"), "tea"))
	check("each glass is looked after once", t.glasses.size() == 6, t.glasses.size())
