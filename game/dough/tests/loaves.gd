extends "res://dough/tests/run.gd"
## Bread for the oven: bigger pieces under both hands, pointed ends, slits with the knife, baking, slicing, a bun cut open.
##   godot --headless --fixed-fps 60 res://dough/tests/loaves.tscn [-- names]

static var HERE := Places.on_table("end_left", 0.00, -0.12)

var loaves: Loaves


func tests() -> Array[Callable]:
	loaves = bakery.loaves
	return [_shapes_a_loaf, _draws_out, _settles, _slants, _leaf, _one_along, _slits_never_meet, _slits_close, _on_the_peel, _more_on_the_peel, _bakes, _by_the_fire, _a_lump, _opens, _slices, _by_finger, _eaten, _toasts, _late, _cost]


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
	oven().hearth.start()
	oven().hot = 0.9


func peel() -> Peel:
	var p := thing("peel") as Peel
	if f.hand().held != p:
		await stand()
		k.my_cook().place = Places.stand("end_left") + Vector2(0, 0.52)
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
	k.my_cook().place = Places.GROUND.oven.cook
	k.my_cook().yaw = atan2(k.my_cook().place.x - oven().room.global_position.x, k.my_cook().place.y - oven().room.global_position.z)
	await wait(0.4)


func at_table() -> void:
	await stand()
	await wait(0.2)


func buns(grams: float, long: float, places: Array, degrees := 0.0) -> Array:
	var turn: float = Places.line("end_left")[1] - PI / 2                 # the places were written for a table turned by 90 degrees
	return places.map(func(q: Vector2) -> ShapedDough:
		var s := bakery.sticks.rope(HERE + Vector3(q.x, 0, q.y).rotated(Vector3.UP, turn), grams, long, degrees + rad_to_deg(turn))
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
	var other := bakery.sticks.rope(HERE + Vector3(0.10, 0, 0.10).rotated(Vector3.UP, Places.line("end_left")[1] - PI / 2), 90.0, 0.08)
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
	s.global_position = o.spot(OnTable.beside("oven", Vector3(4.786, 1.021, 3.625)), s.flat_round())
	var place := o.room.to_local(s.global_position)
	var it: Item = s
	var t := 0.0
	var then := Vector2.ZERO
	var most := 0.0
	while t < 120.0 and it.baking.sum_up().y < 0.13:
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
	var b := bread(420.0, 0.24, 1.0, rad_to_deg(Places.line("end_left")[1]))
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


## nobody rolled it: a lump on the peel becomes bread too, and doesn't jump
func _a_lump() -> void:
	clear()
	hot_oven()
	await stand()
	var o := oven()
	var d := raw_lump(300.0)
	await wait(0.4)
	var was := Vector2(d.radius, d.tall)
	var number := d.id
	d.shelve(true)
	d.global_position = o.spot(o.room.to_global(Vector3(0.16, 0.0, -0.05)), d.radius)
	var at := d.global_position
	var t := 0.0
	while k.of("shaped_dough").is_empty() and t < 3.0:
		await get_tree().process_frame
		t += 1.0 / 60.0
	check("a lump in the oven begins to be bread", k.of("shaped_dough").size() == 1 and not k.thing(number), k.of("shaped_dough").size())
	var s := k.of("shaped_dough")[0] as ShapedDough
	check("it looks as it did", absf(s.form.half.x - was.x) < 0.016 and absf(s.tall() - was.y) < 0.012 and s.global_position.distance_to(at) < 0.02 and s.shelved and not s.worked, [was, s.form.half, s.tall(), s.global_position - at])
	var high := s.tall()
	t = 0.0
	while k.of("loaf").is_empty() and t < 60.0:
		await wait(0.5)
		t += 0.5
	check("and it is bread after %.0f s" % t, k.of("loaf").size() == 1)
	if k.of("loaf"):
		var l := k.of("loaf")[0] as Loaf
		check("risen", l.build.half.y * 2.0 > high * 1.08, [high, l.build.half.y * 2.0])
	clear()


func raw_lump(grams: float) -> Dough:
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), HERE)) as Dough
	var by := pow(grams / Dough.GRAMS, 1.0 / 3.0)
	d.new = false
	d.mix = {flour = grams * 0.60, water = grams * 0.37, leaven = grams * 0.02, "~salt" = grams * 0.01}
	d.kneaded = 0.9
	d.puff = 0.8
	for i in Dough.N:
		d.x[i] *= by
		d.z[i] *= by
		d.h[i] *= by
	d._weigh(d.grams() / Dough.DENSE * 1e-6)
	d._new_body()
	return d


