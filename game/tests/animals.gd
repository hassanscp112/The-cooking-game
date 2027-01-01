extends "res://tests/moving.gd"
## Whole animals from their cart to the pot:   godot --headless --fixed-fps 60 res://tests/animals.tscn
## (the hands and the walking come from tests/moving.gd)

var n: Animals


static var WHEEL := OnTable.by("spit", Vector2(-5.13, 5.16))          # where a cook stands
const SPOT := Vector3(-5.6, 0, 3.0)                       # free ground


func tests() -> Array[Callable]:
	n = k.get_node_or_null("Animals")
	if n == null:                                            # see `node` in animals/part.gd
		print("whole animals stay out of this version")
		return []
	return [_all_there, _carried, _roasts, _apart, _another, _side_by_side, _birds, _dropped, _big_fish]


func one(kind: String) -> Animal:
	for a in n.all:
		if a.kind == kind:
			return a
	return null


func sheep() -> Animal:
	var a := n.on_spit()
	return a if a and a.kind == "sheep" else one("sheep")


## points at a place and clicks
func press(at: Vector3) -> void:
	f.look_to(at)
	await wait(0.25)
	await click()


func hang(a: Animal = sheep(), x := 0.0) -> void:
	a.shelve(false)
	a.global_transform = n._over_bar(a, x)
	n.put_down(a)
	await wait(0.2)


func _all_there() -> void:
	check("seven animals lie on the cart", n.all.size() == 7 and n.all.all(func(a: Animal) -> bool: return a.shelved and n.cart.gap(Vector2(a.global_position.x, a.global_position.z)) <= 0.0), n.all.size())
	for a in n.all:
		check("%s has no head and is whole" % a.kind, a.left_on() == a.plan.size() and not a.plan.any(func(p: Dictionary) -> bool: return "head" in p.name))
	print("MARK they weigh ", n.all.map(func(a: Animal) -> String: return "%s %.1f" % [a.kind, a.kilos()]))
	for a in n.all:
		for b in n.all:
			if a != b:
				var q := a.to_local(b.global_position)
				var half: Vector3 = a.card.solid[0].half
				check("%s lies beside %s, not in it" % [a.kind, b.kind], absf(q.x) > half.x or absf(q.z) > half.z)
	await wait(0.3)
	check("drawn in one go while nobody touches them", n.all.all(func(a: Animal) -> bool: return a._new != null and a._new.visible and not a.limbs[0].skin.visible))
	check("no two of them have the same meat", Foods.ALL.has("veal_leg") and Foods.ALL.has("duck_breast") and Larder.SAME.get("veal_leg") == "beef" and Larder.SAME.get("duck_leg") == "chicken")


func _carried() -> void:
	var a := sheep()
	check("about as heavy as a lamb", a.kilos() > 15.0 and a.kilos() < 40.0, a.kilos())
	var p := Places.at("animal_cart") * Vector3(0, 0, 0)
	await stand(Places.GROUND.animal_cart.cook.x, Places.GROUND.animal_cart.cook.y, a.global_position)
	await press(a.global_position)
	await wait(1.2)
	check("both hands take it", c.hands[0].held == a and c.hands[1].held == a, p)
	check("one in front and one behind", c.hands[0].grip.origin.distance_to(c.hands[1].grip.origin) > 0.4, c.hands[0].grip.origin.distance_to(c.hands[1].grip.origin))
	await stand(WHEEL.x, WHEEL.y, n.spit().to_global(Vector3(0, Spit.HIGH, 0)))
	await wait(0.4)
	await click()
	await wait(1.2)
	await _on_the_spit()


func _on_the_spit() -> void:
	var a := sheep()
	check("it hangs on the spit", a.seat_on != null and n.on_spit() == a and c.hands[0].held == null)
	var w := k.get_node_or_null("Shawarma")
	check("the roll of shawarma lies below the bench", w != null and w.is_away() and w._lying().body.global_position.distance_to(n.bench.below().origin) < 0.12, w._lying().body.global_position if w else null)
	check("and it can't go back now", not w.put_back())
	var s := n.spit()
	s.speed = 1.0
	var was := a.limbs[7].global_position
	await wait(0.8)
	check("it turns with the bar", a.limbs[7].global_position.distance_to(was) > 0.02)
	n.taken(a)
	a.global_position += Vector3.UP
	check("lifted off, the bar is free", s.is_free())
	check("and the roll goes back with one word", w.put_back() and not w.is_away())


