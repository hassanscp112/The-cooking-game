extends "res://dough/tests/run.gd"
## Small dough under the flat of the hands, bread on a stick over the camp fire, dumplings in the soup.
##   godot --headless --fixed-fps 60 res://dough/tests/sticks.tscn [-- names]         -- _heats: how long baking takes in different places

static var HERE := Places.on_table("end_left", 0.00, -0.12)
static var POT := Places.on_table("end_left", -0.03, -0.18)


func tests() -> Array[Callable]:
	var out: Array[Callable] = [_rolls_long, _makes_a_ball, _presses_flat, _winds, _bakes, _stands, _eaten, _pinches, _boils, _by_finger, _late, _cost]
	if "_heats" in OS.get_cmdline_user_args():
		out.append(_heats)
	return out


func clear() -> void:
	for id: int in [39001, 39002, 39008].filter(func(n: int) -> bool: return k.thing(n) != null):
		k.thing(id).global_position = Vector3(6, 0.1, -3)
	for it: Item in k.items.duplicate():
		if it is ShapedDough or it is Dumpling or it is BreadStick and not it.shelved or it is Dough and it.id != Bakery.PIN + 1:
			k.vanish(it)


func small(grams := 110.0) -> ShapedDough:
	var s := bakery.sticks.rope(HERE, grams, 0.06)
	s.long = s.ball()
	s.fit()
	return s


## a rubbing hand, there and back again and again
func rub(way: Vector2, secs: float, long := 0.09) -> void:
	var t := 0.0
	while t < secs:
		await drag(way * long, 0.20)
		await drag(-way * long, 0.20)
		t += 0.40


func _rolls_long() -> void:
	clear()
	await stand()
	var s := small()
	var g := s.grams()
	var ball := s.long
	await wait(0.3)
	await look(s.global_transform * s.shapes_middle())
	check("an empty hand over a small piece rolls", f.job == "roll", f.job)
	check("it lights up by itself, without its bare net standing in the air", s.skin.material_overlay == null and s._mat.get_shader_parameter("aimed") > 0.5)
	f.grip = true
	await wait(0.2)
	var jump := 0.0
	var was := s.long
	for i in 14:
		var t := 0.0
		while t < 0.4:
			f.drag += Vector2(0, (0.12 if t < 0.2 else -0.12) / 12.0)
			await get_tree().process_frame
			t += 1.0 / 60.0
			if is_instance_valid(s):
				jump = maxf(jump, absf(s.long - was))
				was = s.long
	f.grip = false
	await wait(0.6)
	check("to and fro makes a rope", s.long > ball * 3.0 and s.long > 0.28, [ball, s.long])
	check("it grows, it never jumps", jump < 0.02, jump)
	check("nothing of it is lost", absf(s.grams() - g) < 0.01, [g, s.grams()])
	check("the hands lie across it, and it across them", absf(s.global_basis.x.z) > 0.9, s.global_basis.x)
	check("it lies there by itself again", not s.worked and s.lies())
	await look(s.global_transform * s.shapes_middle())
	await click()
	await wait(0.7)
	check("a click takes it", f.hand().held == s, f.hand().held)
	clear()


func _makes_a_ball() -> void:
	clear()
	await stand()
	var s := bakery.sticks.rope(HERE, 90.0, 0.17, 90)
	await wait(0.3)
	await look(s.global_transform * s.shapes_middle())
	f.grip = true
	await wait(0.2)
	var t := 0.0
	while t < 5.0:
		f.drag += Vector2.from_angle(t * 14.0) * 0.012
		await get_tree().process_frame
		t += 1.0 / 60.0
	f.grip = false
	await wait(0.5)
	check("round and round makes a ball", s.long < s.ball() * 1.15, [s.long, s.ball()])
	clear()


func _presses_flat() -> void:
	clear()
	await stand()
	var s := small(120.0)
	var number := s.id
	await wait(0.3)
	await look(s.global_transform * s.shapes_middle())
	f.grip = true
	await wait(1.6)
	f.grip = false
	await wait(0.9)
	var d: Dough
	for it: Dough in k.of("dough"):
		if it.id != Bakery.PIN + 1 and it.id != 39006 and it.global_position.distance_to(HERE) < 0.15:
			d = it
	check("held still it is pressed flat, and a dough", k.thing(number) == null and d != null)
	if d:
		check("as much as before", absf(d.grams() - 120.0) < 0.5, d.grams())
		check("and flatter", d.tall < 0.030, d.tall)
	clear()


