extends "res://tests/burger.gd"
## A whole burger at the station beside the iron, by somebody who only ever clicks and reads the word under the dot, on the kitchen as it is.
##   godot --headless --fixed-fps 60 res://tests/burger_flow.tscn [-- _ball _takes _whole _full_hand _under _journey]

var _met_burger := false


func _enter_tree() -> void:
	pass


func tests() -> Array[Callable]:
	return [_ball, _takes, _whole, _gets_dark, _full_hand, _under, _refills, _plated, _onto_plate, _by_finger]


func _fresh() -> void:
	await super._fresh()
	await here()


## before the iron and what stands beside it
func here() -> void:
	var l := Places.line("stoves")
	var p: Vector2 = l[0] + Vector2(0.72, -0.72).rotated(-l[1])
	await stand(p.x, p.y)


## a free place before the bowl, `side` metres to the left of the iron
func room(side := 0.88, off := -0.20) -> Vector3:
	return Places.on_table("stoves", side, off, Kitchen.TOP)


func bowl() -> Basin:
	return k.thing(Burgers.FIRST + Burgers.MINCE) as Basin


func said() -> String:
	return main.hud._word


func crate(kind: String) -> Pantry.Crate:
	for c in (k.get_node("Pantry") as Pantry).crates:
		if c.kind == kind:
			return c
	return null


## the thing that one takes out of a crate
func first_of(kind: String) -> Item:
	for id in crate(kind).ids:
		if k.thing(id):
			return k.thing(id)
	return null


func at(what: Callable, secs := 0.8) -> void:
	await look(what)
	await click()
	await wait(secs)


func _ball() -> void:
	var had := bowl().mix.grams()
	await look(func() -> Vector3: return bowl().global_position + Vector3.UP * 0.04)
	check("the bowl says what a click does", said() == "Take a handful", said())
	await click()
	await wait(0.9)
	check("a click: a ball of meat", hold() is Patty and absf((hold() as Patty).grams() - Burgers.BALL) < 2.0, hold())
	if not hold() is Patty:
		return
	check("so much less in the bowl", absf(had - bowl().mix.grams() - (hold() as Patty).grams()) < 1.0, [had, bowl().mix.grams()])
	check("its name is what it is", Names.of(hold()) == "Ball of meat", Names.of(hold()))
	k.vanish(hold())
	await wait(0.5)
	await look(func() -> Vector3: return bowl().global_position + Vector3.UP * 0.04)
	f.grip = true
	await wait(2.2)
	f.grip = false
	await wait(0.6)
	check("holding on: a bigger one", hold() is Patty and (hold() as Patty).grams() > 180.0, (hold() as Patty).grams() if hold() is Patty else -1.0)
	if hold():
		k.vanish(hold())


func _takes() -> void:
	await wait(0.5)
	var bun := first_of("bun_bottom")
	check("buns stand beside the iron", bun != null)
	await look(func() -> Vector3: return bun.global_position + Vector3.UP * 0.045)
	check("a bun says what it is", said() == "Bun", said())
	await click()
	await wait(0.8)
	check("a click takes a whole bun", hold() and hold().kind == "bun_bottom" and b.towers.all.has(hold().id), hold())
	bun = hold()
	await at(func() -> Vector3: return crate("bun_bottom").global_position + Vector3.UP * 0.05, 1.2)
	check("and another one puts it back", hold() == null, [hold(), f.job])
	await wait(1.0)
	var c := first_of("cheese_slices")
	check("cut cheese lies there", c != null)
	if c == null:
		return
	await look(func() -> Vector3: return c.global_position + Vector3.UP * 0.003)
	check("it says cheese", said().contains("heese"), said())
	await click()
	await wait(0.8)
	check("a click takes one slice", hold() is Food and hold().kind == "cheese_block" and hold().mass < 0.1, [hold(), hold().mass if hold() else 0.0])
	var one := hold()
	await wait(0.6)
	check("and the next lies there already", first_of("cheese_slices") != null and first_of("cheese_slices") != one)
	await at(func() -> Vector3: return crate("cheese_slices").global_transform * Vector3(0, 0.016, -0.054), 1.4)      # on the wood of its board, as with every crate
	for i in 20:                                             # the pantry looks at one crate after the other
		if is_instance_valid(one) and not one.shelved:
			await wait(0.1)
	check("and it goes back", hold() == null and (not is_instance_valid(one) or one.is_queued_for_deletion() or one.shelved), [hold(), f.job])