## seconds over the embers, `spin` radians a second
func roast(secs: float, spin: float) -> void:
	var a := n.on_spit()
	var s := n.spit()
	s._burns_at(0.5)                                         # a good fire: all of this was measured over that one. A game begins with a gentle one
	for b in s.beds:
		b.settled()
	for i in int(secs / 0.1):
		s.angle = fposmod(s.angle + spin * 0.1, TAU)
		s.axle.basis = Basis(Vector3.BACK, s.angle)
		a._process(0.0)
		for l in a.limbs:
			if is_instance_valid(l) and l.on_body == a:
				l._follow_body()
				n._cook(a, l, s, 0.1)
	for l in a.limbs:
		if is_instance_valid(l) and l.on_body == a:
			l.judged()


func _roasts() -> void:
	await hang()
	n.spit().speed = 0.0
	var a := sheep()
	var leg := a.limbs[6]
	check("it begins raw", leg.by_crust()[0] < 0.05, leg.by_crust())
	roast(75.0, 0.6)
	var half: float = leg.by_crust()[0]
	roast(125.0, 0.6)
	print("MARK parts at 75 ", half)
	check("slowly it gets done", half > 0.15 and half < 0.75 and leg.by_crust()[0] > 0.8, [half, leg.by_crust()[0]])
	for l in a.limbs:
		var b := l.by_crust()
		check("%s is done and not burnt" % l.kind, b[0] > 0.7 and b[0] < 1.25 and b[2] < 0.05, b)
	check("the kitchen knows", absf(Morsels.at(k).of(leg).done - leg.by_crust()[0]) < 0.12, Morsels.at(k).of(leg).done)
	var most := 0.0
	var least := 1.0
	for i in RoastCrust.PLACES:
		if a.limbs[5].net.cover[i] >= 0:                     # a leg lies on it
			continue
		var x := a.limbs[5].crust.brown[i]
		most = maxf(most, x)
		least = minf(least, x)
	check("turned all the time it is brown all round", least > 0.05 and most < Browning.DARK, [least, most])


func _apart() -> void:
	await hang()
	n.spit().speed = 0.0
	roast(210.0, 0.6)
	var a := sheep()
	var cuts: Node = k.get_node("Cuts")
	var leg := a.limbs[6]
	var done: float = leg.by_crust()[0]
	await stand(WHEEL.x, WHEEL.y, a.global_position)
	cuts.take_off(leg)
	await wait(1.6)
	check("a leg comes off into the free hand", leg.on_body == null and leg.holders.size() == 1, leg.holders)
	check("as done as it was", absf(leg.by_crust()[0] - done) < 0.03, [done, leg.by_crust()[0]])
	k.release(leg.holders[0]) if leg.holders else null
	var side := a.limbs[3]
	var shoulder := a.limbs[1]
	cuts.take_off(side)
	await wait(2.2)
	check("a side of ribs brings its shoulder along", side.on_body == null and shoulder.on_body == null)
	for l: Limb in [side, shoulder]:
		check("%s doesn't fall into the embers" % l.kind, l.holders.size() > 0 or l.global_position.y > 0.6 and n.bench.gap(Vector2(l.global_position.x, l.global_position.z)) < 0.1, l.global_position)
	for h in c.hands:
		if h.held:
			k.release(h)
	check("the rest still hangs there", a.left_on() == 6 and n.on_spit() == a, a.left_on())
	await _as_food()
	await _late_friend()


func _as_food() -> void:
	var a := sheep()
	var ribs: Limb = a.limbs[4]
	k.get_node("Cuts").take_off(ribs)
	await wait(2.0)
	for h in c.hands:
		if h.held:
			k.release(h)
	check("it counts as lamb for the taste of a soup", Larder.SAME.get("lamb_leg") == "lamb" and Larder.SAME.get("lamb_tail") == "tail_fat")
	var was := ribs.by_crust()[0] as float
	ribs.global_transform = Transform3D(Basis(), n.bench.to_global(Vector3(0, AnimalBench.TOP + 0.2, 0)))
	var parts: Dictionary = ribs.lump.cut(Vector3.BACK, 0.0) if ribs.lump.has_method("cut") else {}
	check("a knife goes through it anywhere", parts.has("over") and parts.over.volume > 0.0 and parts.under.volume > 0.0 if parts else false)
	check("what is cut from the middle is rarer than the rim", ribs.crust.done_at(ribs.net, ribs.net.row[4]) <= ribs.crust.done_at(ribs.net, ribs.net.spot[4 * 16]) + 0.001, was)


func _late_friend() -> void:
	var a := sheep()
	var w: Dictionary = bytes_to_var(var_to_bytes(n.pack()))
	var had := a.left_on()
	var brown := a.limbs[5].crust.brown_all()
	n.unpack(w)
	await wait(0.2)
	var b := sheep()
	check("a friend who comes late sees the same rest of it", b == a and b.left_on() == had and n.on_spit() == a, [b.left_on(), had])
	check("as brown", absf(b.limbs[5].crust.brown_all() - brown) < 0.02)
	check("all of it fits into one message", var_to_bytes(w).size() < 12000, var_to_bytes(w).size())


