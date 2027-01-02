extends Node
## Checks the travelers without a screen:
##   godot --headless --fixed-fps 60 --path game res://travelers/tests/run.tscn -- [_a_whole_visit _too_hot ...]

const Soup := preload("res://travelers/tests/film.gd").StandInSoup
const Friends := preload("res://travelers/tests/friends.gd")
const Stand := preload("res://travelers/tests/things.gd")

var main := Main.new()
var k: Kitchen
var g: Guests
var soup := Soup.new()
var bad := 0
var good := 0


func _enter_tree() -> void:
	OnTable.before()                                         # these checks were written for the cart's table as it was


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	g = k.get_node_or_null("Guests")                          # the game's own, but nobody comes unless a check calls them
	if g == null:
		g = Guests.new()
		g.name = "Guests"
		g.kitchen = k
		k.add_child(g)
		k.parts.append(g)
	g.coming = false
	g.next_kids = []                                           # and nobody brings a child unless a check wants one
	var only := OS.get_cmdline_user_args()
	if only != PackedStringArray(["_real_soup"]):             # that one needs the real thing, all others a dish they can make up
		var real := k.get_node_or_null("Liquids")
		if real:
			k.parts.erase(real)
			real.name = "Real"
			real.free()
		soup.name = "Liquids"
		k.add_child(soup)
	var real_evening := k.get_node_or_null("Evening")             # a stand-in says how it tastes and what it pays
	if real_evening:
		k.parts.erase(real_evening)
		real_evening.name = "Real_Evening"
		real_evening.free()
	var all := [_same_words, _a_whole_visit, _slip_and_coins, _how_much, _asleep, _biting, _scooping, _long_pieces, _of_another_part, _together, _tea, _from_the_tray, _gates, _low_fire, _something_big, _habits, _faces, _hand_over, _hand_to_hand, _taken_back, _two_bowls, _solid_food, _late_friend, _a_family, _hand_in_hand, _who_is_first, _a_family_and_a_friend, _the_crowd, _seat_not_free_yet, _behind, _legs, _ways, _sizes, _extras, _a_lantern, _under_the_roof, _running_friends]
	if only == PackedStringArray(["_real_soup"]):
		all = [_real_soup]
	for t: Callable in all:
		if only and String(t.get_method()) not in only:
			continue
		await t.call()
		for q: Traveler in g.who.values():
			q.queue_free()
		g.who.clear()
		g._asked.clear()
		k.tidy()
		soup.dish.clear()
		await wait(0.5)
	for key: String in _bends:
		if _bends[key][0] > Puppet.BENDS + 0.1:
			check("no wrist bends that far: " + key, false, _bends[key])
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


var _bends := {}


## how far wrists are bent, by what somebody is doing
func _process(_dt: float) -> void:
	if g == null:
		return
	for t: Traveler in g.who.values():
		if is_instance_valid(t) and t.puppet:
			for s in 2:
				var key := "%s %s %s" % [t.state, t.how, "RL"[s]]
				var b := t.puppet.bent(s)
				if b > _bends.get(key, [0.0])[0]:
					_bends[key] = [b, t.kind]


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
		print("WRONG  ", what, "  ", more)


func until(what: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if what.call():
			return true
		await get_tree().process_frame
		t += 1.0 / 60.0
	return false


## the one with the walnuts only as the last: it is moved in one jump, the nuts would roll into another one, and that is a meal
func bowl(i := 0) -> Item:
	var all := k.items.filter(func(it: Item) -> bool: return it.kind == "bowl")
	return (all.filter(func(it: Item) -> bool: return not nutty(it)) + all.filter(nutty))[i]


func nutty(it: Item) -> bool:
	return k.items.any(func(o: Item) -> bool: return o.kind == "walnut" and o.home.origin.distance_to(it.home.origin) < 0.12)


func put(it: Item, p: Vector3) -> void:
	it.global_transform = Transform3D(Basis(), p)
	it.reset_physics_interpolation()


func fill(b: Item, heat := 0.5, salt := 0.0, burnt := 0.0) -> void:
	soup.dish[b.id] = {amount = 0.8, heat = heat, salt = salt, burnt = burnt, parts = {broth = 0.7, onion = 0.2}}


## one that already sits there
func guest() -> Traveler:
	var n := g.call_one()
	var t: Traveler = g.who[n]
	t.new_run()
	t.skip_to(t.spot, t.yaw, true, "")
	t.wait_here()
	return t


# ------------------------------------------------------------

func _a_whole_visit() -> void:
	var began := Engine.get_process_frames()
	var took := [""]
	var clock := func(what: String) -> void: took[0] += "%s %.0f s  " % [what, (Engine.get_process_frames() - began) / 60.0]
	var n := g.call_one()
	var t: Traveler = g.who[n]
	check("walks in and sits down", await until(func() -> bool: return t.state == "waiting", 60.0), t.state)
	clock.call("sits after")
	check("sits on its seat", t.spot.distance_to(t.seat_spot.at) < 0.06, t.spot)
	check("dark hood while it waits", t.face.shown == "")
	var b := bowl()
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	check("comes for the bowl", await until(func() -> bool: return t._holding, 20.0), t.state)
	clock.call("has the bowl")
	check("the bowl belongs to nobody at the table", b.boss == Guests.NOBODY)
	check("shows a face", await until(func() -> bool: return t.face.shown != "", 8.0))
	clock.call("shows a face")
	check("likes it", t.face.shown == "delighted", t.face.shown)
	var far := 0.0
	for i in 120:
		await get_tree().process_frame
		far = maxf(far, (t.global_transform * t.puppet.joint("hand_R")).distance_to(b.global_position))
	check("the bowl stays in its hands", far < 0.20, far)
	check("takes it to its seat", await until(func() -> bool: return t.state == "eating" and t.sitting >= 1.0, 25.0), t.state)
	check("eats up and brings the bowl back", await until(func() -> bool: return t.state == "returning", 25.0), t.state)
	clock.call("has eaten")
	check("the bowl is empty", soup.dish[b.id].amount < 0.05, soup.dish[b.id])
	check("puts it on the counter", await until(func() -> bool: return not t._holding, 25.0), t.state)
	await wait(0.3)
	check("the bowl is ours again", b.boss == 1 and not b.freeze, [b.boss, b.freeze])
	await wait(0.5)
	check("and stands there", b.global_position.y > 0.95 and b.global_position.z > 0.3, b.global_position)
	clock.call("bowl back")
	check("goes away", await until(func() -> bool: return g.who.is_empty(), 60.0), t.state if is_instance_valid(t) else "")
	clock.call("gone")
	print("   ", took[0])


func empty() -> void:
	for t: Traveler in g.who.values():
		if t._holding:
			t.robbed()
		t.queue_free()
	g.who.clear()
	g._meals.clear()
	g._asked.clear()
	g._left.clear()
	await wait(0.3)


## bread, and whatever else one eats from the hand
func _biting() -> void:
	for kind: String in ["loaf_1", "skewer"]:
		var it: Item = k.items.filter(func(o: Item) -> bool: return o.kind == kind)[0] if kind == "loaf_1" else Stand.add(k, kind, Vector3(0.3, 1.01, 0.47))
		var id := it.id
		var whole := it.skin.mesh
		var box := whole.get_aabb().size
		var long := maxf(box.x, box.z)
		var t := guest()
		put(it, Vector3(0.3, 1.003, 0.47))
		check(kind + ": comes for it", await until(func() -> bool: return t._holding, 20.0), t.state)
		check(kind + ": shows a face", await until(func() -> bool: return t.face.shown != "", 8.0))
		var now := it.skin.mesh.get_aabb().size
		check(kind + ": a bite is gone", Ware.eaten(it) > 0.1 and maxf(now.x, now.z) < long * 0.93 and whole.get_aabb().size == box, [Ware.eaten(it), now, box])
		var apart := 0.0
		var last := 0.0
		var back := false
		while is_instance_valid(it) and t.state in ["tasting", "tasted", "settling", "eating"]:
			await get_tree().process_frame
			if is_instance_valid(it) and t._holding:
				apart = maxf(apart, (t.global_transform * t.puppet.joint("hand_R")).distance_to(it.global_transform * (Ware.shape(it).to as Vector3)))
				back = back or Ware.eaten(it) < last
				last = Ware.eaten(it)
		check(kind + ": stays in its hand", apart < 0.24, apart)      # from the wrist to the middle of it: a tall one with a big hand comes to 0.224
		check(kind + ": only gets less", not back and last > 0.8, last)
		check(kind + ": is gone when it is eaten", await until(func() -> bool: return k.thing(id) == null, 20.0) and not t._holding, t.state)          # some take a nap first
		check(kind + ": and off it goes, there is nothing to bring back", await until(func() -> bool: return t.state == "leaving", 5.0), t.state)
		await empty()
	# a loaf in the bread basket isn't served, and nobody eats the board
	var basket: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "basket")[0]
	var loaf: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "loaf_2")[0]
	put(basket, Vector3(0.0, 1.003, 0.40))
	put(loaf, Vector3(0.0, 1.03, 0.40))
	var t2 := guest()
	await wait(3.0)
	check("nobody takes bread out of the basket", t2.state == "waiting", t2.state)
	# taken back half eaten
	put(loaf, Vector3(0.6, 1.003, 0.47))
	await until(func() -> bool: return t2.face.shown != "", 20.0)
	var h := hold(loaf)
	await wait(0.3)
	check("a cook gets it back with the bite in it", not t2._holding and Ware.eaten(loaf) > 0.1, Ware.eaten(loaf))
	k.release(h)
	put(loaf, Vector3(0.6, 1.003, 0.47))
	await wait(3.0)
	check("nobody wants a bitten loaf", not g._meals.has(g.who.keys()[0]) if g.who else false, t2.state)
	g.unpack(g.pack())
	await wait(0.2)
	check("a late friend sees the bite", loaf.skin.mesh != loaf.get_meta("whole"))
	await empty()


## a bowl with only pieces in it, and a plate with a heap
func _scooping() -> void:
	var b := bowl(4)
	var nuts := k.items.filter(func(o: Item) -> bool: return o.kind == "walnut")
	put(b, Vector3(0.3, 1.003, 0.47))
	for i in nuts.size():
		put(nuts[i], Vector3(0.3 + 0.02 * cos(i * 2.4), 1.03 + 0.012 * i, 0.47 + 0.02 * sin(i * 2.4)))
	var ids := nuts.map(func(o: Item) -> int: return o.id)
	var t := guest()
	check("comes for the pieces", await until(func() -> bool: return t._holding, 25.0), t.state)
	var full := b.cargo.size()
	check("it scoops them", await until(func() -> bool: return t.how == "scoop", 3.0), t.how)
	var carried := false
	while is_instance_valid(t) and t.state not in ["returning", "leaving"]:
		await get_tree().process_frame
		for o in t._bits:
			carried = carried or (is_instance_valid(o) and o.global_position.y > b.global_position.y + 0.15)
	check("its fingers bring them up", full > 5 and carried, full)
	check("all are eaten", ids.filter(func(i: int) -> bool: return k.thing(i) != null).size() <= nuts.size() - full and b.cargo.is_empty(), b.cargo.size())
	check("it brings the bowl back", await until(func() -> bool: return not t._holding, 25.0) and is_instance_valid(b), t.state)
	await empty()
	var plate := Stand.add(k, "plate", Vector3(0.3, 1.003, 0.47))
	t = guest()
	await until(func() -> bool: return t.face.shown != "", 25.0)
	var some := Ware.eaten(plate)
	check("the heap gets smaller", some > 0.05 and some < 0.5, some)
	check("until it is empty", await until(func() -> bool: return t.state == "returning", 40.0) and Ware.eaten(plate) > 0.95, [t.state, Ware.eaten(plate)])
	await until(func() -> bool: return not t._holding, 25.0)
	await empty()
	k.remove_item(plate.id)


