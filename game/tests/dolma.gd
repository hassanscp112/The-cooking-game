extends "res://tests/moving.gd"
## Rice and dolma, by hand:   godot --headless --fixed-fps 60 res://tests/dolma.tscn [-- _rolling ...]
## (the hands and the walking come from tests/moving.gd)

var d: DolmaStation
var g: Grains
var soup: Liquids


func tests() -> Array[Callable]:
	return [_rolling, _by_clicks, _in_one_go, _another_pinch, _onions, _vegetables, _chops, _into_the_palm, _walking_off, _pressing, _stove_door, _cooking_dolma, _burning, _washing, _onto_the_stove, _cooking_rice, _sack_to_plate, _turning_rice, _turning_dolma, _sharing, _under_the_plate, _serving, _saffron, _late_friend, _with_a_finger]


func find() -> void:
	d = DolmaStation.at(k)
	g = Grains.at(k)
	soup = k.get_node("Liquids") as Liquids


## everything back where it was and nothing in it. `fire`: and the wide pot stands on the stove
func again(fire := false) -> void:
	find()
	for h in c.hands:
		if h.held:
			k.release(h)
	k.tidy()
	d.tidy()
	g.tidy()
	d.goal = 0.6
	load("res://input/jobs/dolma_wrap.gd")._last = "leaf"      # and not what the step before wrapped
	for it: Item in k.items:
		if it.id >= DolmaStation.FIRST and it.id < DolmaStation.FIRST + 100:
			it.global_transform = it.home
			it.linear_velocity = Vector3.ZERO
			it.sleeping = true
	for it in k.items.duplicate():
		if it is Rolls:
			k.vanish(it)
	if fire:
		on_the_fire()
	f.walk = Vector2(0, 0.3)                                   # a step, and the cook stands upright again after the stove's low door
	await wait(0.1)
	f.walk = Vector2.ZERO
	await wait(0.7)


func on_the_fire() -> void:
	var pot := thing("wide_pot")
	pot.global_transform = Transform3D(Basis(Vector3.UP, d.stove.turn), Vector3(d.STOVE.x, DolmaStation.SEAT + 0.002, d.STOVE.y))
	pot.linear_velocity = Vector3.ZERO


## stands at the rice table, x along it, z from the cook's side (minus) to the fire, and looks at something
func by(x: float, z: float, it: Item, spot := Vector3(0, 0.02, 0)) -> void:
	var p := d.table.out(Vector2(x, z))
	await stand(p.x, p.y, it.global_transform * spot)
	f.look_to(it.global_transform * spot)
	await wait(0.12)


func pull(x: float, y: float, secs: float) -> void:
	var n := maxi(1, roundi(secs * 60.0))
	for i in n:
		f.drag += Vector2(x, y) / n
		await get_tree().process_frame


func press(on := true) -> void:
	f.grip = on
	await wait(0.03)


func what() -> Array:
	return [f.job, f.over.kind if f.over else "", f._hit.collider if f._hit else null, f.hand().held, f.other().held, f.state]


func lid_off() -> void:
	thing("cloth_lid").global_transform = Transform3D(Basis(), Vector3(0.0, Kitchen.TOP + 0.05, 0.55))


func lid_on() -> void:
	var pot := thing("wide_pot")
	thing("cloth_lid").global_transform = pot.global_transform * Transform3D(Basis(), Vector3(0, DolmaStation._rim(pot) + 0.001, 0))


func board() -> RollBoard:
	return thing("roll_board") as RollBoard


## so many cooked rolls stand in the wide pot, ring by ring
func packed(n: int, cooked := 1.0, tight := 0.2) -> Pack:
	var pot := thing("wide_pot")
	var p := d.pack_of(pot)
	var near := Vector2(0, 0.13)
	for i in n:
		var w := Wrap.new()
		w.seed = float(i % 2) + fmod(i * 0.377, 0.97)
		w.tight = tight
		w.fill = Lot.handful({rice = 17.0, lamb = 17.0, onion = 5.0, parsley = 1.0, dill = 0.6, tomato_paste = 1.6, "~salt" = 0.36})
		for what: String in ["skin", "done", "meat", "sauce"]:
			w.set(what, cooked)
		var t := p.place(w, near)
		p.add(w, t)
		near = Vector2(t.origin.x, t.origin.z)
	d._show(pot)
	return p


# ------------------------------------------------------------ rolling, one at a time

const HERE := 0.055              # before the board

## what lies in the wide pot
func laid() -> int:
	return d.pack_of(thing("wide_pot")).what.size()


## looks at the board and clicks: the step it offers has to be this one
func step(what: String, secs: float, on: Item = null) -> void:
	f.look_to((on if on else board() as Item).global_position)
	await wait(0.2)
	check("it says " + what, f.job == what, f.job)
	await click()
	await wait(secs)