func _another() -> void:
	await hang()
	var a := sheep()
	for i in 9:
		var l: Variant = a.limbs[i] if is_instance_valid(a) else null
		if is_instance_valid(l) and l.on_body == a:
			k.get_node("Cuts").take_off(l)
			await wait(0.1)
	await wait(1.0)
	check("nothing is left of it", n.on_spit() == null and one("sheep") == null, n.all.size())
	for i in k.items.duplicate():
		if i is Limb:
			k.vanish(i)
	n._gone[0] = Animals.SOON - 0.5
	await wait(1.5)
	check("and another one is brought", sheep() != null and sheep().left_on() == 9 and sheep().shelved)
	check("a raw one", sheep() != null and sheep().limbs[6].by_crust()[0] < 0.01)
	await hang()
	roast(20.0, 0.0)
	k.tidy()
	await wait(1.0)
	check("starting over, all of them lie there raw", n.all.size() == 7 and n.all.all(func(a: Animal) -> bool: return a.is_new() and a.shelved and a.seat_on == null), n.all.size())
	var limbs := k.items.filter(func(i: Item) -> bool: return i is Limb and not (Roast.at(k) and i.id == Roast.at(k)._leg))
	check("and nothing of the old one is left", n.on_spit() == null and limbs.size() == 47, limbs.size())
	check("the roll is back on the spit", not k.get_node("Shawarma").is_away())


func _side_by_side() -> void:
	k.tidy()
	await wait(0.3)
	var birds: Array = n.all.filter(func(a: Animal) -> bool: return a.kind in ["hen", "duck", "turkey"])
	check("four birds", birds.size() == 4)
	for b: Animal in birds:
		var x := n.room_at(b, 0.1)
		check("there is room for %s" % b.kind, x < 9.0, x)
		await hang(b, x)
	await wait(1.0)
	check("all four on one bar", n.turning().size() == 4, n.turning().size())
	check("the bar lies low for them", n.spit().high == Spit.LOW)
	for a: Animal in birds:
		for b: Animal in birds:
			if a != b:
				var far := absf(n.spit().to_local(a.global_position).x - n.spit().to_local(b.global_position).x)
				check("none hangs in another", far > a.card.long + b.card.long - 0.001, far)
	n.taken(birds[0])
	birds[0].global_position += Vector3.UP
	check("one is lifted off, the others go on", n.turning().size() == 3 and not n.spit().is_free())
	k.tidy()
	await wait(0.3)
	await hang(one("goat"))
	check("a goat first, and it hangs in the middle", absf(n.spit().to_local(n.on_spit().global_position).x) < 0.01)
	var c1: Animal = one("hen")
	var x := n.room_at(c1, 0.6)
	check("and a chicken still finds room beside it", x < 9.0 and absf(x) > one("goat").card.long, x)
	await hang(c1, x)
	await wait(0.6)
	check("both hang high", n.turning().size() == 2 and n.spit().high == Spit.HIGH and absf(c1.global_position.y - one("goat").global_position.y) < 0.01)
	check("no room for a calf", n.room_at(one("calf"), 0.0) == 9.0)
	var w: Dictionary = bytes_to_var(var_to_bytes(n.pack()))
	n.unpack(w)
	await wait(0.2)
	check("a friend who comes late sees them in the same places", n.turning().size() == 2 and absf(n.spit().to_local(c1.global_position).x - x) < 0.01, n.spit().to_local(c1.global_position).x)
	k.tidy()
	await wait(0.3)


func _birds() -> void:
	for kind: String in ["goat", "calf"]:
		await hang(one(kind))
		var big := n.on_spit()
		roast(200.0, 0.6)
		print("MARK %s after 200: " % kind, big.limbs.map(func(l: Limb) -> String: return "%s %.2f %.2f %.2f" % ([l.kind] + l.by_crust())))
		k.tidy()
		await wait(0.3)
	var a := one("hen")
	await stand(Places.GROUND.animal_cart.cook.x, Places.GROUND.animal_cart.cook.y, a.global_position)
	await press(a.global_position)
	await wait(1.0)
	check("one hand is enough for a chicken", c.hands[0].held == a and c.hands[1].held == null, c.hands[0].held)
	await stand(WHEEL.x, WHEEL.y, n.spit().to_global(Vector3(0.3, Spit.LOW, 0)))
	await wait(0.4)
	await click()
	await wait(1.2)
	check("it hangs where one points", a.seat_on != null and absf(n.spit().to_local(a.global_position).x - 0.3) < 0.12, n.spit().to_local(a.global_position))
	n.spit().speed = 0.0
	for i in 5:
		roast(25.0, 0.6)
		print("MARK chicken after %d: " % (i * 25 + 25), a.limbs.map(func(l: Limb) -> String: return "%s %.2f %.2f %.2f" % ([l.kind] + l.by_crust())))
	for l in a.limbs:
		var b := l.by_crust()
		check("%s is done and not burnt" % l.kind, b[0] > 0.7 and b[0] < 1.4 and b[2] < 0.10, b)


