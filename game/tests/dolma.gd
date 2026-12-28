extends "res://tests/moving.gd"
## Rice and dolma, by hand:   godot --headless --fixed-fps 60 res://tests/dolma.tscn [-- _rolling ...]
## (the hands and the walking come from tests/moving.gd)

var d: DolmaStation
var g: Grains
var soup: Liquids


func tests() -> Array[Callable]:
	return [_rolling, _by_clicks, _vegetables, _packing, _cooking_dolma, _burning, _washing, _cooking_rice, _turning_rice, _turning_dolma, _sharing, _under_the_plate, _serving, _saffron, _late_friend, _with_a_finger]


func find() -> void:
	d = DolmaStation.at(k)
	g = Grains.at(k)
	soup = k.get_node("Liquids") as Liquids


## everything back where it was and nothing in it
func again() -> void:
	find()
	for h in c.hands:
		if h.held:
			k.release(h)
	k.tidy()
	d.tidy()
	g.tidy()
	d.goal = 0.6
	for it: Item in k.items:
		if it.id >= DolmaStation.FIRST and it.id < DolmaStation.FIRST + 100:
			it.global_transform = it.home
			it.linear_velocity = Vector3.ZERO
			it.sleeping = true
	for it in k.items.duplicate():
		if it is Rolls:
			k.vanish(it)
	await wait(0.8)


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


# ------------------------------------------------------------ rolling

func _rolling() -> void:
	await again()
	var b := board()
	var had := g.ml(thing("filling_bowl"))
	await by(-0.085, -0.72, b)
	check("the empty board says lay", f.job == "lay", f.job)
	await press()
	await pull(0.62, 0.0, 0.5)
	await press(false)
	await wait(0.6)
	check("one swipe lays five leaves", b.leaves() == 5, b.leaves())
	f.look_to(b.global_position)
	await wait(0.2)
	check("then it says fill", f.job == "fill", f.job)
	await press()
	await pull(0.62, 0.0, 1.0)
	await press(false)
	await wait(0.8)
	var each := b.wraps.map(func(w: Wrap) -> int: return roundi(w.ml()) if w else 0)
	check("one swipe fills all of them", b.filled() == 5, each)
	check("what is in them is gone from the bowl", absf(had - g.ml(thing("filling_bowl")) - each.reduce(func(x: int, y: int) -> int: return x + y)) < 20.0, [had, g.ml(thing("filling_bowl")), each])
	f.look_to(b.global_position)
	await wait(0.2)
	check("then it says roll", f.job == "roll", f.job)
	await press()
	await pull(0.0, -0.06, 0.25)
	await wait(0.2)
	var s := b.s.duplicate()
	check("half a push is half a leaf, and only the first", s[0] > 0.1 and s[0] < 0.95 and s.slice(1).max() < 0.01 and f.hand().held == null, s)
	await press(false)
	await wait(0.6)
	check("let go, the hands finish that one, and the others wait", b.s[0] >= 1.0 and b.s[1] < 0.01 and f.hand().held == null, b.s)
	await press()
	await pull(0.0, -0.70, 0.7)
	check("a long push goes on with the next ones, one after the other", b.goal[1] > 0.5 and b.goal[4] < 0.01, b.goal)
	await press(false)
	await wait(3.6)
	var r := f.hand().held as Rolls
	check("pushed through, and the row is in your hand", r != null and r.wraps.size() == 5, r.wraps.size() if r else f.state)
	if r:
		check("firm, and what was filled is in them", r.wraps[0].tight > 0.1 and absf(r.wraps[2].ml() - each[2]) < 3.0, [r.wraps[0].tight, r.wraps[2].ml()])


func _by_clicks() -> void:
	await again()
	var b := board()
	await by(-0.085, -0.72, b)
	for what: String in ["lay", "fill", "roll"]:
		f.look_to(b.global_position)
		await wait(0.2)
		check("a click does the whole row: " + what, f.job == what, f.job)
		await click()
		await wait(2.0 if what != "roll" else 4.2)
	var r := f.hand().held as Rolls
	check("three clicks, five rolls in the hand", r != null and r.wraps.size() == 5, f.hand().held)
	for i in 2:
		for n in 3:
			f.look_to(b.global_position)
			await wait(0.2)
			await click()
			await wait(2.0 if n < 2 else 4.2)
	r = f.hand().held as Rolls
	check("and the next rows come on top of them", r != null and r.wraps.size() == 15, r.wraps.size() if r else 0)


func _vegetables() -> void:
	await again()
	var b := board()
	var basket := thing("veg_basket")
	await by(0.40, -0.72, basket, Vector3(0.07, 0.05, 0))
	check("the basket says lay", f.job == "lay", what())
	await click()
	await wait(1.8)
	check("a click stands a row on the board", b.group() == "cup" and b.leaves() == 5, [b.group(), b.leaves()])
	await by(-0.085, -0.72, b)
	check("they want to be cored", f.job == "core", f.job)
	await click()
	await wait(2.6)
	check("all of them are open", b.shut() == 0, b.shut())
	f.look_to(b.global_position)
	await wait(0.2)
	check("then filled", f.job == "fill", f.job)
	await click()
	await wait(2.0)
	check("they are full", b.filled() == 5, b.filled())
	f.look_to(b.global_position)
	await wait(0.2)
	check("then closed", f.job == "close", f.job)
	await click()
	await wait(4.2)
	var r := f.hand().held as Rolls
	check("and in the hand", r != null and r.wraps.size() == 5 and r.wraps[0].cup(), f.hand().held)


# ------------------------------------------------------------ the pot