## What travelers ask of the parts of the kitchen is asked with so many words. A part that uses the same word for something else stops
## a traveler in the middle of a meal. Two parts once had a `handful` with other arguments
func _same_words() -> void:
	for word: Array in [["eats", 1], ["eaten_from", 2], ["fish_on", 1], ["handful", 1]]:
		var other := k.parts.filter(func(p: Node) -> bool: return p.has_method(word[0]) and p.get_method_argument_count(word[0]) != word[1])
		check(word[0] + " means the same to all", other.is_empty(), other)


## a kebab on a plate or in a bowl: bit by bit, never whole between two fingers
func _long_pieces() -> void:
	var grill := Stand.SomeRolls.new()
	k.add_child(grill)
	k.parts.append(grill)
	var dish := Stand.add(k, "dish", Vector3(0.3, 1.003, 0.47))
	for it: Item in [dish, bowl(3)]:
		put(it, Vector3(0.3, 1.003, 0.47))
		var one := Stand.add(k, "long_one", Vector3(0.3, 1.04, 0.47)) as Stand.SomeLongOne
		var number := one.id
		await wait(1.0)
		var t := guest()
		check(it.kind + ": comes for it", await until(func() -> bool: return t._holding and t.bowl == it, 25.0) and it.cargo.has(one), [t.state, it.cargo.size()])
		check(it.kind + ": with its fingers", await until(func() -> bool: return t.how == "scoop" and t._lump != null, 12.0) and t._bits.is_empty(), [t.how, t._bits.size()])
		var whole := false
		var steps := [0.0]
		while is_instance_valid(t) and t.state not in ["returning", "leaving"]:
			await get_tree().process_frame
			whole = whole or t._bits.has(one)
			if is_instance_valid(one) and one.least > steps[-1]:
				steps.append(one.least)
		check(it.kind + ": bit by bit", not whole and steps.size() > 4 and steps[-1] > 0.95, steps)
		check(it.kind + ": it is gone", await until(func() -> bool: return not t._holding, 25.0) and k.thing(number) == null and it.cargo.is_empty(), t.state)
		await empty()
		put(it, Vector3(-0.9, 1.003, 0.10))
	k.parts.erase(grill)
	grill.queue_free()
	k.remove_item(dish.id)


## a friend who came while it ate is a second behind: the host is done, here it still chews. Its last face shows all the same
func _behind() -> void:
	for way: Array in [["all", "pleased"], ["bounce", "delighted"], ["half", "salty"]]:
		var t := guest()
		var b := bowl()
		fill(b)
		put(b, Vector3(0.3, 1.003, 0.47))
		if not await until(func() -> bool: return t.state == "eating", 60.0):
			check("eats, " + way[0], false, t.state)
			continue
		t.eats = way[0]
		t.why = "salty"
		await wait(0.5)
		g._done(g.who.find_key(t), 0.3, true, false)
		check("its last face, " + way[0], t.face.shown == way[1] and t.state == "returning", [t.face.shown, t.state])
		await until(func() -> bool: return g.who.is_empty(), 60.0)
		k.tidy()


## rice, dolma: only their own part knows what lies on a plate or in a bowl
func _of_another_part() -> void:
	var rolls := Stand.SomeRolls.new()
	k.add_child(rolls)
	k.parts.append(rolls)
	var dish := Stand.add(k, "dish", Vector3(0.3, 1.003, 0.47))
	check("an empty plate is nothing to eat", g.food_in(dish).is_empty() and g.food_in(bowl(3)).is_empty(), [g.food_in(dish), g.food_in(bowl(3))])
	var t := guest()
	await until(func() -> bool: return t.state == "waiting", 20.0)
	await wait(1.5)
	check("nobody takes an empty plate", t.state == "waiting" and dish.holders.is_empty() and not t._holding, t.state)
	for it: Item in [dish, bowl(3)]:
		if it != dish:
			put(it, Vector3(0.3, 1.003, 0.47))
			t = guest()
		rolls.on[it.id] = 6
		rolls.fetched = 0
		check(it.kind + ": there is something on it", g.food_in(it).get("alone", false) and g.food_in(it).parts.has("carrot"), g.food_in(it))
		check(it.kind + ": comes for it", await until(func() -> bool: return t._holding and t.bowl == it, 25.0), t.state)
		check(it.kind + ": with its fingers", await until(func() -> bool: return t.how == "scoop" and rolls.fetched == 1, 10.0), [t.how, rolls.fetched])
		check(it.kind + ": it gets less", await until(func() -> bool: return rolls.least.get(it.id, 0.0) > 0.1 and rolls.least[it.id] < 0.5, 5.0), rolls.least)
		check(it.kind + ": until nothing is left", await until(func() -> bool: return t.state == "returning", 40.0) and rolls.on[it.id] == 0 and rolls.fetched == 6, [t.state, rolls.on, rolls.fetched])
		await until(func() -> bool: return not t._holding, 25.0)
		await wait(0.3)
		check(it.kind + ": and empty it stays", g.food_in(it).is_empty(), g.food_in(it))
		if it != dish:
			rolls.on[it.id] = 3
			check("a bowl can be filled again", Ware.eaten(it) == 0.0 and not g.food_in(it).is_empty(), Ware.eaten(it))
		await empty()
	k.parts.erase(rolls)
	rolls.queue_free()
	k.remove_item(dish.id)


## one big fish for all of them, on the low table, and on the counter
func _together() -> void:
	var fishery := Stand.SomeFishery.new()
	k.add_child(fishery)
	k.parts.append(fishery)
	var low := Stand.low_table(k)
	var tray := Stand.add(k, "big_tray", Vector3(2.06, 0.622, 3.93))
	var there := Vector2(2.06, 3.93)
	var e := evening({face = "pleased", eats = "all", coins = 3, line = ""})
	fishery.raw = 1.0
	var fish := fishery.lay(tray)
	var five: Array[Traveler] = []
	var all := Figure.travelers().filter(func(n: String) -> bool: return Figure.of(n, "juts") == 0.0)      # beside the one with the light there is less room, see below
	all.shuffle()
	for i in 5:
		g.next_kind = all[i]
		five.append(guest())
	await wait(5.0)
	check("nobody wants it raw", five.all(func(t: Traveler) -> bool: return t.state == "waiting"), five.map(func(t: Traveler) -> String: return t.state))
	fishery.raw = 0.0
	var c := k.my_cook()
	var was := c.place
	var flat := k.flat
	k.flat = null
	c.place = Vector2(1.56, 3.52)
	c.hands[0].aim = Transform3D(Basis(), tray.global_position + Vector3(-0.1, 0.2, 0))
	g._alone.clear()
	await wait(5.0)
	check("nor while a cook's hand is at it", five.all(func(t: Traveler) -> bool: return t.state == "waiting"), [five.map(func(t: Traveler) -> String: return t.state), c.hands[0].global_position])
	c.place = was
	c.hands[0].aim.origin = Vector3(0, 1.3, 0)
	k.flat = flat
	await wait(3.0)
	var at_it := func() -> Array: return five.filter(func(t: Traveler) -> bool: return not t.feast.is_empty())
	check("then four of them come, one after the other", await until(func() -> bool: return at_it.call().size() == 4, 12.0), at_it.call().size())
	check("they kneel down round it", await until(func() -> bool: return at_it.call().filter(func(t: Traveler) -> bool: return t.kneeling >= 1.0).size() == 4, 25.0), five.map(func(t: Traveler) -> String: return t.state))
	var four: Array = at_it.call()
	var fifth: Traveler = five.filter(func(t: Traveler) -> bool: return t not in four)[0]
	check("there is no fifth place", fifth.state == "waiting", fifth.state)
	for a: Traveler in four:
		var p := Vector2(a.global_position.x, a.global_position.z)
		check("beside the table, not in it", low.gap(p) > 0.25 and p.distance_to(there) < 1.05, [low.gap(p), p])
		check("not in the fire and not in a log", Paths.open(p, 0.20), p)
		check("both knees on the ground", [0, 1].all(func(s: int) -> bool: return absf(a.puppet.joint(["knee_R", "knee_L"][s]).y) < 0.16), [a.kind, a.puppet.joint("knee_R"), a.puppet.joint("knee_L")])
		for b: Traveler in four:
			check("with room between them", a == b or a.global_position.distance_to(b.global_position) > 0.45, a.global_position.distance_to(b.global_position))
	check("each of them says what it thinks", await until(func() -> bool: return four.all(func(t: Traveler) -> bool: return t.why == "pleased"), 10.0) and e.asked == 4, e.asked)
	# their fingers really are at the fish when a piece comes off
	var worst := [0.0]
	var deep := [0.0, ""]
	var looks := func() -> void:
		var now := touching(four, Vector2(0.48, 0.96))           # there their arms cross over the fish
		if now[0] > deep[0]:
			deep.assign(now)
	get_tree().process_frame.connect(looks)
	for a: Traveler in four:
		a.pulls.connect(func(place: Vector2) -> void: worst[0] = maxf(worst[0], (a.global_transform * a.puppet.joint("hand_R")).distance_to(fish.global_transform * fish.flat_spot(place))))
	check("all of them get up again", await until(func() -> bool: return four.all(func(t: Traveler) -> bool: return t.kneeling == 0.0), 60.0), four.map(func(t: Traveler) -> String: return t.state))
	get_tree().process_frame.disconnect(looks)
	check("nobody in anybody else meanwhile", deep[0] < 0.02, deep)
	check("the hand was at the fish each time", worst[0] > 0.0 and worst[0] < 0.24, worst)
	check("seven handfuls each", fishery.bites.size() >= 28 and fishery.bites.size() < 32, fishery.bites.size())
	print("    a fish for four: %.2f left" % fish.left())
	check("then it is the fifth one's turn", await until(func() -> bool: return not fifth.feast.is_empty(), 10.0), fifth.state)
	check("all four pay", await until(func() -> bool: return four.all(func(t: Traveler) -> bool: return t.number in e.paid), 40.0), e.paid)
	check("the tray stays where it is", tray.global_position.distance_to(Vector3(2.06, 0.622, 3.93)) < 0.03 and tray.holders.is_empty(), tray.global_position)
	# somebody carries it away from under its nose
	check("it eats", await until(func() -> bool: return fifth.state == "sharing" and fifth.why != "", 20.0), fifth.state)
	put(tray, Vector3(0.9, 1.003, -0.2))
	check("taken away: it notices", await until(func() -> bool: return fifth.state in ["waiting", "robbed", "rising"] and fifth.feast.is_empty() or fifth.state == "leaving", 20.0), [fifth.state, fifth.feast])      # up from its knees, and back to its seat, however far that is
	check("and doesn't kneel there for ever", await until(func() -> bool: return not is_instance_valid(fifth) or fifth.kneeling == 0.0, 10.0), fifth.state if is_instance_valid(fifth) else "")
	await empty()
	# leaves half of it, or spits
	for how: String in ["half", "spits"]:
		fish.gone = 0
		put(tray, Vector3(2.06, 0.622, 3.93))
		e.says = {face = {half = "bland", spits = "burnt"}[how], eats = how, coins = 1 if how == "half" else 0, line = ""}
		var t := guest()
		check(how + ": gets up again", await until(func() -> bool: return t.state == "sharing", 25.0) and await until(func() -> bool: return t.kneeling == 0.0, 40.0), t.state)
		check(how + ": so many handfuls", fish.gone == {half = 4, spits = 1}[how], fish.gone)
		check(how + ": pays or doesn't", await until(func() -> bool: return not is_instance_valid(t) or t.state == "leaving", 40.0) and (t.number in e.paid) == (how == "half"), e.paid)
		await empty()
	# on the counter: they stand
	e.says = {face = "delighted", eats = "bounce", coins = 5, line = ""}
	fish.gone = 0
	put(tray, Vector3(0.35, 1.003, 0.30))
	var up := guest()
	check("at the counter it stands", await until(func() -> bool: return up.state == "sharing", 25.0) and up.kneeling == 0.0 and up.global_position.z > 0.6, [up.state, up.global_position])
	check("and pays there", await until(func() -> bool: return up.number in e.paid, 60.0), [up.state, e.paid])
	await empty()
	# a friend who comes in the middle of it
	e.says = {face = "pleased", eats = "all", coins = 3, line = ""}
	put(tray, Vector3(2.06, 0.622, 3.93))
	# the one with the light on a long tip is the first, and others come beside it
	g.next_kind = "lantern"
	var few: Array[Traveler] = [guest()]
	await until(func() -> bool: return few[0].kneeling >= 1.0, 20.0)
	for i in 3:
		g.next_kind = all[i]
		few.append(guest())
	deep.assign([0.0, ""])
	var more := [0]
	var at_once := func() -> void:
		var now := touching(few, Vector2(0.48, 0.96))
		if now[0] > deep[0]:
			deep.assign(now)
		more[0] = maxi(more[0], few.filter(func(t: Variant) -> bool: return is_instance_valid(t) and t.kneeling >= 1.0).size())
	get_tree().process_frame.connect(at_once)
	await until(func() -> bool: return few[0].state == "paying", 60.0)
	get_tree().process_frame.disconnect(at_once)
	check("somebody else kneels at the table of the one with the light", more[0] >= 2, more[0])
	check("and its light is in nobody", deep[0] < 0.02, deep)
	await empty()
	# every kind reaches it from every place
	var reach := {}
	var kinds: Array = Array(OS.get_environment("KIND").split(",")) if OS.has_environment("KIND") else Figure.travelers()      # KIND=dune,leaf: these, for those from far away
	for kind: String in kinds:
		for i in 4:
			fish.gone = 0
			g._alone.clear()
			var others := []
			for o in i:                                             # the places before it are taken
				others.append(Feast.place(k, tray, others))
			g.next_kind = kind
			var t := guest()
			await wait(0.1)
			var here := Feast.place(k, tray, others, t.puppet.arm_length(), Figure.of(kind, "juts"))
			if here.is_empty() and Figure.of(kind, "juts") > 0.0 and i > 0:      # it waits for its turn
				await empty()
				continue
			t.stand_at(here.at, 0.0)
			g._gather(t.number, tray.id, here)
			var far := [0.0]
			t.pulls.connect(func(place: Vector2) -> void: far[0] = maxf(far[0], (t.global_transform * t.puppet.joint("hand_R")).distance_to(fish.global_transform * fish.flat_spot(place))))
			await until(func() -> bool: return fish.gone >= 3, 25.0)
			reach["%s %d" % [kind, i]] = snappedf(far[0], 0.01)
			await empty()
	check("every kind reaches it from every place", reach.values().all(func(d: float) -> bool: return d > 0.0 and d < 0.19), reach)
	for at in ["gathering", "gathered", "sharing", "rising"]:
		fish.gone = 0
		var t := guest()
		var told: Callable = func() -> void: pass
		if at == "gathered":                                       # that one is over at once: ask in the same moment
			t.gathered.connect(func() -> void: told.call())
		if not await until(func() -> bool: return t.state == at or at == "gathered" and t.state == "sharing", 60.0):
			check("gets as far as " + at, false, t.state)
			continue
		if at != "gathered":
			await wait(0.4)
		var spot := t.spot
		var knees := t.kneeling
		at = t.state
		g.unpack(g.pack())
		await wait(0.1)
		var u: Traveler = g.who.values()[0]
		check("a late friend sees it at the same place while " + at, u != t and u.spot.distance_to(spot) < 0.35, [u.spot, spot])
		check("on its knees or not while " + at, at == "rising" or at == "gathering" or u.kneeling >= knees - 0.01, [u.kneeling, knees])
		var n := u.number
		check("goes on from " + at, await until(func() -> bool: return g.who.is_empty(), 150.0) and n in e.paid, [u.state if is_instance_valid(u) else "", e.paid])
		await empty()
	e.free()
	k.parts.erase(fishery)
	fishery.queue_free()
	k.remove_item(tray.id)
	k.tables.erase(low)
	low.queue_free()