## from the bowl to a closed burger in the hand: every step a click
func _whole() -> void:
	hot()
	var t0 := Time.get_ticks_msec()
	var clicks := 0
	# a bun first, onto the free place
	await at(func() -> Vector3: return first_of("bun_bottom").global_position + Vector3.UP * 0.045)
	var bun := hold()
	await at(func() -> Vector3: return room(), 1.0)
	check("the bun lies on the free place", hold() == null and bun and bun.global_position.distance_to(room()) < 0.10, [hold(), f.job])
	# the ball
	await at(func() -> Vector3: return bowl().global_position + Vector3.UP * 0.04, 0.9)
	var p := hold() as Patty
	await look(func() -> Vector3: return b.plate.global_position + Vector3.UP * 0.01)
	check("with the ball over the iron", said() == "Lay on the iron", [said(), f.job])
	await click()
	await wait(1.2)
	check("it lies on the iron", hold() == null and p != null and b.lies(p).size() == 2, [hold(), p])
	if p == null:
		return
	# the press
	var iron := k.thing(Burgers.FIRST + Burgers.SMASHER)
	await at(func() -> Vector3: return iron.global_position + Vector3.UP * 0.056)
	check("the press in the hand", hold() == iron, hold())
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.01)
	check("over the ball it says so", said() == "Press flat", said())
	f.grip = true
	await wait(1.3)
	f.grip = false
	await wait(0.2)                                          # not longer: it browns meanwhile, and the word below is asked before it does
	check("and it is flat", p.flat() and p.high < 0.0125, p.high)
	await at(func() -> Vector3: return iron.home.origin + Vector3.UP * 0.01 if iron.home else room(0.3), 1.0)
	check("the press is put away", hold() == null, [hold(), f.job])
	# turned when the word says brown
	var tool := kind_of("pan_turner")
	await at(func() -> Vector3: return tool.global_transform * tool.shapes_middle())
	check("the turner in the hand", hold() == tool, hold())
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.004)
	await wait(0.2)
	check("before that it only says how it is", said() in ["Patty, raw below", "Patty, pale below"], said())
	var s := 0.0
	while not said().ends_with("brown below") and s < 20.0:
		await wait(0.25)
		s += 0.25
	check("it says when to turn it", said() == "Flip, brown below", [said(), s])
	await click()
	await wait(0.8)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.004)
	s = 0.0
	while f.job != "take off" and s < 25.0:
		await wait(0.25)
		s += 0.25
	check("and when it is done", said() == "Take off, done", [said(), s])
	# cheese with the other hand
	await at(func() -> Vector3: return first_of("cheese_slices").global_position + Vector3.UP * 0.003, 0.9)
	var c: Item
	for h in k.my_cook().hands:
		if h.held and h.held.kind == "cheese_block":
			c = h.held
	check("the other hand takes the cheese", c != null, [f.hand().held, f.other().held])
	if c:
		await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.006)
		check("over the patty it says so", said() == "Lay on patty", [said(), f.job, f.hand().held])
		await click()
		await wait(0.9)
		check("the cheese lies on it", b.towers.base_of(c) == p, [b.towers.base_of(c), c.holders])
		await wait(3.0)
	# off the iron, into the bun
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.010)
	if f.hand().held == null:
		f.swap = true
		await wait(0.3)
	check("off with it", f.job in ["take off", "take"], [f.job, f.hand().held, said()])
	await click()
	await wait(1.0)
	var lid := k.thing(b.towers.all[bun.id].layers[-1].id)
	await look(func() -> Vector3: return lid.global_position + Vector3.UP * 0.02)
	check("over the bun it goes inside", said() == "Lay in bun", [said(), f.job])
	await click()
	await wait(1.4)
	var t: Tower = b.towers.all.get(bun.id)
	check("patty and cheese are in it, the lid on top", t and t.find(p.id) >= 0 and t.layers[-1].id == lid.id and (c == null or t.find(c.id) >= 0), t.layers.map(func(l: Tower.Layer) -> String: return k.thing(l.id).kind) if t else null)
	check("and it is shut", t and t.layers[-1].open == 0.0 and t.layers[-1].fall <= 0.0, t.layers[-1].open if t else -1.0)
	# onions and what else: with the lid on
	# taken as one
	if f.hand().held:
		await at(func() -> Vector3: return tool.home.origin + Vector3.UP * 0.01 if tool.home else room(0.2), 1.0)
	await look(func() -> Vector3: return lid.global_position + Vector3.UP * 0.02)
	check("and it is a burger", said() == "Burger", said())
	await click()
	await wait(0.9)
	check("a click takes all of it", hold() == bun, hold())
	check("and it counts as one", Dish.of(k, bun).what == "burger", Dish.of(k, bun).what)
	print("took %.0f s" % ((Time.get_ticks_msec() - t0) * 0.001))