func _rolling() -> void:
	await again()
	DolmaByHand.made = 0
	var b := board()
	var had := g.ml(thing("filling_bowl"))
	await by(HERE, -0.81, b)
	check("the empty board says lay", f.job == "lay", f.job)
	await press()
	await pull(0.20, 0.0, 0.3)
	await wait(0.10)
	check("the leaf hangs from your hand", d.carry.what(c.peer, 1) == "leaf" and b.leaves() == 0, [d.carry.what(c.peer, 0), d.carry.what(c.peer, 1), b.leaves()])
	await wait(0.8)
	check("one leaf lies on the board", b.leaves() == 1 and not d.carry.has(c.peer, 1), b.leaves())
	await pull(0.0, 0.20, 0.3)
	await wait(0.25)
	check("a pinch of filling is in your hand", d.carry.what(c.peer, 0) == "stuff", d.carry.what(c.peer, 0))
	await wait(0.9)
	check("and lies on the leaf", b.filled() == 1 and not d.carry.has(c.peer, 0), b.filled())
	var ml: float = b.wraps[1].ml() if b.wraps[1] else 0.0
	check("what is in it is gone from the bowl", ml > 20.0 and absf(had - g.ml(thing("filling_bowl")) - ml) < 4.0, [had, g.ml(thing("filling_bowl")), ml])
	await pull(0.0, -0.05, 0.15)
	await wait(0.5)
	check("half a push is half a roll", b.s[1] > 0.1 and b.s[1] < 0.7, b.s)
	await pull(0.0, -0.40, 0.5)
	await wait(1.0)
	check("pushed on it is rolled", b.s[1] >= 1.0, b.s)
	await pull(0.20, 0.0, 0.3)
	await wait(0.4)
	check("it is between your fingers", d.carry.what(c.peer, 0) == "wrap" or laid() == 1, [d.carry.what(c.peer, 0), laid()])
	await wait(1.0)
	await press(false)
	await wait(0.4)
	check("and lies in the pot", laid() == 1 and b.leaves() == 0 and f.hand().held == null and not d.carry.has(c.peer, 0), [laid(), b.leaves(), f.hand().held])
	var w := d.pack_of(thing("wide_pot")).what[0]
	check("firm, and with all that was put into it", w.tight > 0.1 and absf(w.ml() - ml) < 0.5, [w.tight, w.ml(), ml])


func _by_clicks() -> void:
	await again()
	await by(HERE, -0.81, board())
	for n in 3:
		await step("lay", 1.2)
		await step("fill", 1.2)
		await step("roll", 1.5)
		await step("pack", 1.4)
	var p := d.pack_of(thing("wide_pot"))
	check("three of them, one after the other", p.what.size() == 3, p.what.size())
	var near := 9.0
	for i in 2:
		near = minf(near, p.at[i].origin.distance_to(p.at[i + 1].origin))
	check("beside each other, not in each other", near > 0.02 and near < 0.12, near)


## without ever letting go, and faster than the hands: they remember what comes next
func _in_one_go() -> void:
	await again()
	DolmaByHand.made = 8
	await by(HERE, -0.81, board())
	await press()
	for n in 2:
		await pull(0.20, 0.0, 0.25)
		await wait(0.30)
		await pull(0.0, 0.20, 0.25)
		await wait(0.35)
		await pull(0.0, -0.40, 0.40)
		await wait(0.35)
		await pull(0.20, 0.0, 0.25)
		await wait(0.75)
		await pull(-0.20, 0.0, 0.25)
		await wait(0.55)
	await press(false)
	await wait(0.8)
	check("two dolma in one go", laid() == 2, [laid(), board().leaves(), f.job])


func _another_pinch() -> void:
	await again()
	var b := board()
	await by(HERE, -0.81, b)
	await step("lay", 1.2)
	await step("fill", 1.2)
	var ml: float = b.wraps[1].ml()
	f.look_to(b.global_position)
	await wait(0.2)
	await press()
	await pull(0.0, 0.20, 0.3)
	await press(false)
	await wait(1.4)
	check("towards you once more: a fuller one", b.wraps[1].ml() > ml * 1.5, [ml, b.wraps[1].ml()])


func _onions() -> void:
	await again()
	await by(0.53, -0.81, thing("veg_basket"), Vector3(-0.06, 0.08, 0))
	check("the basket says lay", f.job == "lay", what())
	await click()
	await wait(1.5)
	check("a shell of an onion lies on the board", board().wraps.any(func(w: Wrap) -> bool: return w != null and w.kind == "onion"), board().leaves())
	await step("fill", 1.2)
	await step("roll", 1.5)
	await step("pack", 1.4)
	check("rolled up in the pot", laid() == 1 and d.pack_of(thing("wide_pot")).what[0].kind == "onion", laid())
	await step("lay", 1.2)
	check("and the next one is an onion too", board().wraps.any(func(w: Wrap) -> bool: return w != null and w.kind == "onion"), board().leaves())