## how deep two of these are in each other now, metres, and who. `arms`: between these heights their arms may cross, over what they share
func touching(some: Array, arms := Vector2.ZERO) -> Array:
	var out := [0.0, ""]
	if Engine.get_process_frames() % 6 != 0:                         # that is a lot of work
		return out
	var fills := some.filter(func(t: Variant) -> bool: return is_instance_valid(t) and t.visible).map(func(t: Traveler) -> Bulk: return Bulk.new(t))
	var cross := Vector2i(roundi(arms.x / Bulk.BAND), roundi(arms.y / Bulk.BAND))      # (not int(): 0.84 / 0.12 is a little less than 7)
	for i in fills.size():
		for j in range(i + 1, fills.size()):
			var d := Bulk.deep(fills[i], fills[j], cross)
			if d.x > out[0]:
				out = [d.x, "%s %s (%s) and %s %s (%s), %.2f m up" % [fills[i].t.kind, fills[i].t.state, fills[i].towards(fills[j], int(d.y)), fills[j].t.kind, fills[j].t.state, fills[j].towards(fills[i], int(d.y)), d.y * Bulk.BAND]]
	return out


func evening(says: Dictionary) -> Stand.SomeTill:
	var e := Stand.SomeTill.new()
	e.says = says
	k.add_child(e)
	return e


func served(kind := "bowl") -> Item:
	var it: Item = k.items.filter(func(o: Item) -> bool: return o.kind == kind and Ware.eaten(o) == 0.0 and not nutty(o))[0]
	if kind == "bowl":
		fill(it)
	put(it, Vector3(0.3, 1.003, 0.47))
	return it


## its wish to the counter first, then to the fire; and coins when it has eaten
func _slip_and_coins() -> void:
	var e := evening({face = "salty", eats = "all", coins = 4, line = ""})
	var n := g.call_one()
	var t: Traveler = g.who[n]
	check("comes to the counter first", await until(func() -> bool: return t.state == "ordering", 40.0), t.state)
	var there := e.slip_place(n)
	check("stands before the place for its slip", absf(t.spot.x - there.origin.x) < 0.05 and absf(t.spot.z - Traveler.BEFORE) < 0.05, t.spot)
	check("with the paper in its hand", t._sheet == e.paper_of(n) and e.paper_of(n).global_position.distance_to(t.global_transform * t.puppet.joint("hand_R")) < 0.25)
	check("lays it down", await until(func() -> bool: return e.laid == ([n] as Array[int]), 3.0), e.laid)
	check("there", e.paper_of(n).global_position.distance_to(there.origin) < 0.004)
	var far := (t.global_transform * t.puppet.joint("hand_R")).distance_to(there.origin)
	check("its hand was there too", far < 0.20, far)
	check("then it sits down", await until(func() -> bool: return t.state == "waiting", 25.0) and t.sitting >= 1.0, t.state)
	var b := served()
	check("comes for its bowl", await until(func() -> bool: return t._holding, 20.0), t.state)
	check("asks once how it tastes, and shows it", await until(func() -> bool: return t.face.shown == "salty", 9.0) and e.asked == 1, [t.face.shown, e.asked])
	check("eats all of it", await until(func() -> bool: return t.state == "returning", 60.0) and soup.dish[b.id].amount < 0.05, [t.state, soup.dish[b.id]])
	check("puts the bowl next to its slip", await until(func() -> bool: return not t._holding, 20.0) and absf(b.global_position.x - there.origin.x) < 0.3, b.global_position)
	check("pays", await until(func() -> bool: return e.paid == ([n] as Array[int]), 5.0), [t.state, e.paid])
	far = (t.global_transform * t.puppet.joint("hand_R")).distance_to(e.coins_place(n))
	check("out of its hand", far < 0.20, far)
	check("and goes", await until(func() -> bool: return t.state == "leaving", 4.0), t.state)
	await empty()
	# bread: nothing to bring back, but it still pays
	var it := served("loaf_1")
	t = guest()
	await until(func() -> bool: return t._holding, 20.0)
	check("comes back only to pay for its bread", await until(func() -> bool: return e.paid.size() == 2, 60.0) and absf(t.spot.z - Traveler.BEFORE) < 0.05, [t.state, t.spot])
	check("nothing in its hands", not t._holding and not is_instance_valid(it))
	await empty()
	# no coins: no gesture either
	e.says = {face = "bland", eats = "half", coins = 0, line = ""}
	served("bowl")
	t = guest()
	check("half eaten and not paid", await until(func() -> bool: return t.state == "leaving", 80.0) and e.paid.size() == 2, [t.state, e.paid])
	await empty()
	e.free()


## spits it out, leaves half of it, eats it up, or eats it up and hops
func _how_much() -> void:
	var e := evening({})
	var spat := [0]
	g.next_kind = "wanderer"                                # the sleeper naps after the best ones, and has more faces
	for how: String in ["spits", "half", "all", "bounce"]:
		e.says = {face = {spits = "burnt", half = "sour", all = "pleased", bounce = "delighted"}[how], eats = how, coins = 0, line = ""}
		var b := served()
		var t := guest()
		t.spits.connect(func() -> void: spat[0] += 1)
		await until(func() -> bool: return t.state == "tasting", 20.0)
		var faces: Array[String] = []
		var highest := 0.0
		var began := Engine.get_process_frames()
		while t.state != "leaving" or t.sitting == 0.0 and t._jump >= 0.0 or t.state == "leaving" and not t.walking():
			await get_tree().process_frame
			highest = maxf(highest, minf(t._up, 1.0))
			if t.face.shown and (faces.is_empty() or faces[-1] != t.face.shown):
				faces.append(t.face.shown)
			if Engine.get_process_frames() - began > 6000:
				break
		var left: float = soup.dish[b.id].amount
		print("    %s: %s, %.2f left of 0.80, %.0f s" % [how, faces, left, (Engine.get_process_frames() - began) / 60.0])
		check(how + ": first why, then how much", faces == ({spits = ["burnt"], half = ["sour"], all = ["pleased"], bounce = ["delighted"]}[how] as Array), faces)
		check(how + ": so much is left", {spits = left > 0.4 and left < 0.6, half = left > 0.15 and left < 0.45}.get(how, left < 0.05), left)
		check(how + ": spits once or not at all", spat[0] == 1, spat)
		check(how + ": hops or doesn't", (highest > 0.10) == (how == "bounce"), highest)
		var next := guest()
		await wait(1.5)
		check(how + ": nobody else takes what is left", next.state == "waiting", next.state)
		await empty()
	# half a bread comes back
	e.says = {face = "bland", eats = "half", coins = 0, line = ""}
	var it := served("loaf_2")
	var t2 := guest()
	check("half a bread lies on the counter again", await until(func() -> bool: return t2.state == "leaving", 80.0) and is_instance_valid(it) and it.global_position.y > 0.99 and Ware.eaten(it) > 0.3 and Ware.eaten(it) < 0.7, [t2.state, Ware.eaten(it)])
	await empty()
	e.free()
	g.next_kind = ""


