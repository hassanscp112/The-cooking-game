class_name PlateWords
extends RefCounted
## Words about plates for the tests that play a station by themselves: play.gd, play_pan.gd, play_noodles.gd and play_fish.gd beside this file.
##   plate left|right       a plate is in that hand
##   plateat X Y Z          or stands there
##   plateby NAME [FAR]     or stands on the same table as this, where there is room, as near to the cook as it gets
##   onto NAME KIND [DX DZ] a new thing of this kind falls on that
##   cooked new|NAME BROWN  as if the fire had had it
##   flip new|NAME          on its other side
##   blind 1|0              nothing is drawn: a minute of cooking goes by quickly
##   upto NAME [S]          stands before it where its cook stands, and looks at its middle
##   on_plate               what lies on every plate that isn't in the pile, and what somebody who eats it would say
##   handful WHICH          stands before this roll of shawarma (0 the lying one, 1 the tower) and looks at the meat in its pan
##   quarters               the pizza is cut in four
##   asks WORD              what is in both hands, what a press would do here, and to what


## one of these words was said: true. Otherwise the test's own words are meant
static func did(run: Node, c: String) -> bool:
	var w := c.split(" ", false)
	var k: Kitchen = run.main.kitchen
	match w[0] if w else "":
		"plate":
			var p := _pile(k)
			var h: Hand = k.my_cook().hands[1 if w[1] == "left" else 0]
			k.grab(h, p, p.easy_grip(h.side, Vector3.ZERO, Vector3(0, 0.3, 1)))
			await run.get_tree().create_timer(0.4).timeout
		"plateat":
			var p := _pile(k)
			p.global_transform = Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3])))
			p.reset_physics_interpolation()
		"plateby":
			var by: Item = run.thing(w[1])
			var p := _pile(k)
			var best := Vector3.INF
			var me := k.my_cook().place
			for r: float in [0.24, 0.30, 0.36, 0.44]:
				for i in 24:
					var q := Vector2(by.global_position.x, by.global_position.z) + Vector2.from_angle(TAU * i / 24.0) * maxf(r, by.wide() + 0.16)
					var high := k.top_at(q)
					if high < 0.35 or k.items.any(func(o: Item) -> bool: return o != p and o.visible and Vector2(o.global_position.x - q.x, o.global_position.z - q.y).length() < 0.15 + o.round_part() and absf(o.global_position.y - high) < 0.3):
						continue
					if range(8).any(func(n: int) -> bool: return absf(k.top_at(q + Vector2.from_angle(n * TAU / 8.0) * 0.15) - high) > 0.02):
						continue
					if best == Vector3.INF or q.distance_to(me) < Vector2(best.x, best.z).distance_to(me):
						best = Vector3(q.x, high + 0.002, q.y)
			print("ASK the plate stands at ", best)
			if best != Vector3.INF:
				p.global_transform = Transform3D(Basis(), best)
				p.reset_physics_interpolation()
		"onto":                                                # onto NAME KIND [DX DZ]: a new one falls on that
			var on: Item = run.thing(w[1]) if w[1] != "plate" else k.items.filter(func(o: Item) -> bool: return o.kind == "dinner_plate" and not Plates.at(k).piled(o)).front()
			k.make(w[2], k.new_id(), Transform3D(Basis(), on.global_transform * (on.shapes_middle() + Vector3(float(w[3]) if w.size() > 3 else 0.0, 0.10, float(w[4]) if w.size() > 4 else 0.0))))
		"cooked":                                              # cooked new|NAME BROWN: as if the fire had had it
			var it: Item = k.items.back() if w[1] == "new" else run.thing(w[1])
			Morsels.at(k).tell(it, {done = 0.7, brown = float(w[2]), how = "grill", heat = 75.0})
		"blind":                                               # blind 1|0: nothing is drawn, so a minute of cooking goes by quickly
			RenderingServer.render_loop_enabled = w[1] == "0"
			for i in 4:
				await run.get_tree().process_frame
		"flip":                                                # flip new|NAME: on its other side
			var it: Item = k.items.back() if w[1] == "new" else run.thing(w[1])
			it.global_transform = Transform3D(Basis(Vector3.RIGHT, PI) * it.global_basis, it.global_transform * it.shapes_middle() + Vector3.UP * 0.03 - Basis(Vector3.RIGHT, PI) * it.global_basis * it.shapes_middle())
		"upto":                                                # "plate" is the one that isn't in the pile, "new" what was made last
			var it: Item = k.items.back() if w[1] == "new" else run.thing(w[1]) if w[1] != "plate" else k.items.filter(func(o: Item) -> bool: return o.kind == "dinner_plate" and not Plates.at(k).piled(o)).front()
			if it == null:
				print("ASK there is no ", w[1])
				return true
			var mid := it.global_transform * it.shapes_middle()
			var me := k.my_cook()
			var far := Vector2(me.place.x - mid.x, me.place.y - mid.z)
			if far.length() > 0.75:
				me.place = Vector2(mid.x, mid.z) + far.normalized() * 0.68
			await run._look(func() -> Vector3: return it.global_transform * it.shapes_middle() if is_instance_valid(it) else mid, float(w[2]) if w.size() > 2 else 0.4)
			await run.get_tree().create_timer(0.1).timeout
		"on_plate":
			for p: Item in k.items.filter(func(o: Item) -> bool: return o.kind == "dinner_plate" and not Plates.at(k).piled(o)):
				var d := Dish.of(k, p)
				print("PLATE ", "held " if p.holders else "stands ", p.global_position.snappedf(0.01), " has ", (p.cargo if p.cargo else k.riders(p)).map(func(o: Item) -> String: return o.kind),
					" dish ", d.get("what", "-"), " ", d.get("word", ""), " bad '", d.get("bad", ""), "' ", roundi(d.get("grams", 0.0)), " g, of ", d.get("kinds", {}), " wanted ", k.get_node("Guests")._good(p))
		"handful":                                             # handful WHICH: stands before this roll of shawarma and looks at the meat in its pan
			var seat: Shawarma.Seat = (k.get_node("Shawarma") as Shawarma).seats[int(w[1])]
			var to := seat.pan.global_position
			var me := k.my_cook()
			me.place = Vector2(to.x, to.z) + (me.place - Vector2(to.x, to.z)).normalized() * 0.66
			await run._look(func() -> Vector3: return (k.get_node("Shawarma") as Shawarma).best_in(seat, seat.pan.global_position), 0.5)
		"quarters":                                            # the pizza is cut, twice through its middle
			var all: Array[Item] = []
			all.assign(k.items.filter(func(o: Item) -> bool: return o is Dough and (k.get_node("Pizzas") as Pizzas).all.has(o.id)))
			var mid := all[0].global_position
			for way: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				(k.get_node("Pizzas") as Pizzas).cut(all, mid, way)
				await run.get_tree().create_timer(0.3).timeout
				all.assign(k.items.filter(func(o: Item) -> bool: return o is PizzaSlice))
		"asks":
			var f := k.flat
			print("ASK ", " ".join(w.slice(1)), ": hands ", k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"), " job '", f.job, "' over ",
				f.over.kind if is_instance_valid(f.over) else "-", " line '", Deeds.line(f.job, Names.of(f.over) if is_instance_valid(f.over) else ""), "' sees ", f._hit.get("collider"))
		_:
			return false
	return true


static func _pile(k: Kitchen) -> Item:
	return Plates.at(k).own().filter(func(o: Item) -> bool: return Plates.at(k).piled(o)).back()
