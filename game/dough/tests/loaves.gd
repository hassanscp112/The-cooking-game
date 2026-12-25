extends "res://dough/tests/run.gd"
## Bread for the oven: bigger pieces under both hands, pointed ends, slits with the knife, baking, slicing, a bun cut open.
##   godot --headless --fixed-fps 60 res://dough/tests/loaves.tscn [-- names]

const HERE := Vector3(3.36, 0.89, -0.42)

var loaves: Loaves


func tests() -> Array[Callable]:
	loaves = bakery.loaves
	return [_shapes_a_loaf, _draws_out, _settles, _slants, _leaf, _one_along, _slits_never_meet, _slits_close, _on_the_peel, _more_on_the_peel, _bakes, _by_the_fire, _opens, _slices]


func clear() -> void:
	for id: int in [39001, 39002, 39008].filter(func(n: int) -> bool: return k.thing(n) != null):
		k.thing(id).shelve(true)
		k.thing(id).global_position = Vector3(6, 0.1, -3)
	for it: Item in k.items.duplicate():
		if it is ShapedDough or it is Loaf or it is Dough and it.id != Bakery.PIN + 1 and it.kind == "dough":
			k.vanish(it)


func piece(grams: float, long: float, degrees := 0.0) -> ShapedDough:
	var s := bakery.sticks.rope(HERE, grams, long, degrees)
	s.sat = 1.0
	s.fit()
	return s


func knife() -> void:
	if f.hand().held == null:
		f._start_take(thing("knife"))
		await wait(1.0)


## a line on the skin, in shares of the half length and half width, drawn by the player
func stroke(s: ShapedDough, from: Vector2, to: Vector2) -> void:
	var b := Vector2(s.form.long * 0.5, s.form.half.x)
	var a := from * b
	var c := to * b
	await look(s.global_transform * Vector3(a.x, s.height(a.x, a.y), a.y))
	await wait(0.1)
	f.grip = true
	await wait(0.12)
	var by := s.global_basis * Vector3(c.x - a.x, 0, c.y - a.y)
	var q := k.my_cook().facing().inverse() * by
	await drag(Vector2(q.x, q.z) / 0.34, 0.45)
	await wait(0.15)
	f.grip = false
	await wait(0.35)


## the least distance between any two of its slits, metres
func apart(s: ShapedDough) -> float:
	var b := Vector2(s.form.long * 0.5, s.form.half.x)
	var least := INF
	for i in s.slits.size():
		for j in i:
			var p := s.slits[i]
			var q := s.slits[j]
			var a := Vector2(p.x, p.y) * b
			var a2 := Vector2(p.z, p.w) * b
			var c := Vector2(q.x, q.y) * b
			var c2 := Vector2(q.z, q.w) * b
			if Geometry2D.segment_intersects_segment(a, a2, c, c2) != null:
				return 0.0
			var pts := Geometry2D.get_closest_points_between_segments(a, a2, c, c2)
			least = minf(least, pts[0].distance_to(pts[1]))
	return least


## a round lump of so much dough
func lump(d: Dough, grams: float, kneaded: float) -> void:
	var s := ShapedDough.new()
	s.mix = {flour = grams * 0.61, water = grams * 0.38, "~salt" = grams * 0.01}
	s.kneaded = kneaded
	s.round_ = 1.0
	s.sat = 0.6
	s.long = s.ball()
	s.form.out_of(s.amount(), s.long, 0.5, 0.6, 0.0, 0.0)
	d.out_of(s)
	s.free()


func _shapes_a_loaf() -> void:
	clear()
	await stand()
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), HERE)) as Dough
	lump(d, 415.0, 0.95)
	await wait(0.5)
	await look(d.global_transform * d.shapes_middle())
	check("a well kneaded piece for a loaf is rolled by both hands", f.job == "roll", [f.job, d.grams(), d.tall])
	f.grip = true
	await wait(0.2)
	for i in 6:
		await drag(Vector2(0, 0.12), 0.20)
		await drag(Vector2(0, -0.12), 0.20)
	f.grip = false
	await wait(0.5)
	var s: ShapedDough = k.of("shaped_dough")[0] if k.of("shaped_dough") else null
	check("and becomes a loaf", s != null and s.long > s.ball() * 1.25, [s.long, s.ball()] if s else "")
	check("nothing of it is lost", s != null and absf(s.grams() - 415.0) < 0.1)
	clear()
	d = k.make("dough", k.new_id(), Transform3D(Basis(), HERE)) as Dough
	lump(d, 415.0, 0.5)
	await wait(0.4)
	await look(d.global_transform * d.shapes_middle())
	check("not kneaded yet, it is kneaded first", f.job == "knead", f.job)
	clear()


