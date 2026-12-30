extends "res://dough/tests/run.gd"
## From the sack to a risen dough, by hand:   godot --headless --fixed-fps 60 res://dough/tests/flour.tscn [-- _mixes ...]


func tests() -> Array[Callable]:
	return [_from_the_sack, _mixes, _leaven, _divides, _pulls_off, _puts_back, _kneads_in, _dusts, _covers, _covers_a_fold, _covers_a_row, _rests, _drinks, _tap_and_slide, _late_batch, _busy]


func say(what: String) -> void:
	if "-v" in OS.get_cmdline_user_args():
		print("   ", what)


## the bakery's own one first: there is another scoop at the rice
func thing(kind: String) -> Item:
	for it in k.items:
		if it.kind == kind and it.id >= Bakery.PIN and it.id < Bakery.PIN + 20:
			return it
	return super(kind)


func all_grams() -> float:
	var g: float = bakery.batch(thing("trough")).grams()
	for it in k.items:
		if it is Dough and not it.shelved:
			g += it.grams()
	return g


func doughs() -> Array:
	return k.items.filter(func(it: Item) -> bool: return it is Dough and not it.shelved)


func take(kind: String, up := 0.02) -> void:
	await look(thing(kind).global_position + Vector3.UP * up)
	await click()
	await wait(0.7)
	check("the %s is in the hand" % kind, f.hand().held == thing(kind), [f.hand().held, f.job])


## put it down on a free place of the board
func lay_down(at := Vector2(-0.02, -0.20)) -> void:
	await look(bakery.on(at.x, at.y).origin)
	await click()
	await wait(0.7)


func into(what: Dictionary) -> void:
	var v := thing("trough")
	bakery.pour_in(v, what, 20.0, v.global_transform * Vector3(0, 0.05, 0))


func round_and_round(turns: float, secs: float, wide := 0.10) -> void:
	var t := 0.0
	var was := Vector2.ZERO
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var now := Vector2.from_angle(TAU * turns * t / secs) * wide * smoothstep(0.0, 0.3, t)
		f.drag += (now - was) / 0.5
		was = now


func _from_the_sack() -> void:
	await stand()
	var v := thing("trough")
	var b := bakery.batch(v)
	b.clear()
	await look(thing("flour_scoop").global_transform * thing("flour_scoop").shapes_middle())
	await take("flour_scoop", 0.0)
	var bin := thing("flour_bin")
	await look(bin.global_position + Vector3.UP * 0.18)
	check("a scoop over the flour scoops", f.job == "scoop", f.job)
	await click()
	await wait(0.8)
	var g := Grains.at(k)
	check("and it is full of flour", g.ml(f.hand().held) > 60.0, g.ml(f.hand().held))
	await look(v.global_position + Vector3.UP * 0.03)
	say("over the trough: " + f.job)
	await click()
	await wait(1.6)
	check("a click tips it into the trough", b.flour() > 40.0, b.flour())
	check("and nothing of it is left", g.ml(f.hand().held) < 6.0, g.ml(f.hand().held))


func _mixes() -> void:
	await stand()
	var v := thing("trough")
	bakery.batch(v).clear()
	into({flour = 500.0})
	await wait(0.3)
	into({water = 300.0, "~salt" = 9.0})
	await wait(0.3)
	var had := all_grams()
	await look(v.global_position + Vector3.UP * 0.03)
	check("an empty hand over the flour mixes", f.job == "mix", f.job)
	var n := doughs().size()
	f.grip = true
	await round_and_round(9, 9.0)
	f.grip = false
	await wait(0.6)
	check("it catches together", doughs().size() == n + 1, [doughs().size(), bakery.batch(v).one, bakery.batch(v).off])
	var d := bakery.dough_in(v)
	check("a rough lump, not kneaded yet", d and d.kneaded < 0.35, d.kneaded if d else -1.0)
	check("nothing got lost", absf(all_grams() / had - 1.0) < 0.01, [had, all_grams()])
	if d:
		check("with its salt in it", d.mix.get("~salt", 0.0) + d.loose.get("~salt", 0.0) > 7.0, [d.mix, d.loose])
		check("it lies in the trough", bakery.trough_under(d) == v and d.lies(), d.global_position - v.global_position)
		await look(d.global_position + Vector3.UP * 0.05)
		check("there it can be kneaded", f.job == "knead", f.job)
		f.grip = true
		await wait(0.4)
		for i in 4:
			await drag(Vector2(0.0, -0.26), 0.30)
			await drag(Vector2(0.0, 0.24), 0.34)
		f.grip = false
		await wait(0.9)
		check("and stays in it", bakery.trough_under(d) == v and d.kneaded > 0.15, [d.global_position - v.global_position, d.kneaded])
		check("still nothing got lost", absf(all_grams() / had - 1.0) < 0.01, [had, all_grams()])


