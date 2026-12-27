extends "res://tests/oven_try.gd"
## Meat in the oven and whole animals in pots, for pictures and films. More commands:
##   inoven KIND X Z (it lies there), bakeon S, inpot KIND VESSEL ML (that much hot water is in it; 0: dry), boil VESSEL S, off KIND (that part comes off its animal),
##   ocam X Y Z TX TY TZ FOV (seen from the oven's own space), vcam VESSEL X Y Z FOV (seen from there, looking into it), hand KIND (into the hand), level VESSEL (looks at its soup),
##   drop KIND VESSEL (into whatever is in there), tell WHEN (every part of every animal in a pot or the oven, one line each, to compare what friends see)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	match w[0] if w else "":
		"inoven":
			var it := thing(w[1])
			for o in k.items:                                    # one that lies there on its own
				if o.kind == w[1] and not (o is Food and o.on_body) and not o in oven().lying():
					it = o
			it.shelve(false)
			var to: Variant = oven().roaster.place_for(it, oven().room.to_global(Vector3(float(w[2]), 0, float(w[3]))))
			print("SEE place ", to)
			if to != null:
				k.claim(it)
				oven().lay(it, to)
			await get_tree().create_timer(0.3).timeout
			print("SEE lies ", it.kind, it.id, oven().room.to_local(it.global_position), it.shelved, it.visible, it is Limb and (it as Limb).homing > 0.0)
		"bakeon":
			for i in int(float(w[1]) / 0.5):
				for it in oven().lying():
					for x: Food in ((it as Animal).here() if it is Animal else [it]):
						oven().roaster.bake(x, 0.5)
		"inpot":
			var v := thing(w[2])
			(k.get_node("Liquids") as Liquids).brews[v.id] = Brew.new({water = float(w[3])} if float(w[3]) > 0.0 else {}, 95.0)
			await get_tree().create_timer(0.3).timeout
			await _drop(w[1], v, float(w[4]) if w.size() > 4 else 0.6)
		"drop":
			await _drop(w[1], thing(w[2]), 0.6)
		"tell":
			for it in k.items:
				if it is Animal and (it.inside or it in oven().lying()):
					for x: Limb in (it as Animal).here():
						print("PART %s %d %s in %s at %.3f %.3f %.3f soft %.3f done %.3f brown %.3f" % [w[1], x.id, x.kind, it.inside.kind if it.inside else "oven", it.global_position.x, it.global_position.y, it.global_position.z, x.soft(), Morsels.at(k).of(x).done, x.by_crust()[1]])
		"boil":
			var v := thing(w[1])
			var l := k.get_node("Liquids") as Liquids
			var all := Morsels.at(k)
			for i in int(float(w[2]) / 0.5):
				l.brews[v.id].heat = 99.0
				all.now += 0.5
				all._in_pots(0.5)
				l.stew.step(0.5)
		"off":
			for it in k.items:
				if it is Limb and it.kind == w[1] and it.on_body:
					k.get_node("Cuts").take_off(it)
					break
		"ocam", "vcam":
			var at := oven().room.global_transform if w[0] == "ocam" else thing(w[1]).global_transform
			var i := 1 if w[0] == "ocam" else 2
			var p := at * Vector3(float(w[i]), float(w[i + 1]), float(w[i + 2]))
			var q := at * Vector3(float(w[4]), float(w[5]), float(w[6])) if i == 1 else Vector3(at.origin.x, k.rim_of(thing(w[1])) - 0.05, at.origin.z)
			await super("cam %f %f %f %f %f %f %s" % [p.x, p.y, p.z, q.x, q.y, q.z, w[7] if i == 1 else w[5]])
		"hand":
			k.flat._spot = Vector3.INF
			k.flat._start_take(thing(w[1]))
			await get_tree().create_timer(1.0).timeout
		"level":
			var v := thing(w[1])
			await _look(func() -> Vector3: return Vector3(v.global_position.x, ((k.get_node("Liquids") as Liquids).tops[v.id] as Surface).high, v.global_position.z), 0.4)
		_:
			await super(c)


func _drop(kind: String, v: Item, yaw: float) -> void:
	var a := thing(kind)
	main.kitchen.claim(a)
	a.shelve(false)
	if a is Animal:
		a.global_transform = AnimalPots.over(a as Animal, v, Basis(Vector3.UP, yaw), main.kitchen.rim_of(v))
		(main.kitchen.get_node("Animals") as Animals).put_down(a)
	else:
		a.global_position = v.global_position + Vector3.UP * (main.kitchen.rim_of(v) - v.global_position.y + 0.05)
	await get_tree().create_timer(1.2).timeout