## nods off when it takes long; food wakes it
func _asleep() -> void:
	var t := guest()
	t.waited = Traveler.LATE + 1.0
	check("falls asleep", await until(func() -> bool: return t.asleep, 20.0), t.state)
	check("shows it", t.face.shown == "asleep" and t.state == "waiting", [t.face.shown, t.state])
	await wait(6.0)
	check("goes on sleeping", t.asleep and t.face.shown == "asleep")
	var was := g.pack()
	check("a friend who comes now sees it asleep soon", was.who[0][13] > Traveler.LATE)
	served()
	check("wakes up for food", await until(func() -> bool: return not t.asleep and t.face.shown == "", 3.0), [t.asleep, t.face.shown])
	check("and gets it", await until(func() -> bool: return t._holding, 20.0), t.state)
	await empty()
	# from a cook's hand
	var flat := k.flat
	k.flat = null
	t = guest()
	t.waited = Traveler.LATE + 1.0
	await until(func() -> bool: return t.asleep, 20.0)
	var b := bowl(3)
	fill(b)
	var h := hold(b)
	h.aim = Transform3D(Basis(), t.global_transform * Vector3(0, 1.0, -1.0)) * h.grip
	check("wakes up when a cook comes with a bowl", await until(func() -> bool: return not t.asleep and t.face.shown == "", 3.0), [t.asleep, t.face.shown])
	h.aim = Transform3D(Basis(), g.wants_at(t)) * h.grip
	check("and takes it", await until(func() -> bool: return t._holding, 3.0), t.state)
	k.flat = flat
	await empty()


func tea(at: Vector3) -> Item:
	var it := Stand.add(k, "glass", at)
	soup.dish[it.id] = {amount = 0.8, heat = 0.6, parts = {tea = 0.9, sugar = 0.1}}
	return it


## soup first, then a glass of tea: the saucer stays in the left hand, the glass goes up without it, and all of it comes back together
func _tea() -> void:
	var b := bowl()
	fill(b)
	var t := guest()
	var glass := tea(Vector3(-1.4, 1.008, -0.2))
	put(b, Vector3(0.3, 1.003, 0.47))
	check("has the soup", await until(func() -> bool: return t._holding, 20.0), t.state)
	check("stays, because there is tea", await until(func() -> bool: return t.state == "staying", 60.0), t.state)
	check("sits down again with empty hands", await until(func() -> bool: return t.state == "waiting", 20.0) and not t._holding, t.state)
	check("one empty hood does not ask for the same twice", t.had == (["bowl"] as Array[String]), t.had)
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	await wait(3.0)
	check("no second soup", t.state == "waiting", t.state)
	put(glass, Vector3(0.6, 1.008, 0.47))
	check("comes for the tea", await until(func() -> bool: return t._holding, 20.0) and t.bowl == glass, t.state)
	var saucer := glass.find_child("saucer", true, false) as Node3D
	var spoon := glass.find_child("spoon", true, false) as Node3D
	var rest := glass.global_transform.affine_inverse() * saucer.global_transform
	var lifted := 0.0
	var stirred := 0.0
	var turned := 0.0
	while t.face.shown == "" and t._holding:
		await get_tree().process_frame
		if t.bowl == null:
			break
		var from := glass.global_transform.affine_inverse() * saucer.global_transform
		lifted = maxf(lifted, from.origin.distance_to(rest.origin))
		turned = maxf(turned, saucer.global_basis.y.angle_to(Vector3.UP))
		stirred = maxf(stirred, (glass.global_transform.affine_inverse() * spoon.global_transform).basis.z.normalized().y)
	check("it stirs", stirred > 0.8, stirred)
	check("the glass goes up without the saucer", lifted > 0.18, lifted)
	check("the saucer stays level", turned < 0.25, turned)
	var began := Engine.get_process_frames()
	check("drinks it slowly by the fire", await until(func() -> bool: return t.state == "returning", 90.0), t.state)
	print("    a glass of tea takes %.0f s" % ((Engine.get_process_frames() - began) / 60.0))
	check("the glass is empty", soup.dish[glass.id].amount < 0.05, soup.dish[glass.id])
	check("brings it back", await until(func() -> bool: return not t._holding, 25.0), t.state)
	await wait(0.3)
	var after := glass.global_transform.affine_inverse() * saucer.global_transform
	check("on its saucer", after.origin.distance_to(rest.origin) < 0.001 and glass.global_position.y > 0.99, [after.origin, rest.origin, glass.global_position])
	check("then it goes", await until(func() -> bool: return g.who.is_empty(), 60.0))
	k.remove_item(glass.id)
	# only tea: stays for something to eat, but not for ever
	soup.dish.erase(b.id)
	t = guest()
	glass = tea(Vector3(0.6, 1.008, 0.47))
	await until(func() -> bool: return t.had.size() > 0, 120.0)
	check("this one had only a tea", t.had == (["glass"] as Array[String]), t.had)
	await until(func() -> bool: return t.state == "waiting", 40.0)
	check("after a tea it stays for something to eat", t.state == "waiting" and t.stays > 50.0, [t.state, t.stays])
	t.stays = 0.5
	check("and goes when nothing comes", await until(func() -> bool: return t.state == "leaving", 5.0), t.state)
	await empty()
	k.remove_item(glass.id)


## a cook comes round with a tray: everyone takes a glass, the others stay on it
func _from_the_tray() -> void:
	var flat := k.flat
	k.flat = null
	var tray := Stand.add(k, "tray", Vector3(0.0, 1.2, 1.0))
	var glasses: Array[Item] = []
	for i in 3:
		glasses.append(tea(Vector3(cos(TAU * i / 3.0) * 0.11, 1.222, 1.0 + sin(TAU * i / 3.0) * 0.11)))
	await get_tree().physics_frame
	var one := guest()
	var two := guest()
	await wait(0.5)
	var h := hold(tray)
	check("the glasses ride along", tray.cargo.size() + tray.train.size() == 3, [tray.cargo.size(), tray.train.size()])
	for t: Traveler in [one, two]:
		var from := tray.global_position
		var to := g.wants_at(t)
		var s := 0.0
		while not t._holding and s < 6.0:
			await get_tree().process_frame
			s += 1.0 / 60.0
			h.aim = Transform3D(Basis(), from.lerp(to, minf(1.0, s / 1.5))) * h.grip
		check("takes a glass off the tray", t._holding and t.bowl in glasses, t.state)
	check("each has its own", one.bowl != two.bowl)
	check("one is left on it", tray.cargo.size() + tray.train.size() == 1, tray.cargo.size() + tray.train.size())
	check("in the cook's hands", h.held == tray)
	await wait(1.0)
	check("theirs go with them", one.bowl.global_position.distance_to(one.global_transform * one.puppet.joint("chest")) < 0.7 and two.bowl.global_position.distance_to(two.global_transform * two.puppet.joint("chest")) < 0.7)
	k.release(h)
	await empty()
	for o: Item in glasses + ([tray] as Array[Item]):
		k.remove_item(o.id)
	k.flat = flat


## the same with the real soup: `-- _real_soup`, alone
func _real_soup() -> void:
	var real: Node = k.get_node("Liquids")
	var b := bowl()
	real.brews[b.id] = Brew.new({"broth": Hollow.of(b).room * 0.04}, 90.0)
	check("a few drops from the bowl beside it are no meal", g.food_in(b).is_empty(), g.food_in(b))
	for degrees: float in [60.0, 97.0]:
		real.brews[b.id] = Brew.new({"broth": Hollow.of(b).room * 0.6, "onion": Hollow.of(b).room * 0.1}, degrees)
		put(b, Vector3(0.3, 1.003, 0.47))
		var t := guest()
		check("comes for the real soup", await until(func() -> bool: return t._holding, 20.0), t.state)
		check("tastes it", await until(func() -> bool: return t.face.shown != "", 10.0), real.taste(b))
		print("   ", degrees, " degrees: ", t.face.shown, "  ", real.taste(b))
		var full: float = real.taste(b).get("amount", 0.0)
		check("eats up", await until(func() -> bool: return t.state == "returning", 40.0), t.state)
		check("the real bowl is empty", full > 0.3 and real.taste(b).get("amount", 0.0) < 0.05, [full, real.taste(b)])
		check("brings it back", await until(func() -> bool: return not t._holding, 25.0), t.state)
		await until(func() -> bool: return g.who.is_empty(), 40.0)


## a pack goes along with the back, a helmet is lifted for drinking and comes down again, a face of its own is used
func _extras() -> void:
	g.figure = func(_kind: String) -> Skeleton3D:
		var sk := StandIn.build()
		for x in [["pack", "chest", Vector3(0, 0.05, 0.2)], ["helm", "head", Vector3(0, 0.05, 0)], ["visor", "helm", Vector3(0, 0.1, -0.1)]]:
			var i := sk.add_bone(x[0])
			sk.set_bone_parent(i, sk.find_bone(x[1]))
			sk.set_bone_rest(i, Transform3D(Basis(), x[2]))
		sk.reset_bone_poses()
		var q := QuadMesh.new()
		q.size = Vector2(0.2, 0.1)
		q.center_offset = Vector3(0, 0.15, -0.12)
		sk.set_meta("face", q)
		return sk
	var t := guest()
	var sk: Skeleton3D = t.puppet.bones
	check("its own face, at the helmet", t.face.mesh.get_aabb().size.y < 0.11 and t.face.position.distance_to(Vector3(0, -0.05, 0)) < 0.001 and t.face.get_parent().bone_name == "helm")
	var b := bowl()
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	var off := 0.0
	var open := 0.0
	var turned := 0.0
	while t.state not in ["tasted", "settling"]:
		await get_tree().process_frame
		var chest := sk.get_bone_global_pose(sk.find_bone("chest"))
		var pack := sk.get_bone_global_pose(sk.find_bone("pack"))
		off = maxf(off, pack.origin.distance_to(chest * Vector3(0, 0.05, 0.2)))
		turned = maxf(turned, pack.basis.get_rotation_quaternion().angle_to(chest.basis.get_rotation_quaternion()))
		open = maxf(open, sk.get_bone_pose_position(sk.find_bone("helm")).y - 0.05)
	check("the pack stays on the back", off < 0.002 and turned < 0.01, [off, turned])
	check("the helmet goes up to drink", absf(open - 0.10) < 0.005, open)
	check("and comes down again", absf(sk.get_bone_pose_position(sk.find_bone("helm")).y - 0.05) < 0.001 and t.puppet.visor == 0.0)
	t.robbed()
	g.figure = Figure.build


## a lantern hangs down whatever its hook does
func _a_lantern() -> void:
	g.figure = func(_kind: String) -> Skeleton3D:
		var sk := StandIn.build()
		for x in [["tip", "head", Vector3(0, 0.25, 0.2)], ["lantern", "tip", Vector3(0, -0.02, 0.1)]]:
			var i := sk.add_bone(x[0])
			sk.set_bone_parent(i, sk.find_bone(x[1]))
			sk.set_bone_rest(i, Transform3D(Basis(), x[2]))
		sk.reset_bone_poses()
		return sk
	var t := guest()
	var sk: Skeleton3D = t.puppet.bones
	var b := bowl()
	fill(b, 0.95)
	put(b, Vector3(0.3, 1.003, 0.47))
	var leans := 0.0
	var time := 0.0
	while t.state not in ["done", "returning"] and time < 60.0:
		await get_tree().process_frame
		time += 1.0 / 60.0
		var down := (t.global_basis * sk.get_bone_global_pose(sk.find_bone("lantern")).basis * Vector3.DOWN).normalized()
		leans = maxf(leans, down.angle_to(Vector3.DOWN))
	check("the lantern swings and stays down", leans > 0.03 and leans < 0.9, leans)
	if t._holding:
		t.robbed()
	g.figure = Figure.build


