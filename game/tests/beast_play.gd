extends "res://tests/play.gd"
## play.gd with the stand-in animal on the counter: see beast.gd


func _do(c: String) -> void:
	if c == "beast":
		var k := main.kitchen
		for it in k.items.duplicate():
			if it.kind in ["pot", "lid", "carrot", "onion", "mushroom", "meat", "jug", "bowl", "walnut"]:
				it.shelve(true)
				it.global_position.z += 40.0
		load("res://tests/beast.gd").bring(k, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.05, Kitchen.TOP + 0.002, -0.32)))
		return
	if c.begins_with("slab "):                                 # slab KIND: a big piece of meat on the board, the same one for all players
		for it in main.kitchen.items.duplicate():
			if it.id < 100 and it is Food:
				main.kitchen.remove_item(it.id)
		main.kitchen.make(c.get_slice(" ", 1), 6960, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.40, Kitchen.TOP + 0.03, -0.47)))
		return
	if c.begins_with("roasted "):                              # roasted ID MUCH: it was over the fire until it was so brown (0.7 is golden), and done
		var it: Food = main.kitchen.thing(int(c.get_slice(" ", 1)))
		var much := float(c.get_slice(" ", 2))
		for i in it.crust.brown.size():
			it.crust.brown[i] = much * (1.0 + 0.16 * sin(i % 16 * 1.7 + i / 16 * 2.3))
			it.crust.wet[i] = maxf(0.0, 0.3 - much)
			it.crust.deep[i] = 1.0
		it.crust.touched = true
		it.crust.show()
		it.judged()
		return
	if c == "tools":                                            # one line for every tool, and who still sits on the animal
		for it in main.kitchen.items:
			if it.kind in ["knife", "cleaver", "long_knife"]:
				print("TOOL %d %s %.3f %.3f %.3f %s" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z, "home" if it.shelved else "out"])
			if it is Slices and it.id < 35000 and it.id >= 7000:
				print("STACK %d of %d %s %.3f %.3f %.3f" % [it.id, it.kinds.size(), ",".join(Array(it.kinds).map(str)), it.global_position.x, it.global_position.y, it.global_position.z])
			if it is Food and it.kind == "limb":
				print("TOOL %d limb %.3f %.3f %.3f %s" % [it.id + 100000, it.global_position.x, it.global_position.y, it.global_position.z, "on" if it.on_body else "off"])
		return
	await super._do(c)
