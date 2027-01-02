extends "res://evening/tests/save.gd"
## The burgers' place on a journey, where everything runs out and a new cart has nothing but what came as a gift:
##   godot --headless --fixed-fps 60 res://tests/burger_journey.tscn

var p: Pantry
var b: Burgers


func tests() -> Array[Callable]:
	super()
	return [_small_cart, _comes, _runs_out, _travels]


func all_there() -> bool:
	return p.crate("bun_bottom") != null and p.crate("cheese_slices") != null and k.thing(Burgers.FIRST + Burgers.MINCE) != null


## a new endless game with only soup on it, and then a traveler brings the burger iron
func _small_cart() -> void:
	main.to_front()
	await wait(0.1)
	Saved.start_new(false)
	await start_again()

	p = k.get_node("Pantry")
	check("a new cart has nothing of it", not k.has_node("Burger") and p.crate("bun_bottom") == null and p.crate("cheese_slices") == null and k.thing(Burgers.FIRST + Burgers.MINCE) == null)
	for id: String in ["second_pot", "pan", "burger"]:
		e.gifts.owned.append(id)
		e.gifts.give(Worth.gift(id), PackedInt32Array())
	await wait(1.5)
	check("with the gift comes all of it", all_there(), [p.crate("bun_bottom"), p.crate("cheese_slices"), k.thing(Burgers.FIRST + Burgers.MINCE)])
	b = k.get_node("Burger")
	check("and meat in the bowl, though nobody has a kebab grill", b and (k.thing(Burgers.FIRST + Burgers.MINCE) as Basin).mix.grams() > 700.0 and not k.has_node("Manqal"), k.has_node("Manqal"))
	_beside()


func _beside() -> void:
	var plate := b.plate.global_position
	var near := func(q: Vector3) -> bool: return Vector2(q.x - plate.x, q.z - plate.z).length() < 0.56 and absf(q.y - Kitchen.TOP) < 0.12
	check("all of it within reach of the iron", near.call(p.crate("bun_bottom").global_position) and near.call(p.crate("cheese_slices").global_position) and near.call(k.thing(Burgers.FIRST + Burgers.MINCE).global_position),
			[plate, p.crate("bun_bottom").global_position, p.crate("cheese_slices").global_position, k.thing(Burgers.FIRST + Burgers.MINCE).global_position])


func _comes() -> void:
	main.to_front()
	await wait(0.1)
	Saved.start_new(false, true)
	await start_again()

	await wait(0.5)
	p = k.get_node("Pantry")
	g.crowd.on = false
	check("on the road things run out", Stock.counts and Journey.on)
	for id: String in ["second_pot", "pan", "burger"]:
		if not id in e.gifts.owned:
			e.gifts.owned.append(id)
			e.gifts.give(Worth.gift(id), PackedInt32Array())
	await wait(1.5)
	b = k.get_node("Burger")
	check("all of it is there on a journey too", all_there(), [p.crates.map(func(c_: Pantry.Crate) -> String: return c_.kind)])
	_beside()
	check("and no crate of it stands on the cart as well", p.crates.filter(func(c_: Pantry.Crate) -> bool: return c_.kind in ["bun_bottom", "cheese_slices"]).size() == 2)


func _runs_out() -> void:
	var bowl := k.thing(Burgers.FIRST + Burgers.MINCE) as Basin
	p.bring(["meat"] if p.crate("meat") == null else [])
	await wait(1.0)
	p.gets("meat", 2 - p.left("meat"))
	await wait(0.5)
	check("two pieces of beef in the pantry", p.left("meat") == 2, p.left("meat"))
	bowl.fill_with(Burgers.mince(20.0))
	await wait(2.5)
	check("the bowl is empty: one of them goes into it", bowl.mix.grams() > 700.0 and p.left("meat") == 1, [bowl.mix.grams(), p.left("meat")])
	p.gets("meat", -p.left("meat"))
	await wait(0.5)
	bowl.fill_with(Burgers.mince(20.0))
	await wait(2.5)
	check("no beef, no mince", bowl.mix.grams() < 30.0 and Names.of(bowl) == "Mince bowl, empty", [bowl.mix.grams(), Names.of(bowl)])
	# cheese
	var c := p.crate("cheese_slices")
	p.gets("cheese_block", 1 - p.left("cheese_block"))
	c.some = 0
	await wait(0.5)
	var n := 0
	for i in 20:
		var it := c.gives(c.global_position)
		if it == null:
			break
		n += 1
		k.grab(f.hand(), it, it.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
		await wait(0.15)
		k.release(f.hand())
		k.vanish(it)
		await wait(0.8)
	check("one block of cheese is a dozen slices and the one that lay there", n in [12, 13] and p.left("cheese_block") == 0, [n, p.left("cheese_block")])
	p.gets("cheese_block", 1)
	await wait(1.5)
	check("a new block, and there are slices again", c.gives(c.global_position) != null, p.left("cheese_block"))


## saved and loaded again
func _travels() -> void:
	var left := [p.left("meat"), p.left("cheese_block"), p.left("bun_bottom")]
	main.to_front()
	await wait(0.3)
	await start_again()

	await wait(1.0)
	p = k.get_node("Pantry")
	b = k.get_node("Burger")
	check("the next day all of it stands there again", b != null and all_there())
	if b and all_there():
		_beside()
		check("with as much in it", [p.left("meat"), p.left("cheese_block"), p.left("bun_bottom")] == left, [left, p.left("meat"), p.left("cheese_block"), p.left("bun_bottom")])
