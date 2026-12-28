extends "res://tests/animals.gd"
## Whole birds, legs and slabs of meat in the oven and in the pots:   godot --headless --fixed-fps 60 res://tests/whole.tscn   (`-- _oven_bird` only that)

var o: Oven
var l: Liquids
var all: Morsels


func tests() -> Array[Callable]:
	n = k.get_node_or_null("Animals")
	o = k.get_node("Oven")
	l = k.get_node("Liquids")
	all = Morsels.at(k)
	return [_fits, _oven_bird, _oven_meat, _pot_bird, _dry_pot, _big_pot, _off_the_bone, _saved]


## it is in the right hand at once
func hold(it: Item) -> void:
	it.shelve(false)
	k.release(f.hand()) if f.hand().held else null
	f._spot = Vector3.INF
	f._start_take(it)
	await wait(1.0)


func at_oven() -> void:
	var p := o.room.to_global(Vector3(0.05, 0, 1.30))
	await stand(p.x, p.z, o.room.to_global(Vector3(0.12, 0.05, 0.10)))
	await wait(0.4)


func hen(nth := 0) -> Animal:
	return n.all.filter(func(a: Animal) -> bool: return a.kind == "hen")[nth]


func piece(kind: String) -> Limb:
	for a in n.all:
		for x in a.here():
			if x.kind == kind:
				k.get_node("Cuts").take_off(x)
				await wait(0.3)
				return x
	return null


func in_oven(it: Item) -> void:
	await at_oven()
	await hold(it)
	f.look_to(o.room.to_global(Vector3(0.14, 0.05, 0.10)))
	await wait(0.4)
	await click()
	await wait(1.4)


func bake_on(secs: float) -> void:
	for i in int(secs / 0.5):
		for it in o.lying():
			for x: Food in ((it as Animal).here() if it is Animal else [it]):
				o.roaster.bake(x, 0.5)


func _fits() -> void:
	for a in n.all:
		var s := Roaster.size(Roaster.lies(a))
		print("MARK %s oven %s pot %s cauldron %s big %s" % [a.kind, s, AnimalPots.fits(a, thing("pot")), AnimalPots.fits(a, thing("cauldron")), AnimalPots.fits(a, thing("bigpot"))])
		for x in a.here():
			print("MARK    %s oven %s" % [x.kind, Roaster.size(Roaster.lies(x))])
	check("a chicken fits in a pot", AnimalPots.fits(hen(), thing("pot")))
	check("a sheep doesn't", not AnimalPots.fits(one("sheep"), thing("pot")))


func _oven_bird() -> void:
	var a := hen()
	await in_oven(a)
	check("the chicken lies in the oven", a.shelved and a.holders.is_empty() and o.inside(a.global_position), [o.room.to_local(a.global_position), f.job, a.holders.size()])
	o.hot = 0.8
	for t in 6:
		bake_on(30.0)
		print("MARK %d s  " % (30 * (t + 1)), a.here().map(func(x: Limb) -> Array: return x.by_crust().map(func(v: float) -> float: return snappedf(v, 0.01))))
		if t == 3:
			for x in a.here():
				var b := x.by_crust()
				check("%s after two minutes: done, golden, not burnt" % x.kind, b[0] > 0.85 and b[0] < 1.35 and b[1] > 0.18 and b[2] < 0.05, b)
	check("the kitchen says oven", all.of(a.limbs[0]).how == "oven" and all.of(a.limbs[0]).done > 0.9)
	await at_oven()
	f.look_to(a.global_transform * a.shapes_middle())
	await wait(0.3)
	await click()
	await wait(1.6)
	check("a hand takes it out again", f.hand().held == a and not o.inside(a.global_position), [f.hand().held, f.job, o.room.to_local(a.global_position)])


func _oven_meat() -> void:
	for kind: String in ["lamb_leg", "lamb_ribs", "goat_shoulder", "meat", "lamb"]:
		var x: Food = await piece(kind) if Foods.ALL[kind].has("net") else k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0, 1.5, -0.6)))
		await in_oven(x)
		check("%s lies in the oven" % kind, x.shelved and o.inside(x.global_position), [o.room.to_local(x.global_position), Roaster.size(Roaster.lies(x))])
		o.hot = 0.8
		for t in 7:
			bake_on(30.0)
			print("MARK %d s  " % (30 * (t + 1)), (x as Limb).by_crust() if x is Limb else [all.of(x).done, all.of(x).brown])
		var low := INF
		for p in x._pts:
			low = minf(low, o.room.to_local(x.global_transform * p).y)
		check("and on its floor", absf(low) < 0.006, low)
		await hold(x)
		k.release(f.hand())
		k.vanish(x)
		await wait(0.1)


func into_pot(a: Item, v: Item) -> void:
	var to := v.global_position
	var off := Vector2(to.x, to.z) - Vector2(-0.2, 0.75)
	await stand(to.x, -1.10 if absf(to.z) < 0.9 else to.z + 0.95, to)
	await hold(a)
	f.look_to(to + Vector3.UP * 0.10)
	await wait(0.4)
	print("MARK job ", f.job, " over ", f.over)
	await click()
	await wait(1.6)


func boil(v: Item, secs: float) -> void:
	for i in int(secs / 0.5):
		l.brews[v.id].heat = 99.0
		all.now += 0.5
		all._in_pots(0.5)
		l.stew.step(0.5)