## Somebody forgets it: a quarter of a minute it is just right, then the word warns, and then it is burnt
func _gets_dark() -> void:
	hot()
	var p := patty(b.plate.global_position + Vector3(0, 0.05, 0), 110.0, 0.0095, 0.0)
	var at := {}
	var s := 0.0
	while s < 50.0 and p.word() != "burnt":
		await wait(0.25)
		s += 0.25
		if not at.has(p.word()):
			at[p.word()] = s
	check("time enough to fetch the turner", at.get("getting dark", 0.0) - at.get("brown below", 99.0) > 13.0, at)
	check("and time enough to hurry", at.get("burnt", 0.0) - at.get("getting dark", 99.0) > 6.0, at)


## with the left hand full, what comes in pushes the lid up by itself
func _full_hand() -> void:
	var bun := whole("bun_bottom", room() + Vector3.UP * 0.012)
	b.towers.put(bun, b.towers.arrange(bun, [whole("bun_top", room() + Vector3.UP * 0.1)] as Array[Item], Vector2.ZERO))
	await wait(0.6)
	var p := patty(room(0.86, 0.0) + Vector3.UP * 0.4, 110.0, 0.0095, 1.0)
	await take(p)
	var o := slice("onion")
	k.grab(f.other(), o, Grips.best(o.grip_card() if o.has_method("grip_card") else o.card, -1.0, Vector3(0.07, 0.09, 0), Vector3(0, 0, 1)))
	await wait(0.4)
	var lid := b.towers.all[bun.id].layers[-1].id as int
	await at(func() -> Vector3: return k.thing(lid).global_position + Vector3.UP * 0.02, 1.4)
	var t: Tower = b.towers.all.get(bun.id)
	check("the patty is in, the onion is still in the other hand", t and t.find(p.id) >= 0 and t.layers[-1].id == lid and not o.holders.is_empty(), [t.layers.size() if t else -1, o.holders])


## in any order, as high as one likes, and the lid stays on top until a second bun comes
func _under() -> void:
	var bun := whole("bun_bottom", room() + Vector3.UP * 0.012)
	b.towers.put(bun, b.towers.arrange(bun, [whole("bun_top", room() + Vector3.UP * 0.1)] as Array[Item], Vector2.ZERO))
	await wait(0.6)
	var lid := b.towers.all[bun.id].layers[-1].id as int
	var n := 1
	for what: String in ["patty", "cheese_block", "onion", "patty", "onion", "patty"]:
		var o: Item = patty(room(0.86, 0.0) + Vector3.UP * 0.4, 110.0, 0.0095, 1.0) if what == "patty" else slice(what)
		await take(o)
		await look(func() -> Vector3: return k.thing(lid).global_position + Vector3.UP * 0.02)
		f.grip = true
		for i in 4:
			await get_tree().process_frame
		f.grip = false
		var open := 0.0
		var sunk := 0.0
		for i in 80:
			await get_tree().process_frame
			var t: Tower = b.towers.all[bun.id]
			open = maxf(open, t.layers[-1].open)
		n += 1
		var t: Tower = b.towers.all[bun.id]
		check("%s goes in, the lid opens and shuts" % what, t.layers.size() == n and t.layers[-1].id == lid and open > 0.9 and t.layers[-1].open == 0.0, [t.layers.size(), snappedf(open, 0.01), f.job])
	var t: Tower = b.towers.all[bun.id]
	var top_ := whole("bun_top", room(0.86, 0.0) + Vector3.UP * 0.4)
	await take(top_)
	await at(func() -> Vector3: return k.thing(lid).global_position + Vector3.UP * 0.02, 1.2)
	check("another bun goes on top", t.layers[-1].id == top_.id and t.layers[-2].id == lid, t.layers.map(func(l: Tower.Layer) -> String: return k.thing(l.id).kind))


