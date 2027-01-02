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
	for c: Callable in [_twice, _bread, _anything, _on_bread]:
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


## whatever can lie on a plate is a meal, and a traveler leaves nothing of it
func _anything() -> void:
	var p := k.thing(Plates.FIRST + Plates.MANY - 3)
	var at := Vector3(0.05, Kitchen.TOP + 0.004, -0.20)       # not on the travelers' side yet
	var grains := Grains.at(k)
	var soups: Liquids = k.get_node("Liquids")
	var mortars: Mortars = k.get_node("Mortars")
	var clumps := Clumps.at(k)
	var rice := func() -> void: grains.give(p, Lot.handful({rice = 90.0}, {done = 1.0, drunk = 130.0, heat = 70.0}), Vector2.ZERO, 0.05)
	var sauce := func() -> void: mortars.pour_in(p, {tomato_sauce = 60.0, water = 20.0}, 70.0, p.global_position)
	var balls := func() -> void:
		for i in 3:
			var o := clumps.put_down(k.new_id(), p.global_transform * Transform3D(Basis(), Vector3(0.045 * cos(i * 2.1), 0.05, 0.045 * sin(i * 2.1))), clumps.of_mix({lamb = 30.0, onion = 5.0, salt = 0.4}, 35.0, 0.6), k.me())
			Morsels.at(k).tell(o, {done = 1.0, how = "pan", heat = 70.0})
	var noodles := func() -> void:
		var n := Noodles.make(k, p.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0)), {grams = 140.0})
		Morsels.at(k).tell(n, {done = 1.0, how = "pot", heat = 70.0})
	var one := func(kind: String) -> void:
		var o := k.make(kind, k.new_id(), p.global_transform * Transform3D(Basis(), Vector3(0, 0.05, 0)))
		o.set_boss(k.me())
		if o is Shavings:
			var strips: Array[PackedFloat32Array] = []
			for i in 40:
				var lo := fmod(i * 0.618, 1.0)
				strips.append(PackedFloat32Array([Shawarma._breaks_at(lo), 0.028, 0.6, 0.7, 0.0, 0.1, 0.05, lo]))
			o.heap(strips)
		else:
			Morsels.at(k).tell(o, {done = 1.0, how = "pan", heat = 70.0})
	Crush.has("potato")
	var mash := func() -> void: mortars.bed(p)._pulp("potato", 120.0, Vector3(0.0, 0.01, 0.0))
	for way: Array in [["rice", rice], ["sauce alone", sauce], ["meatballs", balls], ["noodles", noodles], ["fried dough or an egg", one.bind("curd")], ["mash", mash], ["shavings", one.bind("shavings")],
			["a handful of cheese", one.bind("melting_cheese")]]:
		put(p, at)
		await wait(0.2)
		way[1].call()
		await wait(1.0)
		check("%s on a plate is a meal" % way[0], g._good(p), [g.food_in(p), k.riders(p), Spoken.on(k, p), Ware.eaten(p), g._taken(p), p.cargo, k.get_node("Liquids").taste(p), Dish.of(k, p).get("kinds")])
		_wiped(p)
		await wait(0.3)
		check("   and a clean plate none", not g._good(p), [g.food_in(p), k.riders(p)])
	put(p, Vector3(0.0, Kitchen.TOP + 0.004, 0.24))
	await wait(0.2)
	rice.call()
	await wait(0.3)
	sauce.call()
	balls.call()
	await wait(0.8)
	print("   it is ", Spoken.on(k, p))
	var t := guest()
	check("somebody takes rice with meatballs and sauce", await until(func() -> bool: return t._holding, 45.0), t.state)
	check("and brings back the plate", await until(func() -> bool: return not t._holding and p.holders.is_empty() and p.boss != Guests.NOBODY and p.global_position.y > 0.9, 120.0), [t.state, Ware.eaten(p)])
	await wait(0.5)
	check("there is nothing left on it", k.riders(p).is_empty() and p.cargo.is_empty() and grains.ml(p) < 2.0 and (not soups.brews.has(p.id) or soups.brews[p.id].amount() < 6.0), [k.riders(p), p.cargo, grains.ml(p), soups.brews[p.id].parts if soups.brews.has(p.id) else {}])


func _wiped(p: Item) -> void:
	for o in k.riders(p):
		k.vanish(o, false)
	var n := (k.get_node("Noodles") as Noodles).in_it(p)
	if n:
		k.vanish(n, false)
	if Grains.at(k).lot(p):
		Grains.at(k).lot(p).clear()
	(k.get_node("Mortars") as Mortars).bed(p).wipe()
	if (k.get_node("Liquids") as Liquids).brews.has(p.id):
		(k.get_node("Liquids") as Liquids).brews[p.id] = Brew.new()


## Whatever is laid on a flatbread on a plate: the bread stays under it
func _on_bread() -> void:
	var p := k.thing(Plates.FIRST + Plates.MANY - 2)
	for o: Item in k.items.duplicate():                      # what the parts before have left on that place would push the plate about
		if is_instance_valid(o) and o != p and not o.shelved and o.holders.is_empty() and Vector2(o.global_position.x + 0.3, o.global_position.z - 0.24).length() < 0.32 and o.global_position.y > 0.9:
			print("   lay there: ", o.kind, " ", o.global_position.snappedf(0.01))
			k.vanish(o, false)
	await wait(0.2)
	for kind: String in ["meat", "lamb", "lamb_shank", "tomahawk", "goat_shoulder", "chicken_leg", "marinated_beef"]:
		put(p, Vector3(-0.3, Kitchen.TOP + 0.004, 0.24))
		var b := k.make("flatbread", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0)))
		laid(p, b)
		await wait(0.6)
		var on := meat(kind)
		laid(p, on)
		await wait(1.5)
		var at := p.to_local(b.global_position)
		check("the bread stays under it (%s)" % kind, Vector2(at.x, at.z).length() < 0.03 and b in k.riders(p), [at.snappedf(0.001), p.to_local(on.global_position).snappedf(0.001)])
		k.remove_item(on.id)
		k.remove_item(b.id)
		await wait(0.6)
