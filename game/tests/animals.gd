extends "res://tests/moving.gd"
## Whole animals from the bench to the pot:   godot --headless --fixed-fps 60 res://tests/animals.tscn
## (the hands and the walking come from tests/moving.gd)

var n: Animals


func tests() -> Array[Callable]:
	n = k.get_node_or_null("Animals")
	if n == null:                                            # see `node` in animals/part.gd
		print("whole animals stay out of this version")
		return []
	return [_carried, _roasts, _apart, _another]


func sheep() -> Animal:
	return n.all[0] if n.all else null


## points at a place and clicks
func press(at: Vector3) -> void:
	f.look_to(at)
	await wait(0.25)
	await click()


func hang() -> void:
	var a := sheep()
	a.shelve(false)
	a.global_transform = n._over_bar(a)
	n.put_down(a)
	await wait(0.2)


func _carried() -> void:
	var a := sheep()
	check("a raw sheep lies on its bench", a != null and a.left_on() == 9 and a.shelved and n.bench.gap(Vector2(a.global_position.x, a.global_position.z)) <= 0.0)
	check("without a head", not a.plan.any(func(p: Dictionary) -> bool: return "head" in p.name))
	check("about as heavy as a lamb", a.kilos() > 15.0 and a.kilos() < 40.0, a.kilos())
	var p := Places.at("animal_bench") * Vector3(0, 0, 0)
	await stand(-5.62, 4.46, a.global_position)
	await press(a.global_position)
	await wait(1.2)
	check("both hands take it", c.hands[0].held == a and c.hands[1].held == a, p)
	check("one in front and one behind", c.hands[0].grip.origin.distance_to(c.hands[1].grip.origin) > 0.4, c.hands[0].grip.origin.distance_to(c.hands[1].grip.origin))
	await stand(-5.13, 5.16, n.spit().to_global(Vector3(0, Spit.HIGH, 0)))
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
			n._say_done(l)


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
	await stand(-5.13, 5.16, a.global_position)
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
	check("nothing is left of it", n.on_spit() == null and n.all.is_empty(), n.all.size())
	for i in k.items.duplicate():
		if i is Limb:
			k.vanish(i)
	n._gone = Animals.SOON - 0.5
	await wait(1.5)
	check("and another one is brought", sheep() != null and sheep().left_on() == 9 and sheep().shelved)
	check("a raw one", sheep() != null and sheep().limbs[6].by_crust()[0] < 0.01)
	await hang()
	roast(20.0, 0.0)
	k.tidy()
	await wait(1.0)
	check("starting over, a whole raw one lies on the bench", n.all.size() == 1 and sheep().left_on() == 9 and sheep().seat_on == null and sheep().shelved, n.all.size())
	check("and nothing of the old one is left", n.on_spit() == null and k.items.filter(func(i: Item) -> bool: return i is Limb).size() == 9)
	check("the roll is back on the spit", not k.get_node("Shawarma").is_away())