## every real figure at the counter: nothing of it goes through the edge of the cart's roof, whatever the food does to it
func _under_the_roof() -> void:
	var fringe := _fringe()
	var only := OS.get_environment("KIND").split(",", false)                # KIND=dune,leaf: only these
	for kind: String in Figure.travelers() + Figure.far():
		if only and kind not in only:
			continue
		var worst := -9.0
		var when := ""
		for food: Array in [[0.5, 0.0, 0.0], [0.95, 0.0, 0.0], [0.5, 0.0, 0.9]]:
			g.next_kind = kind
			var t := guest()
			var b := bowl()
			fill(b, food[0], food[1], food[2])
			put(b, Vector3(0.3, 1.003, 0.47))
			t.stand_at(Vector3(0.6, 0, 1.75), 0.0)
			var points := _skin(t.puppet.bones)
			var time := 0.0
			while is_instance_valid(t) and t.state not in ["settling", "eating", "returning"] and time < 25.0:
				for i in 4:
					await get_tree().process_frame
				time += 4.0 / 60.0
				if not is_instance_valid(t) or t.state not in ["at_counter", "tasting", "tasted", "giving"]:
					continue
				for bone: int in points:
					var m := t.global_transform * t.puppet.bones.get_bone_global_pose(bone)
					for q: Vector3 in points[bone]:
						var at := m * q
						var i := int(floor(at.x / 0.05))
						if absf(at.z - 1.22) < 0.11 and fringe.has(i) and at.y - fringe[i] > worst:
							worst = at.y - fringe[i]
							when = "%s, %s, %s" % [t.state, t.face.shown, t.puppet.bones.get_bone_name(bone)]
			if is_instance_valid(t):
				if t._holding:
					t.robbed()
				t.queue_free()
			g.who.clear()
			g._asked.clear()
			g._meals.clear()                                         # or the bowl is still the last one's, and nobody comes for it
			g._left.clear()
			k.tidy()
			soup.dish.clear()
			await wait(0.2)
		print("   %-10s %.0f cm %s the fringe (%s)" % [kind, absf(worst) * 100.0, "into" if worst > 0.0 else "below", when])
		check("%s stays below the fringe" % kind, worst < 0.0 and worst > -9.0, worst)      # -9: it never stood there


## friends who run, jump, slide and get shoved: the figure keeps together, stays above the ground, comes to rest, and leaves busy hands alone
func _running_friends() -> void:
	var f := Friends.Friend.new()
	k.add_child(f)
	k.cooks[101] = f
	f.setup(k, 101, 1, false)
	f.p = Vector2(-3, 2.3)
	f.y = -PI / 2
	f.place = f.p
	f.yaw = f.y
	f.head = Vector3(-3, Cook.TALL + Clearing.high(f.p), 2.3)
	var r: Runner = f.runner
	var it := bowl()
	k._hold(101, 0, it.id, Transform3D())
	await wait(0.5)
	var low := 9.0
	var arm := 0.0
	var hips := 9.0
	var broken := 0
	var fly := 0.0
	for speed: float in [1.2, 3.9, 5.6, 9.0]:
		f.top = speed
		f.way.append_array([Vector2(1.5, 2.2), Vector2(1.7, 2.9), Vector2(-2.6, 2.4)])
		var n := 0
		while f.way and n < 900:
			await get_tree().process_frame
			n += 1
			if n == 40:
				f.up = sqrt(2.0 * Stride.FALL * Stride.JUMP)
			if n == 100:
				r.shoved(Vector3(3, 0, 4))
			var p := r.puppet
			for s in 2:
				var side: String = Puppet.SIDES[s]
				var sole := r.transform * p.bones.transform * p.joint("foot_" + side)
				low = minf(low, sole.y - p.ankle * 0.6 - Clearing.high(Vector2(sole.x, sole.z)))
				arm = maxf(arm, (f.hands[s] as Hand).aim.origin.distance_to(f.shoulder(Puppet.SIGN[s])) if s == 1 else 0.0)
			hips = minf(hips, p.joint("hips").y / p.rest[p.at.hips].y)
			fly = maxf(fly, f.air)
			if not r.transform.is_finite() or not p.bones.get_bone_global_pose(p.at.head).is_finite():
				broken += 1
	check("nothing breaks", broken == 0, broken)
	check("feet stay above the ground", low > -0.06, low)
	check("its hips stay up", hips > 0.55, hips)
	check("it jumped", fly > 0.3, fly)
	check("the loose arm is no longer than an arm", arm < 0.80, arm)
	check("the arm with the bowl reaches it", f.arm < 0.95, f.arm)
	check("the hand stays on the bowl", f.apart < 0.03, f.apart)
	await wait(1.6)
	var still := r.puppet.joint("head")
	await wait(0.4)
	check("then it stands still", r.speed < 0.05 and still.distance_to(r.puppet.joint("head")) < 0.02 and r._step[0] < 0.0 and r._step[1] < 0.0, [r.speed, still.distance_to(r.puppet.joint("head"))])
	check("on both feet, under itself", r._sole[0].distance_to(r._home(0, r.yaw)) < 0.08 and r._sole[1].distance_to(r._home(1, r.yaw)) < 0.08, [r._sole, r.spot])
	k._unhold(101, 0)
	k.cooks.erase(101)
	f.queue_free()


## how low the straw in front hangs, every 5 cm along the counter
func _fringe() -> Dictionary:
	var out := {}
	var mesh := Paint.mesh("res://assets/cart/cart.glb", "Cart")
	for v: Vector3 in mesh.get_faces():
		if v.z > 1.10 and v.y > 1.9:
			var i := int(floor(v.x / 0.05))
			for j in [i - 1, i, i + 1]:
				out[j] = minf(out.get(j, 9.0), v.y)
	return out


## the points of a figure, each with the bone that moves it most
func _skin(sk: Skeleton3D) -> Dictionary:
	var out := {}
	for n: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		if not n.skin:
			continue
		for s in n.mesh.get_surface_count():
			var a := n.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var many := bones.size() / maxi(v.size(), 1)
			for i in v.size():
				var top := 0
				for j in many:
					if w[i * many + j] > w[i * many + top]:
						top = j
				var bind := bones[i * many + top]
				var bone := n.skin.get_bind_bone(bind)
				if bone < 0:
					bone = sk.find_bone(n.skin.get_bind_name(bind))
				if not out.has(bone):
					out[bone] = []
				out[bone].append(n.skin.get_bind_pose(bind) * v[i])
	return out


## small, tall and broad ones sit, reach the counter, hold the bowl and get it to their face
func _sizes() -> void:
	for z: Vector2 in [Vector2(1, 1), Vector2(0.80, 0.9), Vector2(1.15, 0.95), Vector2(1.0, 1.35), Vector2(1.08, 0.72)]:
		g.figure = StandIn.build.bind(z.x, z.y)
		g.next_kind = "wanderer"                                   # the lantern one's own gesture, its bowl held far out, is made for its long arms
		var t := guest()
		g.next_kind = ""
		for i in 40:
			await get_tree().process_frame
		var foot := 0.0
		for s in 2:
			foot = maxf(foot, absf(t.puppet.foot[s].origin.y - t.puppet.ankle))
			var knee := t.puppet.joint("knee_" + Puppet.SIDES[s])
			check("feet reach the ground, knees are bent, size %s" % z, foot < 0.03 and knee.y > t.puppet.ankle + 0.2, [foot, knee])
		var b := bowl()
		fill(b)
		put(b, Vector3(0.3, 1.003, 0.47))
		check("takes the bowl, size %s" % z, await until(func() -> bool: return t._holding, 25.0), t.state)
		var far := 0.0
		var near := 9.0
		while is_instance_valid(t) and t._holding and t.state not in ["eating", "returning"]:
			await get_tree().process_frame
			for s in 2:
				if t.state == "tasting" and t.face.shown == "":
					var off := t.puppet.tips(s).distance_to(t.puppet.tips(s, t.hands[s].now))
					far = maxf(far, off)
			near = minf(near, b.global_position.distance_to(t.face.global_position))
		check("its hands stay at the bowl, size %s" % z, far < 0.03, far)
		check("the bowl gets to its face, size %s" % z, near < 0.20, near)
		if t._holding:
			t.robbed()
		t.queue_free()
		g.who.clear()
		g._meals.clear()
		g._left.clear()
		k.tidy()
		await wait(0.3)
	g.figure = Figure.build


func _faces() -> void:
	for what: String in Face.FACES:
		var lit := 0
		for moment in 2:
			var im := Face.picture(what, moment).get_image()
			for y in Face.CELLS:
				for x in Face.CELLS:
					lit += int(im.get_pixel(x, y).a > 0.5)
		check("%s is drawn and has its beat" % what, lit > 30 and Face.BEAT.has(what), lit)
	var knight := Face.new()
	knight.draw("faces_knight")
	check("the knight's own sheet has every face", knight._rows == Face.FACES.size(), knight._rows)
	knight._rows = 6
	check("a sheet with six faces shows the nearest one", knight._row("sour") == Face.FACES.find("salty") and knight._row("hot") == 4, knight._row("sour"))
	knight.free()
	for c in [["delighted", 0.5, 0.0, 0.0], ["hot", 0.95, 0.0, 0.0], ["salty", 0.5, 0.9, 0.0], ["disgusted", 0.5, 0.0, 0.8], ["unsure", 0.1, 0.0, 0.0]]:
		var t := guest()
		var b := bowl()
		fill(b, c[1], c[2], c[3])
		put(b, Vector3(-0.4, 1.003, 0.45))
		await until(func() -> bool: return t.face.shown != "", 25.0)
		check("face for " + c[0], t.face.shown == c[0], t.face.shown)
		var ate: bool = await until(func() -> bool: return t.state in ["eating", "leaving"], 25.0)
		check("goes on after " + c[0], ate and (t.state == "leaving") == (c[0] == "disgusted"), t.state)
		if t._holding:
			t.robbed()
		t.queue_free()
		g.who.clear()
		g._meals.clear()
		g._left.clear()
		k.tidy()
		await wait(0.3)


func hold(b: Item) -> Hand:
	var h: Hand = k.my_cook().hands[0]
	h.grip = b.grip_for(1.0, Vector3(0, 0.05, 0.08), Vector3(0.1, 0.4, 0.5))
	h.aim = b.global_transform * h.grip
	k.grab(h, b, h.grip)
	return h


func _hand_over() -> void:
	var flat := k.flat
	k.flat = null
	var t := guest()
	var b := bowl()
	fill(b)
	var h := hold(b)
	k.my_cook().place = Vector2(t.spot.x, t.spot.z - 1.6)
	h.aim = Transform3D(Basis(), t.global_transform * Vector3(0, 1.0, -1.0)) * h.grip
	check("puts its hands out", await until(func() -> bool: return g._asked.size() == 1, 2.0))
	await wait(0.6)
	h.aim = Transform3D(Basis(), g.wants_at(t)) * h.grip
	check("takes it out of the hand", await until(func() -> bool: return t._holding and h.held == null, 3.0), [t.state, h.held])
	check("tastes sitting down", await until(func() -> bool: return t.face.shown == "delighted", 8.0) and t.sitting >= 1.0)
	k.flat = flat