func _vegetables() -> void:
	await again()
	var b := board()
	await by(0.53, -0.81, thing("veg_basket"), Vector3(0.06, 0.08, 0))
	check("the basket says lay", f.job == "lay", what())
	await click()
	await wait(1.5)
	check("a click stands one on the board", b.leaves() == 1 and b.wraps.any(func(w: Wrap) -> bool: return w != null and w.cup()), b.leaves())
	await step("core", 2.2)
	check("it is open", b.wraps[1] != null and b.wraps[1].open > 0.5, b.wraps[1].open if b.wraps[1] else -1.0)
	check("and the corer lies where it was", not d.carry.has(c.peer, 0), d.carry.what(c.peer, 0))
	await step("fill", 1.2)
	check("it is full", b.filled() == 1, b.filled())
	await step("close", 1.2)
	await step("pack", 1.4)
	check("and in the pot", laid() == 1 and d.pack_of(thing("wide_pot")).what[0].cup(), laid())


func _chops() -> void:
	await again()
	await by(-0.60, -0.81, thing("rib_dish"), Vector3(0, 0.05, 0))
	check("the chops want into the pot", f.job == "pack", what())
	await click()
	await wait(1.3)
	check("a click is one chop", laid() == 1, laid())
	f.look_to(thing("rib_dish").global_position + Vector3.UP * 0.05)
	await wait(0.2)
	await press()
	await wait(3.6)
	await press(false)
	await wait(1.2)
	check("held, your hand goes on, one by one", laid() >= 3 and laid() <= 7, laid())


## no pot there: they gather in your left hand, and go from there into a pot
func _into_the_palm() -> void:
	await again(true)
	await by(HERE, -0.81, board())
	for n in 3:
		await step("lay", 1.2)
		await step("fill", 1.2)
		await step("roll", 1.5)
		await step("pack", 1.4)
	var r := c.hands[1].held as Rolls
	check("three rolls lie in the left hand", r != null and r.wraps.size() == 3 and c.hands[0].held == null, [c.hands[1].held, c.hands[0].held])
	var pot := thing("wide_pot")
	await by(-1.49, -0.71, pot, Vector3(0, 0.05, 0))
	check("over the pot they want in", f.job == "pack", f.job)
	await press()
	await wait(4.5)
	await press(false)
	await wait(1.0)
	check("one after the other, and all of them lie in it", laid() == 3 and c.hands[1].held == null, [laid(), c.hands[1].held])


## you walk away with something in your fingers: it goes back, nothing hangs in the air and nothing is lost
func _walking_off() -> void:
	await again()
	var b := board()
	var bowl := thing("filling_bowl")
	var had := g.ml(bowl)
	for at: Array in [["lay", 0.45], ["fill", 0.55], ["roll", 0.40], ["pack", 0.50]]:
		await by(HERE, -0.81, b)
		check("next is " + str(at[0]), f.job == at[0], f.job)
		await click()
		await wait(at[1])
		f.walk = Vector2(0, 1)
		await wait(0.5)
		f.walk = Vector2.ZERO
		await wait(0.3)
		check("walked off at %s: the hands are empty" % at[0], not d.carry.has(c.peer, 0) and not d.carry.has(c.peer, 1) and d.hands == null, [d.carry.what(c.peer, 0), d.carry.what(c.peer, 1)])
		var on := 0.0
		for w in b.wraps:
			on += w.ml() if w else 0.0
		check("and nothing is lost", absf(had - g.ml(bowl) - on) < 4.0 or laid() > 0, [had, g.ml(bowl), on])
		await by(HERE, -0.81, b)
		if laid() == 0 and f.job == at[0]:                   # once more, to the end
			await click()
			await wait(1.6)
	check("and in the end it lies in the pot", laid() == 1, laid())


func _pressing() -> void:
	await again(true)
	var pot := thing("wide_pot")
	var p := packed(15, 0.0, 0.0)
	var firm := p.firm()
	await by(-1.49, -0.71, pot, Vector3(0, 0.05, 0))
	check("the bare hand wants to press", f.job == "press", f.job)
	await press()
	await pull(0.0, 0.2, 0.3)
	await wait(1.6)
	await press(false)
	check("leaning on them makes them firm", p.pressed > 0.3 and p.firm() >= firm, [p.pressed, firm, p.firm()])


## the iron door, with nothing on the stove and with the pot on it
func _stove_door() -> void:
	for pot: bool in [false, true]:
		await again(pot)
		var p := d.table.out(Vector2(-1.49, -0.84))
		await stand(p.x, p.y, d.handle())
		f.look_to(d.handle())
		await wait(0.2)
		check("the handle is for sliding, pot or no pot", f.job == "stove door", f.job)
		await press()
		await pull(0.0, 0.20, 0.4)
		await press(false)
		await wait(0.5)
		check("pulled down it burns lower", d.goal < 0.3 and c.hands[0].held == null, [d.goal, c.hands[0].held])


