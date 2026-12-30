extends "res://tests/wood.gd"
## Wood in the fire, embers and the rake:   godot --headless --fixed-fps 60 res://tests/fire.tscn

var fire: Fire


func _tests() -> Array[Callable]:
	fire = k.get_node("Fire")
	return [_start, _worth, _burns_down, _feed, _oven, _pull, _heat, _late, _gift]


func _burn(secs: float) -> void:
	for i in int(secs * 4.0):
		for h in fire.hearths:
			h.burn(0.25)


func _start() -> void:
	check("the evening starts with a good fire", fire.camp.flame > 0.95 and fire.camp.embers > 0.95 and fire.camp.wood.size() == 6, [fire.camp.flame, fire.camp.embers])
	check("the soup sees it", Clearing.fire_power() > 0.95, Clearing.fire_power())


func _piece(thick: float) -> Timber:
	return Timber.whole(5, thick * 0.5, 0.32, true)


func _worth() -> void:
	var thin := Hearth.worth(_piece(0.026))
	var mid := Hearth.worth(_piece(0.085))
	var big := Hearth.worth(_piece(0.14))
	check("thin wood is gone soon, thick wood burns long", thin.x < 130.0 and absf(mid.x - 420.0) < 80.0 and big.x > 600.0, [thin.x, mid.x, big.x])
	check("thin wood burns brighter", thin.y > mid.y and mid.y > big.y, [thin.y, mid.y, big.y])
	check("thick wood leaves more embers", thin.z < mid.z and mid.z < big.z, [thin.z, mid.z, big.z])


func _burns_down() -> void:
	var h := fire.camp
	_burn(300.0)
	check("after five minutes it still burns well", h.flame > 0.6, h.flame)
	_burn(420.0)
	check("without new wood it sinks to embers", h.flame <= 0.31, [h.flame, h.embers, h.wood.size()])
	check("but it never goes out", h.flame >= 0.3 and h.embers >= 0.3 and Clearing.fire_power() >= 0.3)
	_burn(900.0)
	check("not even much later", h.flame >= 0.3 and h.embers >= 0.3 and h.wood.is_empty(), [h.flame, h.embers, h.wood.size()])


func _feed() -> void:
	var s := w.stacks[1]
	await stand(s.global_position, 0.95)
	await look(s.global_position + Vector3.UP * 0.1)
	await press(1.6)
	await calm()
	var a := f.hand().held as Armful
	check("an armful from the stack", a != null and a.parts.size() > 5, a.parts.size() if a else 0)
	if a == null:
		return
	var n := a.parts.size()
	await stand(Clearing.FIRE, 1.35, Vector2(-1, 0.4))
	await look(Clearing.FIRE + Vector3.UP * 0.2)
	check("the fire takes it", f.job == "feed", [f.job, f._hit.get("position")])
	await press()
	await calm()
	check("a click gives it five", fire.camp.wood.size() == 5 and a.parts.size() == n - 5, [fire.camp.wood.size(), n])
	await look(Clearing.FIRE + Vector3.UP * 0.2)
	await press(2.0)
	await calm()
	check("holding gives it the rest", fire.camp.wood.size() == mini(10, n) and (n > 10 or f.hand().held == null), [fire.camp.wood.size(), n])
	_burn(40.0)
	check("and it burns high again", fire.camp.flame > 0.9, fire.camp.flame)
	_burn(500.0)
	check("the waiting pieces make it last", fire.camp.flame > 0.7, [fire.camp.flame, fire.camp.wood.map(func(b: Hearth.Burning) -> float: return snappedf(b.burnt, 0.01))])
	if f.hand().held:
		var p := k.my_cook().place
		await look(Vector3(p.x - 0.6, 0, p.y + 0.9))
		await press()
		await calm()