func _draws_out() -> void:
	clear()
	await stand()
	var s := piece(130.0, 0.12, 90.0)
	await wait(0.3)
	var x := s.global_basis.x
	if x.dot(k.my_cook().facing().x) < 0.0:
		x = -x
	await look(s.global_transform * s.shapes_middle() + x * s.form.long * 0.40)
	check("an end of it is drawn", f.job == "pull", f.job)
	var was := s.long
	var jump := 0.0
	var before := s.long
	f.grip = true
	await wait(0.2)
	for i in 50:
		f.drag += Vector2(0.004, 0)
		await get_tree().process_frame
		jump = maxf(jump, absf(s.long - before))
		before = s.long
	await wait(0.3)
	f.grip = false
	await wait(0.4)
	check("its ends are pointed", s.sharp > 0.95, s.sharp)
	check("it is longer, never at once", s.long > was * 1.1 and jump < 0.004, [was, s.long, jump])
	check("nothing of it is lost", absf(s.grams() - 130.0) < 0.01)
	await look(s.global_transform * s.shapes_middle())
	check("in its middle it still rolls", f.job == "roll", f.job)
	f.grip = true
	await wait(0.2)
	for i in 90:
		f.drag += Vector2.from_angle(i * 0.24) * 0.010
		await get_tree().process_frame
	f.grip = false
	await wait(0.3)
	check("round and round the points go in again", s.sharp < 0.6, s.sharp)
	clear()


func _settles() -> void:
	clear()
	await stand()
	var s := bakery.sticks.rope(HERE, 420.0, 0.22)
	await wait(0.2)
	var a := Vector2(s.form.half.x, s.form.half.y)
	await wait(ShapedDough.SETTLES)
	check("a loaf settles, wider and flatter", s.form.half.x > a.x * 1.15 and s.form.half.y < a.y, [a, s.form.half])
	clear()


func _slants() -> void:
	clear()
	await stand()
	var s := piece(420.0, 0.24)
	await knife()
	await look(s.global_transform * s.shapes_middle())
	check("the knife over it wants to score", f.job == "score", f.job)
	for i in 4:
		var x := -0.60 + i * 0.4
		await stroke(s, Vector2(x + 0.12, 0.7), Vector2(x - 0.12, -0.7))
	check("four strokes, four slits", s.slits.size() == 4, s.slits)
	check("far enough apart", apart(s) > 0.010, apart(s))
	check("across its back", Array(s.slits).all(func(v: Vector4) -> bool: return v.y * v.w < 0.0), s.slits)
	await wait(2.0)
	check("and they open", s.opened > 0.9, s.opened)
	clear()


func _leaf() -> void:
	clear()
	await stand()
	var s := piece(420.0, 0.24)
	await knife()
	for i in 3:
		var x := -0.5 + i * 0.45
		await stroke(s, Vector2(x, 0.18), Vector2(x + 0.2, 0.7))
		await stroke(s, Vector2(x, -0.18), Vector2(x + 0.2, -0.7))
	check("six short strokes make a leaf", s.slits.size() == 6 and Array(s.slits).all(func(v: Vector4) -> bool: return v.y * v.w > 0.0), s.slits)
	check("none meets another", apart(s) > 0.007, apart(s))
	clear()


func _one_along() -> void:
	clear()
	await stand()
	var s := piece(300.0, 0.24)
	await knife()
	await stroke(s, Vector2(-0.6, 0.02), Vector2(0.6, 0.05))
	check("one along it", s.slits.size() == 1 and absf(s.slits[0].y - s.slits[0].w) < 0.02 and absf(s.slits[0].x - s.slits[0].z) > 0.7, s.slits)
	await stroke(s, Vector2(0.0, 0.6), Vector2(0.0, -0.6))
	check("and nothing across that", s.slits.size() == 1, s.slits)
	clear()