## how long until they are done, and what they are like then
func _cook(p: Pack, secs: float) -> float:
	var t := 0.0
	while t < secs:
		await wait(1.0)
		t += 1.0
		if p.done() > 0.98:
			break
	return t


func _cooking_dolma() -> void:
	await again(true)
	var pot := thing("wide_pot")
	var p := packed(25, 0.0)
	soup.fill(pot, {sour_red = 1500.0}, 20.0)
	d.goal = 1.0
	await wait(0.5)
	Engine.time_scale = 4.0
	var t := await _cook(p, 240.0)
	Engine.time_scale = 1.0
	var w := p.what[3]
	print("dolma: done after %.0f s, drank %.1f g each, burst %.2f, black %.2f, sauce left %.0f ml" % [t, w.drunk, w.burst, w.black, soup.brews[pot.id].amount() if soup.brews.has(pot.id) else 0.0])
	check("done in a time one likes to wait", t > 25.0 and t < 200.0, t)
	check("they drank the sauce", w.drunk > 5.0 and w.soaked.has("sour_red"), w.soaked)
	check("and nothing burnt", w.black < 0.5, w.black)


func _burning() -> void:
	await again(true)
	var pot := thing("wide_pot")
	var p := packed(20, 0.5)
	d.goal = 1.0
	Engine.time_scale = 4.0
	await wait(200.0)
	Engine.time_scale = 1.0
	var worst: float = p.what.map(func(w: Wrap) -> float: return w.black).max()
	var best: float = p.what.map(func(w: Wrap) -> float: return w.black).min()
	print("dry on a full fire for 200 s: black %.2f at the bottom, %.2f on top" % [worst, best])
	check("without sauce the bottom burns", worst > 0.7, worst)
	check("the top less", best < worst - 0.2, best)


# ------------------------------------------------------------ rice

func _washing() -> void:
	await again()
	var sack := thing("rice_sack")
	var bowl := thing("wash_bowl")
	await by(-0.80, -0.84, thing("scoop"))
	await click()
	await wait(0.8)
	check("takes the scoop", f.hand().held and f.hand().held.kind == "scoop", f.hand().held)
	for i in 2:
		await by(-0.735, -0.81, sack, Vector3(0, 0.24, 0))
		check("over the sack it scoops", f.job == "scoop", f.job)
		await click()
		await wait(1.1)
		var had := g.ml(f.hand().held)
		check("a click fills it", had > 60.0, had)
		await by(0.0, -0.81, bowl)
		await click()
		await wait(2.6)
		check("and a click empties it over the bowl", g.ml(f.hand().held) < 5.0, g.ml(f.hand().held))
	var l := g.lot(bowl)
	check("the rice is in the bowl", l != null and l.heap.ml > 150.0, l.heap.ml if l else 0.0)
	k.release(f.hand())
	await wait(0.4)
	soup.fill(bowl, {water = 700.0}, 18.0)
	var dull := l.starch
	await by(0.19, -0.81, bowl)
	check("the bare hand goes in", f.job == "mix", f.job)
	await press()
	for i in 6:
		await pull(0.14, 0.0, 0.18)
		await pull(0.0, 0.14, 0.18)
		await pull(-0.14, 0.0, 0.18)
		await pull(0.0, -0.14, 0.18)
	await press(false)
	await wait(0.3)
	check("washing takes the starch out of it", l.starch < dull - 0.15, [dull, l.starch])
	check("into the water", soup.brews[bowl.id].parts.get("starch", 0.0) > 0.0, soup.brews[bowl.id].parts)


## taken with a click and put down with a click where the fire is: from in front of it, and from as far as an arm reaches
func _onto_the_stove() -> void:
	for from: Vector2 in [Vector2(-1.45, -0.75), Vector2(-1.05, -0.82)]:
		await again()
		g._arrive(thing("wide_pot").id, Lot.handful({rice = 500.0}, {starch = 0.2}), Vector2.ZERO, 0.13)
		var pot := thing("wide_pot")
		await by(-0.5, -0.9, pot)
		await click()
		await wait(0.8)
		check("the pot is in the hands", f.hand().held == pot, what())
		var p := d.table.out(from)
		var fire := Vector3(d.STOVE.x, DolmaStation.SEAT, d.STOVE.y)
		await stand(p.x, p.y, fire)
		f.look_to(fire)
		await wait(0.5)
		await click()
		await wait(1.0)
		var at := pot.global_position
		check("and stands on the stove, in the middle of the fire", pot.holders.is_empty() and Vector2(at.x - fire.x, at.z - fire.z).length() < 0.02 and absf(at.y - fire.y) < 0.02, [from, at, fire, what()])
		await by(-1.45, -0.75, pot, Vector3(0, 0.05, 0))
		await click()
		await wait(0.8)
		check("and comes off it again", f.hand().held == pot, what())