## too much water, too little
func _drinks() -> void:
	var v := thing("trough")
	var b := bakery.batch(v)
	for much: Array in [[500.0, 200.0, "dry"], [500.0, 420.0, "wet"]]:
		k.tidy()
		await wait(0.4)
		into({flour = much[0]})
		into({water = much[1]})
		for i in 900:
			var u := Vector2.from_angle(i * 0.12) * (0.05 + 0.05 * sin(i * 0.05))
			bakery.stir(v, u, 0.02, u.orthogonal() * 0.12)
			if bakery.dough_in(v):
				break
			if i % 10 == 0:
				await get_tree().process_frame
		var d := bakery.dough_in(v)
		check("%d g flour and %d ml water become a dough" % [much[0], much[1]], d != null, [b.one, b.off])
		if d:
			check("a %s one" % much[2], (d.dry() if much[2] == "dry" else d.runny()) > 0.15, [d.wet(), d.dry(), d.runny()])


func _leaven() -> void:
	await stand()
	var id: int = bakery.pot.ids[0]
	await wait(1.0)
	var old := k.thing(id) as Dough
	var r := old.radius
	await wait(3.0)
	check("what is in the pot keeps its size", absf(old.radius - r) < 0.0005, [r, old.radius])
	await look(bakery.pot.places[0].origin)
	await click()
	await wait(0.8)
	check("a bit of leaven is in the hand", f.hand().held == old, [f.hand().held, f.job])
	var d := dough()
	await look(d.global_position + Vector3.UP * d.tall)
	check("over a dough it can be pressed in", f.job == "press in", f.job)
	var had := d.grams()
	await click()
	await wait(0.9)
	check("and the dough has it", k.thing(id) == null and d.mix.get("leaven", 0.0) + d.loose.get("leaven", 0.0) > 30.0 and d.grams() > had + 40.0, [d.mix, d.loose])
	check("sound", sound(d))
	await wait(4.5)
	check("new leaven comes up in the pot", bakery.pot.ids[0] != id and k.thing(bakery.pot.ids[0]) != null and k.thing(bakery.pot.ids[0]).shelved)
	var small := d.amount()
	var vol := _space(d)
	await wait(40.0)
	check("and the dough rises", d.puff > 0.3 and _space(d) > vol * 1.12, [d.puff, _space(d) / vol])
	check("without growing heavier", absf(d.grams() - had - 70.0) < 5.0, [d.grams() - had, d.amount() / small])
	var puffed := d.puff
	await look(d.global_position + Vector3.UP * 0.03)
	f.grip = true
	await wait(0.4)
	for i in 3:
		await drag(Vector2(0.0, -0.26), 0.30)
		await drag(Vector2(0.0, 0.24), 0.34)
	f.grip = false
	await wait(0.6)
	check("kneading pushes the air out", d.puff < puffed * 0.7, [puffed, d.puff])


## how much room it takes up
func _space(d: Dough) -> float:
	var a := d._areas()
	var s := 0.0
	for i in Dough.N:
		s += a[i] * d.h[i]
	return s


