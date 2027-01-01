extends "res://journey/tests/roof.gd"
## "Tidy the table" on a journey: the fire made by hand, the pot over it, the crates and the coins stay as they are:
##   godot --headless --fixed-fps 60 res://ease/tests/tidy_journey.tscn


func tests() -> Array[Callable]:
	super()
	return [_begin, _tidied, _clean_up]


func _tidied() -> void:
	var day := k.get_node("Day") as Day
	var soups := k.get_node("Liquids") as Liquids
	var pot := (k.get_node("Tripod") as Tripod).pot
	day.set_to(15.0, 3)
	e.coins = 37
	e.purse.tell(37)
	h.flame = 0.35
	h.embers = 0.4
	h.wood.clear()
	soups.fill(pot, {"cream": 100.0, "~salt": 8.0}, 60.0)
	await wait(2.0)
	var idle := k.items.filter(func(it: Item) -> bool: return Homeward.at(k)._astray(it) != null)
	check("nothing is out of place yet", idle.is_empty(), idle.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position, it.home.origin]))
	var all: Array = [k.thing(3), k.thing(6), k.thing(29), k.thing(30), k.thing(31), k.thing(7)].filter(func(it: Item) -> bool: return it != null and it.holders.is_empty() and not k.ask("pours", it))
	for i in all.size():
		var it: Item = all[i]
		it.shelve(false)
		it.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.6 * i), Vector3(1.0 + 0.4 * i, 0.5, -2.8))
		it.linear_velocity = Vector3.ZERO
		it.reset_physics_interpolation()
	await wait(2.0)
	var ml: float = soups.brews[pot.id].amount()
	var things := k.items.size()
	var w: Dictionary = k.whole().duplicate(true)
	w.erase("items")
	main.hud.tidy.emit()
	var w2: Dictionary = k.whole().duplicate(true)
	w2.erase("items")
	check("nothing else has changed", var_to_bytes(w) == var_to_bytes(w2), w.keys().filter(func(q: Variant) -> bool: return var_to_bytes(w[q]) != var_to_bytes(w2[q])))
	await wait(3.5)
	var off := all.filter(func(it: Item) -> bool: return it.global_position.distance_to(it.home.origin) > 0.06)
	check("%d things are back on the cart" % all.size(), all.size() > 2 and off.is_empty(), off.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position, it.home.origin]))
	check("the pot is as full as it was", absf(soups.brews[pot.id].amount() - ml) < 60.0, [ml, soups.brews[pot.id].amount()])
	check("the fire is as low as it was", h.flame < 0.45 and h.wood.is_empty(), h.flame)
	check("same day, same hour, same coins", day.number == 3 and absf(day.hour - 15.0) < 0.3 and e.coins == 37, [day.number, day.hour, e.coins])
	check("nothing came and nothing went", things == k.items.size(), [things, k.items.size()])
