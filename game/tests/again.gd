extends "res://tests/pantry.gd"
## A thing goes, and another one with the same number comes in the very same moment, as when a cart is loaded or a new crate is put up:
##   godot --headless --fixed-fps 60 res://tests/again.tscn
## What others hung on the first one (a heap of rice, the tea in a glass, a lid, a mash) went with it. Whoever still asks for that stops a release build


func tests() -> Array[Callable]:
	return [_far, _near]


func dolma() -> DolmaStation:
	return DolmaStation.at(k)


func tea() -> Node:
	return k.get_node("Tea")


func mortars() -> Node:
	return k.get_node("Mortars")


## all that somebody has hung something on
func ones() -> Array:
	var out := {}
	for m: Dictionary in [Grains.at(k).lots, dolma().packs, tea().glasses, tea().lids, mortars().beds, mortars().stocks]:
		out.merge(m)
	return out.keys()


func anew(id: int) -> void:
	var it := k.thing(id)
	var what := [it.kind, id, it.home]
	k.remove_item(id)
	k.make(what[0], what[1], what[2])


## everything that is kept belongs to what stands there now
func right(where: String) -> void:
	for id: int in ones():
		var it := k.thing(id)
		var v: Variant = Grains.at(k).views.get(id)
		check("%s %d %s: the heap" % [it.kind, id, where], v == null or is_instance_valid(v) and v.get_parent() == it)
		v = dolma()._views.get(id)
		check("%s %d %s: what is packed" % [it.kind, id, where], not dolma().packs.has(id) or is_instance_valid(v) and v.get_parent() == it)
		if it.kind == "glass":
			v = tea().glasses.get(id)
			check("glass %d %s" % [id, where], is_instance_valid(v) and v.item == it)
		if it.kind == "quri":
			v = tea().lids.get(id)
			check("the lid %s" % where, is_instance_valid(v) and v.get_parent() == it)
		if it.kind in mortars().BEDS:
			v = mortars().beds.get(id)
			check("%s %d %s: the mash" % [it.kind, id, where], is_instance_valid(v) and v.get_parent() == it)
		if mortars().HOLDS.has(id - mortars().FIRST):
			check("%s %d %s: the spices" % [it.kind, id, where], mortars().stocks.has(id) and is_instance_valid(mortars().stocks[id].it) and mortars().stocks[id].it == it)


func _all() -> void:
	dolma().pack_of(k.of("pot")[0])
	await wait(0.3)
	var ids := ones()
	print("  %d things: %s" % [ids.size(), ids.map(func(id: int) -> String: return k.thing(id).kind)])
	for id: int in ids:
		anew(id)


func _far() -> void:
	var was := c.place
	for it: Item in k.items:                                 # seen once, so that everything has its picture
		if Grains.at(k).lots.has(it.id):
			c.place = Vector2(it.global_position.x, it.global_position.z + 0.8)
			await wait(0.05)
	c.place = was + Vector2(0, 40)
	await wait(0.2)
	check("the heaps have a picture", Grains.at(k).views.size() > 3, Grains.at(k).views.size())
	await _all()
	await wait(0.5)
	right("far away")
	c.place = was
	await wait(0.3)


func _near() -> void:
	await _all()
	await wait(0.5)
	right("near by")
	var sack: Item = k.of("small_rice_sack")[0]
	c.place = Vector2(sack.global_position.x, sack.global_position.z + 0.8)
	await wait(0.3)
	check("rice is seen in the new sack", is_instance_valid(Grains.at(k).views.get(sack.id)))