func _pot_bird() -> void:
	var a := hen()
	var v := thing("pot")
	l.brews[v.id] = Brew.new({water = 5000.0}, 90.0)
	await wait(0.4)
	var was := (l.tops[v.id] as Surface).high
	print("MARK in the pot ", l.brews[v.id].parts)
	await into_pot(a, v)
	check("the chicken swims in the pot", a.afloat and a.inside == v and l._swims.get(a.id) == v.id, [a.afloat, a.inside, a.holders.size(), a.global_position, v.global_position])
	await wait(1.5)
	check("the soup has risen", (l.tops[v.id] as Surface).high > was + 0.008, (l.tops[v.id] as Surface).high - was)
	check("and stays in the pot", l.brews[v.id].amount() > 4900.0, l.brews[v.id].amount())
	for t in 5:
		boil(v, 40.0)
		print("MARK %d s " % (40 * (t + 1)), a.here().map(func(x: Limb) -> float: return snappedf(all.of(x).done, 0.01)), " ", l.brews[v.id].parts, l.brews[v.id].colour())
		if t == 3:
			check("done all through", a.here().all(func(x: Limb) -> bool: return all.of(x).done >= 1.0))
			check("and it looks it", a.here().all(func(x: Limb) -> bool: return x._paint.get_shader_parameter("cooked") > 0.95), a.limbs[0]._paint.get_shader_parameter("cooked"))
			check("the water is broth", l.brews[v.id].parts.get("broth", 0.0) > 2000.0 and l.brews[v.id].parts.get("chicken", 0.0) > 300.0)
	await stand(v.global_position.x, -1.10, v.global_position)
	f.look_to(Vector3(v.global_position.x, (l.tops[v.id] as Surface).high + 0.01, v.global_position.z))
	await wait(0.3)
	await click()
	await wait(1.2)
	check("a hand lifts it out", f.hand().held == a and not a.afloat, [f.hand().held, f.job])
	check("it still looks done", a.limbs[0]._paint.get_shader_parameter("cooked") > 0.95)


func _dry_pot() -> void:
	var a := hen()
	var v := thing("pot")
	l.brews[v.id] = Brew.new()
	await wait(0.3)
	await into_pot(a, v)
	check("it lies on the bottom", a.shelved and AnimalPots.under(a) == v, [a.shelved, v.to_local(a.global_position)])
	l.fill(v, {water = 4000.0}, 60.0)
	await wait(1.2)
	check("water comes: it swims", a.afloat and a.inside == v)


func _big_pot() -> void:
	var v := thing("bigpot")
	if v == null:
		print("MARK no big pot ", k.items.map(func(i: Item) -> String: return i.kind))
		return
	l.fill(v, {water = 15000.0}, 90.0)
	var a := one("goat")
	a.shelve(false)
	a.global_transform = AnimalPots.over(a, v, Basis(), k.rim_of(v))
	n.put_down(a)
	await wait(2.0)
	check("a whole goat swims in the big pot", a.afloat and a.inside == v, [v.to_local(a.global_position), (l.tops[v.id] as Surface).high - v.global_position.y])
	boil(v, 190.0)
	check("and is done", a.here().all(func(x: Limb) -> bool: return all.of(x).done >= 1.0), a.here().map(func(x: Limb) -> float: return snappedf(all.of(x).done, 0.01)))
	print("MARK ", l.brews[v.id].parts)


func _off_the_bone() -> void:
	var a := hen()
	var v := thing("cauldron")
	l.fill(v, {water = 5000.0}, 90.0)
	await wait(0.2)
	a.shelve(false)
	a.global_transform = AnimalPots.over(a, v, Basis(), k.rim_of(v))
	n.put_down(a)
	await wait(1.5)
	check("it swims in the hanging pot", a.afloat, v.to_local(a.global_position))
	for x in a.here():
		all.tell(x, {done = 1.8, gave = 0.7, how = "pot"})
	var x := a.limbs[1]
	for i in 60:
		if not l.flows.has(v.id) or a.left_on() < 5:
			break
		l.flows[v.id].wild = 0.6
		l.brews[v.id].heat = 95.0
		l.stew._fall_apart(v, l.brews[v.id], all, 1.0)
	await wait(1.0)
	check("overdone and stirred it comes apart", a.left_on() < 5, a.left_on() if is_instance_valid(a) else 0)
	var off := k.items.filter(func(i: Item) -> bool: return i is Limb and i.on_body == null and i.afloat and i.inside == v)
	check("and the pieces stay in the soup", off.size() >= 1, off)


func _saved() -> void:
	var a := hen()
	var v := thing("pot")
	l.fill(v, {water = 4000.0}, 90.0)
	await wait(0.2)
	a.shelve(false)
	a.global_transform = AnimalPots.over(a, v, Basis(), k.rim_of(v))
	n.put_down(a)
	await wait(1.0)
	boil(v, 60.0)
	var b := hen(1)
	b.shelve(false)
	o.lay(b, o.roaster.place_for(b, o.room.to_global(Vector3(0.12, 0, 0.1))))
	await wait(0.4)
	bake_on(60.0)
	var ids := [a.id, b.id]
	var w := k.whole()
	k.become(w)
	await wait(1.0)
	a = k.thing(ids[0]) as Animal
	b = k.thing(ids[1]) as Animal
	check("it still swims", a != null and a.afloat and a.left_on() == 5 and a.inside == thing("pot"))
	check("and looks half done", a.limbs[0]._paint.get_shader_parameter("cooked") > 0.2, a.limbs[0]._paint.get_shader_parameter("cooked"))
	check("the other one still bakes", b != null and b.shelved and b in o.lying() and b.limbs[0].crust.touched)