func _cooking_rice() -> void:
	await again(true)
	var pot := thing("wide_pot")
	g._arrive(pot.id, Lot.handful({rice = 700.0}, {starch = 0.2}), Vector2.ZERO, 0.13)
	soup.fill(pot, {water = 1150.0}, 20.0)
	lid_on()
	d.goal = 0.75
	await wait(0.5)
	var l := g.lot(pot)
	var small := l.heap.ml
	Engine.time_scale = 4.0
	var t := 0.0
	while l.done < 0.98 and t < 260.0:
		await wait(1.0)
		t += 1.0
	print("rice: done after %.0f s, %.0f ml from %.0f, drank %.0f g, crust %.2f" % [t, l.heap.ml, small, l.drunk, l.crust])
	check("rice is done in a time one likes to wait", t > 25.0 and t < 200.0, t)
	check("it swells", l.heap.ml > small * 1.8, [small, l.heap.ml])
	var crust := l.crust
	await wait(40.0)
	check("left on the fire it gets a crust", l.crust > crust + 0.1, [crust, l.crust])
	d.goal = 1.0
	await wait(160.0)
	Engine.time_scale = 1.0
	check("and forgotten it burns", l.crust > 1.0, l.crust)


func takes(x: float, z: float, it: Item, spot := Vector3(0, 0.02, 0)) -> bool:
	await by(x, z, it, spot)
	await click()
	await wait(0.9)
	return it in [f.hand().held, f.other().held]


## out of the hands and back in its place: how it is put down is looked at in tests/put_back.gd
func home(it: Item) -> void:
	for h in c.hands:
		if h.held == it:
			k.release(h)
	it.global_transform = it.home
	it.linear_velocity = Vector3.ZERO


## looks at a place on the table or the ground, x along the table
func at_place(x: float, y: float, z: float) -> void:
	var p := d.table.out(Vector2(x, z))
	f.look_to(Vector3(p.x, y, p.y))
	await wait(0.25)


## The whole way as somebody goes it who only ever clicks, and holds the button still for water and for washing
func _sack_to_plate() -> void:
	await again()
	var sack := thing("rice_sack")
	var bowl := thing("wash_bowl")
	var jar := thing("water_jar")
	var pot := thing("wide_pot")
	var lid := thing("cloth_lid")
	check("the scoop", await takes(-0.60, -0.88, thing("scoop")), what())
	for i in 2:
		await by(-0.60, -0.88, sack, Vector3(0, 0.2, 0))
		await click()
		await wait(0.9)
		await by(-0.20, -0.90, bowl, Vector3(0, 0.05, 0))
		await click()
		await wait(1.2)
	check("two scoops lie in the bowl", g.ml(bowl) > 600.0, g.ml(bowl))
	home(thing("scoop"))
	for i in 2:
		check("the water", await takes(0.20, -0.90, jar, Vector3(0, 0.1, 0)), what())
		await by(0.10, -0.90, bowl, Vector3(0, 0.05, 0))
		await press()
		await wait(3.0)
		await press(false)
		await wait(0.3)
		home(jar)
		await wait(0.5)
		await by(0.10, -0.90, bowl, Vector3(0, 0.05, 0))
		await press()
		await wait(2.4)
		await press(false)
		await wait(0.4)
		check("the bowl of white water", await takes(0.10, -0.90, bowl, Vector3(0, 0.05, 0)), what())
		await at_place(-0.3, 0.0, -1.5)
		var had := g.ml(bowl)
		await click()
		await wait(1.6)
		check("a click pours the water away and no rice", soup.brews.get(bowl.id) == null or soup.brews[bowl.id].amount() < 20.0 and g.ml(bowl) > had * 0.93, [soup.brews.get(bowl.id), had, g.ml(bowl)])
		if i == 0:
			home(bowl)
			await wait(0.5)
	check("two washes make it clean", g.lot(bowl).starch < 0.30, g.lot(bowl).starch)
	await by(-0.20, -0.90, pot, Vector3(0, 0.06, 0))
	var all := g.ml(bowl)
	await click()
	var longest := 0.0
	var runs := 0.0
	var before := all
	for i in 160:
		await wait(1.0 / 60.0)
		longest = maxf(longest, before - g.ml(bowl))
		runs += 1.0 / 60.0 if before - g.ml(bowl) > 1.0 else 0.0
		before = g.ml(bowl)
	check("it runs into the pot as a stream, not as one lump", runs > 0.7 and longest < 70.0, [runs, longest])
	check("all of it, and nothing beside it", g.ml(pot) > all * 0.97, [all, g.ml(pot)])
	home(bowl)
	await takes(0.20, -0.90, jar, Vector3(0, 0.1, 0))
	await by(-0.20, -0.90, pot, Vector3(0, 0.06, 0))
	await press()
	await wait(4.0)
	await press(false)
	await wait(0.3)
	check("there is enough water on it", soup.brews.get(pot.id) != null and soup.brews[pot.id].amount() > 500.0, soup.brews.get(pot.id))
	home(jar)
	await wait(0.4)
	check("the pot", await takes(-0.60, -0.88, pot, Vector3(0, 0.06, 0)), what())
	var p := d.table.out(Vector2(-1.25, -0.80))
	var fire := Vector3(d.STOVE.x, DolmaStation.SEAT, d.STOVE.y)
	await stand(p.x, p.y, fire)
	f.look_to(fire)
	await wait(0.3)
	await click()
	await wait(1.0)
	check("stands on the fire after one click", f.hand().held == null and Vector2(pot.global_position.x, pot.global_position.z).distance_to(d.STOVE) < 0.03, [what(), pot.global_position])
	check("the lid, two steps from there", await takes(-1.25, -0.80, lid), what())
	await by(-1.25, -0.80, pot, Vector3(0, 0.08, 0))
	await click()
	await wait(1.0)
	check("and it is on the pot", d.shut(pot) if d.has_method("shut") else lid.global_position.y > pot.global_position.y + 0.1, lid.global_position - pot.global_position)
	var l := g.lot(pot)
	Engine.time_scale = 4.0
	var t := 0.0
	while l.done < 0.97 and t < 120.0:
		await wait(1.0)
		t += 1.0
	Engine.time_scale = 1.0
	check("it is done in about a minute, on the fire as it was", t > 20.0 and t < 80.0, t)
	check("off comes the lid", await takes(-1.25, -0.80, lid, Vector3(0, 0.05, 0)), what())
	home(lid)
	await wait(0.3)
	check("the turner", await takes(-0.60, -0.88, thing("turner")), what())
	await by(-1.20, -0.85, pot, Vector3(0, 0.06, 0))
	check("first it loosens the rice", f.job == "loosen", f.job)
	await click()
	await wait(1.8)
	var plate := thing("plate", 3)
	check("a plate in the other hand", await takes(0.80, -0.92, plate), what())
	await by(-1.20, -0.85, pot, Vector3(0, 0.06, 0))
	for i in 2:
		check("it is loose: now it is lifted out", f.job == "scoop", f.job)
		await click()
		await wait(1.1)
		check("the turner is full", g.ml(thing("turner")) > 100.0, g.ml(thing("turner")))
		await click()
		await wait(1.7)
	check("and a good plate of rice it is", g.ml(plate) > 250.0 and g.lot(plate).done > 0.9, g.ml(plate))
	var dish := Dish.of(k, plate)
	check("whoever gets it says rice", dish != null and "rice" in str(dish.what), dish.what if dish else "")