func _divides() -> void:
	await stand()
	var knife := thing("knife")
	knife.global_transform = bakery.on(-0.02, -0.20, 90, 0.02)
	knife._goal = knife.global_transform
	await wait(0.6)
	await take("knife", 0.0)
	var d := dough()
	var had := d.grams()
	var n := doughs().size()
	await look(d.global_position + Vector3.UP * d.tall)
	check("a knife over dough cuts", f.job == "cut", f.job)
	await click()
	await wait(0.9)
	check("one becomes two", doughs().size() == n + 1, doughs().size())
	var sum := 0.0
	for it: Dough in doughs():
		sum += it.grams()
		check("sound", sound(it) and it.grams() > had * 0.15, it.grams())
	check("nothing got lost", absf(sum / had - 1.0) < 0.004, sum / had)
	await look(d.global_position + Vector3.UP * d.tall)
	f.grip = true
	await drag(Vector2(0.45, 0.0), 1.6)
	f.grip = false
	await wait(0.9)
	check("press and go along: many", doughs().size() >= n + 2, doughs().size())
	sum = 0.0
	for it: Dough in doughs():
		sum += it.grams()
	check("still nothing got lost", absf(sum / had - 1.0) < 0.006, sum / had)
	k.release(f.hand())


func _side_of(d: Dough) -> Vector3:
	var u := Vector2(0.35, 1.0).normalized()               # towards the cook, a little to the side
	var w := k.my_cook().facing() * Vector3(u.x, 0, u.y)
	var q := d.global_basis.inverse() * w
	var e := d.edge_at(Vector2(q.x, q.z).normalized()) * 0.86
	return d.global_position + w * e + Vector3.UP * d.height(q.x * e, q.z * e) * 0.9


func _pulls_off() -> void:
	await stand()
	var d := dough()
	var had := d.grams()
	var n := doughs().size()
	await look(_side_of(d))
	check("its side can be pulled at", f.job == "pull off", f.job)
	f.grip = true
	await wait(0.25)
	await drag(Vector2(0.02, 0.10), 0.3)
	check("it stretches", d.pull.size() > 0 and f.hand().held == null, d.pull)
	await drag(Vector2(0.0, -0.10), 0.3)
	f.grip = false
	await wait(0.8)
	check("let go early and it is whole again", d.pull.is_empty() and doughs().size() == n and absf(d.grams() / had - 1.0) < 0.004, [doughs().size(), d.grams() / had])
	await look(_side_of(d))
	f.grip = true
	await wait(0.25)
	await drag(Vector2(0.04, 0.42), 0.8)
	f.grip = false
	await wait(0.5)
	var bit := f.hand().held as Dough
	check("pull on and the bit is in the hand", bit != null and doughs().size() == n + 1, [f.hand().held, doughs().size()])
	if bit:
		check("a handful", bit.grams() > 25.0 and bit.grams() < had * 0.35, bit.grams())
		check("nothing got lost", absf((bit.grams() + d.grams()) / had - 1.0) < 0.004, (bit.grams() + d.grams()) / had)
		check("sound", sound(bit) and sound(d))


func _puts_back() -> void:
	await _pulls_off()
	var d := dough()
	var bit := f.hand().held as Dough
	if bit == null:
		return
	var had := d.grams() + bit.grams()
	await lay_down()
	check("it can be put down", bit.holders.is_empty() and bit.lies(), [f.hand().held, bit.global_position])
	await look(bit.global_position + Vector3.UP * 0.02)
	await click()
	await wait(0.7)
	check("and taken again", f.hand().held == bit, [f.hand().held, f.job])
	_jump = 0.0
	await look(d.global_position + Vector3.UP * d.tall)
	await click()
	await wait(0.9)
	check("and pressed back in", not is_instance_valid(bit) or k.thing(bit.id) == null, f.job)
	check("nothing got lost", absf(d.grams() / had - 1.0) < 0.004, d.grams() / had)
	check("sound", sound(d))