## whatever it is, in whichever hand, for whoever: their hands close round it first, then the cook's hand is empty, and nothing jumps
func _hand_to_hand() -> void:
	var flat := k.flat
	k.flat = null
	var plate := Stand.add(k, "plate", Vector3(-0.9, 1.01, 0.1))
	var skewer := Stand.add(k, "skewer", Vector3(-0.6, 1.01, 0.1))
	var other: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "spoon" or o.kind == "ladle" or o.kind == "loaf_2")[0]
	var i := 0
	for one: String in ["glass door 0", "glass nest 1", "bowl wanderer 1", "loaf_1 sleeper 0", "skewer lantern 1", "plate knight 0", "glass sleeper 1"]:
		var w := one.split(" ")
		g.next_kind = w[1]
		var t := guest()
		await wait(0.5)
		var it: Item
		match w[0]:
			"glass": it = tea(Vector3(0.0, 1.01, 0.1))
			"plate": it = plate
			"skewer": it = skewer
			"bowl":
				it = bowl()
				fill(it)
			_: it = k.items.filter(func(o: Item) -> bool: return o.kind == w[0])[0]
		var c := k.my_cook()
		var h: Hand = c.hands[int(w[2])]
		var idle: Hand = c.hands[1 - int(w[2])]
		var to := t.wants_at()
		var facing := Basis(Vector3.UP, t.yaw + PI + 0.5 * (i % 3 - 1))          # the cook looks at it, more or less
		c.place = Vector2(to.x, to.z) - Vector2(facing.z.x, facing.z.z) * -0.6
		k.grab(h, it, Transform3D(Basis(), Vector3(0.06, 0.04, 0.05)))
		k.grab(idle, other, Transform3D(Basis(), Vector3(0, 0.04, 0.05)))
		idle.aim = Transform3D(facing, to + facing.z * 0.5 + facing.x * 0.3) * idle.grip
		check(one + ": would take it", g.wants(t, it) and not g.wants(t, other) or other.kind.begins_with("loaf"), [t.state, g.wants(t, it)])
		var s := 0.0
		var before := [Vector3.ZERO, Vector3.ZERO]
		var worst := 0.0
		var empty_hand := -1.0
		var gap := [9.0, 9.0]
		while s < 5.0 and (empty_hand < 0.0 or s < empty_hand + 0.5):
			h.aim = Transform3D(facing, (to + facing.z * 0.7).lerp(t.wants_at(), minf(1.0, s / 0.8))) * h.grip
			await get_tree().process_frame
			s += 1.0 / 60.0
			if not is_instance_valid(it):
				break
			if h.held == null and empty_hand < 0.0:
				empty_hand = s
			if s > 0.9:
				worst = maxf(worst, (it.global_position - before[0]).distance_to(before[0] - before[1]))
			before = [it.global_position, before[0]]
			if h.held:
				for a in 2:
					gap[a] = (t.global_transform * t.puppet.joint(["hand_R", "hand_L"][a])).distance_to(t.global_transform * t.hands[a].now.origin)
				if t.state == "taking":
					gap[1] = maxf(gap[1], 0.0) if t.how != "bite" or t._both_hands() else 0.0
		check(one + ": takes it", t._holding and t.bowl == it and h.held == null, [t.state, h.held])
		check(one + ": before the cook lets go its hands are there", gap[0] < 0.03 and gap[1] < 0.03, gap)
		check(one + ": nothing jumps", worst < 0.02, worst)
		check(one + ": the other hand keeps what it has", idle.held == other, idle.held)
		var r := t.puppet.joint("hand_R")
		var l := t.puppet.joint("hand_L")
		check(one + ": its hands don't cross", r.x > l.x, [r, l])
		check(one + ": quickly", empty_hand > 0.0 and empty_hand < 2.2, empty_hand)
		k.release(idle)
		await empty()
		k.tidy()
		i += 1
	# past it, or while somebody still pours
	g.next_kind = ""
	var t2 := guest()
	var b := bowl()
	fill(b)
	var h2 := hold(b)
	await wait(0.5)                                          # until it really sits
	var p := t2.wants_at()
	k.my_cook().place = Vector2(p.x, p.z - 0.6)
	for f in 60:
		h2.aim = Transform3D(Basis(), p + Vector3(-0.75 + 1.5 * f / 60.0, 0, 0)) * h2.grip
		await get_tree().process_frame
	check("nobody takes what is only carried past", h2.held == b, t2.state)
	soup.dish[b.id].amount = 0.1
	for f in 60:
		h2.aim = Transform3D(Basis(), p) * h2.grip
		soup.dish[b.id].amount += 0.01
		await get_tree().process_frame
	check("nor while it is still being filled", h2.held == b, t2.state)
	check("but then", await until(func() -> bool: return t2._holding and h2.held == null, 3.0), t2.state)
	await empty()
	for o: Item in [plate, skewer]:
		if is_instance_valid(o):
			k.remove_item(o.id)
	k.flat = flat


func _taken_back() -> void:
	var flat := k.flat
	k.flat = null
	var t := guest()
	var b := bowl()
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	await until(func() -> bool: return t._holding, 20.0)
	var h := hold(b)
	await wait(0.2)
	check("a cook can take the bowl back", h.held == b and not t._holding and b.boss == 1, [h.held, t._holding, b.boss])
	h.aim = Transform3D(Basis(), Vector3(0.3, 1.3, -0.5)) * h.grip
	check("then it waits again", await until(func() -> bool: return t.state == "waiting" and t.sitting >= 1.0, 25.0), t.state)
	k.release(h)
	k.flat = flat


func _two_bowls() -> void:
	var a := guest()
	var c := guest()
	var more := []
	while g.free_seat() >= 0:
		more.append(guest())
	check("only as many as there are seats", g.call_one() == -1 and g.who.size() == Clearing.camp().seats.size())
	for t: Traveler in more:
		g.who.erase(g.who.find_key(t))
		t.queue_free()
	for i in 2:
		fill(bowl(i))
		put(bowl(i), Vector3(-0.5 + i, 1.003, 0.47))
	check("both get one", await until(func() -> bool: return a._holding and c._holding, 25.0), [a.state, c.state])
	check("not the same one", a.bowl != c.bowl)


func _solid_food() -> void:
	var t := guest()
	var b := bowl()
	put(b, Vector3(0.3, 1.003, 0.47))
	var left := k.items.size()
	for it in k.items:
		if it.kind == "onion":
			put(it, Vector3(0.3, 1.04, 0.47))
			break
	check("takes a bowl with an onion in it", await until(func() -> bool: return t._holding, 25.0), t.state)
	check("the onion goes along", b.cargo.size() == 1, b.cargo.size())
	await until(func() -> bool: return t.state == "leaving", 45.0)
	check("and is eaten", k.items.size() == left - 1 or t.face.shown == "disgusted", [k.items.size(), left, t.state])
	# the bowl itself isn't used up: filled again, the next one takes it
	b.cargo.clear()
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	g._left.clear()
	var next := guest()
	check("the same bowl is good for the next one", await until(func() -> bool: return next._holding and next.bowl == b, 25.0) and Ware.eaten(b) == 0.0, [next.state, Ware.eaten(b)])


## the gate opens before somebody is there, and shuts behind them; who leaves has given up the seat
func _gates() -> void:
	g.next_kind = "wanderer"
	var t: Traveler = g.who[g.call_one()]
	g.next_kind = ""
	await wait(0.2)
	var east: Gate = main.find_child("Way_East", true, false)
	var west: Gate = main.find_child("Way_West", true, false)
	check("the gates hang there", east != null and west != null)
	var at := {}
	for d: Dictionary in Clearing.camp().gates:
		at[d.name] = Vector3(d.at[0], 0, d.at[2])
	check("comes from outside, and the gate is shut", t.spot.distance_to(at.East) > 5.0 and east.open == 0.0, [t.spot, east.open])
	check("it opens", await until(func() -> bool: return t.spot.distance_to(at.East) < 1.9, 20.0) and east.open > 0.95, [t.spot.distance_to(at.East), east.open])
	check("the other one doesn't", west.open == 0.0)
	var began := Time.get_ticks_msec()
	check("sits by the fire", await until(func() -> bool: return t.state == "waiting", 60.0), t.state)
	check("the gate is shut again", east.open == 0.0, east.open)
	var seat := t.seat_no
	t.leave(Paths.way_out())
	await wait(0.2)
	check("its seat is free now", g.free_seat() == seat, [g.free_seat(), seat])
	check("goes out through the other one", await until(func() -> bool: return west.open > 0.95, 60.0) and t.spot.distance_to(at.West) < 5.0, t.spot)
	check("and is gone", await until(func() -> bool: return g.who.is_empty(), 20.0))
	check("which shuts too", await until(func() -> bool: return west.open == 0.0, 5.0), west.open)


## in through the gate with something big on its back, down by the road, and then to the counter like everybody else
func _something_big() -> void:
	var e := Stand.SomeTill.new()
	k.add_child(e)
	var n: int = g.call_one("oven")
	var t: Traveler = g.who[n]
	check("somebody with room on its back", Figure.of(t.kind, "carries"), t.kind)
	var b: Node3D = e.bundle("oven")
	await wait(4.0)
	check("has it on its back", t.state == "bringing" and b.visible and b.global_position.distance_to(t.global_position + Vector3(0, 0.6, 0)) < 0.9, [t.state, b.global_position, t.global_position])
	var behind_it := -(b.global_transform * Vector3(0, 0.4, 0) - t.global_position).dot(Body.dir(t.yaw))
	check("behind it, not in its belly", behind_it > 0.25, behind_it)
	var lowest := INF
	for x: float in [-0.33, 0.33]:
		for z: float in [-0.23, 0.23]:
			lowest = minf(lowest, (b.global_transform * Vector3(x, 0, z)).y - Paths.height(b.global_position))
	check("off the ground", lowest > 0.10, lowest)
	# a friend who comes now, or a game that is saved and opened again
	var w := g.pack()
	g.unpack(w)
	t = g.who[n]
	await wait(0.3)
	check("still has it after that", t.state == "bringing" and t.gift == "oven" and b.global_position.distance_to(t.global_position) < 1.6, [t.state, t.gift])
	check("sets it down", await until(func() -> bool: return e.down == ["oven"], 60.0), t.state)
	check("where it belongs", b.global_position.distance_to(e.bundle_place("oven").origin) < 0.01, b.global_position)
	check("nobody stands in it", t.spot.distance_to(e.bundle_place("oven").origin) > 0.4, t.spot.distance_to(e.bundle_place("oven").origin))
	check("and then orders", await until(func() -> bool: return e.laid.has(n), 30.0) and t.gift == "", t.state)
	check("and sits down", await until(func() -> bool: return t.state == "waiting", 30.0), t.state)
	w = g.pack()
	g.unpack(w)
	await wait(0.3)
	check("a friend who comes later sees it only once", g.who[n].load_.is_empty() and e.down == ["oven"], e.down)
	k.remove_child(e)
	e.free()