## the tray in the hand, over the pot, round, a knock, and up
func turn_over() -> void:
	var pot := thing("wide_pot")
	var tray := thing("big_tray")
	await by(1.23, -0.84, tray)
	await click()
	await wait(1.0)
	check("the tray is in both hands", f.hand().held == tray, f.hand().held)
	await by(-1.49, -0.71, pot, Vector3(0, 0.05, 0))
	check("over the pot it wants on top", f.job == "tray", f.job)
	await click()
	await wait(1.1)
	check("it lies on it", d.flips.has(pot.id), d.flips.size())
	f.look_to(pot.global_position + Vector3.UP * 0.1)
	await wait(0.3)
	check("then round", f.job == "flip", f.job)
	await press()
	await pull(0.0, -0.45, 0.6)
	await wait(0.3)
	await press(false)
	await wait(1.0)
	f.look_to(pot.global_position + Vector3.UP * 0.05)
	await wait(0.3)
	check("then up", f.job == "lift", f.job)
	await press()
	await pull(0.0, -0.6, 2.2)
	await press(false)
	await wait(1.5)


func _turning_rice() -> void:
	await again(true)
	lid_off()
	var pot := thing("wide_pot")
	g._arrive(pot.id, Lot.handful({rice = 800.0}, {drunk = 1200.0, done = 1.0, starch = 0.15, loose = 0.2, heat = 95.0}), Vector2.ZERO, 0.14)
	var l := g.lot(pot)
	l.crust = 0.5
	l.boiled = true
	l.rested = 60.0
	var had := l.heap.ml
	await turn_over()
	var cake := g.lot(thing("big_tray"))
	check("a golden cake of rice stands on the tray", cake != null and cake.stands > 0.6 and absf(cake.heap.ml - had) < had * 0.05, [had, cake.heap.ml if cake else 0.0, cake.stands if cake else 0.0])
	check("and the pot is empty", g.ml(pot) < 5.0, g.ml(pot))


func _turning_dolma() -> void:
	await again(true)
	lid_off()
	var p := packed(34)
	p.rested = 30.0
	p.press(0.6)
	p.press(0.6)
	await turn_over()
	var t := d.packs.get(thing("big_tray").id) as Pack
	check("all of them stand on the tray", t != null and t.what.size() == 34 and t.cake, t.what.size() if t else 0)
	check("and none is left in the pot", not d.packs.has(thing("wide_pot").id) or d.packs[thing("wide_pot").id].empty())