func _kneads_in() -> void:
	await stand()
	var d := dough()
	var place := d.global_position + Vector3.UP * (d.tall + 0.01)
	check("salt strewn on it lies on it", bakery.strewn(d, "salt", 6.0, place) and d.loose.get("~salt", 0.0) > 5.9, d.loose)
	bakery.strewn(d, "cumin", 5.0, place)
	k.make("mushroom", 990002, Transform3D(Basis(), place + Vector3.UP * 0.01))
	var leaf := k.thing(990002)
	leaf.mass = 0.02
	await wait(0.8)
	say("mushroom %s mass %s" % [leaf.global_position - d.global_position, leaf.mass])
	await look(d.global_position + Vector3(0.0, 0.03, 0.0) + k.my_cook().facing() * Vector3(-0.03, 0, 0.02))
	say("job " + f.job)
	f.grip = true
	await wait(0.4)
	for i in 5:
		await drag(Vector2(0.0, -0.26), 0.30)
		await drag(Vector2(0.0, 0.24), 0.34)
	f.grip = false
	await wait(0.7)
	check("the herbs on it went in", k.thing(990002) == null, k.thing(990002))
	check("and all is worked in", d.mix.get("~salt", 0.0) > 15.0 and d.mix.get("cumin", 0.0) > 3.0 and d.mix.get("mushroom", 0.0) > 5.0, [d.mix, d.loose])


func _dusts() -> void:
	await stand()
	bakery.dust.clear()
	await take("flour_dish", 0.01)
	var at := bakery.on(-0.02, -0.12).origin
	await look(at)
	check("flour over the bare board dusts", f.job == "dust", f.job)
	f.grip = true
	await wait(0.5)
	await drag(Vector2(0.15, 0.0), 0.8)
	f.grip = false
	await wait(0.5)
	var there := 0.0
	for x in 9:
		there = maxf(there, bakery.dust.take(bakery.table.mine(Vector2(at.x, at.z)) + Vector2((x - 4) * 0.02, 0), 0.05, 0.0))
	check("and it lies there", there > 0.1, there)


func _covers() -> void:
	await stand()
	await take("cloth", 0.01)
	var d := dough()
	var cloth := thing("cloth") as Cloth
	await look(d.global_position + Vector3.UP * d.tall)
	check("a cloth over dough covers", f.job == "lay over", f.job)
	await click()
	await wait(1.6)
	check("it lies over it", cloth.over == d.id and f.hand().held == null, [cloth.over, f.hand().held])
	check("and the dough knows", d.cover == 1.0, d.cover)
	var low := 9.0
	var high := -9.0
	for p in cloth._p:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	check("it hangs over the lump down to the board", high > d.global_position.y + d.tall * 0.8 and high < d.global_position.y + d.tall + 0.03 and low < d.global_position.y + 0.012 and low > bakery.table.top - 0.03, [low - bakery.table.top, high - bakery.table.top])
	await look(d.global_position + Vector3.UP * d.tall)
	await click()
	await wait(0.8)
	check("a click takes it off", f.hand().held == cloth and cloth.over == 0, [f.hand().held, f.job, cloth.over])
	await wait(0.4)
	check("and the dough knows that too", d.cover == 0.0, d.cover)
	await look(thing("trough").global_position + Vector3.UP * 0.05)
	await click()
	await wait(1.0)
	check("over the trough too", cloth.over == thing("trough").id, [cloth.over, f.job])


