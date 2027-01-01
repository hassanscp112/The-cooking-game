extends "res://market/tests/village.gd"
## The whole errand by hand: up on the horse at the camp, down before the grocery, a saddle basket filled and paid, back on its hook, the other one,
## home, and with them to the crates:   godot --headless --fixed-fps 60 res://ride/tests/errand.tscn

var ride: Ride
var horse: Horse


func tests() -> Array[Callable]:
	super()
	return [_errand]


func _errand() -> void:                                # in one go: after each check the kitchen is tidied, and all baskets are empty
	await _starts_out()
	await _rides_there()
	await _fills(0)
	await _fills(1)
	await _rides_home()
	await _takes_off()


func _starts_out() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(false, true)
	await start_again()
	g.crowd.on = false
	(k.get_node("Day") as Day).set_to(10.0, 1)
	m = k.get_node("Market")
	s = m.stalls.grocery
	has_coins(60)
	y().owned.append("saddle")
	y().give(Worth.gift("saddle"), PackedInt32Array())
	ride = k.get_node("Ride")
	await wait(1.5)
	horse = (k.get_node("Stable") as Stable).ours
	check("the horse wears its saddle, two baskets on it", ride.saddled and ride.basket(0) != null and ride.basket(1) != null)


func beside(side: float, z: float, far := 0.95) -> void:
	var p := horse.global_transform * Vector3(side * far, 0, z)
	await stand(p.x, p.z, horse.global_transform * Vector3(0, 1.3, z))


func _up() -> void:
	await beside(-1.0, 0.1)
	var at := horse.global_transform * horse.bones.carried("body", Vector3(0, 1.30, 0.10))
	f.look_to(at)
	await wait(0.2)
	check("its back says ride", f.job == "ride", f.job)
	await click()
	await wait(1.6)
	check("up you are", ride.rider == c.peer, ride.rider)


func _down() -> void:
	f.walk = Vector2.ZERO
	f.hop = true
	await wait(1.9)
	check("down again", ride.rider == 0 and ride.out, [ride.rider, ride.out])


func _rides_there() -> void:
	await _up()
	# the road right before its door
	var door: Vector3 = (s.root.find_child("door", true, false) as Node3D).global_position
	var l: Array = VillageLand.info().road.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var road := Curve2D.new()
	for p: Vector2 in l:
		road.add_point(p)
	var at := road.get_closest_offset(Vector2(door.x, door.z))
	var a := road.sample_baked(at - 9.0)
	var b := road.sample_baked(at)
	horse.stand_at(Vector3(a.x, 0, a.y), atan2(a.x - b.x, a.y - b.y))
	f.walk = Vector2(0, -1)
	await until(func() -> bool: return Vector2(horse.position.x, horse.position.z).distance_to(b) < 2.0, 6.0)
	f.walk = Vector2(0, 1)
	await until(func() -> bool: return ride.v <= 0.0, 2.0)
	await _down()
	print("       the horse waits %.1f m from the door" % Vector2(horse.position.x, horse.position.z).distance_to(Vector2(door.x, door.z)))


## one basket off the horse, filled with what the shop has, paid, and back on the same hook
func _fills(i: int) -> void:
	var side := -1.0 if i == 1 else 1.0
	var b := ride.basket(i)
	await beside(side, 0.5)
	f.look_to(b.global_position + Vector3.UP * 0.10)
	await wait(0.2)
	check("the basket says take", f.job == "take", f.job)
	await click()
	await wait(0.8)
	check("it is on your arm", trug() == b, trug())
	var got := 0
	for id: String in (["onion", "tomato", "cucumber"] if i == 0 else ["lentils", "carrot", "chickpeas"]):
		if s.shelves.has(id) and m.could_have_room(trug(), "ware_" + id, s.shelves[id].lot):
			var n := b.things.size()
			await grab_here(id)
			got += b.things.size() - n
	var had := e.coins
	var cost := Stall.worth(s.carries(c))
	await at_counter()
	await buys(9.0)
	check("paid: %d things for %d coins" % [got, cost], got > 0 and e.coins == had - cost, [had, e.coins, b.things.size()])
	check("it is on your arm again", await until(func() -> bool: return trug() == b, 1.0), trug())
	var n := b.things.size()
	await beside(side, 0.55)
	var loins := horse.global_transform * horse.bones.carried("body", Vector3(0.27 * side, 1.25, 0.55))
	f.look_to(loins)
	await wait(0.2)
	check("its loins say put", f.job == "put", [f.job, f._hit.get("collider")])
	await click()
	await wait(0.9)
	check("it hangs on the horse, all of it in there", b.hooked and b.hook == Gather.FIXED + i and b.things.size() == n and trug() == null, [b.hooked, b.hook, n, b.things.size()])


func _rides_home() -> void:
	await _up()
	await wait(0.3)
	var n: int = ride.basket(0).things.size() + ride.basket(1).things.size()
	horse.stand_at(Vector3(-8.0, 0, 13.0), 0.0)
	f.sprint = true
	f.walk = Vector2(0, -1)
	await until(func() -> bool: return horse.position.z < 3.2, 8.0)
	f.sprint = false
	await until(func() -> bool: return horse.position.z < 1.4, 3.0)
	f.walk = Vector2(0, 1)
	await until(func() -> bool: return ride.v <= 0.0, 2.0)
	check("home, with everything", horse.position.z < 2.6 and ride.basket(0).things.size() + ride.basket(1).things.size() == n, [horse.position, n])
	f.walk = Vector2.ZERO
	f.hop = true
	await wait(2.0)
	check("down", ride.rider == 0, ride.rider)
	await until(func() -> bool: return not ride.out, 20.0)
	check("the horse stands at its place", not ride.out)
	for i in 2:
		check("and its basket hangs there", ride.basket(i) != null and ride.basket(i).things.size() > 0)


func _takes_off() -> void:
	for i in 2:
		var side := 1.0 - 2.0 * i
		var b := ride.basket(i)
		await beside(side, 0.5)
		f.look_to(b.global_position + Vector3.UP * 0.10)
		await wait(0.2)
		check("the basket says take", f.job == "take", [f.job, c.place])
		await click()
		await wait(0.8)
		check("it comes off at the camp", trug() == b, trug())
		print("       in it: ", in_it())
		k.get_node("Gather").act("lay", [b.id, k.get_node("Gather").hung(b.hook if b.hook >= 0 else Gather.FIXED + i), true])
		await wait(0.5)
