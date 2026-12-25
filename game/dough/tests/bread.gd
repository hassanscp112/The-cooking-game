extends "res://dough/tests/run.gd"
## The flat bread: the pile, how it lies, hangs and wraps, what is in it, and what friends are sent. No screen needed.


func tests() -> Array:
	return [_pile, _shapes, _wraps, _hangs, _holds, _stains, _late, _costs]


func one(at := Vector3(3.42, 0.89, -0.42)) -> Flatbread:
	return k.make("flatbread", k.new_id(), Transform3D(Basis(), at)) as Flatbread


func clear() -> void:
	for id: int in [39001, 39002, 39008]:
		k.thing(id).global_position = Vector3(6, 0.1, -3)
	for it: Item in k.items.duplicate():
		if it is Flatbread and not it.shelved:
			k.vanish(it)


func _pile() -> void:
	await stand()
	var c := k.my_cook()
	c.place = Vector2(-1.1, -1.1)
	c.yaw = c.table_yaw()
	var cat: Cat = k.get_children().filter(func(n: Node) -> bool: return n is Cat)[0]
	for i in 40:                                             # the kitten comes along, and makes room
		await wait(0.25)
		if i > 8 and not cat.kit.walking() and not cat._covers(c):
			break
	print("the kitten has made room: ", not cat._covers(c), " ", cat.kit.at())
	var p: Pantry.Crate = bakery.breads.pile
	var first := k.thing(p.ids[0])
	check("a bread lies on the pile", first is Flatbread and first.shelved)
	await look(first.global_position)
	await click()
	await wait(0.8)
	check("one click takes it", f.hand().held == first, f.hand().held)
	await wait(1.2)
	check("and the next one lies there", p.ids[0] != first.id and k.thing(p.ids[0]) is Flatbread and k.thing(p.ids[0]).shelved, p.ids)
	var b := first as Flatbread
	check("it hangs from the hand", b.over_it(Vector3(0, 0, 0.15)).origin.y < -0.02 or b.over_it(Vector3(0, 0, -0.15)).origin.y < -0.02, [b.over_it(Vector3(0, 0, 0.15)).origin, b.over_it(Vector3(0, 0, -0.15)).origin])
	k.release(f.hand())
	k.vanish(b)


func _shapes() -> void:
	clear()
	var b := one()
	await wait(1.0)
	check("lying on a table it is flat", b.over_it(Vector3(0.10, 0, 0.12)).origin.distance_to(Vector3(0.10, 0, 0.12)) < 0.004, b.over_it(Vector3(0.10, 0, 0.12)).origin)
	check("and lies on it, not in it", absf(b.global_position.y - Flatbread.THICK - 0.88) < 0.006, b.global_position.y)
	check("large enough for a kebab", b.HALF.x * 2.0 >= 0.26 and b.HALF.y * 2.0 >= 0.34, b.HALF * 2.0)
	k.vanish(b)


func _wraps() -> void:
	clear()
	var b := one()
	const L := 0.20
	const W := 0.05
	const T := 0.036
	b.wrap(L, W, T, 0.5)
	await wait(1.0)
	var r := b.over_it(Vector3(0.12, 0, 0)).origin
	var l := b.over_it(Vector3(-0.12, 0, 0)).origin
	check("half shut both sides stand up", r.y > 0.07 and l.y > 0.07 and absf(r.x) < 0.045 and absf(l.x) < 0.055, [r, l])
	check("its floor stays where it was", b.over_it(Vector3.ZERO).origin.length() < 0.001, b.over_it(Vector3.ZERO).origin)
	b.wrap(L, W, T, 1.0)
	await wait(1.2)
	var least := INF                                         # nothing of it goes through what it is wrapped round
	var wide := 0.0
	var high := 0.0
	for i in 41:
		for z: float in [-0.06, 0.0, 0.05]:
			var p := b.over_it(Vector3(lerpf(-0.125, 0.125, i / 40.0), 0, z)).origin
			var out := maxf(absf(p.x) - W * 0.5, maxf(-p.y, p.y - T))
			least = minf(least, out)
			wide = maxf(wide, absf(p.x))
			high = maxf(high, p.y)
	check("shut it goes round the filling", least > -0.017 and wide < W * 0.5 + 0.02 and high < T + 0.02, [least, wide, high])
	var top_r := b.over_it(Vector3(W * 0.5 + T, 0, 0)).origin
	var top_l := b.over_it(Vector3(-W * 0.5 - T - 0.01, 0, 0)).origin
	check("one side lies over the other", top_l.y > top_r.y + 0.004 and top_r.y > T * 0.9, [top_l, top_r])
	check("shut", b.shut())
	check("now a hand takes it round its middle", b.card.grips[0].has("bar"), b.card.grips)
	b.eaten_to(0.4)
	check("bitten off from one end", absf(b.edge() - lerpf(-0.181, 0.181, 0.4)) < 0.001, b.edge())
	b.wrap(L, W, T, 0.0)
	await wait(0.5)
	b.flat()
	await wait(1.0)
	check("and open again it lies flat", b.over_it(Vector3(0.10, 0, 0.10)).origin.distance_to(Vector3(0.10, 0, 0.10)) < 0.004 and b.card.grips[0].has("edge"), b.over_it(Vector3(0.10, 0, 0.10)).origin)
	k.vanish(b)


