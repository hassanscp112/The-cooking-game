extends "res://stock/tests/unload.gd"
## The manqal's charcoal burns down on a journey, its basket gets empty, and one brings another:
##   godot --headless --fixed-fps 60 res://stock/tests/coal.tscn -- [_burns ...]

var mq: Manqal


func tests() -> Array[Callable]:
	super()
	return [_endless_game, _burns, _tips_less, _brought, _kept]


func _with_it(journey := true) -> void:
	await _begins(journey)
	y().give(Worth.gift("manqal"), PackedInt32Array())
	await wait(1.0)
	mq = k.get_node("Manqal")


func basket() -> Item:
	return k.of("charcoal")[0]


func bed() -> float:
	return Array(mq.coals.amount).reduce(func(a: float, b_: float) -> float: return a + b_, 0.0) / mq.coals.cells


func _glows() -> void:
	for x in range(-7, 8):
		mq.coals.tip(x * 0.1, 0.0, 3.0, 0.8)
		mq.coals.tip(x * 0.1, 0.1, 3.0, 0.8)
		mq.coals.tip(x * 0.1, -0.1, 3.0, 0.8)


func _endless_game() -> void:
	await _with_it(false)
	_glows()
	var was := bed()
	for i in 6000:
		mq.coals.step(0.1)
	check("in the endless game it never burns down", is_equal_approx(bed(), was) and mq.coals.glow > 0.3, [was, bed()])
	check("and the basket is always full", not Stock.runs_out(basket()) and basket()._many == 17)


func _burns() -> void:
	await _with_it()
	_glows()
	await wait(0.2)
	var was := bed()
	var heat := mq.coals.rises(0.3, 0.0)
	var mins := []
	for m_ in 40:
		for i in 600:
			mq.coals.step(0.1)
		mins.append(snappedf(bed(), 0.01))
	check("a full bed lasts about a day, and then embers stay", was > 0.8 and mins[9] > 0.45 and mins[9] < 0.75 and is_equal_approx(mins[-1], Coals.EMBERS), [was, mins])
	check("they still glow, only gentler", mq.coals.glow > 0.05 and mq.coals.rises(0.3, 0.0) > 0.25 and mq.coals.rises(0.3, 0.0) < heat * 0.7, [heat, mq.coals.rises(0.3, 0.0)])
	mq.add_coal(5.0, 0.0, 0.3)
	for i in 600:
		mq.coals.step(0.1)
	check("new charcoal catches by itself", mq.coals.rises(0.3, 0.0) > 0.6, mq.coals.rises(0.3, 0.0))


func _tips_less() -> void:
	await _with_it()
	var it := basket()
	check("full at first", st.left(it) == 30.0 and st.has("charcoal") == 30.0 and st.belongs_in("bag_charcoal") == null and m.has("charcoal"), st.left(it))
	var was := bed()
	await _takes(it)
	await _over()
	check("it says tip", f.job == "coal", f.job)
	f.grip = true
	await wait(2.0)
	f.grip = false
	await wait(0.8)
	var left := st.left(it)
	check("the basket has less, the bed has more", left < 27.5 and left > 20.0 and bed() > was + 0.02, [left, was, bed()])
	check("one sees it", it._many == ceili(left / 30.0 * 17), [it._many, left])
	st.level[it.id] = 1.0
	await _over()
	f.grip = true
	await wait(2.5)
	was = bed()
	await wait(1.0)
	f.grip = false
	await wait(0.8)
	check("empty: nothing more falls", st.left(it) == 0.0 and bed() <= was and it._many == 0, [st.left(it), was, bed()])


func _takes(it: Item) -> void:
	c.hands[0].held = null
	f._choose_grip(c.hands[0], it)
	k.grab(c.hands[0], it, c.hands[0].grip)
	await wait(0.4)


func _over() -> void:
	var q := mq.to_global(Vector3(0.2, 0, -0.85))
	await stand(q.x, q.z, mq.to_global(Vector3(0.2, 0.1, 0.0)))
	await wait(0.5)


func _brought() -> void:
	await _with_it()
	var it := basket()
	st.level[it.id] = 3.0
	_fill({bag_charcoal = 1})
	var q := mq.to_global(mq.to_local(it.global_position) * Vector3(1, 0, 0) + Vector3(0, 0, -0.95))
	await stand(q.x, q.z, it.global_position)
	await wait(0.5)
	check("it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	await _presses()
	await wait(4.5)
	check("full again", absf(st.left(it) - 33.0) < 0.5 or absf(st.left(it) - 30.0) < 0.5, st.left(it))
	check("the other basket is gone", in_b().is_empty() and st._open.is_empty() and not k.items.any(func(o: Item) -> bool: return o.kind == "bag_charcoal"))


func _kept() -> void:
	await _with_it()
	y().owned.append("manqal")
	st.level[basket().id] = 12.0
	await wait(0.3)
	e.save()
	main.to_front()
	await wait(0.5)
	await start_again()
	await wait(1.5)
	st = Stock.at(k)
	check("as much as before", absf(st.left(basket()) - 12.0) < 0.1, st.left(basket()))