## somebody who wants a cross, or just scrawls
func _slits_never_meet() -> void:
	await stand()
	await knife()
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for shape: Array in [[420.0, 0.24, 0.0], [120.0, 0.06, 0.0], [130.0, 0.13, 50.0], [450.0, 0.11, 0.0]]:
		clear()
		var s := piece(shape[0], shape[1], shape[2])
		s.long = maxf(s.long, s.ball())
		s.fit()
		await stroke(s, Vector2(0.0, 0.7), Vector2(0.05, -0.7))
		await stroke(s, Vector2(-0.6, 0.0), Vector2(0.6, 0.02))
		var least := apart(s)
		for i in 9:
			await stroke(s, Vector2(r.randf_range(-0.7, 0.7), r.randf_range(-0.7, 0.7)), Vector2(r.randf_range(-0.8, 0.8), r.randf_range(-0.8, 0.8)))
			least = minf(least, apart(s))
		check("%d g, %d cm: whatever one scrawls, no two slits meet" % [shape[0], shape[1] * 100.0], least > 0.006 and s.slits.size() > 1 and s.slits.size() <= ShapedDough.SLITS, [least, s.slits.size()])
	clear()


func _slits_close() -> void:
	clear()
	await stand()
	var s := piece(420.0, 0.24)
	s.scored(ShapedDough.score("slant", 4))
	await wait(0.4)
	await look(s.global_transform * s.shapes_middle())
	f.grip = true
	await wait(0.2)
	for i in 4:
		await drag(Vector2(0, 0.12), 0.20)
		await drag(Vector2(0, -0.12), 0.20)
	f.grip = false
	await wait(0.4)
	check("rolled again the slits are gone", s.slits.is_empty(), s.slits)
	clear()


func oven() -> Oven:
	return k.get_node("Oven") as Oven


func hot_oven() -> void:
	oven().burns = 0.9
	oven().hot = 0.9


func peel() -> Peel:
	var p := thing("peel") as Peel
	if f.hand().held != p:
		await stand()
		k.my_cook().place = Vector2(2.72, 0.1)
		p.lean()
		await wait(0.2)
		f._start_take(p)
		await wait(1.2)
	return p


func press_at(p: Vector3) -> void:
	await look(p)
	await wait(0.15)
	await click()
	await wait(1.6)


func before_oven() -> void:
	k.my_cook().place = Vector2(2.78, 2.94)
	k.my_cook().yaw = -PI / 2.0
	await wait(0.4)


func at_table() -> void:
	await stand()
	await wait(0.2)


func buns(grams: float, long: float, places: Array, degrees := 0.0) -> Array:
	return places.map(func(q: Vector2) -> ShapedDough:
		var s := bakery.sticks.rope(HERE + Vector3(q.x, 0, q.y), grams, long, degrees)
		s.long = maxf(long, s.ball())
		s.sat = 1.0
		s.puff = 0.9
		s.fit()
		s.look()
		return s)


func _on_the_peel() -> void:
	clear()
	hot_oven()
	await stand()
	await knife()
	k.release(f.hand())
	await wait(0.3)
	var p := await peel()
	await at_table()
	var all := buns(80.0, 0.0, [Vector2(-0.05, -0.05), Vector2(0.05, -0.05), Vector2(-0.05, 0.05), Vector2(0.05, 0.05)])
	await wait(0.3)
	await look(all[0].global_position + Vector3.UP * 0.02)
	check("the peel goes under breads", f.job == "take" and f.over == all[0] and f._job != null, [f.job, f.over])
	await press_at(all[0].global_position + Vector3.UP * 0.02)
	check("all four that lie together are on it at once", p.cargo.size() == 4, p.cargo.size())
	await before_oven()
	await press_at(oven().room.to_global(Vector3(0.16, 0.02, 0.0)))
	check("and they lie in the oven", p.cargo.is_empty() and all.all(func(s: ShapedDough) -> bool: return s.shelved and oven().inside(s.global_position)), all.map(func(s: ShapedDough) -> Vector3: return oven().room.to_local(s.global_position)))
	var least := INF
	for i in 4:
		for j in i:
			least = minf(least, Peel.between(Peel.print_of(all[i], all[i].global_transform), Peel.print_of(all[j], all[j].global_transform)))
	check("each has its own place", least > 0.0, least)
	await wait(1.0)
	await press_at(all[2].global_position + Vector3.UP * 0.02)
	check("one press takes all four out again", p.cargo.size() == 4, p.cargo.size())
	await at_table()
	await press_at(HERE + Vector3(0.0, 0, 0.0))
	check("and puts them on the table", p.cargo.is_empty() and all.all(func(s: ShapedDough) -> bool: return absf(s.global_position.y - k.top_at(Vector2(HERE.x, HERE.z))) < 0.01 and not s.shelved), all.map(func(s: ShapedDough) -> Vector3: return s.global_position))
	clear()