func _packing() -> void:
	await _by_clicks()
	var pot := thing("wide_pot")
	lid_off()
	await by(-1.16, -0.62, pot, Vector3(0, 0.05, 0))
	check("over the pot they want in", f.job == "pack", f.job)
	await press()
	for i in 4:
		await pull(0.16, 0.0, 0.25)
		await pull(0.0, 0.16, 0.25)
		await pull(-0.16, 0.0, 0.25)
		await pull(0.0, -0.16, 0.25)
	await press(false)
	await wait(1.2)
	var p := d.pack_of(pot)
	check("round and round, and all fifteen lie in it", p.what.size() == 15 and f.hand().held == null, [p.what.size(), f.hand().held])
	var firm := p.firm()
	await by(-1.16, -0.62, pot, Vector3(0, 0.05, 0))
	check("the bare hand wants to press", f.job == "press", f.job)
	await press()
	await pull(0.0, 0.2, 0.3)
	await wait(1.6)
	await press(false)
	check("leaning on them makes them firm", p.pressed > 0.3 and p.firm() >= firm, [p.pressed, firm, p.firm()])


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
	await again()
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
	await again()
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
	await by(-0.565, -0.75, thing("scoop"))
	await click()
	await wait(0.8)
	check("takes the scoop", f.hand().held and f.hand().held.kind == "scoop", f.hand().held)
	for i in 2:
		await by(-0.5, -0.72, sack, Vector3(0, 0.24, 0))
		check("over the sack it scoops", f.job == "scoop", f.job)
		await click()
		await wait(1.1)
		var had := g.ml(f.hand().held)
		check("a click fills it", had > 60.0, had)
		await by(-0.30, -0.72, bowl)
		await click()
		await wait(2.6)
		check("and a click empties it over the bowl", g.ml(f.hand().held) < 5.0, g.ml(f.hand().held))
	var l := g.lot(bowl)
	check("the rice is in the bowl", l != null and l.heap.ml > 150.0, l.heap.ml if l else 0.0)
	k.release(f.hand())
	await wait(0.4)
	soup.fill(bowl, {water = 700.0}, 18.0)
	var dull := l.starch
	await by(-0.225, -0.72, bowl)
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


func _cooking_rice() -> void:
	await again()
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


## the tray in the hand, over the pot, round, a knock, and up
func turn_over() -> void:
	var pot := thing("wide_pot")
	var tray := thing("big_tray")
	await by(0.9, -0.75, tray)
	await click()
	await wait(1.0)
	check("the tray is in both hands", f.hand().held == tray, f.hand().held)
	await by(-1.16, -0.62, pot, Vector3(0, 0.05, 0))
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
	await again()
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
	await again()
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
	await again()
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
	await again()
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
	await by(0.95, -0.80, pot)
	f.look_to(Vector3(d.BENCH.x, DolmaStation.BENCH_TOP, d.BENCH.y))
	await wait(0.2)
	await click()
	await wait(1.0)
	check("and goes down where the tray stood", f.hand().held == null and Vector2(pot.global_position.x, pot.global_position.z).distance_to(d.BENCH) < 0.1, [what(), pot.global_position])
	var tray := thing("big_tray")
	var t: Pack = d.packs[tray.id]
	thing("pot_weight").global_transform = Transform3D(Basis(), Vector3(0.3, Kitchen.TOP + 0.05, 0.55))      # it lies on the plates until a pot needs it
	await wait(0.3)
	await by(0.65, -0.72, thing("plate", 3))
	await click()
	await wait(0.8)
	var plate := f.hand().held
	check("the upper plate is in the hand", plate and plate.kind == "plate", what())
	if plate == null:
		return
	await by(-1.16, -0.62, tray, Vector3(0, 0.05, 0))
	check("over the tray it wants to be filled", f.job == "serve", f.job)
	await click()
	await wait(1.8)
	var on: Pack = d.packs.get(plate.id)
	check("a click brings a portion", on != null and on.what.size() == 5 and on.what.size() + t.what.size() == 34, [on.what.size() if on else 0, t.what.size()])
	var dish := Dish.of(k, plate)
	check("whoever eats it says dolma", dish.what == "dolma" if "what" in dish else dish != null, dish)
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
	await by(-0.385, -0.72, thing("saffron_cup"))
	await click()
	await wait(0.8)
	await by(-0.225, -0.72, bowl, Vector3(0, 0.06, 0))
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
	await by(-0.085, -0.72, b)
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
	check("and unpacked it is all back", b.leaves() == 5 and d.pack_of(thing("wide_pot")).what.size() == 12 and absf(g.ml(thing("wash_bowl")) - ml) < 3.0, [b.leaves(), d.pack_of(thing("wide_pot")).what.size(), g.ml(thing("wash_bowl")), ml])


## real touches on the glass
func _with_a_finger() -> void:
	await again()
	main.hud.touch = true
	main.hud.cooking(true)
	var b := board()
	await by(-0.085, -0.72, b)
	for what: String in ["lay", "fill", "roll"]:
		var at := _on_glass(b.global_position + b.global_basis.x * 0.10)
		var high := main.view.size.y
		_finger(2, at, 1)
		await wait(0.15)
		check("a finger on the board: " + what, f.state == FlatHands.WORK and f.job == what, [f.state, f.job])
		if what == "roll":
			await _drag(2, at, at + Vector2(0, -0.65) * high, 0.8)
		else:
			await _drag(2, at, at + Vector2(0.62, 0) * high, 0.9)
		_finger(2, at, -1)
		await wait(1.4 if what != "roll" else 3.6)
	var r := f.hand().held as Rolls
	check("three swipes of a finger, five rolls in the hand", r != null and r.wraps.size() == 5, r.wraps.size() if r else -1)
	main.hud.touch = false
