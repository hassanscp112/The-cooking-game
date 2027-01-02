extends "res://tests/run.gd"
## Plays the noodles without a screen, from the dough to a full bowl, with the mouse and with a finger:
##   godot --headless --fixed-fps 60 res://noodles/tests/run.tscn
##   godot --headless --fixed-fps 60 res://noodles/tests/run.tscn -- _pull _toppings     only these

var l: Liquids
var n: Noodles


func _ready() -> void:
	OnTable.before()                                         # one pot without a ladle, which would hide the egg
	Places.other.board = Vector3(-0.40, -0.47, 90)           # the bowl and the slices are laid beside it there
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	l = k.get_node("Liquids")
	n = Noodles.at(k)
	await wait(0.3)
	clear()
	var only := OS.get_cmdline_user_args()
	for f: Callable in [_pull, _pull_by_finger, _cooking, _lift, _lift_by_finger, _pile, _toppings, _egg, _strewing, _what_it_is, _a_guest, _in_a_friends_eyes, _without]:
		if only and String(f.get_method()) not in only:
			continue
		await f.call()
		main.hud.touch = false
		main.hud.cooking(true)
		main.touch.used = false
		for h in k.my_cook().hands:
			k.release(h)
		k.tidy()
		clear()
		await wait(0.5)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


# ---------------------------------------------------------------- helpers

## nothing lies about where things are put down, and nothing of one test in the next
func clear() -> void:
	for it in k.items.duplicate():
		if it is Food and it.holders.is_empty() and (it.id >= 7000 or it.home.origin.x < -0.2 and it.home.origin.z < 1.0):
			k.vanish(it)


func fill(it: Item, what: Dictionary, degrees: float) -> void:
	l.brews[it.id] = Brew.new(what, degrees)


func bowl(nth := 0) -> Item:
	return k.thing(Noodles.STICKS + 1 + nth)


## a big bowl stands here, with a portion of done noodles and broth in it
func ready_bowl(at_: Vector2, broth := true, nth := 0) -> Item:
	var b := bowl(nth)
	b.empty_out()
	b.global_transform = Transform3D(Basis(), Vector3(at_.x, k.top_at(at_) + 0.002, at_.y))
	b.linear_velocity = Vector3.ZERO
	b.reset_physics_interpolation()
	var some := Noodles.make(k, Transform3D(Basis(), b.global_position + Vector3.UP * 0.1), {grams = 160.0, thick_m = 0.0024, length_m = 0.9})
	n.say("into", [some.id, b.id])
	Morsels.at(k).tell(some, {done = 0.95})
	some.set_cooked(0.95)
	if broth:
		fill(b, {water = 200.0, bone = 90.0, oil = 8.0}, 85.0)
	return b


## two slices of beef on the table
func slices(at_: Vector2, many := 3) -> Array:
	var whole: Food = k.make("meat", k.new_id(), Transform3D(Basis(), Vector3(at_.x, 3.0, at_.y)))
	whole.freeze = true
	var ax := Vector3.UP if Foods.ALL[whole.kind].axis == 1 else Vector3.BACK
	var span: Vector2 = whole.lump.along(ax)
	var out: Array[Food] = [whole]
	for i in range(4, 5 + many):
		var piece: Food = k.get_node("Cuts")._split(whole, ax, lerpf(span.x, span.y, i / 11.0), k.new_id(), true, k.me())
		if piece:
			out.append(piece)
	k.vanish(out.pop_front())
	k.vanish(out.pop_front())
	for i in out.size():
		var p: Food = out[i]
		var b := Toppings.box_of(p)
		p.freeze = false
		Morsels.at(k).tell(p, {done = 0.95, how = "pot"})
		p.set_cooked(0.95)
		p.global_transform = Transform3D(Basis(), Vector3(at_.x + i * 0.139, k.top_at(at_) + b[0].y + 0.001, at_.y)) * (b[1] as Transform3D)
		p.linear_velocity = Vector3.ZERO
		p.reset_physics_interpolation()
	return out


func bundles() -> Array:
	return k.items.filter(func(it: Item) -> bool: return it is NoodleBundle and it.kind == "noodles")      # not the dry ones on the stall from far away