func _refills() -> void:
	bowl().fill_with(Burgers.mince(200.0))
	await wait(2.4)
	check("it is filled again", bowl().mix.grams() > Burgers.FULL - 5.0, bowl().mix.grams())


func _plate() -> Item:
	return Plates.at(k).own()[-1]


func _closed() -> Item:
	var bun := whole("bun_bottom", room() + Vector3.UP * 0.012)
	var t := b.towers
	await wait(0.4)
	for o: Item in [patty(room() + Vector3.UP * 0.4, 110.0, 0.0095, 1.0), slice("cheese_block"), slice("onion"), whole("bun_top", room() + Vector3.UP * 0.2)]:
		t.put(bun, t.arrange(bun, [o] as Array[Item], Vector2.ZERO))
		await wait(0.1)
	await wait(0.5)
	return bun


## onto a plate: with the burger in the hand, and with the plate in the other one
func _plated() -> void:
	var bun := await _closed()
	var v := _plate()
	v.global_transform = Transform3D(Basis(), room(0.98, -0.20) + Vector3.UP * 0.01)
	bun.global_position = room(0.80, -0.24) + Vector3.UP * 0.01
	await wait(0.6)
	await at(func() -> Vector3: return b.towers.top(bun).origin + Vector3.UP * 0.05, 0.9)
	check("the burger in the hand", hold() == bun, hold())
	await look(func() -> Vector3: return v.global_position + Vector3.UP * 0.012)
	check("over a plate", f.job == "drop", [f.job, said()])
	await click()
	await wait(1.5)
	var t: Tower = b.towers.all.get(bun.id)
	check("it stands on the plate, whole", hold() == null and bun in k.riders(v) and t and t.layers.size() == 4, [hold(), k.riders(v), t.layers.size() if t else -1])
	check("upright, in its middle", bun.global_basis.y.y > 0.97 and Vector2(bun.global_position.x - v.global_position.x, bun.global_position.z - v.global_position.z).length() < 0.04, [bun.global_basis.y.y, bun.global_position - v.global_position])
	check("whoever gets the plate gets a burger", Dish.of(k, v).what == "burger", Dish.of(k, v).what)
	# the plate carried
	await at(func() -> Vector3: return v.global_transform * Vector3(0, 0.026, -0.135), 1.0)
	check("one takes the plate with it", hold() == v and bun in v.cargo, [hold(), v.cargo])
	if hold() == v:
		await at(func() -> Vector3: return room(0.95, -0.20), 1.3)
		check("and sets it down, nothing has fallen", hold() == null and b.towers.all.has(bun.id) and b.towers.all[bun.id].layers.size() == 4 and bun in k.riders(v), [hold(), k.riders(v)])
	await _fresh()
	bun = await _closed()
	bun.global_position = room(0.80, -0.24) + Vector3.UP * 0.01
	await wait(0.5)
	await take(v)
	await look(func() -> Vector3: return b.towers.top(bun).origin + Vector3.UP * 0.05)
	check("a plate in one hand, the look on a burger", f.job == "plate" and said() == "Put burger on the plate", [f.job, said()])
	await click()
	await wait(1.8)
	t = b.towers.all.get(bun.id)
	check("it comes onto the plate, whole", bun in v.cargo and t and t.layers.size() == 4, [v.cargo, bun.holders, t.layers.size() if t else -1])
	check("and it counts", Dish.of(k, v).what == "burger", Dish.of(k, v).what)
	# somebody eats it from there
	await at(func() -> Vector3: return room(0.95, -0.20), 1.3)
	for share: float in [0.3, 0.6]:
		Ware.less(v, share)
	var bread := bun.skin.mesh.get_aabb().get_volume()
	check("one eats it off the plate bite by bite", bread < 0.8 * (bun.get_meta("whole") as Mesh).get_aabb().get_volume() and t.layers.size() == 4, [bread, (bun.get_meta("whole") as Mesh).get_aabb().get_volume() if bun.has_meta("whole") else -1.0])
	Ware.less(v, 1.0)
	await wait(0.3)
	check("and then it is gone", not bun.skin.visible and (not b.towers.all.has(bun.id) or t.layers.is_empty()), [bun.skin.visible, t.layers.size()])


