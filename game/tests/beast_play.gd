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
	if c == "tools":                                            # one line for every tool, and who still sits on the animal
		for it in main.kitchen.items:
			if it.kind in ["knife", "cleaver", "long_knife"]:
				print("TOOL %d %s %.3f %.3f %.3f %s" % [it.id, it.kind, it.global_position.x, it.global_position.y, it.global_position.z, "home" if it.shelved else "out"])
			if it is Food and it.kind == "limb":
				print("TOOL %d limb %.3f %.3f %.3f %s" % [it.id + 100000, it.global_position.x, it.global_position.y, it.global_position.z, "on" if it.on_body else "off"])
		return
	await super._do(c)