## on the open ground it must not fight with its own legs
func _dropped() -> void:
	k.tidy()
	await wait(0.3)
	for kind: String in ["sheep", "hen"]:
		var a := one(kind)
		a.shelve(false)
		a.global_transform = Transform3D(Basis(), Vector3(-20, 0.6, -3))
		var spun := 0.0
		var t := 0.0
		while t < 1.9:
			await wait(0.1)
			t += 0.1
			if t > 1.0:
				spun = maxf(spun, a.angular_velocity.length() + a.linear_velocity.length())
		check("%s that somebody drops lies still" % kind, spun < 0.3, spun)
	await wait(3.0)
	var s := one("sheep")
	check("and waits there for somebody to pick it up", s.global_position.distance_to(Vector3(-20, 0, -3)) < 1.0, s.global_position)
	await wait(60.0)
	check("forgotten there, it is back on the cart after a while", s.global_position.distance_to(n.cart.global_position) < 1.5, s.global_position)
	k.tidy()
	await wait(0.3)


## the giant of the pond without its kettle: too long for one hand, right for the bench, the cleaver and the spit
func _big_fish() -> void:
	var a := n._bring("mangar", range(5).map(func(_i: int) -> int: return k.new_id()), Transform3D(Basis(), SPOT + Vector3(0, 0.3, 0)))
	a.shelve(false)
	await wait(3.5)
	check("no head, and all in one skin", a.left_on() == 4 and not a.plan.any(func(p: Dictionary) -> bool: return "head" in p.name) and a.kilos() > 25.0, a.kilos())
	check("it stays where somebody left it", Vector2(a.global_position.x, a.global_position.z).distance_to(Vector2(SPOT.x, SPOT.z)) < 0.5, a.global_position)
	c.place = Vector2(SPOT.x + 0.2, SPOT.z - 0.9)
	await wait(0.2)
	await press(a.global_position)
	await wait(1.2)
	check("both arms take it", c.hands[0].held == a and c.hands[1].held == a, c.hands[0].held)
	await stand(SPOT.x + 0.2, SPOT.z - 1.15, SPOT + Vector3(0, 0.05, 0.2))
	await click()
	await wait(1.5)
	check("a click on the ground lays it down there", c.hands[0].held == null and a.global_position.distance_to((SPOT + Vector3(0, 0.1, 0.2))) < 1.0 and a.global_position.y < 0.4, [f.job, a.global_position])
	check("on its side", absf(a.global_basis.x.y) > 0.9, a.global_basis.x)
	await wait(40.0)
	check("and nothing takes it away", is_instance_valid(a) and a.global_position.distance_to((SPOT + Vector3(0, 0.1, 0.2))) < 1.0, "")
	await stand(SPOT.x + 0.2, SPOT.z - 0.95, a.global_position)
	await click()
	await wait(1.2)
	check("and both arms take it again", c.hands[0].held == a and c.hands[1].held == a, c.hands[0].held)
	await stand(Places.ground("animal_bench").cook.x, Places.ground("animal_bench").cook.y, n.bench.to_global(Vector3(0, AnimalBench.TOP, 0)))
	await wait(0.4)
	await click()
	await wait(1.4)
	check("on the bench it lies on its side", absf(a.global_basis.x.y) > 0.95 and n.bench.gap(Vector2(a.global_position.x, a.global_position.z)) <= 0.0, [a.global_basis.x, a.global_position])
	n.taken(a)
	await hang(a)
	n.spit().speed = 0.0
	roast(230.0, 0.6)
	for l in a.limbs:
		var b := l.by_crust()
		check("%s is done and not burnt" % l.kind, b[0] > 0.7 and b[0] < 1.25 and b[2] < 0.10, b)
	k.get_node("Cuts").take_off(a.limbs[3])
	await wait(1.8)
	check("its tail comes off over the fire", a.left_on() == 3 and not k.items.filter(func(i: Item) -> bool: return i.kind == "mangar_tail").is_empty(), a.left_on())
	check("and tastes of carp", Larder.SAME.get("mangar_tail") == "carp", Larder.SAME.get("mangar_tail"))
	k.tidy()
	await wait(1.0)
	check("starting over, it is gone", one("mangar") == null and n.all.size() == 7, n.all.size())