func tap(p: Vector3) -> void:
	var q := _on_glass(p)
	_finger(0, q, 1)
	await wait(0.08)
	_finger(0, q, -1)
	await wait(0.6)


func by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)


# ---------------------------------------------------------------- pulling

func _at_dough() -> Dough:
	var d := thing("dough") as Dough
	if d == null:                                            # it was made into noodles by the test before
		d = k.make("dough", k.new_id(), Transform3D(Basis(), Places.on_table("end_left", -0.33, -0.17, 1.003)))
	d.kneaded = 1.0
	d.tense = 0.0
	await stand(Places.stand("end_left").x, Places.stand("end_left").y)
	k.my_cook().yaw = -PI / 2
	await wait(0.2)
	return d


func _pull() -> void:
	var d: Dough = await _at_dough()
	var grams := d.grams()
	await look(d)
	await click()
	check("a click takes the dough", held() == d, held())
	await look_at_place(func() -> Vector3: return Places.on_table("end_left", -0.01, -0.18, 1))
	k.flat.grip = true
	await wait(0.25)
	check("over the free table it is pulled", k.flat.job == "pull", k.flat.job)
	for i in 5:
		await drag(Vector2(0.14 if i % 2 == 0 else -0.14, 0.03), 0.33)
	await wait(0.4)
	check("the lump became one rope", bundles().size() == 1 and bundles()[0].count == 1 and not is_instance_valid(d) or thing("dough") == null, bundles().size())
	if bundles().is_empty():
		return
	var b: NoodleBundle = bundles()[0]
	var many := [b.count]
	await drag(Vector2(0.42, 0), 0.5)
	await wait(0.15)
	await drag(Vector2(-0.30, 0), 0.4)
	await wait(0.25)
	for i in 6:
		await drag(Vector2(0.50 if i % 2 == 0 else -0.50, 0), 0.70)
		await drag(Vector2(-0.34 if i % 2 == 0 else 0.34, 0), 0.55)
		many.append(b.count)
	check("every fold makes twice as many", b.count >= 8 and b.count == nearest_po2(b.count), many)
	check("and none of the dough is lost", absf(b.grams / grams - 1.0) < 0.03, [b.grams, grams])
	k.flat.grip = false
	await wait(1.2)
	check("let go, they hang from one hand", held() == b, held())
	await look_at_place(func() -> Vector3: return Places.on_table("end_left", 0.17, -0.24, 1))
	await click()
	await wait(0.6)
	check("a click lays them down", held() == null and b.holders.is_empty() and absf(b.global_position.y - k.top_at(Vector2(b.global_position.x, b.global_position.z))) < 0.03, b.global_position)


func _pull_by_finger() -> void:
	var d: Dough = await _at_dough()
	by_finger()
	await look(d)
	await tap(d.global_position + Vector3.UP * 0.03)
	check("a tap takes the dough", held() == d, held())
	await look_at_place(func() -> Vector3: return Places.on_table("end_left", -0.01, -0.18, 1))
	_finger(0, Vector2(0.5, 0.5), 1)
	await wait(0.2)
	var x := 0.5
	for i in 12:
		var to := 0.72 if i % 2 == 0 else 0.30
		await _slide(0, Vector2(x, 0.5), Vector2(to, 0.5), 0.55)
		x = to
	var b: NoodleBundle = bundles()[0] if bundles() else null
	check("one finger to and fro pulls noodles", b != null and b.count >= 4, b.count if b else "none")
	_finger(0, Vector2(x, 0.5), -1)
	await wait(1.2)
	check("and they are in the hand", b != null and held() == b, held())


# ---------------------------------------------------------------- water