## what only one of them does: see the end of moods.gd
func _habits() -> void:
	g.figure = Figure.build
	var e := evening({face = "unsure", eats = "half", coins = 3, line = "", why = "minds"})
	# the one with the door knocks on it before it orders
	g.next_kind = "door"
	var t: Traveler = g.who[g.call_one()]
	await until(func() -> bool: return t.state == "ordering", 60.0)
	var near := INF
	var knocks := 0
	var was := 0.0
	while t.state == "ordering" and not t.laid:
		await get_tree().process_frame
		var c: Vector3 = t.puppet.turn[t.puppet.at.chest].inverse() * (t.puppet.joint("hand_L") - t.puppet.joint("chest"))
		near = minf(near, c.distance_to(Vector3(-0.205, 0.40, 0.06)))
		if t.pat == 0.0 and was != 0.0:
			knocks += 1
		was = t.pat
	check("knocks on its own door", knocks == 3 and near < 0.16, [knocks, near])
	check("and then lays its slip there", t.laid, t.state)
	await empty()
	# small bowls and eggs
	for kind: String in ["wanderer", "nest"]:
		g.next_kind = kind
		served()
		t = guest()
		var high := 0.0
		check(kind + ": this isn't for one like it", await until(func() -> bool: return t.minds and t.state == "tasted" or t.face.shown == "unsure", 30.0), t.state)
		var began := Engine.get_process_frames()
		while t.state == "tasting":
			await get_tree().process_frame
			high = maxf(high, t.puppet.joint("hand_R").y - t.puppet.joint("head").y)
		check(kind + ": takes its time to say so", Engine.get_process_frames() - began > 150, Engine.get_process_frames() - began)
		if kind == "nest":
			check("nest: a hand up to the nest", high > 0.25, high)
		check(kind + ": still has the bowl in its hands", t._holding and t._at_bowl() != null, t.state)
		await empty()
		k.tidy()
	# the bottom of the bowl
	e.says = {face = "delighted", eats = "bounce", coins = 5, line = ""}
	g.next_kind = "lantern"
	served()
	t = guest()
	await until(func() -> bool: return t.state == "tasting", 30.0)
	var deep := 0.0
	while t.face.shown == "" and t.state == "tasting":
		await get_tree().process_frame
		deep = maxf(deep, t.lean.x)
	check("the lantern goes over the bowl before the first sip", deep > 0.27, deep)
	await empty()
	k.tidy()
	# and a good sleep
	g.next_kind = "sleeper"
	served()
	t = guest()
	check("the sleeper drops off after a good meal", await until(func() -> bool: return t.state == "done" and t.face.shown == "asleep", 90.0), t.state)
	check("with the bowl still in its hands", t._holding)
	check("wakes up again and brings it back", await until(func() -> bool: return t.state == "returning", 20.0) and t.face.shown != "asleep", [t.state, t.face.shown])
	check("and hops, and pays", await until(func() -> bool: return e.paid.size() == 1, 40.0), t.state)
	await empty()
	g.next_kind = ""
	e.free()


## the fire is low: one of those who wait throws a stick on it, once in a while
func _low_fire() -> void:
	var f := k.get_node_or_null("Fire")
	var mine := f == null
	if mine:
		f = Stand.SomeLowFire.new()
		f.name = "Fire"
		k.add_child(f)
	var t := guest()
	g._fire_wait = 0.0
	await wait(3.0)
	check("a good fire needs nothing", t._stick == null and g._fire_wait <= 2.0)
	if mine:
		f.camp.flame = 0.3
	else:
		f.camp.wood.clear()
	check("picks up a stick", await until(func() -> bool: return is_instance_valid(t._stick), 12.0))
	check("and throws it on", await until(func() -> bool: return f.gifts.size() == 1 if mine else f.camp.wood.size() == 1, 4.0))
	check("its hand is empty", not is_instance_valid(t._stick) and t.state == "waiting")
	await wait(6.0)
	check("not another one at once", g._fire_wait > 100.0 and not is_instance_valid(t._stick), g._fire_wait)
	# something better to do in the middle of it
	g._stoke(t.number, 3)
	check("again", await until(func() -> bool: return is_instance_valid(t._stick), 4.0))
	var b := bowl()
	fill(b)
	put(b, Vector3(0.3, 1.003, 0.47))
	check("drops it for a soup", await until(func() -> bool: return t._holding, 25.0) and not is_instance_valid(t._stick), t.state)
	if mine:
		k.remove_child(f)
		f.free()


## what a friend sees who comes in the middle of it, whatever is going on just then: the same one goes on and ends the visit
func _late_friend() -> void:
	for at in ["coming", "fetching", "tasting", "settling", "eating", "returning", "giving", "paying"]:
		var e := evening({face = "pleased", eats = "all", coins = 3, line = ""}) if at == "paying" else null
		var t := guest() if at != "coming" else g.who[g.call_one()] as Traveler
		var b := bowl()
		fill(b)
		put(b, Vector3(0.3, 1.003, 0.47))
		if not await until(func() -> bool: return t.state == at, 60.0):
			check("gets as far as " + at, false, t.state)
			continue
		await wait(0.4)
		at = t.state
		var spot := t.spot
		g.unpack(g.pack())
		await wait(0.1)
		var u: Traveler = g.who.values()[0]
		check("the same place while " + at, u != t and u.spot.distance_to(spot) < 0.3, [u.spot, spot])
		check("the bowl in its hands while " + at, u._holding == (at not in ["coming", "fetching", "paying"]), u._holding)
		check("goes on from " + at, await until(func() -> bool: return g.who.is_empty(), 170.0), u.state if is_instance_valid(u) else "")
		check("and the bowl is ours, from " + at, b.boss == 1 and b.global_position.y > 0.95, [b.boss, b.global_position])
		if e:
			e.free()
		k.tidy()


	var road := Paths.way_in()
	var half: Vector3 = road[2].lerp(road[3], 0.5)
	check("on the road it follows the road", Paths.rest_of_way_in(half) == road.slice(3) and Paths.rest_of_way_in(road[-1]).is_empty() and Paths.rest_of_way_in(Vector3(0, 0, 1.1)).is_empty(), Paths.rest_of_way_in(half))


## a parent and two children: hand in hand down the road, each with its own slip and meal, and home together
func _a_family() -> void:
	var e := evening({face = "pleased", eats = "all", coins = 2, line = ""})
	g.next_kind = "wanderer"
	g.next_kids = ["kid_spoon", "kid_egg"]
	var n := g.call_one()
	g.next_kind = ""
	g.next_kids = []
	var t: Traveler = g.who[n]
	check("two children come along", g.who.size() == 3 and t.kids.size() == 2 and t.kids.all(func(c: Traveler) -> bool: return c is Little and c.parent == n and c.big == t), g.who.keys())
	await wait(2.5)
	var far := 0.0
	for i in 150:
		await get_tree().process_frame
		for c: Little in t.kids:
			far = maxf(far, (c.global_transform * c.puppet.joint("hand_" + "RL"[1 - c.hand])).distance_to(t.global_transform * t.puppet.joint("hand_" + "RL"[c.hand])))
	check("hand in hand", t.state == "together" and far < 0.145, [t.state, far])
	check("each lays down its own slip", await until(func() -> bool: return e.laid.size() == 3, 60.0), e.laid)
	check("all three sit", await until(func() -> bool: return g.who.values().all(func(c: Traveler) -> bool: return c.state == "waiting" and c.sitting >= 1.0), 40.0), g.who.values().map(func(c: Traveler) -> String: return c.state))
	for c: Little in t.kids:
		check("beside its parent, legs in the air", c.spot.distance_to(t.spot) < 0.75 and c.puppet.foot[0].origin.y > c.puppet.ankle + 0.04, [c.spot.distance_to(t.spot), c.puppet.foot[0].origin.y])
	for i in 3:
		var b := bowl(i)
		fill(b)
		put(b, Vector3(-0.3 + 0.35 * i, 1.003, 0.47))
		check("number %d has a bowl" % i, await until(func() -> bool: return b.boss == Guests.NOBODY, 25.0), g.who.values().map(func(c: Traveler) -> String: return c.state))
		var it: Traveler = g.who.values().filter(func(c: Traveler) -> bool: return c.bowl == b)[0]
		check("and pays", await until(func() -> bool: return it.number in e.paid, 90.0), it.state)
		if i < 2:
			check("but stays by the fire until all have eaten", await until(func() -> bool: return it.state == "resting", 25.0), it.state)
			await wait(3.0)
			check("and nobody goes", g.who.values().all(func(c: Traveler) -> bool: return c.state in ["waiting", "resting"]), g.who.values().map(func(c: Traveler) -> String: return c.state))
	check("then they all go", await until(func() -> bool: return g.who.values().all(func(c: Traveler) -> bool: return c.state == "leaving"), 15.0), g.who.values().map(func(c: Traveler) -> String: return c.state))
	check("together", await until(func() -> bool: return t.sets_off, 20.0))
	await wait(4.0)
	check("side by side", t.kids.all(func(c: Traveler) -> bool: return c.spot.distance_to(t.spot) < 0.8), t.kids.map(func(c: Traveler) -> float: return c.spot.distance_to(t.spot)))
	await empty()
	e.free()


## Home together. They all set off at once, but not from the same place, so one of them is at the road first, and there the others still find
## room beside it, or between two of them
func _who_is_first() -> void:
	var kids := Figure.kids()
	var bigs := Figure.travelers()
	var far := [Vector3(-0.7, 0, 1.2), Vector3(0.1, 0, 1.2), Vector3(0.9, 0, 1.2)]      # before the counter
	for i in bigs.size():
		for first in ["nobody", "the children", "the parent", "one child"]:
			g.next_kind = bigs[i]
			g.next_kids = [kids[i % kids.size()], kids[(i + 1) % kids.size()]]
			var t: Traveler = g.who[g.call_one()]
			g.next_kind = ""
			g.next_kids = []
			var near: Array = {"nobody": [t] + t.here(), "the children": t.here(), "the parent": [t], "one child": [t.here()[0]]}[first]
			var all := g.family(t)
			for c: Traveler in all:
				c.new_run()                                      # (it doesn't come any more)
				c.stop()
				c.stand_at(c.seat_spot.stand if c in near else far[all.find(c)], c.seat_spot.face if c in near else 0.0)
				c.state = "resting"
			await wait(0.3)
			for c: Traveler in all:
				c.leave(Paths.way_out())
			var since := g.berth.clock
			var went: bool = await until(func() -> bool: return t.sets_off, 40.0)
			var took := g.berth.clock - since
			await wait(1.5)
			var held := t.here().filter(func(c: Little) -> bool: return not c._free).size()
			check("%s with two children, first at the road: %s. Off they go" % [bigs[i], first], went and took < 13.0 and held == 2, "after %.1f s, %d at its hand" % [took, held])
			await empty()


## how far a child's hand is from its parent's: 10 cm from wrist to wrist is the grip itself, each holds the other's palm
func _hands_apart(c: Little) -> float:
	return (c.global_transform * c.puppet.joint("hand_" + "RL"[1 - c.hand])).distance_to(c.big.global_transform * c.big.puppet.joint("hand_" + "RL"[c.hand]))


