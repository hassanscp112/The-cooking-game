extends "res://tests/pan_eaten.gd"
## Travelers eat what comes off a roasted animal and out of the fire: a whole leg from the hand, ribs, a steak on a plate with something beside it. What is raw they
## leave alone, and what is far too heavy, too.    godot --headless --fixed-fps 60 res://grill/tests/eaten.tscn


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	g = k.get_node("Guests")
	g.coming = false
	await wait(0.5)
	var only := OS.get_cmdline_user_args()
	for c: Callable in [_bites, _raw, _leg, _plate]:
		if only and c.get_method() not in only:
			continue
		await c.call()
		for t: Traveler in g.who.values():
			t.queue_free()
		g.who.clear()
		for it in k.items.duplicate():
			if it is Food:
				k.vanish(it)
		await wait(0.5)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## a piece of this, done and brown
func meat(kind: String, done := 1.0, brown := 0.45) -> Food:
	var o := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0))) as Food
	o.set_boss(k.me())
	if done > 0.0:
		if o is Limb:
			var l := o as Limb
			l.crust.brown.fill(brown)
			l.crust.deep.fill(0.08 * done)
			l.crust.touched = true
			l.crust.show()
			l.judged()
		Morsels.at(k).tell(o, {done = done, brown = brown, how = "spit", heat = 80.0})
		var sides := PackedFloat32Array()
		sides.resize(6)
		sides.fill(brown)
		o.set_cooked(done)
		o.set_brown(sides)
	Morsels.at(k).season(o, {salt = o.mass * 10.0})
	return o


func serve(o: Item) -> void:
	var low := 0.0
	if o is Food:
		for p in (o as Food)._pts:
			low = minf(low, p.y)
	put(o, Vector3(0.3, Kitchen.TOP + 0.006 - low, 0.24))


func left_of(o: Food) -> float:
	return Lump.from_mesh(o.skin.mesh).volume


## a bite takes a real piece away, every one a little more, and it is quick
func _bites() -> void:
	for kind: String in ["lamb_leg", "lamb_ribs", "lamb_shoulder", "chicken_leg", "tomahawk", "short_ribs", "beef", "venison", "sausage", "lamb_rack", "turkey_leg"]:
		if not Foods.ALL.has(kind):
			continue
		var o := meat(kind)
		check("%s can be eaten" % kind, Ware.can(o) and Ware.of(o).how == "bite", o.mass)
		var whole := Lump.from_mesh(o.skin.mesh).volume
		var was := whole
		var ms := 0.0
		var ok := true
		for share: float in [0.18, 0.36, 0.54, 0.72, 0.86]:
			var t0 := Time.get_ticks_usec()
			Ware.bite_off(o, share)
			ms += (Time.get_ticks_usec() - t0) / 5000.0
			var now := left_of(o)
			ok = ok and now < was * 0.97
			was = now
		check("%s gets smaller with every bite" % kind, ok and was < whole * 0.25, "%.2f" % (was / whole))
		check("and that is quick", ms < 40.0, "%.1f ms" % ms)
		Ware.bite_off(o, 0.0)
		check("given back it is whole", o.skin.visible and absf(left_of(o) - whole) < whole * 0.01)
		k.vanish(o)
	await wait(0.1)


func _raw() -> void:
	for a: Array in [["lamb_leg", 0.0, false], ["lamb_leg", 0.4, true], ["lamb_leg", 1.0, true], ["veal_leg", 1.0, false], ["lamb_saddle", 1.0, false]]:
		var o := meat(a[0], a[1], 0.4 * float(a[1] > 0.0))
		serve(o)
		await wait(1.0)
		check("%s, so done: %.1f. Somebody takes it: %s" % a, g._good(o) == a[2], [o.mass, g._good(o)])
		k.vanish(o)
		await wait(0.1)


func _leg() -> void:
	var o := meat("lamb_leg")
	var dish := Dish.of(k, o)
	check("it is a dish", dish.get("bad", "x") == "" and dish.right > 0.9, dish)
	serve(o)
	var id := o.id
	var t := guest()
	check("a traveler comes for the leg", await until(func() -> bool: return t._holding, 40.0), t.state)
	var least := [9.0]
	await until(func() -> bool:
		if is_instance_valid(o):
			least[0] = minf(least[0], o.skin.mesh.get_aabb().size.length())
		return k.thing(id) == null, 90.0)
	check("and eats it bite by bite", least[0] < 0.30 and k.thing(id) == null, [least[0], t.state if is_instance_valid(t) else "gone"])


func _plate() -> void:
	if k.items.all(func(o: Item) -> bool: return o.kind != "flat_plate"):
		k.make("flat_plate", k.new_id(), Transform3D())
	var b: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "flat_plate")[0]
	put(b, Vector3(0.3, Kitchen.TOP + 0.004, 0.24))
	var o := meat("venison")
	put(o, Vector3(0.3, Kitchen.TOP + 0.06, 0.24))
	var side := []
	for n in 2:
		var x := meat("mushroom", 1.0, 0.2)
		put(x, Vector3(0.24 + 0.12 * n, Kitchen.TOP + 0.09, 0.27))
		side.append(x.id)
	await wait(1.0)
	var id := o.id
	check("all of it is one plate", Dish.of(k, b).get("kinds", {}).size() == 2, Dish.of(k, b).get("kinds"))
	var t := guest()
	check("a traveler comes for the plate", await until(func() -> bool: return t._holding, 40.0), t.state)
	var least := [9.0]
	await until(func() -> bool:
		if is_instance_valid(o):
			least[0] = minf(least[0], o.skin.mesh.get_aabb().size.length())
		return k.thing(id) == null, 120.0)
	check("the steak got smaller on it", least[0] < 0.16, least[0])
	check("all of it is gone", k.thing(id) == null and side.all(func(i: int) -> bool: return k.thing(i) == null), t.state if is_instance_valid(t) else "gone")
