extends "res://tests/tools.gd"
## Foods the knife does something of its own to:   godot --headless --fixed-fps 60 res://tests/foods.tscn


func _all() -> Array:
	return [_burst_and_crush, _held_it_cuts, _swept_up_whole, _crush_by_finger]


func _garlic() -> Food:
	_room()
	return k.make("garlic", k.new_id(), Transform3D(Basis(), Vector3(-0.40, Kitchen.TOP + 0.045, -0.47))) as Food


## nothing else on the board
func _room() -> void:
	for it in k.items.duplicate():
		if it is Food and it.id < 100 and not it.shelved:
			it.shelve(true)
			it.global_position.z += 40.0


func _all_of(root: int) -> Array:
	return k.items.filter(func(it: Item) -> bool: return it is Food and it.root == root)


func _burst_and_crush() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await click(g.global_transform * Vector3(0, 0.02, 0))
	await wait(0.9)
	var all := _all_of(g.id)
	check("one smack, and the bulb bursts into five cloves", all.size() == 5, all.size())
	check("they lie close together on the board", all.all(func(o: Food) -> bool: return Vector2(o.global_position.x + 0.40, o.global_position.z + 0.47).length() < 0.11 and o.global_position.y < Kitchen.TOP + 0.08 and o.linear_velocity.length() < 0.05), all.map(func(o: Food) -> Vector3: return o.global_position.snappedf(0.001)))
	check("the paper lies about", k.get_node("Cuts").flakes.multimesh.visible_instance_count > 0)
	await click(Vector3(-0.40, Kitchen.TOP + 0.025, -0.47))
	await wait(1.6)
	check("the next click goes over all five", all.all(func(o: Food) -> bool: return not o.smashes() and o.dice != null and o.dice.chips.size() >= 4), all.map(func(o: Food) -> int: return o.ops.size()))
	check("they are flat now", all.all(func(o: Food) -> bool: return o.top() - o.low() < 0.0125), all.map(func(o: Food) -> float: return snappedf(o.top() - o.low(), 0.0001)))
	check("and hotter than sliced ones", all.all(func(o: Food) -> bool: return Morsels.at(k).of(o).fine >= 0.7), all.map(func(o: Food) -> float: return Morsels.at(k).of(o).fine))
	check("the knife waits again", f.state == FlatHands.CARRY and not f._job.busy() if f._job else f.state == FlatHands.CARRY, f.state)
	var most: int = all.map(func(o: Food) -> int: return o.dice.chips.size()).max()
	await look(all[0].global_position)
	f.grip = true
	await wait(0.35)
	for i in 4:
		await swipe(-0.2 if i % 2 else 0.2, 0.5)
	f.grip = false
	await wait(0.6)
	check("holding chops it finer", all.map(func(o: Food) -> int: return o.dice.chips.size()).max() > most + 3, all.map(func(o: Food) -> int: return o.dice.chips.size()))
	await wait(5.5)
	check("the paper is gone", k.get_node("Cuts").flakes.multimesh.visible_instance_count == 0)


## hold instead, and the knife goes through it like through everything
func _held_it_cuts() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await look(g.global_transform * Vector3(0, 0.02, 0))
	f.grip = true
	await wait(0.8)
	f.grip = false
	await wait(0.6)
	var all := _all_of(g.id)
	check("held, it cuts the bulb", all.size() > 5 and g.cuts > 0 and all.all(func(o: Food) -> bool: return o.form == Basis()), all.size())


## swiped between the cloves the knife picks them up as they are: whole ones are good in a soup
func _swept_up_whole() -> void:
	var g := _garlic()
	await wait(0.4)
	await click(tool("knife").global_position)
	await wait(0.8)
	await click(g.global_transform * Vector3(0, 0.02, 0))
	await wait(0.9)
	await look(Vector3(-0.40, Kitchen.TOP + 0.022, -0.47))
	f.grip = true
	for i in 4:
		await swipe(-0.24 if i % 2 else 0.24, 0.4)
	f.grip = false
	await wait(0.5)
	var on: Array = _all_of(g.id).filter(func(o: Food) -> bool: return o in f.hand().held.cargo)
	check("a swipe takes whole cloves along", on.size() >= 3 and on.all(func(o: Food) -> bool: return o.smashes()), on.size())


func _crush_by_finger() -> void:
	f.by_finger = true
	f.at = f.view_size * 0.5
	var g := _garlic()
	await wait(0.4)
	await tap(tool("knife").global_position)
	await wait(0.9)
	await tap(g.global_transform * Vector3(0, 0.02, 0))
	await wait(1.1)
	var all := _all_of(g.id)
	check("a tap bursts it too", all.size() == 5, all.size())
	await tap(all[0].global_position)
	await wait(1.8)
	check("and the next one crushes them", all.all(func(o: Food) -> bool: return not o.smashes()), all.map(func(o: Food) -> int: return o.ops.size()))
	f.by_finger = false