## several travelers eat from the big tray: the host takes one roll after another off it, or fingers full of rice
func _sharing() -> void:
	await again(true)
	var tray := thing("big_tray")
	check("an empty tray is nothing to sit round", Feast.food(k, tray) == null)
	packed(20)
	var fl := PotFlip.new()
	fl.pot = thing("wide_pot").id
	fl.tray = tray.id
	fl.base = thing("wide_pot").global_transform
	fl.high = DolmaStation._rim(thing("wide_pot"))
	d._turned_over(fl)
	d._opens(fl, 0.95, 7, 0.4)
	thing("cloth_lid").global_position = Vector3(0.0, Kitchen.TOP + 0.05, 0.55)
	await wait(1.5)
	check("cooked dolma on it is", Feast.ready(k, tray), Dish.of(k, tray))
	var food := Feast.food(k, tray)
	var side := tray.global_position + Vector3(0.6, 0, 0)
	var near := tray.global_transform.affine_inverse() * side
	for i in 20:
		var p: Vector2 = food.next_bite(side)
		if i == 0:
			check("the first one is on the eater's own side", p.dot(Vector2(near.x, near.z).normalized()) > 0.02, [p, near])
			var bit: Node3D = food.mouthful(p)
			check("a roll is what the fingers bring up", bit is WrapsView, bit)
			bit.free()
		Feast.part(k, tray).bite(food, p, Feast.WIDE)
		await wait(0.05)
		if i == 9:
			check("half of them are left", absf(food.left() - 0.5) < 0.01, food.left())
			check("and nothing hangs in the air", _hangs(d.packs[tray.id]) < 0.03, _hangs(d.packs[tray.id]))
	check("they eat until the tray is empty", Feast.food(k, tray) == null and not d.packs.has(tray.id))
	g._arrive(tray.id, Lot.handful({rice = 400.0}, {starch = 0.2, done = 1.0, drunk = 500.0, heat = 70.0}), Vector2.ZERO, 0.12)
	await wait(1.0)
	food = Feast.food(k, tray)
	check("rice works the same way", food is HeapView, food)
	var was := g.lot(tray).heap.ml
	for i in 5:
		Feast.part(k, tray).bite(food, food.next_bite(side), Feast.WIDE)
		await wait(0.05)
	check("every handful is gone from it", absf(was - g.lot(tray).heap.ml - 5.0 * Grains.FINGERS) < 25.0, [was, g.lot(tray).heap.ml])


## how far the worst piece is over whatever is under it
func _hangs(p: Pack) -> float:
	var worst := 0.0
	for i in p.what.size():
		var under := p.low
		for j in p.what.size():
			if j != i and p.at[j].origin.y < p.at[i].origin.y and Vector2(p.at[j].origin.x - p.at[i].origin.x, p.at[j].origin.z - p.at[i].origin.z).length() < 0.055:
				under = maxf(under, p.at[j].origin.y + Pack.size(p.what[j]).y)
		worst = maxf(worst, p.at[i].origin.y - Pack.size(p.what[i]).y - under)
	return worst


## the clay plate goes onto the rolls: nothing sticks through it, and it stays there while they swell
func _under_the_plate() -> void:
	await again(true)
	lid_off()
	var pot := thing("wide_pot")
	var p := packed(34, 0.0)
	soup.fill(pot, {sour_red = 900.0}, 90.0)
	await wait(0.3)
	var plate := thing("pot_weight")
	plate.global_transform = pot.global_transform * Transform3D(Basis(), Vector3(0, p.top() + 0.01, 0))
	d.goal = 0.8
	await wait(1.5)
	check("the plate lies on them", d.weight_on(pot))
	var under := func() -> float: return plate.global_position.y - pot.global_position.y - p.top()
	check("and nothing sticks through it", under.call() > -0.003, under.call())
	Engine.time_scale = 4.0
	await wait(30.0)
	Engine.time_scale = 1.0
	await wait(0.6)
	check("also when they have swollen", under.call() > -0.004 and d.weight_on(pot), [under.call(), p.top()])
	check("and all of them are done together", p.done() > 0.3, p.done())