func _stick() -> BreadStick:
	return k.thing(bakery.sticks.jar.ids[0]) as BreadStick


func _takes_stick() -> BreadStick:
	var s := _stick()
	await look(s.global_transform * Vector3(0, 0, 0.05))
	await click()
	await wait(0.9)
	return f.hand().held as BreadStick


func _winds() -> void:
	clear()
	if k.of("trough"):
		k.remove_item(k.of("trough")[0].id)               # it hides the rope's left end
	await stand()
	var s := bakery.sticks.rope(HERE, 110.0, 0.45, 90)
	var number := s.id
	await wait(0.3)
	var b := await _takes_stick()
	check("a stick comes out of the jar", b != null and b.bare(), f.hand().held)
	if b == null:
		return
	await look(s.global_transform * Vector3(0.19, 0.01, 0))
	check("over a rope it winds", f.job == "wind", f.job)
	var here := f._job.motion() as String
	await look(s.global_transform * Vector3(-0.19, 0.01, 0))
	check("the little picture shows the way along the rope, from either end", [here, f._job.motion()] in [["side", "left"], ["left", "side"]], [here, f._job.motion()])
	await look(s.global_transform * Vector3(0.19, 0.01, 0))
	f.grip = true
	await wait(0.4)
	var most := 0.0
	var was := 0.0
	var t := 0.0
	var way := -1.0 if k.my_cook().camera.unproject_position(s.global_transform * Vector3(-0.19, 0, 0)).x < k.my_cook().camera.unproject_position(s.global_transform * Vector3(0.19, 0, 0)).x else 1.0
	while t < 1.4 and b.bare():
		f.drag += Vector2(way * 0.5 / 60.0, 0)
		await get_tree().process_frame
		t += 1.0 / 60.0
		if is_instance_valid(s):
			most = maxf(most, s.wound - was)
			was = s.wound
	f.grip = false
	await wait(1.6)
	check("the whole rope is on it", not b.bare() and k.thing(number) == null, was)
	check("bit by bit", most < 0.03, most)
	if b.bare():
		return
	check("as much dough as there was", absf(b.dough.mix.flour - 110.0 * 0.61) < 0.1, b.dough.mix)
	check("it is still in the hand", f.hand().held == b)
	await wait(2.6)
	check("and the jar has another one", _stick() != b and _stick().shelved, bakery.sticks.jar.ids)
	k.release(f.hand())
	clear()


func at_fire(far := 1.10) -> void:
	var c := k.my_cook()
	c.place = Vector2(Clearing.FIRE.x + 0.12, Clearing.FIRE.z - far)
	var to := Clearing.FIRE - Vector3(c.place.x, 0, c.place.y)
	c.yaw = atan2(-to.x, -to.z)
	f.look = Vector2.ZERO
	await wait(0.2)


## a stick with raw bread on it, in the hand
func ready_stick() -> BreadStick:
	clear()
	await stand()
	var b := await _takes_stick()
	bakery.sticks.wound(b, 110.0, 0.45)
	await at_fire()
	return b


func _bakes() -> void:
	var b := await ready_stick()
	await look(Clearing.FIRE + Vector3.UP * 0.30)
	check("over the fire one turns it", f.job == "turn", f.job)
	f.grip = true
	await wait(0.8)
	var z0 := b.global_basis.z
	var t := 0.0
	var grew := 0.0
	var was := 0.0
	while t < 40.0 and b.sum_up().x < 0.42:
		f.drag += Vector2(0.45 / 60.0, 0)
		await get_tree().process_frame
		t += 1.0 / 60.0
		var now := b.sum_up().x
		grew = maxf(grew, now - was)
		was = now
	var sum := b.sum_up()
	check("turned all the time it gets golden brown", sum.x > 0.40 and sum.y < 0.08, [sum, t])
	check("in a time one likes to sit there", t > 12.0 and t < 34.0, t)
	check("on all sides", b.brown[0] >= 0.0 and Array(b.brown).max() - Array(b.brown).min() < 0.5, [Array(b.brown).min(), Array(b.brown).max()])
	check("slowly, not at once", grew < 0.05, grew)
	check("the hand holds still while its fingers turn it", b.global_basis.z.angle_to(z0) < 0.6)
	check("it is more than it was", b.swell() > 0.05, b.swell())
	var spun := b.spin
	await drag(Vector2(-0.3, 0), 0.5)
	check("back again it turns back", b.spin < spun, [spun, b.spin])
	var hot := b.hottest
	await drag(Vector2(0, 0.6), 0.6)
	await wait(1.2)
	check("towards you it comes out of the heat", b.hottest < hot * 0.8, [hot, b.hottest])
	await drag(Vector2(0, -0.9), 0.6)
	var burnt := 0.0
	t = 0.0
	while t < 45.0 and burnt < 0.2:
		await get_tree().process_frame
		t += 1.0 / 60.0
		burnt = b.sum_up().y
	check("held still in the flames it burns", burnt >= 0.2, [burnt, t])
	check("on one side first", Array(b.brown).max() - Array(b.brown).min() > 0.25, Array(b.brown).max() - Array(b.brown).min())
	f.grip = false
	await wait(0.5)
	k.release(f.hand())
	clear()