func _cooking() -> void:
	var pot := thing("pot")
	fill(pot, {water = 3200.0}, 99.0)
	await stand(-0.1)
	var b := Noodles.make(k, Transform3D(Basis(), Vector3(-0.36, 1.003, -0.50)), {grams = 160.0, thick_m = 0.0024, length_m = 0.9})
	await wait(0.2)
	await look(b, Vector3(0, 0.02, 0))
	await click()
	check("a click takes the noodles", held() == b, held())
	await look(pot, Vector3(0, 0.08, 0))
	await wait(0.2)
	check("over the pot they are let down", k.flat.job == "lower", k.flat.job)
	await click()
	await wait(1.0)
	check("and lie in the water", b.on == pot.id and held() == null, b.on)
	var raw := b.cooked
	await wait(4.0)
	check("they cook", b.cooked > raw + 0.02, b.cooked)
	Morsels.at(k).tell(b, {done = 1.0})
	b.set_cooked(1.0)
	await wait(8.0)
	check("and make the water milky", float(l.brews[pot.id].parts.get("starch", 0.0)) > 8.0, l.brews[pot.id].parts)


func _lift() -> void:
	var pot := thing("pot")
	fill(pot, {water = 3200.0}, 99.0)
	var b := Noodles.make(k, Transform3D(Basis(), pot.global_position + Vector3.UP * 0.2), {grams = 330.0, thick_m = 0.0024, length_m = 0.9})
	n.say("into", [b.id, pot.id])
	b.set_cooked(0.95)
	var to := bowl()
	to.global_transform = Transform3D(Basis(), Vector3(-0.36, 1.002, -0.42))
	to.reset_physics_interpolation()
	await wait(0.4)
	await stand(1.45)
	var s := thing("noodle_sticks")
	await look_at_place(func() -> Vector3: return s.global_transform * Vector3(0, 0.0, 0.25))
	await click()
	check("a click takes the sticks", held() == s, held())
	await stand(-0.1)
	await look(pot, Vector3(0, 0.08, 0))
	await wait(0.2)
	check("over the noodles they lift", k.flat.job == "lift", k.flat.job)
	await click()
	await wait(1.6)
	var up: NoodleBundle = (s as NoodleSticks).load_()
	check("a click brings one portion up", up != null and absf(up.grams - 150.0) < 2.0, up.grams if up else "none")
	check("the rest stays in the pot", b.on == pot.id and absf(b.grams - 180.0) < 3.0, b.grams)
	check("they hang over the pot and don't sink back", s.global_position.y > k.rim_of(pot) + 0.12, s.global_position.y - k.rim_of(pot))
	for i in 20:                                            # swung about: the free hand must not take them for something that flies by
		k.my_cook().yaw += 0.09 * (1 if i < 10 else -1)
		await wait(0.03)
	check("the other hand doesn't snatch them", k.flat.other().held == null, k.flat.other().held)
	await look(to, Vector3(0, 0.05, 0))
	await wait(0.3)
	check("over the bowl they are let down", k.flat.job == "lower", k.flat.job)
	await click()
	await wait(1.0)
	check("and lie in the bowl", n.in_it(to) != null and absf(n.in_it(to).grams - 150.0) < 2.0 and held() == s, n.in_it(to))


func _lift_by_finger() -> void:
	var pot := thing("pot")
	fill(pot, {water = 3200.0}, 99.0)
	var b := Noodles.make(k, Transform3D(Basis(), pot.global_position + Vector3.UP * 0.2), {grams = 150.0, thick_m = 0.0024, length_m = 0.9})
	n.say("into", [b.id, pot.id])
	var to := bowl()
	to.global_transform = Transform3D(Basis(), Vector3(-0.36, 1.002, -0.42))
	to.reset_physics_interpolation()
	await wait(0.4)
	await stand(1.45)
	by_finger()
	var s := thing("noodle_sticks") as NoodleSticks
	await look_at_place(func() -> Vector3: return s.global_transform * Vector3(0, 0.0, 0.25))
	await tap(s.global_transform * Vector3(0, 0, 0.25))
	check("a tap takes the sticks", held() == s, held())
	await stand(-0.1)
	await look(pot, Vector3(0, 0.08, 0))
	var p := _on_glass(pot.global_position + Vector3.UP * 0.08)
	_finger(0, p, 1)
	await wait(0.4)
	await _slide(0, p, p - Vector2(0, 0.5), 0.8)
	await wait(0.3)
	_finger(0, p - Vector2(0, 0.5), -1)
	await wait(1.0)
	check("a finger that goes up lifts them", s.load_() == b, s.load_())
	await look(to, Vector3(0, 0.05, 0))
	await tap(to.global_position + Vector3.UP * 0.05)
	await wait(1.0)
	check("a tap on the bowl lets them down", n.in_it(to) == b, n.in_it(to))


