extends "res://tests/beginner.gd"
## A plate with rice in one hand, a ladle of stew in the other: it goes onto the rice, and all of it stays there. How food lies on a plate: plates/plates.gd
##   godot --headless --fixed-fps 60 res://tests/ladle_plate.tscn

var l: Liquids
var g: Grains


func tests() -> Array[Callable]:
	l = k.get_node("Liquids")
	g = Grains.at(k)
	k.get_node("Guests").coming = false
	return [_a_pile, _in_each_other, _flat, _deep, _with_meat, _out_of_the_pan]


## a steak on the top one of the pile is one steak, whichever plate is asked, and asking takes no time
func _a_pile() -> void:
	var on := OnStation.new(k)
	var all: Array = k.of("dinner_plate")
	all.sort_custom(func(a: Item, b: Item) -> bool: return a.global_position.y < b.global_position.y)
	var food: Item = on.pieces("meat", "chopped", 1)[0]
	on.all.tell(food, {done = 1.0, how = "pan", heat = 60.0})
	on._drop(food, all[-1].global_transform * Vector3(0, 0.02, 0))
	await wait(0.8)
	var top := Dish.of(k, all[-1])
	check("a piece on the top plate", top.get("grams", 0.0) > 1.0, top)
	var at := Time.get_ticks_usec()
	var low := Dish.of(k, all[0])
	var took := (Time.get_ticks_usec() - at) / 1000.0
	check("the plate at the bottom knows of the same piece, once", low.is_empty() or absf(low.grams - top.grams) < 0.5, [low.get("grams"), top.get("grams")])
	check("and says so at once", took < 15.0, took)
	k.remove_item(food.id)


## When a pile falls over, the first plate may lie in the second, that in the third, and the third in the first: each is asked once, and not for ever
func _in_each_other() -> void:
	var all: Array = k.of("dinner_plate").slice(0, 3)
	var was := all.map(func(it: Item) -> Transform3D: return it.global_transform)
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var ring := false
	for n in 20000:
		for it: Item in all:
			it.global_transform = Transform3D(Basis.from_euler(Vector3(dice.randf_range(-1.2, 1.2), dice.randf() * TAU, dice.randf_range(-1.2, 1.2))), Vector3(0, 3, 0) + Vector3(dice.randf_range(-1, 1), dice.randf_range(-1, 1), dice.randf_range(-1, 1)) * 0.07)
		if k._lies_in(all[0], all[1]) and k._lies_in(all[1], all[2]) and k._lies_in(all[2], all[0]):
			ring = true
			break
	check("three plates can lie in each other in a ring", ring)
	for it: Item in all:
		check("nothing to eat in them, and the question comes to an end", Dish.of(k, it).is_empty())
	for i in 3:
		all[i].global_transform = was[i]
		all[i].linear_velocity = Vector3.ZERO
	await wait(0.5)


func _flat() -> void:
	await _both("flat_plate", false)


func _deep() -> void:
	await _both("dinner_plate", false)


func _with_meat() -> void:
	await _both("dinner_plate", true)


func _both(kind: String, meat: bool) -> void:
	var on := OnStation.new(k)
	var to: Item = k.of(kind)[0]
	for v in k.of(kind):                                     # the top one of the pile
		to = v if v.global_position.y > to.global_position.y + 0.01 else to
	var ladle: Item = k.of("ladle")[0]
	await _both_empty()
	await stand(0.0, 2.6, Vector3(0, 1.0, 6))
	check("%s: I have the plate" % kind, await give(to), f.hand().held)
	await wait(0.6)
	g.give(to, Lot.handful({rice = 60.0}, {done = 1.0, drunk = 110.0, heat = 70.0}), Vector2.ZERO, 0.06)
	await wait(0.5)
	check("%s: the rice stays on it while I walk" % kind, g.lot(to) != null and g.lot(to).grams() > 58.0, g.lot(to).grams() if g.lot(to) else null)
	var other := f.other()
	ladle.shelve(false) if ladle.shelved else null
	ladle.global_position = other.global_position
	other.grip = ladle.easy_grip(other.side, Vector3.ZERO, Vector3.BACK)
	k.grab(other, ladle, other.grip)
	await wait(1.0)
	l.brews[ladle.id] = Brew.new({water = 40.0, tomato_sauce = 40.0, roux = 3.0}, 92.0)
	var some: Array[Item] = []
	if meat:
		some = on.pieces("meat", "chopped", 2)
		for i in 2:
			on.all.tell(some[i], {done = 1.0, how = "pot", heat = 80.0})
			on._drop(some[i], ladle.global_transform * Vector3(0.008 * i, 0.02, 0))
			l._go(some[i].id, ladle.id)                      # it swims in what the ladle brought up
			l._send(Liquids.HAND, ladle.id, {l._name(some[i].id): 1}, 80.0)
	await wait(0.8)
	var had: float = l.brews[ladle.id].amount()
	check("%s: the ladle is full, and both are in my hands" % kind, had > 60.0 and f.hand().held and other.held and f.hand().held != other.held, [had, f.hand().held, other.held])
	for o in some:
		check("%s: the meat lies in the ladle" % kind, o.global_position.distance_to(ladle.global_position) < 0.06, [ladle.to_local(o.global_position), o.inside, ladle.cargo])
	check("%s: one goes into the other" % kind, not f._pair().is_empty(), f._pair())
	f.grip = true
	await wait(2.5)
	f.grip = false
	await wait(1.0)
	var d := Dish.of(k, to)
	check("%s: the stew is on the plate" % kind, l.brews[ladle.id].amount() < 12.0 and d.get("seen", {}).get("tomato_sauce", 0.0) > 0.05, [l.brews[ladle.id].amount(), d.get("seen")])
	check("%s: and it is rice with a sauce" % kind, d.get("what") == "rice", [d.get("what"), Spoken.of(d)])
	check("%s: it lies on the plate, not beside it" % kind, d.get("grams", 0.0) > 150.0 + had * 0.8, d.get("grams"))
	for o in some:
		check("%s: and the meat with it" % kind, is_instance_valid(o) and o.global_position.distance_to(to.global_position) < 0.12, to.to_local(o.global_position) if is_instance_valid(o) else null)
		if is_instance_valid(o):
			k.vanish(o, false)