func _eaten() -> void:
	clear()
	await stand()
	var b := bread(90.0, 0.0)
	await wait(0.2)
	var said: Dictionary = bakery.eats(b)
	check("a traveler gets bread out of the oven", said.what == "bread" and said.how == "oven" and absf(said.bites[0].grams - b.grams()) < 1.0 and said.bites[0].done > 0.95, said)
	var one := b.skin.mesh.get_faces().size()
	var was := b.skin.mesh.get_aabb().size
	b.eaten_to(0.5)
	check("half of it eaten", b.skin.mesh.get_aabb().size.length() < was.length() * 0.95 and b.skin.mesh.get_faces().size() > 0, [was, b.skin.mesh.get_aabb().size, one])
	b.eaten_to(0.0)
	check("and whole again", b.skin.mesh.get_aabb().size.is_equal_approx(was))
	clear()


## a slice lies in the heat: it gets brown by itself
func _toasts() -> void:
	clear()
	hot_oven()
	await stand()
	var b := bread(420.0, 0.22)
	var c := k.get_node("Cuts")
	c.part(b, Vector3.RIGHT.rotated(Vector3.UP, b.global_rotation.y), b.global_transform * b.heart())
	var two := k.of("loaf").duplicate()
	check("cut in two", two.size() == 2, two.size())
	var a := two[0] as Loaf
	var before := a.sum_up().x
	a.shelve(true)
	a.global_position = oven().spot(oven().room.to_global(Vector3(0.16, 0.0, -0.05)), 0.1)
	await wait(15.0)
	check("a cut piece turns to toast", a.toast.size() == 6 and Array(a.toast).max() > 0.2 and two[1].toast.is_empty(), [before, a.sum_up(), a.toast])
	clear()


## Somebody comes later: what he is told gives him the same breads, cut the same way
func _late() -> void:
	clear()
	await stand()
	var s := piece(420.0, 0.24)
	s.scored(ShapedDough.score("leaf", 6))
	s.baking.heart = 0.3
	s.baking.rise = 0.4
	s.fit()
	var s2: ShapedDough = k.make("shaped_dough", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.3)))
	s2.unpack(s.pack())
	check("the same raw loaf", s2.slits == s.slits and absf(s2.form.long - s.form.long) < 0.0005 and s2.form.half.is_equal_approx(s.form.half) and s2.baking.heart == s.baking.heart, [s2.form.pack(), s.form.pack()])
	check("in a letter that everybody takes", s.pack().size() < 2000, s.pack().size())
	k.vanish(s)
	k.vanish(s2)
	var b := bread(420.0, 0.22)
	var c := k.get_node("Cuts")
	var x := b.global_basis.x
	var second: Food = c.part(b, x, b.global_transform * b.heart())
	var third: Food = c.part(second, x, second.global_transform * second.heart())
	var all := [b, second, third]
	for i in 3:
		var one := all[i] as Loaf
		var l := Loaf.new()
		l.setup("loaf", one.id, one.global_transform, k)      # with the same number, as on his own device
		add_child(l)
		l.unpack(one.pack())
		check("piece %d is the same for him" % (i + 1), absf(l.lump.volume - one.lump.volume) < one.lump.volume * 0.002 and absf(l.mass - one.mass) < 0.001 and l.baking.brown == one.baking.brown, [l.lump.volume * 1e6, one.lump.volume * 1e6, l.mass, one.mass])
		check("in a small letter", one.pack().size() < 2600, one.pack().size())
		l.free()
	var l := bread(90.0, 0.0)
	var mass_ := l.mass
	l.unpack(PackedByteArray([1, 2, 3]))
	check("rubbish changes nothing", l.mass == mass_ and l.entire())
	clear()