## how far the dough comes through the linen at its worst place, in metres. Below 0: nowhere
func _pokes(cloth: Cloth, d: Variant) -> float:
	var worst := -1.0
	var all := []
	if d is Dough:
		for i in d.N:
			all.append(Vector3(d.x[i], d.h[i], d.z[i]))
	else:
		for i in 400:
			var q: Vector2 = Vector2((i % 20) / 19.0 - 0.5, (i / 20) / 19.0 - 0.5) * d.long
			if d.height(q.x, q.y) > 0.0:
				all.append(Vector3(q.x, d.height(q.x, q.y), q.y))
	for q: Vector3 in all:
		var p: Vector3 = d.global_transform * q
		for t in range(0, cloth._index.size(), 3):
			var a := cloth._p[cloth._index[t]]
			var b := cloth._p[cloth._index[t + 1]]
			var c := cloth._p[cloth._index[t + 2]]
			if absf(a.x - p.x) > 0.04 or absf(a.z - p.z) > 0.04:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(p.x, 3.0, p.z), Vector3.DOWN, a, b, c)
			if hit != null:
				worst = maxf(worst, p.y - (hit as Vector3).y)
	return worst


## a dough that was just folded is high on one side: the linen lies over that too
func _covers_a_fold() -> void:
	await stand()
	var d := dough()
	d.take_edge(Vector2(0.6, 0.8).normalized())
	d.fold_to(d.fold_most())
	await wait(0.3)
	d.let_edge()
	await wait(0.5)
	await take("cloth", 0.01)
	await look(d.global_position + Vector3.UP * d.tall)
	await click()
	await wait(1.6)
	var cloth := thing("cloth") as Cloth
	check("the linen covers all of a folded dough", cloth.over == d.id and _pokes(cloth, d) < 0.0, _pokes(cloth, d))
	await wait(6.0)
	check("also a while later", _pokes(cloth, d) < 0.0, _pokes(cloth, d))


## rolls in a row under one cloth, as every baker does it
func _covers_a_row() -> void:
	await stand()
	var d := dough()
	d.global_position = bakery.on(-0.30, -0.10).origin
	var row: Array[Item] = []
	for i in 3:
		row.append(bakery.sticks.rope(bakery.on(-0.02 + 0.10 * i, -0.12).origin, 90.0, 0.13, 90.0))
	await wait(0.4)
	await take("cloth", 0.01)
	await look(row[1].global_position + Vector3.UP * row[1].tall())
	check("a cloth goes over a shaped piece too", f.job == "lay over", f.job)
	await click()
	await wait(1.8)
	var cloth := thing("cloth") as Cloth
	check("it lies over the middle one", cloth.over == row[1].id, cloth.over)
	check("and over both beside it", cloth.also.size() == 2, cloth.also)
	for it in row:
		check("nothing of it comes through", _pokes(cloth, it) < 0.0, _pokes(cloth, it))
		check("it knows that it is covered", it.cover == 1.0, it.cover)
	await look(row[0].global_position + Vector3.UP * row[0].tall())
	check("the farther ones are taken through the cloth's side or with the cloth", f.job in ["take", "roll", "lay over"], f.job)


func _rests() -> void:
	var d := dough()
	d.kneaded = 0.9
	d.tense = 1.0
	await wait(20.0)
	check("after a while it lets go", d.tense < 0.6, d.tense)
	var r := d.radius
	await wait(20.0)
	check("and gets a little flatter, not a puddle", d.radius >= r - 0.0005 and d.radius < 0.14, [r, d.radius])