func _spot_of(p: Vector3) -> Vector2:
	return k.my_cook().camera.unproject_position(p) / Vector2(main.view.view.size) * main.view.size


func _tap(p: Vector3, secs := 0.07, after := 1.2) -> void:
	var q := _spot_of(p)
	_finger(q, true)
	await wait(secs)
	_finger(q, false)
	await wait(after)


## the same on a phone: taps, and a finger that rests on the ball
func _by_finger() -> void:
	hot()
	main.hud.touch = true
	main.hud.cooking(true)
	await look(func() -> Vector3: return room(0.74, 0.0))
	await _tap(first_of("bun_bottom").global_position + Vector3.UP * 0.045)
	var bun := hold()
	check("a tap takes a bun", bun and bun.kind == "bun_bottom", hold())
	await _tap(room())
	check("a tap lays it down", hold() == null and bun and bun.global_position.distance_to(room()) < 0.12, [hold(), bun.global_position - room() if bun else null])
	await _tap(bowl().global_position + Vector3.UP * 0.04)
	var p := hold() as Patty
	check("a tap takes a ball of meat", p != null, hold())
	if p == null or bun == null:
		return
	await _tap(b.plate.global_position + Vector3.UP * 0.01)
	check("a tap lays it on the iron", hold() == null and b.lies(p).size() == 2, hold())
	var iron := k.thing(Burgers.FIRST + Burgers.SMASHER)
	await _tap(iron.global_position + Vector3.UP * 0.056)
	check("a tap takes the press", hold() == iron, hold())
	await _tap(p.global_position + Vector3.UP * 0.012, 1.5)
	check("a finger that rests there presses it flat", p.flat() and p.high < 0.013, p.high)
	await _tap(iron.home.origin + Vector3.UP * 0.01)
	check("a tap puts the press away", hold() == null, hold())
	var tool := kind_of("pan_turner")
	await _tap(tool.global_transform * tool.shapes_middle())
	check("a tap takes the turner", hold() == tool, hold())
	var s: Skillet.Sear = b.frying().sears[p.id]
	s.done = 0.5
	var up := p.global_basis.y.y > 0.0
	await _tap(p.global_position + Vector3.UP * 0.005)
	check("a tap turns it over", up != (p.global_basis.y.y > 0.0), hold())
	b.frying().sears[p.id].done = 1.0
	_brown(p)
	await wait(0.2)
	await _tap(p.global_position + Vector3.UP * 0.005)
	check("done, a tap takes it off", p in tool.cargo, [tool.cargo, hold()])
	await _tap(b.towers.top(bun).origin + Vector3.UP * 0.05, 0.07, 1.6)
	var t: Tower = b.towers.all.get(bun.id)
	check("a tap lays it in the bun", t and t.find(p.id) >= 0 and t.layers[-1].id != p.id, t.layers.map(func(l: Tower.Layer) -> String: return k.thing(l.id).kind) if t else null)
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


## from the iron straight onto a plate in the other hand: with the turner, and with the bare hand
func _onto_plate() -> void:
	hot()
	var v := _plate()
	for how: String in ["turner", "hand"]:
		var p := patty(b.plate.global_position + Vector3(-0.02, 0.03, 0.0), 110.0, 0.0095, 1.0)
		await wait(0.6)
		b.frying().sears[p.id].done = 1.0
		_brown(p)
		var c := slice("cheese_block")
		b.towers.put(p, b.towers.arrange(p, [c] as Array[Item], Vector2.ZERO))
		await wait(0.5)
		var tool := kind_of("pan_turner")
		await take(v if how == "hand" else tool)
		if how == "turner":
			k.grab(f.other(), v, v.easy_grip(f.other().side, Vector3.ZERO, Vector3.BACK))
			await wait(0.3)
		await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.006)
		var job := f.job
		await click()
		await wait(1.3)
		if how == "turner":
			await look(func() -> Vector3: return room(0.80, -0.2))
			print("  ", f.job, " ", said())
			await click()
			await wait(1.5)
		check("with the %s: patty and cheese lie on the plate" % how, p in v.cargo and b.towers.base_of(c) == p, [job, v.cargo, tool.cargo, hold(), b.towers.base_of(c)])
		for h in k.my_cook().hands:
			if h.held:
				k.release(h)
		k.vanish(p)
		k.vanish(c)
		k.tidy()
		await wait(0.5)