func _cost() -> void:
	clear()
	hot_oven()
	await stand()
	var all := buns(130.0, 0.12, [Vector2(-0.1, -0.1), Vector2(0.0, -0.1), Vector2(0.1, -0.1), Vector2(-0.1, 0.1), Vector2(0.0, 0.1), Vector2(0.1, 0.1)])
	for i in 6:
		all[i].shelve(true)
		all[i].global_position = oven().spot(oven().room.to_global(Vector3(0.10 + 0.08 * (i % 3), 0.0, -0.10 + 0.12 * (i / 3))), 0.06)
	await wait(1.0)
	var t := Time.get_ticks_usec()
	for i in 50:
		bakery.loaves._bake(0.001)
	var one := (Time.get_ticks_usec() - t) / 50000.0
	print("  six breads in the oven: %.3f ms each time, five times a second" % one)
	check("baking costs little", one < 4.0, one)
	t = Time.get_ticks_usec()
	bakery.loaves.become(all[0])
	var turned := (Time.get_ticks_usec() - t) / 1000.0
	print("  dough becomes bread: %.2f ms once" % turned)
	check("and becoming bread is no hitch", turned < 12.0, turned)
	var l := k.of("loaf")[0] as Loaf
	check("few triangles", l.skin.mesh.get_faces().size() / 3 < 1300 and ShapedDough.net().get_faces().size() / 3 < 1800, [l.skin.mesh.get_faces().size() / 3, ShapedDough.net().get_faces().size() / 3])
	clear()


func _by_finger() -> void:
	clear()
	await stand()
	main.hud.touch = true
	var s := piece(420.0, 0.24, 90.0)
	await knife()
	var mid := s.global_transform * Vector3(0, s.form.half.y * 2.0, 0)
	await look(mid)
	var eye := func(p: Vector3) -> Vector2: return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size)
	for x: float in [-0.05, 0.0, 0.05]:
		await look(mid)
		await _finger(eye.call(mid + k.my_cook().facing().x * x + k.my_cook().facing().z * -0.02), 26, func(_n: int) -> Vector2: return Vector2(0.05, 0.12) / 26.0)
		await wait(0.3)
	check("a finger cuts slits", s.slits.size() == 3 and apart(s) > 0.010, s.slits)
	clear()
	var b := bread(110.0, 0.0)
	await wait(0.3)
	var v := k.my_cook().facing()
	var side := b.global_position + v.z * (1.0 - b.beside(b.global_position + v.z * 1.0) - 0.006) + Vector3.UP * b.build.half.y * 0.6
	await look(b.global_position + Vector3.UP * 0.02)
	await _finger(eye.call(side), 200, func(n: int) -> Vector2: return Vector2((1.0 if n % 40 < 20 else -1.0) * 0.18 / 20.0, 0))
	await wait(0.8)
	check("and opens a bun", k.of("loaf").size() == 2, [k.of("loaf").size(), f.job])
	main.hud.touch = false
	clear()


## one finger goes down there, moves for so many pictures, and is lifted
func _finger(at: Vector2, many: int, by: Callable) -> void:
	var size := Vector2(get_window().size)
	var e := InputEventScreenTouch.new()
	e.position = at * size
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.4)
	var p := at
	for n in many:
		var b: Vector2 = by.call(n)
		var m := InputEventScreenDrag.new()
		m.relative = b * size.y
		p += Vector2(b.x * size.y / size.x, b.y)
		m.position = p * size
		Input.parse_input_event(m)
		await get_tree().process_frame
	e = InputEventScreenTouch.new()
	e.position = p * size
	Input.parse_input_event(e)
	await wait(0.8)