func _oven() -> void:
	var on := Node3D.new()
	add_child(on)
	on.reparent(k)
	on.global_position = Vector3(5, 0.6, 9)
	var h := Fire.light(k, "test", on)
	check("a small fire of its own", h.small and h.wood.size() == 3, h.wood.size())
	check("round logs don't go in", not h.takes(Timber.whole(1, 0.09, 0.32)))
	check("small pieces do", h.takes(_piece(0.06)))
	var lowest := 1.0
	for b in h.wood:
		lowest = minf(lowest, (h.global_transform * b.at * Vector3(0, b.t.half, 0)).y)
	check("they lie in it, not under it", lowest > on.global_position.y, lowest)
	check("it heats what is over it", fire.heat_at(h.global_position + Vector3.UP * 0.25) > 0.3, fire.heat_at(h.global_position + Vector3.UP * 0.25))
	var big := Fire.light(k, "test_big", on, Transform3D(Basis(), Vector3(0, 0, 2)), 1.5)
	check("a broad one takes longer wood, and more", big.takes(Timber.whole(5, 0.045, 0.40, true)) and not h.takes(Timber.whole(5, 0.045, 0.40, true)) and big.room() == 6 and big.wood.size() == 5, big.wood.size())
	check("and is found over all its breadth", fire.meant(big.global_position + Vector3(0.32, 0.05, 0)) == big)
	on.queue_free()
	await wait(0.2)
	fire.hearths.pop_back()
	fire.hearths.pop_back()


func _pull() -> void:
	fire.camp.embers = 1.0
	Fire.patch = 0.3
	var rake := k.thing(Fire.RAKE)
	await stand(rake.global_position, 0.8, Vector2(0.3, -1))
	await look(rake.global_transform * Vector3(0, 0, 0.8))
	check("the rake can be taken", f.over == rake, [f.job, f.over])
	await press()
	await calm()
	check("it is in the hand", f.hand().held == rake)
	k.my_cook().place = OnTable.by("fire", Vector2(1.0, 2.3))
	await look(OnTable.beside("fire", Vector3(0.4, 0.05, 3.6)))
	check("it rakes the fire", f.job == "rake", f.job)
	f.grip = true
	for i in 40:
		f.drag = Vector2(0, 0.02)
		await get_tree().process_frame
	f.grip = false
	await calm()
	check("one pull brings embers", Fire.patch > 0.5, Fire.patch)
	check("they are missing in the fire", fire.camp.embers < 0.95, fire.camp.embers)
	var was := Fire.patch
	await look(OnTable.beside("fire", Vector3(0.4, 0.05, 3.6)))
	await press()
	await calm()
	check("a click pulls by itself", Fire.patch > was + 0.1, [was, Fire.patch])


func _heat() -> void:
	Fire.patch = 1.0
	var mid := fire.heat_at(Fire.PATCH + Vector3(0, 0.05, 0))
	var rim := fire.heat_at(Fire.PATCH + Vector3(0.24, 0.05, 0))
	check("the middle of the patch is hot, its rim gentle", mid > 0.9 and rim > 0.2 and rim < 0.45, [mid, rim])
	check("beside it nothing", fire.heat_at(Fire.PATCH + Vector3(0.5, 0.05, 0)) == 0.0)


func _late() -> void:
	var before := fire.pack()
	var n := fire.camp.wood.size()
	fire.camp.wood.clear()
	fire.unpack(before)
	check("late friends see the same wood in it", fire.camp.wood.size() == n and n > 0, [fire.camp.wood.size(), n])


func _gift() -> void:
	var n := fire.camp.wood.size()
	fire.gift(Vector3(1.5, 0.8, 5.0))
	await wait(0.6)
	check("a guest can put a stick on it", fire.camp.wood.size() == n + 1 or not fire.camp.takes(_piece(0.03)), [n, fire.camp.wood.size()])
	k.tidy()
	await wait(0.2)
	check("starting over lights it again", fire.camp.flame == 1.0 and fire.camp.wood.size() == 6)