# ---------------------------------------------------------------- on top

## what lies in one hand lies flat on each other: a slice standing across another looks like something we don't want to see
func _pile() -> void:
	await stand(-0.3)
	var s := slices(Vector2(-0.42, -0.58))
	check("there are slices to take", s.size() >= 2, s.size())
	await wait(0.4)
	await look_at_place(func() -> Vector3: return s[0].global_transform * s[0].heart())
	await click()
	var base := held() as Food
	check("a click takes a slice", base != null, held())
	if base == null:
		return
	var heap: Heap = k.get_node("Cuts").heap
	for o: Food in s:
		if o != base:
			heap.add(base, o)
	await wait(0.6)
	var worst := 1.0
	for o in base.cargo:
		var a := base.global_basis * Heap._axis(base._turn, base._half.min_axis_index())
		var b := o.global_basis * Heap._axis((o as Food)._turn, (o as Food)._half.min_axis_index())
		worst = minf(worst, absf(a.dot(b)))
	check("the others lie flat on it", not base.cargo.is_empty() and worst > 0.95, worst)
	var up := base.global_basis * Heap._axis(base._turn, base._half.min_axis_index())
	check("and the hand holds them level", absf(up.y) > 0.9, up)


func _toppings() -> void:
	var v := ready_bowl(Vector2(-0.25, -0.40))
	await stand(-0.3)
	var s := slices(Vector2(-0.52, -0.62))
	await wait(0.4)
	var o: Food = s[0]
	await look_at_place(func() -> Vector3: return o.global_transform * o.heart())
	await click()
	check("a click takes the slices, all that lie together", held() == o and o.cargo.size() == s.size() - 1, [held(), o.cargo.size()])
	for i in s.size():
		var was: Array = n.toppings.laid.keys()
		var spot := Vector2.from_angle(0.6 + i * 1.3) * 0.045
		await look(v, Vector3(spot.x, 0.06, spot.y))
		await wait(0.3)
		check("over the noodles they are laid", k.flat.job == "lay", k.flat.job)
		await click()
		await wait(0.4)
		var now: Array = n.toppings.laid.keys().filter(func(id: int) -> bool: return id not in was)
		check("a click lays one of them", now.size() == 1, now)
		if now.size() == 1:
			var at_: Vector3 = n.toppings.laid[now[0]].at.origin
			check("where you pointed", Vector2(at_.x, at_.z).distance_to(spot) < 0.03, [at_, spot])
	check("then the hand is empty", held() == null, held())
	var from := v.global_position
	await look(v, Vector3(0.0, 0.055, -0.098))
	k.grab(k.my_cook().hands[0], v, v.easy_grip(1.0, Vector3(0.1, 0.05, 0), Vector3(0.3, 0.6, -0.5)))
	await wait(0.6)
	var far := 0.0
	for q: Food in s:
		if n.toppings.laid.has(q.id):
			far = maxf(far, (v.global_transform.affine_inverse() * q.global_position).length())
	check("they go along with the bowl", v.global_position.distance_to(from) > 0.05 and far < 0.16, [v.global_position.distance_to(from), far])


func _egg() -> void:
	var pot := thing("pot")
	fill(pot, {water = 3200.0}, 99.0)
	await stand(0.3)
	var e := thing("egg")
	await look(e, Vector3.ZERO)
	await click()
	check("a click takes the egg", held() == e, held())
	await look(pot, Vector3(0, 0.08, 0))
	await wait(0.2)
	check("over hot water it is boiled", k.flat.job == "boil", k.flat.job)
	await click()
	await wait(1.0)
	check("it lies in the water", held() == null and is_instance_valid(e) and inside(e, pot), held())
	var secs := 0.0
	while thing("boiled_egg") == null and secs < 20.0:
		await wait(0.5)
		secs += 0.5
	var b := thing("boiled_egg") as BoiledEgg
	check("after a while it is a boiled egg in its shell", b != null and b.shell >= 0.99, secs)
	if b == null:
		return
	await stand(-0.2)
	await look(b, Vector3.ZERO)
	await click()
	check("a click takes it out of the water", held() == b, held())
	await look_at_place(func() -> Vector3: return Vector3(-0.40, 1.03, -0.45))
	await wait(0.3)
	check("over the table it is peeled", k.flat.job == "peel", [k.flat.job, k.flat.over])
	k.flat.grip = true
	await wait(0.4)
	for i in 8:
		await drag(Vector2(0.3 if i % 2 == 0 else -0.3, 0), 0.35)
	k.flat.grip = false
	await wait(0.6)
	check("rubbing it takes the shell off", b.shell <= 0.01, b.shell)


