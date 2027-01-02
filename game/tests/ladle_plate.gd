extends "res://tests/beginner.gd"
## A plate with rice in one hand, a ladle of stew in the other: it goes onto the rice, and all of it stays there. How food lies on a plate: plates/plates.gd
##   godot --headless --fixed-fps 60 res://tests/ladle_plate.tscn

var l: Liquids
var g: Grains


func tests() -> Array[Callable]:
	l = k.get_node("Liquids")
	g = Grains.at(k)
	k.get_node("Guests").coming = false
	return [_flat, _deep, _with_meat]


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