func _more_on_the_peel() -> void:
	clear()
	hot_oven()
	var p := await peel()
	await at_table()
	var all := buns(130.0, 0.13, [Vector2(-0.10, -0.30), Vector2(0.0, 0.02), Vector2(0.14, 0.34)], 0.0)
	for i in 3:
		await look(all[i].global_position + Vector3.UP * 0.02)
		await press_at(all[i].global_position + Vector3.UP * 0.02)
		check("%d on it" % (i + 1), p.cargo.size() == i + 1, p.cargo.map(func(o: Item) -> Vector3: return o.seat.origin))
	var least := INF
	for i in 3:
		for j in i:
			least = minf(least, Peel.between(Peel.print_of(all[i], all[i].seat), Peel.print_of(all[j], all[j].seat)))
	check("side by side", least > -0.002, least)
	await press_at(Vector3(HERE.x, 0.88, HERE.z + 0.02))
	least = INF
	for s: ShapedDough in all:
		least = minf(least, absf(s.global_position.y - k.top_at(Vector2(HERE.x, HERE.z))))
	check("put down on the table", p.cargo.is_empty() and least < 0.01, least)
	await press_at(all[0].global_position + Vector3.UP * 0.02)
	check("and taken again, all three", p.cargo.size() == 3, p.cargo.size())
	var other := bakery.sticks.rope(HERE + Vector3(0.10, 0, 0.10), 90.0, 0.08)
	await press_at(other.global_position + Vector3(0, -0.01, 0.075))
	least = INF
	for s: ShapedDough in all:
		least = minf(least, Peel.between(Peel.print_of(other, other.global_transform), Peel.print_of(s, s.global_transform)))
	check("put down where another one lies they come beside it", p.cargo.is_empty() and least > -0.001, least)
	k.vanish(other)
	await wait(0.2)
	await press_at(all[0].global_position + Vector3.UP * 0.02)
	await before_oven()
	await press_at(oven().room.to_global(Vector3(0.16, 0.02, 0.0)))
	check("all of them go in together", p.cargo.is_empty() and all.all(func(s: ShapedDough) -> bool: return s.shelved and oven().inside(s.global_position)))
	await at_table()
	var last: Array = buns(420.0, 0.20, [Vector2(0.0, 0.0)], 90.0)
	await press_at(last[0].global_position + Vector3.UP * 0.02)
	await before_oven()
	await press_at(all[1].global_position + Vector3.UP * 0.02)
	least = INF
	for s: ShapedDough in all:
		least = minf(least, Peel.between(Peel.print_of(last[0], last[0].global_transform), Peel.print_of(s, s.global_transform)))
	check("the next one finds its own place beside them", p.cargo.is_empty() and least > 0.0, [p.cargo.size(), least])
	clear()


func _bakes() -> void:
	clear()
	hot_oven()
	await stand()
	var o := oven()
	for how: Array in [["bun", 80.0, 0.0], ["samoon", 130.0, 0.14], ["loaf", 420.0, 0.20]]:
		var s: ShapedDough = buns(how[1], how[2], [Vector2.ZERO])[0]
		s.shelve(true)
		s.global_position = o.spot(o.room.to_global(Vector3(0.16, 0.0, -0.05)), s.flat_round())
		var t := 0.0
		var firm := 0.0
		var done := 0.0
		var golden := 0.0
		var it: Item = s
		var line := ""
		while t < 150.0 and (done == 0.0 or golden == 0.0):
			await wait(0.5)
			t += 0.5
			if not is_instance_valid(it) or it.is_queued_for_deletion() or k.thing(it.id) == null:
				firm = t
				it = k.of("loaf").back()
			var b: Crusting = it.baking
			if golden == 0.0 and b.sum_up().x > 0.35:
				golden = t
				line = "heart %.2f skin %.2f" % [b.heart, b.skin]
			if done == 0.0 and b.heart >= Crusting.DONE:
				done = t
				line += ", when done brown %.2f burnt %.2f" % [b.sum_up().x, b.sum_up().y]
		check("%s: bread after %.0f s, done %.0f s, golden %.0f s" % [how[0], firm, done, golden], it is Loaf and done > 8.0 and done < 60.0 and absf(golden - done) < 14.0, line)
		clear()