func _serving() -> void:
	await _turning_dolma()
	var pot := thing("wide_pot")
	check("the empty pot is still in your hands", f.hand().held == pot, what())
	await by(1.28, -0.89, pot)
	f.look_to(Vector3(d.BENCH.x, DolmaStation.BENCH_TOP, d.BENCH.y))
	await wait(0.2)
	await click()
	await wait(1.0)
	check("and goes down where the tray stood", f.hand().held == null and Vector2(pot.global_position.x, pot.global_position.z).distance_to(d.BENCH) < 0.1, [what(), pot.global_position])
	var tray := thing("big_tray")
	var t: Pack = d.packs[tray.id]
	thing("pot_weight").global_transform = Transform3D(Basis(), Vector3(0.3, Kitchen.TOP + 0.05, 0.55))      # it lies on the plates until a pot needs it
	await wait(0.3)
	await by(0.79, -0.81, thing("plate", 3))
	await click()
	await wait(0.8)
	var plate := f.hand().held
	check("the upper plate is in the hand", plate and plate.kind == "plate", what())
	if plate == null:
		return
	await by(-1.49, -0.71, tray, Vector3(0, 0.05, 0))
	check("over the tray it wants to be filled", f.job == "serve", f.job)
	await click()
	await wait(1.8)
	var on: Pack = d.packs.get(plate.id)
	check("a click brings a portion", on != null and on.what.size() == 5 and on.what.size() + t.what.size() == 34, [on.what.size() if on else 0, t.what.size()])
	var dish := Dish.of(k, plate)
	check("whoever eats it says dolma", dish.what == "dolma" if "what" in dish else dish != null, dish)
	check("onions, leaves, peppers: somebody has ordered one kind of them and sees its own", ["dolma_onions", "dolma_leaves"].any(func(id: String) -> bool: return Orders.compare(dish, Orders.order(id)).missing.is_empty()), [Orders.compare(dish, Orders.order("dolma_onions")), dish.get("seen")])
	d.eaten_from(plate, 0.5)
	await wait(0.2)
	check("half eaten: half of them are gone", d.packs[plate.id].what.size() in [2, 3], d.packs[plate.id].what.size())
	d.eaten_from(plate, 1.0)
	await wait(0.2)
	check("eaten: an empty plate", not d.packs.has(plate.id) or d.packs[plate.id].empty())


func _saffron() -> void:
	await again()
	var bowl := thing("wash_bowl")
	g._arrive(bowl.id, Lot.handful({rice = 500.0}, {drunk = 760.0, done = 1.0, starch = 0.15, loose = 0.8, heat = 80.0}), Vector2.ZERO, 0.1)
	await wait(0.5)
	await by(0.41, -0.81, thing("saffron_cup"))
	await click()
	await wait(0.8)
	await by(0.19, -0.81, bowl, Vector3(0, 0.06, 0))
	check("over cooked rice it draws", f.job == "draw", f.job)
	await press()
	for i in 3:
		await pull(0.2, 0.0, 0.35)
		await pull(-0.2, 0.03, 0.35)
	await wait(0.6)
	await press(false)
	await wait(0.5)
	var l := g.lot(bowl)
	check("there is saffron in it", l.parts.get("saffron", 0.0) > 0.1, l.parts)
	check("it is yellow in places, not everywhere", l.mean()[1].r > 0.01 and l.mean()[1].r < 0.4, l.mean())


# ------------------------------------------------------------ friends

func _late_friend() -> void:
	await again()
	packed(12)
	var b := board()
	await by(HERE, -0.81, b)
	await click()
	await wait(1.5)
	g._arrive(thing("wash_bowl").id, Lot.handful({rice = 300.0}, {drunk = 460.0, done = 1.0}), Vector2.ZERO, 0.1)
	await wait(0.4)
	var w: Dictionary = d.pack()
	var w2: Dictionary = g.pack()
	var size := var_to_bytes(w).size() + var_to_bytes(w2).size()
	print("what a late friend gets: %d bytes" % size)
	check("a late friend gets it in one go", size < 60000, size)
	var ml := g.ml(thing("wash_bowl"))
	var w3 := b.pack()
	d.tidy()
	g.tidy()
	await wait(0.2)
	check("tidied: all empty", b.leaves() == 0 and g.ml(thing("wash_bowl")) < 5.0)
	d.unpack(bytes_to_var(var_to_bytes(w)))
	g.unpack(bytes_to_var(var_to_bytes(w2)))
	b.unpack(w3)
	await wait(0.4)
	check("and unpacked it is all back", b.leaves() == 1 and d.pack_of(thing("wide_pot")).what.size() == 12 and absf(g.ml(thing("wash_bowl")) - ml) < 3.0, [b.leaves(), d.pack_of(thing("wide_pot")).what.size(), g.ml(thing("wash_bowl")), ml])


## real touches on the glass
func _with_a_finger() -> void:
	await again()
	main.hud.touch = true
	main.hud.cooking(true)
	var b := board()
	await by(HERE, -0.81, b)
	for step: Array in [["lay", Vector2(0.25, 0)], ["fill", Vector2(0, 0.25)], ["roll", Vector2(0, -0.40)], ["pack", Vector2(0.25, 0)]]:
		var at := _on_glass(b.global_position + b.global_basis.x * 0.10)
		var high := main.view.size.y
		_finger(2, at, 1)
		await wait(0.15)
		check("a finger on the board: " + step[0], f.state == FlatHands.WORK and f.job == step[0], [f.state, f.job])
		await _drag(2, at, at + step[1] * high, 0.5)
		_finger(2, at, -1)
		await wait(1.5)
	check("four swipes of a finger, one dolma in the pot", laid() == 1, laid())
	main.hud.touch = false
