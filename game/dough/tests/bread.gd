extends "res://dough/tests/run.gd"
## The flat bread: the pile, how it lies, hangs and wraps, what is in it, and what friends are sent. No screen needed.


func _enter_tree() -> void:
	OnTable.before()                                         # these checks were written for the cart's table as it was


func tests() -> Array:
	return [_pile, _shapes, _wraps, _hangs, _holds, _stains, _late, _whirls, _whirls_by_finger, _bakes, _late_from_the_iron, _costs]


const Play := preload("res://tests/play.gd")


func one(at := Places.on_table("end_left", 0.00, -0.06)) -> Flatbread:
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
	var o := one(Places.on_table("end_left", -0.32, -0.05))
	o.unpack(b.pack())
	check("a late friend gets the same bread", o.shut() and o.filling.size() == 1 and o.filling[0].own == PackedByteArray([1, 2]) and o.stains.size() == 1 and absf(o.eaten - 0.3) < 0.001 and o.roll.is_equal_approx(b.roll), [o.how, o.roll, o.filling, o.stains])
	check("small enough to send", b.pack().size() < 600, b.pack().size())
	k.vanish(b)
	k.vanish(o)
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), Places.on_table("end_left", 0.00, -0.06))) as Dough
	await wait(2.0)
	check("a dough nobody has touched needs nothing", d.pack().is_empty(), d.pack().size())
	k.vanish(d)


## a rolled sheet in the hand, and the head up: it hangs between two fists
func _takes_a_sheet() -> Dough:
	clear()
	await stand()
	var d := Play.sheet(k, Places.on_table("end_left", 0.00, -0.06), 210.0, 0.095)
	await wait(0.5)
	await look(d.global_position)
	await click()
	await wait(1.0)
	check("a click takes the sheet", f.hand().held == d, f.hand().held)
	await look(Vector3(9, 1.5, -0.42))
	await wait(0.4)
	return d


func _whirls() -> void:
	var d := await _takes_a_sheet()
	var wide := d.radius
	var much := d.amount()
	f.grip = true
	await wait(0.4)
	check("held in the air it lies on two fists", f.job == "stretch", [f.state, f.job])
	var last := d.radius
	var jump := 0.0
	for n in 260:
		f.drag += Vector2.from_angle(n * 0.42) * 0.035
		await get_tree().process_frame
		jump = maxf(jump, absf(d.radius - last))
		last = d.radius
	check("it whirls", absf(d.whirl) > 4.0, d.whirl)
	f.grip = false
	await wait(0.8)
	check("it got wider", d.radius > wide * 1.25, [wide, d.radius])
	check("little by little", jump < 0.002, jump)
	check("none of it is lost", absf(d.amount() / much - 1.0) < 0.01, d.amount() / much)
	check("round, not a rag", round_(d) > 0.8, round_(d))
	check("and it stays in the hand", f.hand().held == d and f.state != FlatHands.WORK, [f.hand().held, f.state])
	check("nothing broken", sound(d))
	k.release(f.hand())
	k.vanish(d)


func _whirls_by_finger() -> void:
	var d := await _takes_a_sheet()
	var wide := d.radius
	main.hud.touch = true
	await wait(0.2)
	var size := Vector2(get_window().size)
	var at := k.my_cook().camera.unproject_position(d.global_position) / Vector2(main.view.view.size)
	var e := InputEventScreenTouch.new()
	e.position = at * size
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.5)
	check("a finger on the sheet takes it on two fists", f.job == "stretch", [f.state, f.job, at])
	var p := at
	for n in 240:
		var m := InputEventScreenDrag.new()
		var by := Vector2.from_angle(n * 0.21) * 0.022
		m.relative = by * size.y
		p += Vector2(by.x * size.y / size.x, by.y)
		m.position = p * size
		Input.parse_input_event(m)
		await get_tree().process_frame
	e = InputEventScreenTouch.new()
	e.position = p * size
	Input.parse_input_event(e)
	await wait(0.8)
	check("going round with it stretches it too", d.radius > wide * 1.2, [wide, d.radius])
	main.hud.touch = false
	if f.hand().held:
		k.release(f.hand())
	k.vanish(d)


## a thin dough on the iron plate, made hot
func _lays_on_iron() -> Flatbread:
	clear()
	var plate := thing("iron_plate")
	k.thing(36101).global_position = Vector3(0.2, 1.0, 0.3)
	k.get_node("Frying").irons[plate.id].heat = 0.85
	Play.sheet(k, plate.global_position + Vector3(-0.03, 0.013, 0.0), 210.0, 0.135)
	for i in 30:
		await wait(0.1)
		for it in k.items:
			if it is Flatbread and not it.shelved:
				return it
	return null