## near the flames a side gets dark, but it isn't coal before the bread is done; forgotten it is
func _by_the_fire() -> void:
	clear()
	hot_oven()
	await stand()
	var o := oven()
	var s: ShapedDough = buns(80.0, 0.0, [Vector2.ZERO])[0]
	s.shelve(true)
	s.global_position = o.spot(Vector3(3.723, 1.021, 2.469), s.flat_round())
	var place := o.room.to_local(s.global_position)
	var it: Item = s
	var t := 0.0
	var then := Vector2.ZERO
	var most := 0.0
	while t < 60.0 and it.baking.heart < 1.5:
		await wait(0.5)
		t += 0.5
		if not is_instance_valid(it) or it.is_queued_for_deletion() or k.thing(it.id) == null:
			it = k.of("loaf").back()
		if then == Vector2.ZERO and it.baking.heart >= 1.0:
			then = it.baking.sum_up()
			most = Array(it.baking.brown).max()
	check("near the fire it is dark on one side when it is done, not coal", then.x > 0.3 and most > 0.55 and then.y < 0.05, [place, then, most])
	check("left there it burns", it.baking.sum_up().y > 0.12, [t, it.baking.sum_up()])
	clear()


func bread(grams: float, long: float, much := 1.0, degrees := 0.0) -> Loaf:
	return loaves.ready_made(HERE, grams, long, 0.9, much, 0.45, degrees) as Loaf


func _opens() -> void:
	for how: Array in [["bun", 90.0, 0.0, 0.0], ["samoon across", 130.0, 0.15, 90.0], ["samoon away from you", 130.0, 0.15, 0.0]]:
		clear()
		await stand()
		var b := bread(how[1], how[2], 1.0, how[3])
		await wait(0.4)
		await knife()
		var all := b.lump.volume
		var v := k.my_cook().facing()
		var out := b.beside(b.global_position + v.z * 1.0)
		for i in 5:                                          # the side of it that one sees
			await look(b.global_position + v.z * (1.0 - out - 0.004 * i) + Vector3.UP * b.build.half.y * 0.6)
			if f.job == "open":
				break
		check(how[0] + ": the knife at its side opens it", f.job == "open", [f.job, f._hit.get("normal")])
		f.grip = true
		await wait(0.25)
		for i in 3:
			await drag(Vector2(0, -0.1), 0.2)
		check("only pushing does little", b.cuts == 0 and k.of("loaf").size() == 1)
		var n := 0
		while n < 14 and k.of("loaf").size() == 1:
			await drag(Vector2(0.22 if n % 2 else -0.22, 0), 0.22)
			n += 1
		f.grip = false
		await wait(1.0)
		var two := k.of("loaf").duplicate()
		check("sawed to and fro it is two, after %d strokes" % n, two.size() == 2 and n > 2 and n < 11, n)
		if two.size() == 2:
			var a: Loaf = two[0]
			var c: Loaf = two[1]
			check("an upper half and a lower one", minf(a.lump.volume, c.lump.volume) > all * 0.28 and absf(a.lump.volume + c.lump.volume - all) < all * 0.02, [a.lump.volume / all, c.lump.volume / all])
			var up: Loaf = a if (a.global_transform * a.heart()).y > (c.global_transform * c.heart()).y else c
			var low: Loaf = c if up == a else a
			check("one still lies on the other", Vector2(up.global_position.x - low.global_position.x, up.global_position.z - low.global_position.z).length() < 0.02 and up.global_basis.y.y > 0.97, [up.global_transform, low.global_transform])
			check("the lower one carries a filling", k.get_node("Burger").towers.can_carry(low) if k.get_node_or_null("Burger") else true)
	clear()


func _slices() -> void:
	clear()
	await stand()
	var b := bread(420.0, 0.24, 1.0, 90.0)
	await wait(0.3)
	await knife()
	await look(b.global_transform * Vector3(0, b.build.half.y * 2.0, 0) - k.my_cook().facing().x * 0.08)
	check("over its back the knife cuts slices", f.job == "cut", f.job)
	f.grip = true
	var went := 0.0
	while went < 6.0 and k.of("loaf").size() < 7:
		await drag(Vector2(0.004, 0), 0.05)
		went += 0.05
	f.grip = false
	await wait(0.8)
	check("a loaf in slices, %.1f s" % went, k.of("loaf").size() > 5 and went < 4.0, k.of("loaf").map(func(l: Loaf) -> float: return snappedf(l.mass, 0.001)))
	clear()