func _strewing() -> void:
	var v := ready_bowl(Vector2(-0.25, -0.40))
	await stand(-0.3)
	n.strewn(v, "scallion", 4.0, v.global_position)
	await wait(0.4)
	var d := Dish.of(k, v)
	check("spring onions stay on the noodles", n.garnish.beds.has(v.id) and n.garnish.beds[v.id].bits.size() > 8, n.garnish.beds)
	check("and count for the taste", float(d.kinds.get("scallion", 0.0)) > 0.005, d.kinds)
	var greens := thing("scallions")
	greens.global_position = Vector3(-0.05, k.top_at(Vector2(-0.05, -0.60)) + 0.002, -0.60)
	greens.reset_physics_interpolation()
	await wait(0.2)
	await look(greens, Vector3(0, 0.02, 0))
	await click()
	var had: int = n.garnish.beds[v.id].bits.size()
	var fall: Strew = k.parts.filter(func(p: Node) -> bool: return p is Strew)[0]
	await look(v, Vector3(0.07, 0.05, 0.02))
	k.flat.grip = true
	await wait(1.2)
	await drag(Vector2(0.10, 0.06), 0.5)
	await wait(0.5)
	await drag(Vector2(0.10, 0.20), 0.5)             # to the rim on your side: from there the hand goes home over the table
	k.flat.grip = false
	var beside := 0
	for i in 40:
		await get_tree().physics_frame
		beside = maxi(beside, fall._grains.filter(func(g: Array) -> bool:
			var p: Vector3 = g[6].global_transform * g[0] if g[6] and g[8] == Vector3.ZERO else g[0]
			return p.y < k.rim_of(v) and Vector2(p.x - v.global_position.x, p.z - v.global_position.z).length() > Hollow.of(v).brim.x + 0.002).size())      # those that hang in the air next to it, too
	check("strewn by hand they land in the bowl", held() == greens and n.garnish.beds[v.id].bits.size() > had, [held(), had, n.garnish.beds[v.id].bits.size()])
	check("and not one beside it", beside == 0, beside)


func _what_it_is() -> void:
	var v := ready_bowl(Vector2(-0.25, -0.40))
	await wait(0.3)
	var d := Dish.of(k, v)
	check("a bowl of them is noodles", d.what == "noodles", d.what)
	check("well done, and springy", d.right > 0.9 and d.chewy > 0.5, [d.right, d.chewy])
	check("with its broth", d.kinds.has("bone") and d.grams > 400.0, [d.kinds, d.grams])
	check("who has ordered them with an egg sees that there is none", Orders.compare(d, Orders.order("noodles_egg")).right == [true, false] and Orders.compare(d, Orders.order("noodles_egg")).extra.is_empty(), [Orders.compare(d, Orders.order("noodles_egg")), d.seen])
	Morsels.at(k).tell(n.in_it(v), {done = 0.3})
	n.in_it(v).set_cooked(0.3)
	check("half cooked ones are raw", Dish.of(k, v).raw > 0.9, Dish.of(k, v).raw)
	var gift: Dictionary = {}
	for p in Plugs.all():
		if p.get("title") == "Noodles":
			gift = p.gift
	check("the flag stands between the bowls", gift.get("counter", "") == "noodle_bowl_1", gift)


