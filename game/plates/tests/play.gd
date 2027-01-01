extends "res://tests/oven_try.gd"
## Plays every station up to its plate, see tests/play.gd and what it extends (oven, pizza, roast). More commands:
##   plate left|right       a plate is in that hand
##   plateat X Y Z          or stands there
##   on_plate               what lies on every plate that isn't in the pile, and what somebody who eats it would say
##   ask WORD               what is in both hands, what a press would do here, and to what

func _plates() -> Array:
	return main.kitchen.items.filter(func(o: Item) -> bool: return o.kind == "dinner_plate" and not Plates.at(main.kitchen).piled(o))


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	match w[0] if w else "":
		"plate":
			var p := Plates.at(k).own().filter(func(o: Item) -> bool: return Plates.at(k).piled(o)).back() as Item
			var h: Hand = k.my_cook().hands[1 if w[1] == "left" else 0]
			k.grab(h, p, p.easy_grip(h.side, Vector3.ZERO, Vector3(0, 0.3, 1)))
			await get_tree().create_timer(0.4).timeout
		"plateat":
			var p := Plates.at(k).own().filter(func(o: Item) -> bool: return Plates.at(k).piled(o)).back() as Item
			p.global_transform = Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3])))
			p.reset_physics_interpolation()
		"at":                                                # at NAME [S]: stands before it where its cook stands, and looks at its middle
			var it := thing(w[1])
			if it == null:
				print("ASK there is no ", w[1])
				return
			var mid := it.global_transform * it.shapes_middle()
			var me := k.my_cook()
			var far := Vector2(me.place.x - mid.x, me.place.y - mid.z)
			if far.length() > 0.75:
				me.place = Vector2(mid.x, mid.z) + far.normalized() * 0.68
			await _look(func() -> Vector3: return it.global_transform * it.shapes_middle() if is_instance_valid(it) else mid, float(w[2]) if w.size() > 2 else 0.4)
			await get_tree().create_timer(0.1).timeout
		"on_plate":
			for p: Item in _plates():
				var d := Dish.of(k, p)
				print("PLATE ", "held " if p.holders else "stands ", p.global_position.snappedf(0.01), " has ", (p.cargo if p.cargo else k.riders(p)).map(func(o: Item) -> String: return o.kind),
					" dish ", d.get("what", "-"), " ", d.get("word", ""), " bad '", d.get("bad", ""), "' ", roundi(d.get("grams", 0.0)), " g, of ", d.get("kinds", {}), " wanted ", k.get_node("Guests")._good(p))
		"ask":
			var f := k.flat
			print("ASK ", " ".join(w.slice(1)), ": hands ", k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"), " job '", f.job, "' over ", f.over.kind if is_instance_valid(f.over) else "-", " line '", Deeds.line(f.job, Names.of(f.over) if is_instance_valid(f.over) else ""), "'")
		_:
			await super(c)