## the whole road in and out, every child, with small and tall parents. Closed they are 0.104 apart. 5 cm open for one or two pictures is not seen, 16 were. Slow pictures are the hard ones: run it with --fixed-fps 20 too.
## ALL=lantern,nest in the environment: these parents with every child, on both sides
func _hand_in_hand() -> void:
	var kids := Figure.kids()
	var bigs := Figure.travelers()
	var pairs := []
	if OS.get_environment("ALL"):
		for b: String in OS.get_environment("ALL").split(","):
			for i in kids.size():
				pairs.append([b, kids[i], kids[(i + 1) % kids.size()]])
	else:
		for i in 3:
			pairs.append([[bigs[0], bigs[bigs.size() / 2], bigs[-1]][i], kids[2 * i], kids[2 * i + 1]])
	for p: Array in pairs:
		g.next_kind = p[0]
		g.next_kids = [p[1], p[2]]
		var t: Traveler = g.who[g.call_one()]
		g.next_kind = ""
		g.next_kids = []
		for way in ["in", "out"]:
			var far := {}
			var at := {}
			var held := {}
			if way == "out":
				for c: Traveler in g.family(t):
					c.leave(Paths.way_out())
			for i in 6000:
				await get_tree().process_frame
				if not is_instance_valid(t) or t.state == ("waiting" if way == "in" else "away"):
					break
				for c: Little in t.here():
					held[c.kind] = held.get(c.kind, 0.0) + get_process_delta_time() if not c._free else 0.0
					if OS.get_environment("TRACE") and held[c.kind] > 0.0 and held[c.kind] < 4.0 and i % 6 == 0:
						var rel := t.global_transform.affine_inverse() * c.spot
						print("T %s %s %.1f: big %.2v yaw %.2f want %.2f v %.2f way %s; kid %.2v yaw %.2f v %.2f way %s; beside %.2v apart %.2f hands %.2f" % [way, c.kind, held[c.kind], t.spot, t.yaw, t.want_yaw, t.speed, t._way != null, c.spot, c.yaw, c.speed, c._way != null, rel, c.apart(), _hands_apart(c)])
					if OS.get_environment("TRACE") and held[c.kind] > 0.6 and _hands_apart(c) > 0.115:
						var s2 := 1 - c.hand
						print("H %s %s %.1f: %.3f  high %.2f %.2f  its arm %.2f of %.2f, mine %.2f of %.2f  turned %.2f %.2f speed %.1f %.1f look %.2v kid look %.2v" % [way, c.kind, held[c.kind], _hands_apart(c), t._high, c._high,
								(c.global_transform * c.arm_root(s2)).distance_to(t.met[c.hand]), c.puppet.arm_length(), (t.global_transform * t.arm_root(c.hand)).distance_to(t.met[c.hand]), t.puppet.arm_length(), t._turn_speed, angle_difference(c.yaw, t.yaw), t.speed, c.speed, t.puppet.back, c.puppet.back])
					if held[c.kind] > 0.6 and _hands_apart(c) > far.get(c.kind, 0.0):       # the arms have come up by then
						far[c.kind] = _hands_apart(c)
						at[c.kind] = c.spot.snappedf(0.1)
			check("%s and its children hold hands on the way %s" % [p[0], way], far.size() == 2 and far.values().max() < 0.160, [far, at])
			if way == "in":
				await until(func() -> bool: return g.who.values().all(func(c: Traveler) -> bool: return c.sitting >= 1.0), 60.0)
		await until(func() -> bool: return g.who.is_empty(), 60.0)


## somebody joins the cooks while a family is there
func _a_family_and_a_friend() -> void:
	for at in ["together", "ordering", "waiting", "eating", "resting"]:
		for i in 3:                                                      # behind the counter: two of the table's bowls stand within a traveler's reach
			put(bowl(i), Vector3(-0.4 + 0.4 * i, 1.003, -0.45))
		var e := evening({face = "pleased", eats = "all", coins = 2, line = ""})
		g.next_kind = "beekeeper"
		g.next_kids = ["kid_bee"]
		var n := g.call_one()
		g.next_kind = ""
		g.next_kids = []
		var small := func() -> Traveler: return g.who[n].here()[0]
		if at in ["eating", "resting"]:
			for i in 2:
				fill(bowl(i))
			g.who[n].fed = at == "eating"
			await until(func() -> bool: return small.call().state == "waiting", 60.0)
			g._meals[n] = {}                                         # its parent leaves the first one to it
			put(bowl(), Vector3(0.3, 1.003, 0.47))
		if not await until(func() -> bool: return small.call().state == at, 90.0):
			check("a child gets as far as " + at, false, small.call().state)
		g._meals.erase(n) if at in ["eating", "resting"] else null
		await wait(0.5)
		var spot: Vector3 = small.call().spot
		g.unpack(g.pack())
		await wait(0.1)
		check("the friend sees both while a child is " + at, g.who.size() == 2 and g.who[n].kids.size() == 1 and small.call() is Little and small.call().spot.distance_to(spot) < 0.35, g.who.keys())
		if at != "resting":
			put(bowl(2), Vector3(-0.4, 1.003, 0.47))
			fill(bowl(2))
		for i in 2:
			fill(bowl(i)) if bowl(i).boss != Guests.NOBODY else null
			put(bowl(i), Vector3(0.1 + 0.4 * i, 1.003, 0.47)) if bowl(i).boss != Guests.NOBODY else null
		check("and it all ends well, from " + at, await until(func() -> bool: return g.who.is_empty(), 220.0), g.who.values().map(func(c: Traveler) -> String: return c.state))
		e.free()
		k.tidy()
		await wait(0.5)


## as many as keep the cooks busy, and not one more
func _the_crowd() -> void:
	var day := [Day.number, Day.hour]
	for part: String in Day.PARTS:
		var last := 0
		for d in [1, 3, 6, 10, 30]:
			var n := Crowd.wanted(d, part, 1, 6)
			check("%s, day %d: not fewer than before" % [part, d], n >= last and n >= Crowd.LEAST and n <= Crowd.MOST[0], n)
			last = n
	check("more with more cooks", Crowd.wanted(2, "day", 4, 5) > Crowd.wanted(2, "day", 1, 5))
	check("and with every meal", Crowd.wanted(1, "day", 1, 12) > Crowd.wanted(1, "day", 1, 1))
	var c := g.crowd
	c.begin()
	var came := 0
	for i in 900:                                             # 90 seconds, and nobody gets anything
		if c.comes(0.1, 3):
			g.call_one()
			came += 1
	var want := Crowd.wanted(Day.number, Day.part(), 1, 3)
	check("so many come, and then no more", came == mini(want, g.seats.size()) and c.hungry() == came, [came, want, c.hungry()])
	g._meals[g.who.keys()[0]] = {}
	for i in 200:
		if c.comes(0.1, 3):
			came += 1
			break
	check("one has its food: the next one comes", came == mini(want + 1, g.seats.size()), came)
	g._meals.clear()
	c.on = false
	check("none at all in a test", not c.comes(100.0, 3))
	c.on = true
	Day.number = day[0]
	Day.hour = day[1]


## all seats are taken, but one is eating up: the next one sets off already, and never sits on anybody's lap
func _seat_not_free_yet() -> void:
	var e := evening({face = "pleased", eats = "all", coins = 2, line = ""})
	var all := g.seats
	g.seats = [all[0]] as Array
	var one := guest()
	one.laid = true
	check("full", g.free_seat() == -1 and g.call_one() == -1, g.free_seat())
	served()
	check("somebody eats up", await until(func() -> bool: return one.state == "eating", 40.0), one.state)
	check("so its seat is as good as free", g.free_seat() == 0)
	var two: Traveler = g.who[g.call_one()]
	check("but only for one", g.free_seat() == -1)
	var from := two.spot
	two.new_run()
	two.laid = true
	two.stand_at(Vector3(0.2, 0, Traveler.BEFORE), 0.0)
	two.arrive([])
	await wait(1.0)
	check("the next one is there too soon: it waits beside the counter", two.state == "waiting" and two.sitting == 0.0 and two.spot.z < 2.6 and one.state == "eating", [two.state, two.spot, one.state, from])
	g.unpack(g.pack())
	one = g.who[1] if g.who.has(1) else g.who.values()[0]
	two = g.who.values()[1]
	await wait(1.0)
	check("a friend who comes now sees the same", two.state == "waiting" and two.sitting == 0.0 and two.spot.z < 2.6, [two.state, two.spot])
	var near := INF
	while is_instance_valid(one) and not (two.state == "waiting" and two.sitting >= 1.0):
		near = minf(near, one.spot.distance_to(two.spot)) if one.state in ["eating", "done"] else near
		await get_tree().process_frame
	check("then it sits down", two.state == "waiting" and two.sitting >= 1.0 and near > 1.0, [two.state, near])
	g.seats = all
	await until(func() -> bool: return not is_instance_valid(one) or one.state == "leaving", 40.0)      # it still lays down its coins
	e.free()


## feet reach the ground they stand on, all the way
func _legs() -> void:
	for z: Vector2 in [Vector2.ZERO, Vector2(1.08, 0.72), Vector2(0.80, 0.9)]:                # the real one, a slim one with long legs, a small one
		g.figure = StandIn.build.bind(z.x, z.y) if z else Callable(Figure, "build")
		var n := g.call_one()
		var t: Traveler = g.who[n]
		var off := 0.0
		var deep := 0.0
		var slid := 0.0
		var was := [Vector3.INF, Vector3.INF]
		while t.state != "waiting" and is_instance_valid(t):
			await get_tree().process_frame
			for s in 2:
				var a := t.puppet.joint("foot_" + Puppet.SIDES[s])
				off = maxf(off, a.distance_to(t.puppet.foot[s].origin))
				var toe: Vector3 = t.global_transform * t.puppet.joint("toe_" + Puppet.SIDES[s])
				deep = maxf(deep, t.ground.call(toe) - toe.y)
				if t._step[s] < 0.0:
					if was[s] != Vector3.INF:
						slid = maxf(slid, was[s].distance_to(t._sole[s]))
					was[s] = t._sole[s]
				else:
					was[s] = Vector3.INF
		check("legs are long enough for every step, size %s" % z, off < 0.02, off)
		check("toes stay above the ground, size %s" % z, deep < 0.03, deep)
		check("standing feet don't slide, size %s" % z, slid < 0.001, slid)
		t.queue_free()
		g.who.clear()
	g.figure = Figure.build


## every way in the camp goes round the fire, the logs and the trunks, and is not much longer than it has to be
func _ways() -> void:
	var ends := []
	for s: Dictionary in Paths.seats():
		ends.append(s.stand)
		check("a seat has room to stand before it", Paths.open(Vector2(s.stand.x, s.stand.z)), s.stand)
		check("and a height one can sit on", s.high > 0.36 and s.high < 0.52, s.high)
	for i in 5:
		ends.append(Vector3(-1.3 + 0.65 * i, 0, Traveler.BEFORE))
	ends.append(Paths.way_in()[-1])
	var worst := 1.0
	var longest := []
	for a: Vector3 in ends:
		for b: Vector3 in ends:
			if a == b:
				continue
			var way := [a] + Paths.way(a, b)
			var long := 0.0
			for i in way.size() - 1:
				long += way[i].distance_to(way[i + 1])
				for q in 21:
					var p: Vector3 = way[i].lerp(way[i + 1], q / 20.0)
					if not Paths.open(Vector2(p.x, p.z), 0.12):
						check("nothing stands in the way", false, [a, b, p])
			check("gets there", way[-1].distance_to(b) < 0.01, [a, b])
			if long / maxf(a.distance_to(b), 2.0) > worst:
				worst = long / maxf(a.distance_to(b), 2.0)
				longest = way
	check("without going round and round", worst < 2.2, [worst, longest])
	var road := Paths.way_in()
	check("comes from far down the road", road[0].distance_to(Clearing.FIRE) > 13.0, road[0])
	var gates: Dictionary = {}
	for d: Dictionary in Clearing.camp().gates:
		gates[d.name] = Vector3(d.at[0], 0, d.at[2])
	for one: Array in [[road, gates.East], [Paths.way_out(), gates.West]]:
		var least := INF
		var far := 0.0
		for i in one[0].size() - 1:
			for q in 8:
				var p: Vector3 = one[0][i].lerp(one[0][i + 1], q / 8.0)
				var flat := Vector2(p.x, p.z)
				least = minf(least, p.distance_to(one[1]))
				far = maxf(far, p.distance_to(one[1]) if p.distance_to(Clearing.FIRE) > one[1].distance_to(Clearing.FIRE) else 0.0)
				if not Paths.open(flat):
					check("the road is free", false, p)
				if p.distance_to(one[1]) > 2.5 and p.distance_to(Clearing.FIRE) < one[1].distance_to(Clearing.FIRE):
					if Clearing.room_for(flat).distance_to(flat) > 0.02:
						check("no trunk stands in the road", false, [p, Clearing.room_for(flat)])
					if Clearing.water_at(flat) > Clearing.high(flat):
						check("dry feet", false, p)
		check("goes through the middle of its gate", least < 0.45, least)
		check("and on behind it", far > 5.0, far)
