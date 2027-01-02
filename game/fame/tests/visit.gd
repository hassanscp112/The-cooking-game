extends "res://evening/tests/save.gd"
## Somebody who has walked very far comes, unties what it carried here, and gets its meal (specials.gd, bundles.gd):
##   godot --headless --fixed-fps 60 res://fame/tests/visit.tscn -- [_dune _cliff ...]
## All of it at once takes a while; the parts are independent of each other, so run several side by side

const InPan := preload("res://tests/in_pan.gd")
const GRAMS := {desert_truffle = 60.0, honeycomb = 25.0, onion = 40.0, cloudberry = 40.0, pumpkin = 90.0, vanilla = 3.0}      # what gives itself to the soup. Meat and prawns are real pieces

var fame: Fame


func tests() -> Array[Callable]:
	super()
	fame = k.get_node("Fame")
	g.coming = false
	return [_nowhere_else, _dune, _cliff, _diver, _frost, _leaf, _it_sends_them, _nobody_unties, _cloth_stays, _late_friend_sees, _stop_in_between, _clean_up]


func fresh() -> void:
	super()
	fame.gifts.unpack([])
	fame.kept({points = 60})
	e.pages.clear()


func far(kind: String, meal: String) -> int:
	fame.next_meal = meal
	var n := await come(kind)
	fame.next_meal = ""
	return n


func things_of(kind: String) -> Array:
	return k.items.filter(func(it: Item) -> bool: return it.kind == kind)


## of this kind, on its cloth. There may be more of it elsewhere, in a crate
func on_cloth(n: int, kind: String) -> Array:
	var at: Transform3D = fame.gifts.all[n].at
	return things_of(kind).filter(func(it: Item) -> bool: return it.global_position.distance_to(at.origin) < 0.3)


func clear_of(kinds: Array) -> void:
	for it: Item in k.items.duplicate():
		if it.kind in kinds:
			k.remove_item(it.id)


func opens(n: int) -> bool:
	return fame.gifts.all.has(n) and fame.gifts.all[n].open


## on a cart that has everything one can buy
func _nowhere_else() -> void:
	var here := k.items.filter(func(it: Item) -> bool: return Specials.rare(it.kind)).map(func(it: Item) -> Array: return [it.kind, it.global_position.snappedf(0.1)])
	check("nothing of what they bring stands in this kitchen", here.is_empty(), here)
	check("so nobody else can ask for it", not e.can().foods.any(func(food: String) -> bool: return Specials.rare(food)), e.can().foods)


func _dune() -> void:
	await _whole_visit("dune", "lamb_truffles")


func _cliff() -> void:
	await _whole_visit("cliff", "honey_lamb")


func _diver() -> void:
	await _whole_visit("diver", "prawn_soup")


func _frost() -> void:
	await _whole_visit("frost", "berry_venison")


func _leaf() -> void:
	await _whole_visit("leaf", "pumpkin_vanilla")