func _stands() -> void:
	var b := await ready_stick()
	var c := k.my_cook()
	var side := Vector3(0.80, 0, 0).rotated(Vector3.UP, 0.0)
	var spot := Vector3.INF
	var me := Vector3(c.place.x, 0, c.place.y)
	for a: int in range(-80, 80, 4):                          # wherever there is room for one, not behind a leg of the tripod
		var p := Clearing.FIRE + Vector3(sin(deg_to_rad(a)), 0, -cos(deg_to_rad(a))) * 0.8
		if bakery.sticks._free(float(a)) and p.distance_to(me) < minf(0.9, spot.distance_to(me) if spot != Vector3.INF else 9.0):
			spot = p
	check("there is room by the fire", spot != Vector3.INF, side)
	await look(spot + Vector3.UP * 0.03)
	check("beside the fire it can stand", f.job == "stand", f.job)
	await click()
	await wait(2.0)
	check("it stands there", b.stands and b.holders.is_empty() and f.hand().held == null, [b.stands, b.global_position])
	check("its bread leans over the heat", Vector2(b.global_transform.translated_local(Vector3(0, 0, -0.44)).origin.x, b.global_transform.translated_local(Vector3(0, 0, -0.44)).origin.z - Clearing.FIRE.z).length() < 0.60)
	await wait(4.0)
	check("and it bakes", b.hot > 0.15 and Array(b.brown).max() > 0.01, [b.hot, Array(b.brown).max()])
	var at := b.global_position
	await look(b.global_transform * Vector3(0, 0, -0.10))
	check("an empty hand turns it", f.job == "turn", f.job)
	var spun := b.spin
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0.4, 0), 0.8)
	f.grip = false
	await wait(0.5)
	check("round it goes, and stays where it is", absf(b.spin - spun) > 1.0 and b.stands and b.global_position.distance_to(at) < 0.01, b.spin - spun)
	await look(b.global_transform * Vector3(0, 0, -0.10))
	await click()
	await wait(1.0)
	check("a click takes it", f.hand().held == b and not b.stands, f.hand().held)
	k.release(f.hand())
	clear()


func _eaten() -> void:
	var b := await ready_stick()
	var dish := Dish.of(k, b)
	check("raw it is no meal", dish.raw > 0.5, dish.raw)
	for i in 100:
		b.spin_to(i * 0.4)
		b.global_transform = Transform3D(Basis(Vector3(1, 0, 0), 0.0), Clearing.FIRE + Vector3(0, 0.5, 0.40))
		b.bake(0.3)
	bakery.sticks._bake(0.1)
	await wait(0.3)
	dish = Dish.of(k, b)
	check("done it is bread with salt in it", dish.raw < 0.05 and float(dish.taste.get("salt", 0.0)) > 0.3, [dish.raw, dish.taste, dish.word])
	var full := b.span()
	b.eaten_to(0.5)
	var line: float = b._mat.get_shader_parameter("gone")
	check("half eaten, half is left", line > lerpf(full.x, full.y, 0.35) and line < lerpf(full.x, full.y, 0.65), [full, line])
	b.eaten_to(1.0)
	check("eaten up there is no more of it", float(b._mat.get_shader_parameter("gone")) >= full.y)
	k.release(f.hand())
	clear()


## a pot with something wet in it on the table, and a dough in the hand
func ready_pot(grams := 150.0) -> Array:
	clear()
	await stand()
	var pot := thing("pot")
	pot.global_transform = Transform3D(Basis(), POT)
	pot.reset_physics_interpolation()
	var soups := k.get_node("Liquids") as Liquids
	soups.brews[pot.id] = Brew.new({broth = 2300.0}, 96.0)
	var s := small(grams)
	s.global_position = Places.on_table("end_left", 0.37, -0.29)
	await wait(0.4)
	f._start_take(s)
	await wait(1.0)
	return [pot, s]