## A sauce made in the frying pan: the ladle takes some out of it, and over the plate it runs out again. A dry pan is nothing for a ladle
func _out_of_the_pan() -> void:
	await _both_empty()
	var pan: Item = k.of("frypan")[0]
	var ladle: Item = k.of("ladle")[0]
	l.brews[ladle.id] = Brew.new({}, 20.0)
	l.brews[pan.id] = Brew.new({}, 20.0)
	for i in 12:                                             # where nothing stands between the eyes and the pan
		var p := Vector2(pan.global_position.x, pan.global_position.z) + Vector2.from_angle(i * PI / 6) * 0.8
		if k.room_for(p, p, Clearing.high(p)).distance_to(p) > 0.02:
			continue
		await stand(p.x, p.y, pan.global_position)
		await _eye(pan.global_position + Vector3.UP * 0.02)
		if f._hit.get("collider") == pan and k.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(f.cook.head, pan.global_position + Vector3(0, 0.12, 0))).is_empty():
			break
	if ladle.inside:
		ladle.inside.cargo.erase(ladle)
		ladle.inside = null
	check("the ladle is in my hand", await give(ladle), [f.hand().held, ladle.inside, ladle.carrier])
	await wait(0.6)
	await _eye(pan.global_position + Vector3.UP * 0.02)
	check("nothing to take out of a dry pan", f.job != "stir", f.job)
	l.brews[pan.id] = Brew.new({tomato_sauce = 220.0, oil = 15.0, water = 60.0}, 85.0)
	await wait(0.3)
	await _eye(pan.global_position + Vector3.UP * 0.02)
	check("the ladle goes into the sauce", f.job == "stir", [f.job, f.over])
	await click()
	await wait(1.2)
	check("and comes out full", l.brews[ladle.id].amount() > 35.0 and f.hand().held == ladle, [l.brews[ladle.id].amount(), f.hand().held])
	await _eye(pan.global_position + Vector3.UP * 0.02)
	check("full it would pour it back", f.job == "pour", [f.job, f.over, f._hit.get("collider"), f._hit.get("position", Vector3()) - pan.global_position, f.state])
	var on := OnStation.new(k)
	l.brews[ladle.id] = Brew.new({}, 20.0)
	var some := on.pieces("meat", "chopped", 12)
	for i in some.size():
		on.all.tell(some[i], {done = 1.0, how = "pan", heat = 80.0})
		on._drop(some[i], pan.global_position + Vector3(0.05, 0, 0).rotated(Vector3.UP, i * 1.7) * (0.3 + 0.1 * i) + Vector3.UP * (0.06 + 0.02 * i))
	await wait(2.0)
	await _eye(pan.global_position + Vector3.UP * 0.02)
	await click()
	await wait(1.2)
	var came := some.filter(func(o: Item) -> bool: return is_instance_valid(o) and o.inside == ladle)
	check("and small pieces come along", came.size() >= 2, [came.size(), some.size(), f.job])
	var to: Item = k.of("dinner_plate")[1]
	var other := f.other()
	to.global_position = other.global_position
	other.grip = to.easy_grip(other.side, Vector3.ZERO, Vector3.BACK)
	k.grab(other, to, other.grip)
	await stand(0.0, 2.6, Vector3(0, 1.0, 6))
	await wait(1.0)
	f.grip = true
	await wait(2.5)
	f.grip = false
	await wait(1.2)
	check("sauce and pieces lie on the plate", came.all(func(o: Item) -> bool: return o.global_position.distance_to(to.global_position) < 0.13) and l.brews[ladle.id].amount() < 16.0 and Spoken.of(Dish.of(k, to)) == "Fried beef with tomato", [came.map(func(o: Item) -> Vector3: return to.to_local(o.global_position).snappedf(0.01)), l.brews[ladle.id].amount(), Spoken.of(Dish.of(k, to))])


func _eye(p: Vector3) -> void:
	for i in 30:
		f.look_to(p)
		await get_tree().process_frame