## with a finger instead of the mouse: every new motion
func _tap_and_slide() -> void:
	await stand()
	main.hud.touch = true
	var size := Vector2(get_window().size)
	var finger := func(p: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p * size
		e.pressed = down
		Input.parse_input_event(e)
	var where := func(p: Vector3) -> Vector2:
		return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size)
	var slide := func(p: Vector2, by: Vector2, n: int) -> Vector2:
		for i in n:
			var e := InputEventScreenDrag.new()
			e.index = 0
			e.relative = by / n * size
			p += by / n
			e.position = p * size
			Input.parse_input_event(e)
			await get_tree().process_frame
		return p
	# mixing
	into({flour = 300.0})
	into({water = 180.0})
	var v := thing("trough")
	await look(v.global_position + Vector3.UP * 0.03)
	var p: Vector2 = where.call(v.global_position + Vector3.UP * 0.03)
	finger.call(p, true)
	await wait(0.45)
	check("a finger that stays on the flour mixes", f.state == FlatHands.WORK and f.job == "mix", [f.state, f.job])
	for i in 100:
		p = await slide.call(p, Vector2.from_angle(i * 0.33) * 0.05 * Vector2(size.y / size.x, 1.0), 4)
	finger.call(p, false)
	await wait(0.8)
	check("and it becomes a lump", bakery.dough_in(v) != null, [bakery.batch(v).one, bakery.batch(v).off])
	# pulling off
	var d := dough()
	var n := doughs().size()
	await look(_side_of(d))
	p = where.call(_side_of(d))
	finger.call(p, true)
	await wait(0.45)
	check("a finger on its side pulls", f.job == "pull off", f.job)
	p = await slide.call(p, Vector2(0.02, 0.42), 45)
	finger.call(p, false)
	await wait(0.6)
	check("and a bit comes off", doughs().size() == n + 1 and f.hand().held is Dough, [doughs().size(), f.hand().held])
	# and back
	await look(d.global_position + Vector3.UP * d.tall)
	p = where.call(d.global_position + Vector3.UP * d.tall)
	finger.call(p, true)
	await wait(0.06)
	finger.call(p, false)
	await wait(1.0)
	check("a tap presses it back", doughs().size() == n, [doughs().size(), f.hand().held])
	main.hud.touch = false


## a friend who comes while there is flour in the trough, flour on the board and leaven in the pot
func _late_batch() -> void:
	into({flour = 300.0})
	into({water = 100.0})
	bakery._dust(Vector2(0.0, 0.1), 6.0)
	await wait(0.3)
	var v := thing("trough")
	var w: Dictionary = bakery.pack()
	var had: float = bakery.batch(v).grams()
	var size := var_to_bytes(w).size()
	bakery.batch(v).clear()
	bakery.dust.clear()
	bakery.unpack(bytes_to_var(var_to_bytes(w)))
	check("a late friend finds the same flour", absf(bakery.batch(v).grams() / had - 1.0) < 0.02, [had, bakery.batch(v).grams()])
	check("and the flour on the board", bakery.dust.take(Vector2(0.0, 0.1), 0.03, 0.0) > 0.05, bakery.dust.take(Vector2(0.0, 0.1), 0.03, 0.0))
	check("small enough to send", size < 12000, size)


## what it costs when everything is out
func _busy() -> void:
	bakery.kitchen.release(f.hand())
	into({flour = 500.0})
	into({water = 300.0})
	var v := thing("trough")
	var out := {}
	var time := func(what: String, times: int, what_: Callable) -> void:
		var t := Time.get_ticks_usec()
		for i in times:
			what_.call()
		out[what] = snappedf((Time.get_ticks_usec() - t) / 1000.0 / times, 0.01)
	time.call("stir", 40, func() -> void: bakery.stir(v, Vector2(0.05, 0.03), 0.02, Vector2(0.01, 0.01)))
	var cloth := thing("cloth") as Cloth
	bakery.cover(cloth, dough())
	time.call("cloth over it", 5, func() -> void: cloth._covers(dough()))
	time.call("feel its edge", 20, func() -> void: dough().edge_at(Vector2(0.6, 0.8)))
	time.call("feel its height", 200, func() -> void: dough().height(0.02, 0.03))
	time.call("cloth", 60, func() -> void: cloth._process(0.016))
	time.call("dust", 40, func() -> void: bakery._dust(Vector2(0.0, 0.1), 0.2))
	time.call("bakery", 60, func() -> void: bakery._process(0.016))
	time.call("dough", 60, func() -> void: dough()._process(0.016))
	await wait(4.0)
	time.call("cloth, lying", 60, func() -> void: cloth._process(0.016))
	print("COST ", out)
	check("stirring is quick enough for the phone", out.stir < 2.0, out.stir)
	check("and the cloth", out.cloth < 1.5 and out["cloth, lying"] < 0.1, [out.cloth, out["cloth, lying"]])