func _whole_visit(kind: String, meal: String) -> void:
	fresh()
	var m: Array = Specials.ALL[kind].meals[meal]
	for other: Dictionary in Specials.ALL.values():          # also what the one before left lying: a cloth goes only when it is bare
		for its: Array in other.meals.values():
			clear_of(its[3].keys())
	var n := await far(kind, meal)
	var t: Traveler = g.who[n]
	check("%s wants its own meal" % kind, e.slips[n].say == m[0] + "." and e.slips[n].order.of == m[2] and e.slips[n].far == meal, e.slips[n])
	await wait(0.1)
	check("one doesn't see its gift yet", fame.gifts.all.has(n) and not fame.gifts.all[n].open and not fame.gifts.all[n].node.visible)
	var said := [""]
	var hears := func(what: String, _s: float) -> void: said[0] = what
	k.says.connect(hears)
	check("it unties it on the counter", await until(opens.bind(n), 60.0), t.state)
	check("with its own hands", t.state == "ordering", t.state)
	await wait(0.8)
	k.says.disconnect(hears)
	check("and one line tells what it is", said[0] == Specials.ALL[kind].tells, said[0])
	var at: Transform3D = fame.gifts.all[n].at
	var there := []
	for food: String in m[3]:
		var its := on_cloth(n, food)
		if its.size() != m[3][food]:
			there.append([food, its.size()])
		for it: Item in its:
			var p := at.affine_inverse() * it.global_position
			if absf(p.x) > Bundles.HALF.x or absf(p.z) > Bundles.HALF.y or p.y < -0.01 or p.y > 0.14 or it.linear_velocity.length() > 0.3 or not g._left.has(it.id):
				there.append([food, p, it.linear_velocity, g._left.has(it.id)])
	check("everything it carried lies still on the cloth, and nobody eats it from there", there.is_empty(), there)
	check("beside its slip, on the cooks' side", absf(at.origin.z - (Evening.SLIP_Z - Bundles.BEHIND)) < 0.01 and absf(at.origin.y - Kitchen.TOP) < 0.01)
	check("then it sits down like everybody else", await until(sits.bind(n), 60.0), t.state)
	var b := bowl_at(2, -0.9, 0.0)                           # a cook makes it: what lay on the cloth goes into the bowl, and that to its slip
	for o in k.riders(b):
		k.remove_item(o.id)
	var parts := {water = 250.0, broth = 60.0}
	for food: String in m[2]:
		if GRAMS.has(food):
			parts[food] = GRAMS[food]
	l.brews[b.id] = Brew.new(parts, 64.0)
	l.brews[b.id].melted["~salt"] = l.brews[b.id].amount() * 0.0075
	for food: String in m[3]:
		for it: Item in on_cloth(n, food):
			if GRAMS.has(food):
				k.remove_item(it.id)
				continue
			var all: Array = InPan.cut(k, it, 0.018, 1) if food != "red_prawn" else [it]
			for i in all.size():
				if i > 2:
					k.remove_item(all[i].id)
					continue
				Morsels.at(k).tell(all[i], {done = 1.1, heat = 66.0, how = "pot"})
				l._go(all[i].id, b.id)
	await wait(0.4)
	check("the cloth is bare", fame.gifts.bare(n), k.items.filter(func(it: Item) -> bool: return it.global_position.distance_to(at.origin) < 0.3).map(func(it: Item) -> String: return it.kind))
	b.global_position = Vector3(Evening.SPOTS[e.slips[n].spot] + 0.02, Kitchen.TOP + 0.002, Places.front("bowls"))
	b.reset_physics_interpolation()
	var had := fame.points
	check("it tastes it", await until(func() -> bool: return e.slips.get(n, {}).has("verdict"), 50.0), t.state)
	var v: Dictionary = e.slips[n].get("verdict", {})
	check("that was it, and it was good", v.get("asked", false) and v.get("good", false), v)
	check("it says so in its own words", v.get("line", "") in Specials.ALL[kind].yes, v.get("line"))
	check("and pays more than anybody else", e.coins_in(n) >= Worth.FAR + 5, e.coins_in(n))
	check("the word about that goes far", fame.points - had >= Fame.FAR + Fame.BOTH and fame.points - had <= Fame.FAR + Fame.TO_THE_LETTER + Fame.NEW, fame.points - had)
	await until(func() -> bool: return fame.shown == fame.points, 20.0)
	check("and one sees it when it shows its face", fame.shown == fame.points, [fame.shown, fame.points])
	check("it pays and takes its cloth along", await until(func() -> bool: return t.state in ["paid", "leaving"] or not is_instance_valid(t), 90.0) and not fame.gifts.all.has(n), [t.state if is_instance_valid(t) else "gone", fame.gifts.all.keys(), k.items.filter(func(it: Item) -> bool: return it.global_position.distance_to(at.origin) < 0.3).map(func(it: Item) -> Array: return [it.kind, at.affine_inverse() * it.global_position])])
	check("it is remembered", fame.met[kind].times == 1 and fame.met[kind].meal == meal and fame.last == kind, fame.met)


## the host asks who comes next
func _it_sends_them() -> void:
	fresh()
	e.today.meals = 5
	fame.kept({points = Fame.begins(Specials.FIRST) - 1})
	check("nobody before the word has gone far enough", fame.sends() == "")
	fame.kept({points = Fame.begins(Specials.FIRST)})
	check("then the desert walker", fame.sends() == "dune", fame.sends())
	e.today.meals = 0
	check("but never as the first guest of a day", fame.sends() == "")
	e.today.meals = 5
	g.crowd.on = true
	for i in 3000:
		if g.who:
			break
		e._arrivals(g, 0.1)
	g.crowd.on = false
	check("so that one is on its way", g.who.values().any(func(t: Traveler) -> bool: return t.kind == "dune") or g.next_kind == "dune", [g.who.values().map(func(t: Traveler) -> String: return t.kind), g.next_kind])
	g.next_kind = ""
	if g.who.is_empty():
		await far("dune", "")
	check("and no second one while it is here", fame.sends() == "", fame.sends())