## a traveler takes a bowl, drinks, eats and brings it back: sip by sip there is less of everything
func _a_guest() -> void:
	var g: Node = k.get_node_or_null("Guests")
	if g == null:
		return
	for wet: bool in [true, false]:
		var v := ready_bowl(Vector2(0.0, 0.46), wet)
		var b := n.in_it(v)
		await wait(0.3)
		var some := slices(Vector2(0.9, -0.1))
		for i in some.size():
			var o: Food = some[i]
			n.say("top", [o.id, v.id, n.toppings.place_for(v, o, Vector2.from_angle(i * 2.0) * 0.04, i, Toppings.box_of(o)[0])])
		n.strewn(v, "scallion", 4.0, v.global_position)
		await wait(0.3)
		var was := [b.grams, b.count, n.toppings.on(v).size(), n.garnish.beds[v.id].bits.size()]
		var well := b.cooked
		g.coming = false
		g.call_one()
		var least := []
		var t := 0.0
		var seen := false
		while t < 120.0:
			await wait(0.25)
			t += 0.25
			for a: Traveler in g.who.values():
				seen = seen or a._holding
			if is_instance_valid(b):
				var now := [b.grams, b.count, n.toppings.on(v).size(), n.garnish.beds[v.id].bits.size() if n.garnish.beds.has(v.id) else 0]
				if least.is_empty() or now[0] < least[-1][0] - 1.0:
					least.append(now)
			if not is_instance_valid(b) and v.boss == 1 and v.holders.is_empty() and v.global_position.y > 0.95 and v.global_position.z < 0.75:
				break
		var how := "with broth" if wet else "without broth"
		check("a traveler takes a bowl %s" % how, seen, t)
		check("there is less with every bite", least.size() >= 4 and least[0] == was, [was, least])
		check("also of what lies on them", least.size() >= 4 and least[-1][2] < was[2] and least[-1][3] < was[3], least)
		check("they don't turn to mush in the bowl meanwhile", least.size() > 1 and well < 1.2, well)
		check("then it is empty and stands on the cart again", n.in_it(v) == null and n.toppings.on(v).is_empty() and v.global_position.y > 0.95 and absf(v.global_position.z) < 0.75, [v.global_position, t])
		for a: Traveler in g.who.values():
			a.leave(Paths.way_out())
		await wait(1.0)


## what a friend gets who comes in now
func _in_a_friends_eyes() -> void:
	var v := ready_bowl(Vector2(-0.25, -0.40))
	var s := slices(Vector2(0.9, -0.55))
	var half: Vector3 = Toppings.box_of(s[0])[0]
	n.say("top", [s[0].id, v.id, n.toppings.place_for(v, s[0], Vector2(0.03, 0.01), 0.4, half)])
	n.strewn(v, "scallion", 3.0, v.global_position)
	await wait(0.4)
	var bytes := var_to_bytes(n.pack())
	var many: int = n.garnish.beds[v.id].bits.size()
	check("it is short", bytes.size() < 4000, bytes.size())
	var at_: Vector3 = n.toppings.laid[s[0].id].at.origin
	n.toppings.laid.clear()
	n.garnish.beds.clear()
	n.unpack(bytes_to_var(bytes))
	await wait(0.6)
	check("the slice lies where it lay", n.toppings.laid.has(s[0].id) and n.toppings.laid[s[0].id].at.origin.distance_to(at_) < 0.003, n.toppings.laid)
	check("and as many spring onions", n.garnish.beds.has(v.id) and n.garnish.beds[v.id].bits.size() == many, many)


## a cart that doesn't have this station yet: everything else goes on
func _without() -> void:
	if not k.has_method("drop_part"):
		return
	k.drop_part("Noodles")
	await wait(0.3)
	check("the station can be taken away", Noodles.at(k) == null and thing("noodle_bowl") == null and thing("noodle_sticks") == null)
	await stand(0.1)
	var some := k.make("onion", k.new_id(), Transform3D(Basis(), Vector3(-0.30, 1.06, -0.55)))
	await wait(0.6)
	await pick(some, Vector3.ZERO)
	await look(thing("pot"), Vector3(0, 0.08, 0))
	await wait(0.3)
	await click()
	await wait(0.5)
	check("the hands still work", held() == null, held())
	k.bring_part("Noodles")
	n = Noodles.at(k)
	await wait(0.4)
	check("and it comes again", n != null and thing("noodle_bowl", 1) != null and thing("noodle_sticks") != null and thing("scallions") != null)