func _pinches() -> void:
	var w := await ready_pot()
	var pot: Item = w[0]
	var s: ShapedDough = w[1]
	await look(pot.global_position + Vector3(0, 0.10, 0))
	check("dough over a pot is pinched into dumplings", f.job == "pinch off", f.job)
	await click()
	await wait(1.6)
	check("a click is one of them", k.of("dumpling").size() == 1, k.of("dumpling").size())
	f.grip = true
	await wait(1.6)
	f.grip = false
	await wait(1.4)
	var n: int = k.of("dumpling").size()
	check("held down they fall one after the other", n >= 5 and n <= 7, n)
	check("all of them into the pot", k.of("dumpling").all(func(o: Item) -> bool: return o.inside == pot and o.afloat), k.of("dumpling").map(func(o: Item) -> Array: return [o.inside, o.afloat]))
	check("the dough gets smaller by what they weigh", absf(s.grams() - (150.0 - n * Dumpling.GRAMS)) < 0.5, [n, s.grams()])
	f.grip = true
	await wait(4.5)
	f.grip = false
	await wait(1.0)
	check("until nothing is left of it", f.hand().held == null and k.thing(s.id if is_instance_valid(s) else -1) == null, f.hand().held)
	var all := 0.0
	for o: Dumpling in k.of("dumpling"):
		for q: String in o.mix:
			all += o.mix[q]
	check("no dough lost", absf(all - 150.0) < 0.6, all)
	check("no hand holds a bit that isn't there", not k.get_children().any(func(c: Node) -> bool: return c is MeshInstance3D and (c as MeshInstance3D).material_override is ShaderMaterial and ((c as MeshInstance3D).material_override as ShaderMaterial).shader == preload("res://dough/dumpling.gdshader")))


func _boils() -> void:
	var pot: Item = (await ready_pot(100.0))[0]
	await look(pot.global_position + Vector3(0, 0.10, 0))
	f.grip = true
	await wait(4.0)
	f.grip = false
	await wait(1.0)
	var soups := k.get_node("Liquids") as Liquids
	var bits := soups.bits
	var o: Dumpling = k.of("dumpling")[0]
	check("raw they are at the bottom", o.sinks() and bits.things[o.id].under, o.much)
	var t := 0.0
	var up := -1.0
	while t < 60.0 and Morsels.at(k).of(o).done < 1.0:
		soups.brews[pot.id].heat = 97.0
		await wait(0.5)
		t += 0.5
		if up < 0.0 and not o.sinks():
			up = t
	check("they come up", up > 5.0 and not o.sinks(), up)
	check("and are done soon after", t > 15.0 and t < 60.0, t)
	await wait(2.0)
	var seen := k.of("dumpling").filter(func(d: Item) -> bool: return not bits.things[d.id].under).size()
	check("where one sees them", seen >= mini(5, k.of("dumpling").size()), seen)
	var dish := Dish.of(k, pot)
	check("the soup with them is a meal", dish.raw < 0.05 and dish.kinds.has("flour") and dish.fills > 0.1, [dish.raw, dish.fills, dish.kinds, dish.taste])
	clear()
	k.tidy()
	await wait(0.6)


func _by_finger() -> void:
	clear()
	await stand()
	main.hud.touch = true
	var s := small()
	var ball := s.long
	await wait(0.3)
	await look(s.global_transform * s.shapes_middle())
	var eye := func(p: Vector3) -> Vector2: return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size)
	await _finger(eye.call(s.global_transform * s.shapes_middle()), 360, func(n: int) -> Vector2: return Vector2(0, (1.0 if n % 26 < 13 else -1.0) * 0.11 / 13.0))
	check("a finger rolls a rope", s.long > ball * 2.2, [ball, s.long])
	clear()
	var b := await _takes_stick()
	bakery.sticks.wound(b, 110.0, 0.45)
	await at_fire()
	await look(Clearing.FIRE + Vector3.UP * 0.30)
	var spun := b.spin
	await _finger(Vector2(0.5, 0.5), 90, func(_n: int) -> Vector2: return Vector2(0.25 / 90.0, 0))
	check("and turns it over the fire", absf(b.spin - spun) > 1.0, b.spin - spun)
	k.release(f.hand())
	var w := await ready_pot()
	await look((w[0] as Item).global_position + Vector3(0, 0.10, 0))
	await _finger(Vector2(0.5, 0.5), 110, func(_n: int) -> Vector2: return Vector2.ZERO)
	await wait(0.8)
	check("and pinches dumplings", k.of("dumpling").size() >= 3, k.of("dumpling").size())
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