func _hangs() -> void:
	clear()
	var b := one()
	for i in 60:
		b.hang(Vector3(0, 0.05, -0.10), Vector3(0, 0.05, 0.10), 0.013)
		await get_tree().process_frame
	await wait(0.2)
	var r := b.over_it(Vector3(0.12, 0, 0)).origin
	var l := b.over_it(Vector3(-0.12, 0, 0)).origin
	check("over a skewer both sides hang down", r.y < -0.02 and l.y < -0.02 and r.x > 0.01 and l.x < -0.01, [r, l])
	check("it lies on top of it", b.over_it(Vector3.ZERO).origin.distance_to(Vector3(0, 0.05, 0)) < 0.003, b.over_it(Vector3.ZERO).origin)
	await wait(1.6)
	check("nobody holds it there any more: it lies again", b.how == "flat" and b.over_it(Vector3(0.1, 0, 0)).origin.y > -0.004, [b.how, b.over_it(Vector3(0.1, 0, 0)).origin])
	k.vanish(b)


func _holds() -> void:
	clear()
	var b := one()
	var heard := [0]
	b.filled.connect(func() -> void: heard[0] += 1)
	var alone := bakery.eats(b)
	check("a bread alone can be eaten", alone.bites.size() == 1 and alone.bites[0].kind == "flatbread", alone)
	var bite := Morsel.new().bite("beef", 60.0, 0.01, 0.0)
	b.put_in({place = Vector3(0, 0.01, 0), length = 0.15, width = 0.02, thick = 0.01, grams = 60.0, bites = [bite], own = PackedByteArray([1, 2]), by = "test"})
	check("something lies in it", b.filling.size() == 1 and heard[0] == 1 and absf(b.mass - 0.155) < 0.001, [b.filling.size(), heard, b.mass])
	var said := Dish.of(k, b)
	check("the judge tastes bread and meat", said and absf(said.grams - 155.0) < 1.0 and said.kinds.has("beef") and said.kinds.has("flatbread"), said)
	k.vanish(b)


func _stains() -> void:
	clear()
	var b := one()
	await wait(0.6)
	b.soak(b.global_position + Vector3(0.05, 0, 0.03), 4.0, Color(0.5, 0.2, 0.05, 0.9))
	var i := Vector2i(((Vector2(0.05, 0.03) / b.WIDE + Vector2(0.5, 0.5)) * b.MAP).floor())
	check("fat runs into it where it drips", b._stain.get_pixelv(i).a > 0.7 and b._stain.get_pixel(3, 3).a == 0.0, b._stain.get_pixelv(i))
	b.wrap(0.2, 0.05, 0.036, 0.5)
	await wait(0.8)
	var on := b.over_it(Vector3(0.09, 0, 0.05)).origin
	var q := b.flat_of(b.global_transform * on)
	check("and finds its place on a bent one too", q.distance_to(Vector2(0.09, 0.05)) < 0.03, q)
	k.vanish(b)


func _late() -> void:
	clear()
	var b := one()
	b.put_in({place = Vector3(0, 0.01, 0), length = 0.15, grams = 60.0, bites = [], own = PackedByteArray([1, 2]), by = "test"})
	b.soak(b.global_position, 4.0, Color(0.5, 0.2, 0.05, 0.9))
	b.wrap(0.2, 0.05, 0.036, 1.0)
	b.eaten_to(0.3)
	var o := one(Vector3(3.42, 0.89, -0.1))
	o.unpack(b.pack())
	check("a late friend gets the same bread", o.shut() and o.filling.size() == 1 and o.filling[0].own == PackedByteArray([1, 2]) and o.stains.size() == 1 and absf(o.eaten - 0.3) < 0.001 and o.roll.is_equal_approx(b.roll), [o.how, o.roll, o.filling, o.stains])
	check("small enough to send", b.pack().size() < 600, b.pack().size())
	k.vanish(b)
	k.vanish(o)
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), Vector3(3.42, 0.89, -0.42))) as Dough
	await wait(2.0)
	check("a dough nobody has touched needs nothing", d.pack().is_empty(), d.pack().size())
	k.vanish(d)


func _costs() -> void:
	clear()
	var all: Array[Flatbread] = []
	for i in 6:
		all.append(one(Vector3(3.2 + 0.1 * i, 0.9 + 0.02 * i, -0.42)))
	await wait(1.0)
	var t := Time.get_ticks_usec()
	for i in 200:
		for b in all:
			b._awake = 1.0
			b._process(0.016)
	print("a bread that moves costs %.3f ms" % ((Time.get_ticks_usec() - t) / 1200.0 * 0.001))
	for b in all:
		k.vanish(b)