func _bakes() -> void:
	await stand()
	var c := k.my_cook()
	c.place = Vector2(0.84, -1.12)
	c.yaw = c.table_yaw()
	var b := await _lays_on_iron()
	check("thin dough on hot iron becomes a bread", b != null)
	if b == null:
		return
	check("as wide as the dough was", absf(b.half.x - 0.135) < 0.012 and absf(b.half.y - 0.135) < 0.012, b.half)
	check("and as heavy, with all that is in it", absf(b.grams - 210.0) < 1.0 and b.mix.has("flour"), [b.grams, b.mix])
	check("raw at first", b.own_baking().sum_up().x < 0.15, b.own_baking().sum_up())
	var o := b.own_baking()
	await wait(9.0)
	check("what lies on the iron is baked first", o.mean(o.done, 1) > o.mean(o.done, 0) + 0.2 and o.mean(o.spot, 1) > 0.2, [o.mean(o.done, 1), o.mean(o.done, 0), o.mean(o.spot, 1)])
	check("where the blisters are it browns first", o.mean(o.spot, 1) > o.mean(o.ground, 1) + 0.1, o.mean(o.ground, 1))
	var under := o.mean(o.spot, 1)
	var said := bakery.eats(b)
	check("half raw it is no good yet", said.bites[0].done < 0.8, said.bites[0].done)
	await look(b.global_position)
	await wait(0.3)
	f.grip = true
	await wait(0.3)
	check("an empty hand takes it by its edge", f.job == "turn over", [f.state, f.job])
	await drag(Vector2(0, -0.05), 0.25)
	await drag(Vector2(0, -0.16), 0.5)
	f.grip = false
	await wait(1.2)
	check("and turns it over", b.turned == 1.0 and b.turning == 0.0, [b.turned, b.turning])
	check("the brown side looks up now", o.mean(o.spot, 0) >= under and o.mean(o.spot, 1) < under, [o.mean(o.spot, 0), o.mean(o.spot, 1)])
	check("on the iron, not in it", b.global_basis.y.y > 0.98 and absf(b.global_position.y - thing("iron_plate").global_position.y - 0.0082) < 0.006, b.global_position)
	var most := 0.0
	for i in 40:
		await wait(0.2)
		most = maxf(most, b.blow)
	check("baked on both sides it blows up", most > 0.5, most)
	said = bakery.eats(b)
	check("now it is good", said.bites[0].done > 0.8 and said.bites[0].black < 0.1, [said.bites[0].done, said.bites[0].brown, said.bites[0].black])
	await click()
	await wait(1.4)
	check("a click takes it off", f.hand().held == b, f.hand().held)
	check("then it sighs and is flat again", b.blow < 0.15, b.blow)
	k.release(f.hand())
	k.vanish(b)
	b = await _lays_on_iron()
	var bones := b.own_baking()
	await wait(30.0)
	check("forgotten it burns", bones.sum_up().z > 0.15 and bakery.eats(b).bites[0].black > 0.15, bones.sum_up())
	check("only what lies on the iron", bones.mean(bones.ground, 0) < 0.3, bones.mean(bones.ground, 0))
	k.vanish(b)
	var thick := k.make("dough", k.new_id(), Transform3D(Basis(), thing("iron_plate").global_position + Vector3(-0.03, 0.043, 0.0))) as Dough
	await wait(2.0)
	check("a whole lump doesn't become a flat bread", is_instance_valid(thick) and k.items.has(thick))
	k.vanish(thick)


func _late_from_the_iron() -> void:
	var b := await _lays_on_iron()
	await wait(6.0)
	b.turn_over(Vector2(0, 1), true)
	await wait(4.0)
	k.get_node("Frying").irons[thing("iron_plate").id].heat = 0.0
	var data := b.pack()
	var o := one(Places.on_table("end_left", 0.00, -0.06))
	o.unpack(data)
	var a := b.own_baking()
	var z := o.own_baking()
	check("a late friend gets the bread as it is baked", absf(a.mean(a.spot, 0) - z.mean(z.spot, 0)) < 0.01 and absf(a.mean(a.done, 1) - z.mean(z.done, 1)) < 0.01 and o.turned == b.turned, [a.mean(a.spot, 0), z.mean(z.spot, 0)])
	check("with its shape and what is in it", o.half.distance_to(b.half) < 0.001 and o.mix == b.mix and absf(o.thick - b.thick) < 0.0001, [o.half, b.half, o.mix])
	check("small enough to send", data.size() < 3000, data.size())
	k.vanish(b)
	k.vanish(o)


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
	var baker := Baking.new()
	var heats := PackedFloat32Array()
	heats.resize(Baking.CELLS)
	heats.fill(0.6)
	var t2 := Time.get_ticks_usec()
	for i in 200:
		baker.step(1, heats, 0.2)
	print("a bread that bakes costs %.3f ms, five times a second" % ((Time.get_ticks_usec() - t2) / 200.0 * 0.001))
	print("a bread that moves costs %.3f ms" % ((Time.get_ticks_usec() - t) / 1200.0 * 0.001))
	for b in all:
		k.vanish(b)