func _late() -> void:
	clear()
	await stand()
	var b := await _takes_stick()
	bakery.sticks.wound(b, 110.0, 0.45, 0.4)
	b.spin_to(2.0)
	for i in b.brown.size():
		b.brown[i] = 0.01 * i
	var o: BreadStick = k.make("bread_stick", k.new_id(), Transform3D(Basis(), Places.on_table("end_left", -0.02, -0.08, 1.4)))
	o.unpack(b.pack())
	check("a late friend sees the same bread", not o.bare() and absf(o.grams() - b.grams()) < 0.01 and Array(o.brown).max() > 0.2 and absf(o.spin - b.spin) < 0.001, [o.grams(), b.grams(), o.spin])
	var size := b.pack().size()
	check("in a small letter", size < 1200, size)
	o.unpack(PackedByteArray([1, 2, 3]))
	check("rubbish changes nothing", not o.bare() and absf(o.grams() - b.grams()) < 0.01)
	k.vanish(o)
	k.release(f.hand())
	var s := small()
	s.long = 0.2
	s.fit()
	var s2: ShapedDough = k.make("shaped_dough", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.3)))
	s2.unpack(s.pack())
	check("and the same rope", absf(s2.long - 0.2) < 0.001 and absf(s2.grams() - s.grams()) < 0.01)
	var d: Dumpling = k.make("dumpling", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.2)))
	d.made_of(s, 0.1)
	var d2: Dumpling = k.make("dumpling", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.25)))
	d2.unpack(d.pack())
	check("and what is in a dumpling", d2.mix == d.mix, d2.mix)
	clear()


func _cost() -> void:
	clear()
	var many: Array[BreadStick] = []
	for i in 4:
		var b: BreadStick = k.make("bread_stick", k.new_id(), Transform3D(Basis(), Clearing.FIRE + Vector3(0.1 * i, 0.5, 0.2)))
		b.shelve(true)
		bakery.sticks.wound(b, 110.0, 0.45)
		many.append(b)
	await wait(0.2)
	var t := Time.get_ticks_usec()
	for i in 100:
		for b in many:
			b.bake(0.05)
	var one := (Time.get_ticks_usec() - t) / 400000.0
	t = Time.get_ticks_usec()
	for i in 100:
		bakery.sticks._process(0.0001)
	var all := (Time.get_ticks_usec() - t) / 100000.0
	print("  a bread that bakes %.3f ms, all of it %.3f ms a picture with four of them" % [one, all])
	check("four breads over the fire cost little", all < 0.6, all)
	for b in many:
		k.vanish(b)


## only numbers: how long it takes in different places
func _heats() -> void:
	for far: float in [0.05, 0.2, 0.36, 0.5, 0.62]:
		for turns: float in [2.0, 0.0]:
			var s := BreadStick.new()
			s.setup("bread_stick", 1, Transform3D(), k)
			add_child(s)
			bakery.sticks.wound(s, 110.0, 0.45)
			var sp := s.span()
			var z := (Vector3(0, 0, -1).rotated(Vector3.UP, 0.95) * cos(0.36) + Vector3.UP * sin(0.36)).normalized()
			var x := Vector3.UP.cross(z).normalized()
			var mid := Clearing.FIRE + Vector3(0, lerpf(0.52, 0.42, inverse_lerp(0.04, 0.62, far)), -far)
			s.shelve(true)
			s.global_transform = Transform3D(Basis(x, z.cross(x), z), mid - z * (sp.x + sp.y) * 0.5)
			var t := 0.0
			var told := {}
			while t < 150.0:
				t += 0.2
				s.spin_to(t * turns)
				s.bake(0.2)
				var sum := s.sum_up()
				for w: Array in [["golden", sum.x > 0.30], ["brown", sum.x > 0.5], ["done", s.done > BreadStick.RAW], ["burns", sum.y > 0.15]]:
					if w[1] and not told.has(w[0]):
						told[w[0]] = roundi(t)
			print("far %.2f turning %.0f: mean heat %.2f hottest %.2f  %s" % [far, turns, s.hot, s.hottest, told])
			s.queue_free()