## it goes away again before it has reached the counter: the gift is there all the same, or its slip would ask for what nobody has
func _nobody_unties() -> void:
	fresh()
	clear_of(["desert_truffle"])
	var n := await far("dune", "lamb_truffles")
	await wait(0.5)
	g.who[n].queue_free()
	g.who.erase(n)
	check("it is untied by itself", await until(opens.bind(n), Bundles.LATE + 3.0))
	await wait(0.6)
	check("what was in it is there", things_of("desert_truffle").size() == 2, things_of("desert_truffle").size())


func _cloth_stays() -> void:
	check("the cloth stays as long as something lies on it", fame.gifts.all.size() == 1, fame.gifts.all.keys())
	if fame.gifts.all.is_empty():
		return
	await wait(1.5)
	check("even when nobody it belongs to is there", fame.gifts.all.size() == 1, fame.gifts.all.keys())
	clear_of(["desert_truffle", "lamb"])
	check("then it is folded away", await until(func() -> bool: return fame.gifts.all.is_empty(), 3.0), fame.gifts.all.keys())
	await wait(0.8)
	check("and gone", fame.gifts.get_child_count() == 0, fame.gifts.get_child_count())


## somebody joins: what stands there and what is still in its bag
func _late_friend_sees() -> void:
	fresh()
	clear_of(["desert_truffle", "lamb"])
	var n := await far("dune", "lamb_truffles")
	await wait(0.2)
	var w: Dictionary = bytes_to_var(var_to_bytes(fame.pack()))
	check("a friend hears of the gift in its bag", w.gifts.size() == 1 and w.gifts[0][4] == false, w)
	fame.unpack(w)
	await wait(0.1)
	check("it is as if the friend had been there", fame.gifts.all.has(n) and not fame.gifts.all[n].node.visible and fame.points == 60 and fame.pack() == w, [fame.pack(), w])
	await until(opens.bind(n), 60.0)
	await wait(0.6)
	w = bytes_to_var(var_to_bytes(fame.pack()))
	fame.unpack(w)
	await wait(0.1)
	check("and the same when it lies open", opens(n) and fame.gifts.all[n].node.visible and things_of("desert_truffle").size() == 2, [fame.gifts.all, things_of("desert_truffle").size()])


## the cooks stop for today, once with the gift still in the bag and once with it open
func _stop_in_between() -> void:
	fresh()
	clear_of(["desert_truffle", "lamb"])
	var n := await far("dune", "lamb_truffles")
	await wait(4.0)
	check("it is still on its way", not opens(n))
	await _stop_and_go_on()
	check("fame is back", fame.points == 60 and fame.shown == 60, fame.points)
	check("whoever was on the way has its gift, in the bag or on the counter", fame.gifts.all.size() == 1, fame.gifts.all)
	if fame.gifts.all.is_empty():
		return
	n = fame.gifts.all.keys()[0]
	check("and it comes to lie there", await until(opens.bind(n), 60.0), g.who.values().map(func(t: Traveler) -> Array: return [t.kind, t.state]))
	await wait(0.8)
	check("once, not twice", things_of("desert_truffle").size() == 2, things_of("desert_truffle").size())
	check("all see the star on its slip, and it will still pay for the way", e.slips[n].get("far", "") == "lamb_truffles" and e.slips[n].get("yes", []) == Specials.ALL.dune.yes, e.slips[n])
	await until(sits.bind(n), 60.0)
	await _stop_and_go_on()
	n = fame.gifts.all.keys()[0] if fame.gifts.all else -1
	check("with the cloth open it is the same", opens(n) and fame.gifts.all[n].node.visible and things_of("desert_truffle").size() == 2, [fame.gifts.all, things_of("desert_truffle").size()])
	check("and its slip still wants that meal", e.slips.get(n, {}).get("far", "") == "lamb_truffles", e.slips.get(n))


func _stop_and_go_on() -> void:
	Saved.write({game = Saved.game(), cart = e.to_keep(), whole = k.whole()})
	main.to_front()
	await wait(0.3)
	await start_again()
	g.coming = false
	e.guests().crowd.on = false
	fame = k.get_node("Fame")
