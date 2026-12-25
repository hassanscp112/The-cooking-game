extends Node
## Travelers eat what comes out of the frying pan: a fried egg from the hand, one with a filling set in it, falafel out of a bowl.
##   godot --headless --fixed-fps 60 res://tests/pan_eaten.tscn

var main := Main.new()
var k: Kitchen
var g: Guests
var fry: Frying
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	g = k.get_node("Guests")
	g.coming = false
	fry = k.get_node("Frying")
	await wait(0.5)
	for c: Callable in [_egg, _filled, _falafel_bowl]:
		await c.call()
		for t: Traveler in g.who.values():
			t.queue_free()
		g.who.clear()
		k.tidy()
		await wait(0.5)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func until(what: Callable, most: float) -> bool:
	var s := 0.0
	while s < most:
		if what.call():
			return true
		await get_tree().process_frame
		s += get_process_delta_time()
	return false


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func put(o: Item, at: Vector3) -> void:
	o.set_boss(k.me())
	o.global_transform = Transform3D(Basis(), at)
	o.reset_physics_interpolation()
	o.fly(Vector3.ZERO, Vector3.ZERO)


func guest() -> Traveler:
	return g.who[g.call_one()]


## a fried egg out of the pan. `on`: food that lies in the pan before
func fried(on: Array[Food] = []) -> Egg:
	var pan := InPan.pan(k)
	var i: Skillet = fry.irons[pan.id]
	i.heat = 0.6
	k.get_node("Liquids").fill(pan, {oil = 6.0}, 20.0)
	if on:
		InPan.fill(k, on)
		await wait(1.6)
	var id := k.new_id()
	fry._open_now(-1, pan.id, id, pan.global_position + Vector3(0, 0.09, 0), 0.0, false, k.me())
	await wait(0.4)
	for n in 300:
		fry._run_eggs(pan, i, i.t.speed, 0.05)
		i.heat = 0.6
		i.cook(0.05, fry.sears, k, fry._show)
	await wait(0.8)
	var e := k.thing(id) as Egg
	fry._free(i.t, id)
	return e


func _egg() -> void:
	var e := await fried()
	put(e, Vector3(0.3, Kitchen.TOP + 0.01, 0.50))
	var id := e.id
	var t := guest()
	check("a traveler comes for the fried egg", await until(func() -> bool: return t._holding, 40.0), t.state)
	var part := [0.0]
	await until(func() -> bool:
		if is_instance_valid(e):
			part[0] = maxf(part[0], e.gone())
		return k.thing(id) == null, 60.0)
	check("and eats it bite by bite", part[0] > 0.3 and k.thing(id) == null, [part[0], t.state if is_instance_valid(t) else "gone"])


func _filled() -> void:
	var e := await fried(InPan.chopped(k, InPan.whole(k, "onion")[0], 0.007, 0.006).slice(4, 7))
	var ids: Array = fry.holds.all.get(e.id, {}).keys()
	check("onion has set in this one", ids.size() > 0, ids.size())
	put(e, Vector3(0.3, Kitchen.TOP + 0.01, 0.50))
	await wait(0.6)
	check("whoever judges it knows the onion", Dish.of(k, e).kinds.has("onion"), Dish.of(k, e).kinds)
	var id := e.id
	var t := guest()
	check("it is eaten", await until(func() -> bool: return t._holding, 40.0) and await until(func() -> bool: return k.thing(id) == null, 60.0), t.state if is_instance_valid(t) else "gone")
	await wait(0.3)
	check("and the onion with it", ids.all(func(i: int) -> bool: return k.thing(i) == null))


func _falafel_bowl() -> void:
	var b: Item = k.items.filter(func(o: Item) -> bool: return o.kind == "bowl" and o.global_position.z > 0.2)[0]
	put(b, Vector3(0.3, Kitchen.TOP + 0.004, 0.50))
	var ids := []
	for n in 4:
		var o := k.make("falafel", k.new_id(), Transform3D(Basis(), Vector3(0.3 + 0.024 * cos(n * 1.6), Kitchen.TOP + 0.05 + 0.02 * n, 0.50 + 0.024 * sin(n * 1.6)))) as Falafel
		o.set_boss(k.me())
		o.made_of({mix = {chickpeas = 20.0, parsley = 5.0}, colour = Color(0.55, 0.52, 0.30), holds = 0.9, fine = 0.7}, 25.0)
		ids.append(o.id)
	var t := guest()
	check("a traveler comes for the falafel", await until(func() -> bool: return t._holding, 40.0), t.state)
	check("and eats all four", await until(func() -> bool: return ids.all(func(i: int) -> bool: return k.thing(i) == null), 90.0), t.state if is_instance_valid(t) else "gone")
