extends "res://journey/tests/fire.gd"
## The cart fills up, it rains, the toy wagon gets its coins, and in the morning a cloth is pulled off the new roof:
##   godot --headless --fixed-fps 60 res://journey/tests/roof.tscn   (SHOTS=DIR and a screen: pictures)


func tests() -> Array[Callable]:
	super()
	return [_begin, _full, _rain, _toy, _night, _pull, _more_room, _saved, _endless, _clean_up]


func p() -> Pantry:
	return k.get_node("Pantry")


## so many crates and sacks stand where there is no cart
func beside() -> int:
	return Array(p().stood).filter(func(q: String) -> bool: return p().line_of(q).stands.origin.y < 0.9).size()


func _begin() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	await wait(0.3)
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	h.start()
	g.crowd.on = false
	await wait(0.8)
	check("it doesn't rain on the first day", range(24).all(func(q: int) -> bool: return JourneyRain.due(1, q) == 0.0) and j.next_gift(e.gifts) != "roof")
	check("a light cart stands straight", absf(j.cart.wheels[0].rotation.x) < 0.02 and not j.cart._pan.visible)


func _full() -> void:
	p().bring(["garlic", "potato", "parsley", "lemon", "tomato"])
	await wait(1.5)
	var lean := absf(j.cart.wheels[0].rotation.x)
	check("nine crates: the wheels lean", p().stood.size() == 9 and lean > 0.05, [p().stood, lean])
	p().bring(["lentils", "peas", "beetroot"])
	await wait(1.5)
	check("a pan dangles, and what is too much waits beside it", j.cart._pan.visible and beside() == p().stood.size() - 10 and beside() >= 2, [p().stood, beside()])
	c.place = Vector2(3.0, -4.6)
	await at(Vector3(0.7, 0.9, -0.3), c.place)
	await wait(0.4)
	await shot("r1_full")


func _rain() -> void:
	(k.get_node("Day") as Day).set_to(16.5, 2)
	await wait(4.0)
	check("it rains on the second evening", JourneyRain.now > 0.95 and k.get_node("Journey/Rain/Drops").visible)
	await wait(4.0)
	check("the fire ducks, and burns on", h.flame < 0.62 and h.flame >= 0.3, h.flame)
	var hot := 0
	var luck := RandomNumberGenerator.new()
	luck.seed = 2
	for i in 60:
		hot += int(Wishes.pick("sleeper", e.can(), luck).want.get("heat", []) == Worth.STEAMING)
	check("most want something hot", hot > 25, hot)
	await at(Vector3(0, 0.9, -4.0), Vector2(1.4, -8.0))
	await wait(0.4)
	await shot("r2_rain")


func _toy() -> void:
	(k.get_node("Day") as Day).set_to(17.0, 2)                # tidying up between two tests puts the clock back
	check("now somebody brings the roof", j.next_gift(e.gifts) == "roof", e.gifts.slots.slice(0, 2))
	e.gifts.bring(0, "roof")
	await wait(2.4)
	check("it waits by the road", e.gifts.slots[0].how == "waits" and e.gifts.left(0) == 60)
	e.coins = 70
	e.purse.tell(70)
	var b := e.gifts.bowl_at(0)
	await at(b, Vector2(b.x, b.z - 1.2))
	await wait(0.3)
	await shot("r3_toy")
	e.gifts._in_bowl(0, 45)
	await wait(0.6)
	check("some coins today", e.gifts.left(0) == 15 and e.coins == 25 and j.roof == Journey.NONE)
	await shot("r4_coins")
	e.gifts._in_bowl(0, 15)
	await wait(2.4)
	check("and the rest: it is ordered, and the place is free", e.coins == 10 and j.roof == Journey.ORDERED and e.gifts.slots[0].is_empty() and "roof" in e.gifts.owned)
	check("nobody brings a second one", j.next_gift(e.gifts) != "roof")


func _night() -> void:
	(k.get_node("Day") as Day).set_to(23.0, 2)
	await wait(0.8)
	check("at night it is not there yet", j.roof == Journey.ORDERED and j._knocks > 0, [j.roof, j._knocks, Day.number, Day.hour])
	(k.get_node("Day") as Day).set_to(7.5, 3)
	await wait(1.0)
	check("in the morning a cloth lies over the cart", j.covered() and j._roof._cover.visible and not j.roofed())
	await at(Vector3(0, 1.3, -0.5), Vector2(1.9, -5.2))
	await shot("r5_cloth")
	var off := []
	for it in k.items:
		if it.id < 39000 and not it.shelved and it.holders.is_empty() and it.kind not in ["bucket", "ladle", "cauldron"] and it.global_position.distance_to(it.home.origin) > 0.05:
			off.append([it.kind, it.global_position])
	check("and pushes nothing away", off.is_empty(), off)


func _pull() -> void:
	(k.get_node("Day") as Day).set_to(7.6, 3)
	await at(Vector3(0.2, 1.5, -1.15), Vector2(0.2, -2.3))
	await wait(0.3)
	check("one can take hold of it", job() == "journey_cover.gd", job())
	f.grip = true
	await wait(0.2)
	await drag(Vector2(0, 0.40), 0.4)
	await wait(0.1)
	await shot("r6_pull")
	await drag(Vector2(0, 0.5), 0.4)
	f.grip = false
	await wait(0.8)
	check("and it is off", j.roofed() and j._cloth == null, j.pulled)


func _more_room() -> void:
	await wait(1.0)
	check("six more places: nothing waits beside it", j.room() == 16 and beside() == 0 and p().stood.all(func(q: String) -> bool: return not Pantry.lines()[q].has("thing") or k.items.any(func(it: Item) -> bool: return it.global_position.distance_to(p().line_of(q).stands.origin) < 0.05)), p().crates.map(func(c: Pantry.Crate) -> float: return c.position.x))
	check("what is in the crates went along", p().crates.all(func(c: Pantry.Crate) -> bool: return c.gives(c.position) != null and c.gives(c.position).global_position.distance_to(c.position) < 0.35))
	(k.get_node("Day") as Day).set_to(16.5, 5)
	h.start()
	await wait(8.0)
	check("under it the fire doesn't mind the rain", JourneyRain.now > 0.9 and h.wet == 0.0 and h.flame > 0.7, h.flame)
	await at(Vector3(0, 1.4, -3.0), Vector2(3.6, -9.6))
	await wait(0.4)
	await shot("r7_roof")
	await at(Vector3(0, 1.1, 0), Vector2(0, -1.6))
	await wait(0.4)
	await shot("r8_at_the_cart")
	c.place = Vector2(1.2, 5.0)
	await at(Vector3(0, 1.4, -2.0), c.place)
	await wait(0.4)
	await shot("r9_from_the_road")
	k.bring_part("Tea")
	await wait(1.2)
	check("a kettle takes a place too", j.room() == 15 and j._straw.size() == 1)


func _saved() -> void:
	main.to_front()
	await wait(0.3)
	check("no rain and no roof in the menu", JourneyRain.now == 0.0 and j._roof == null)
	await start_again()
	await wait(1.0)
	check("saved it still has its roof", j.roofed() and j._roof != null and "roof" in e.gifts.owned and beside() == 0)


func _endless() -> void:
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(0.5)
	(k.get_node("Day") as Day).set_to(16.5, 2)
	await wait(2.0)
	check("in the endless game it never rains, and nobody sells a roof", JourneyRain.now == 0.0 and not Gifts.there(Worth.gift("roof")) and h.wet == 0.0 and e.gifts.next_one() != "roof", e.gifts.next_one())
