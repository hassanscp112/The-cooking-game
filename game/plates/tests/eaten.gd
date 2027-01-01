extends "res://grill/tests/eaten.gd"
## A plate goes round: filled, eaten empty by a traveler, brought back, and filled again.   godot --headless --fixed-fps 60 res://plates/tests/eaten.tscn


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	g = k.get_node("Guests")
	g.coming = false
	await wait(0.5)
	var only := OS.get_cmdline_user_args()
	for c: Callable in [_twice, _bread]:
		if only and c.get_method() not in only:
			continue
		await c.call()
		for t: Traveler in g.who.values():
			t.queue_free()
		g.who.clear()
		await wait(0.3)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func laid(p: Item, o: Item, x := 0.0) -> void:
	o.set_boss(k.me())
	o.global_transform = p.global_transform * Plates.place_on(p, o, Basis.from_euler(o.card.get("lay", Vector3.ZERO) * PI / 180.0), p.global_position + Vector3(x, 0, 0))
	o.settle()


func _twice() -> void:
	var p := k.thing(Plates.FIRST + Plates.MANY - 1)
	put(p, Vector3(0.3, Kitchen.TOP + 0.004, 0.24))
	await wait(0.3)
	check("an empty plate is nothing to eat", not g._good(p))
	for round_ in 2:
		var all := [meat("lamb_rack" if round_ == 0 else "tomahawk"), meat("potato", 1.0, 0.3)]
		laid(p, all[0], -0.03)
		laid(p, all[1], 0.07)
		await wait(0.7)
		var d := Dish.of(k, p)
		check("round %d: it is a dish with both" % (round_ + 1), (g._good(p) or g._taken(p)) and k.riders(p).size() == 2, [g._good(p), g._taken(p), d.get("what")])
		var ids := all.map(func(o: Item) -> int: return o.id)
		var t := guest() if not g._taken(p) else null             # who ate from it the first time may stay and want that one, too
		var has := func() -> bool: return g.who.values().any(func(o: Traveler) -> bool: return o._holding and o.bowl == p)
		check("a traveler takes the plate", await until(has, 45.0), g.who.values().map(func(o: Traveler) -> Array: return [o.state, o.bowl]))
		check("it eats all of it", await until(func() -> bool: return ids.all(func(i: int) -> bool: return k.thing(i) == null or k.thing(i) is Food and (k.thing(i) as Food).skin.visible == false), 90.0), [p.cargo, Ware.eaten(p)])
		check("and brings the plate back", await until(func() -> bool: return p.boss != Guests.NOBODY and p.inside == null and p.global_position.y > 0.9 and p.sleeping, 60.0), [p.global_position, p.boss])
		check("nothing is left on it", p.cargo.is_empty() and k.riders(p).is_empty(), [k.riders(p), Ware.eaten(p)])
		if is_instance_valid(t):
			await until(func() -> bool: return not is_instance_valid(t) or t.state in ["leaving", "away"], 20.0)


func _bread() -> void:
	var p := k.thing(Plates.FIRST + Plates.MANY - 2)
	put(p, Vector3(-0.3, Kitchen.TOP + 0.004, 0.24))
	var b := k.make("flatbread", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0)))
	laid(p, b)
	await wait(0.6)
	var beef := meat("marinated_beef")
	laid(p, beef)
	await wait(0.8)
	var d := Dish.of(k, p)
	check("bread with meat on it is a dish", g._good(p), d)
	var t := guest()
	check("somebody takes it", await until(func() -> bool: return t._holding, 45.0), t.state)
	var id := beef.id
	var id2 := b.id
	check("and eats it", await until(func() -> bool: return k.thing(id) == null, 90.0), [Ware.eaten(p)])
	check("the bread, too", await until(func() -> bool: return k.thing(id2) == null, 30.0), k.thing(id2))
