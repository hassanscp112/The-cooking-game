extends "res://tests/play.gd"
## Plays the breads for the oven for pictures and films. More commands than tests/play.gd has:
##   oven HOT BURNS, ospot X Y Z [S]                     how hot it is, and a look at a place in it
##   raw X Z GRAMS LONG [DEGREES] [slant|leaf|long N]    dough in its shape on the table, risen
##   loaves                                              the same in one line, for scripts with several players
##   the name "big" means the heaviest of them
##   ocam X Y Z TX TY TZ FOV                             like cam, seen from the oven's floor
##   lapse PICTURES EVERY                                a film in which time runs: one picture of so many
##   fried X Z                                           a smashed patty straight from the iron
##   ripe X Z GRAMS LONG BROWN                           a bread out of the oven, 0.1 pale, 0.3 golden, 0.6 dark
##   lump X Z GRAMS KNEADED FLOURY                       a piece of dough on the table that has been worked so far, 0 to 1
##   breads                                              how the breads are, one line each


func thing(n: String) -> Item:
	if n != "big":
		return super(n)
	var out: Item = null
	for it in main.kitchen.items:
		if (it is Loaf or it is ShapedDough) and (out == null or it.mass > out.mass):
			out = it
	return out


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"raw":
			var s: ShapedDough = main.kitchen.get_node("Bakery").sticks.rope(Vector3(float(w[1]), 0.89, float(w[2])), float(w[3]), float(w[4]), float(w[5]) if w.size() > 5 else 0.0)
			s.long = maxf(float(w[4]), s.ball())
			s.sat = 1.0
			s.puff = 0.9
			if w.size() > 7:
				s.scored(ShapedDough.score(w[6], int(w[7])))
				s.opened = 1.0
			s.fit()
			s.look()
		"ripe":
			main.kitchen.get_node("Bakery").loaves.ready_made(Vector3(float(w[1]), 0.885 if float(w[1]) > 3.0 else Kitchen.TOP + 0.005, float(w[2])), float(w[3]), float(w[4]), 0.9, 1.0, float(w[5]), 20.0, {slits = ShapedDough.score("slant", 3), opened = 1.0} if float(w[3]) > 200.0 else {})
		"lump":
			await super("bit %s 0.89 %s %s" % [w[1], w[2], w[3]])
			var d := main.kitchen.items.filter(func(i: Item) -> bool: return i is Dough).back() as Dough
			d.kneaded = float(w[4])
			d.floury = float(w[5])
			d._dirty = true
		"oven":
			var o: Oven = main.kitchen.get_node("Oven")
			o.hot = float(w[1])
			o.hearth.flame = float(w[2])
			o.hearth.embers = maxf(o.hearth.embers, 0.7)
		"ospot":
			var room: Node3D = main.kitchen.get_node("Oven").room
			await _look(func() -> Vector3: return room.to_global(Vector3(float(w[1]), float(w[2]), float(w[3]))), float(w[4]) if w.size() > 4 else 0.35)
		"peel":                                             # it is in the hand
			var p := thing("peel") as Peel
			main.kitchen.my_cook().place = Places.stand("end_left") + Vector2(0, 0.52)
			p.lean()
			await get_tree().create_timer(0.2).timeout
			main.kitchen.flat._start_take(p)
			await get_tree().create_timer(1.2).timeout
		"known":                                            # no more pictures about how to move
			for n in ["take", "score", "put", "slice", "roll", "pull"]:
				main.kitchen.flat.done[n] = true
		"ocam":
			var room: Node3D = main.kitchen.get_node("Oven").room
			var a := room.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			var b := room.to_global(Vector3(float(w[4]), float(w[5]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [a.x, a.y, a.z, b.x, b.y, b.z, w[7]])
		"lapse":
			for i in int(w[1]):
				await super("film 1")
				await get_tree().process_frame
				await super("film 0")
				for j in int(w[2]) - 1:
					await get_tree().process_frame
		"fried":
			var k := main.kitchen
			var p := k.make("patty", k.new_id(), Transform3D(Basis(Vector3.UP, 0.7), Vector3(float(w[1]), 0.885, float(w[2])))) as Patty
			p.set_boss(k.me())
			k.get_node("Burger")._mixed(p, Mix.new({beef = 80.0, tail_fat = 9.0}, 1.0, 0.6))
			p.high = 0.0095
			p.rag = 1.0
			p.lace = 0.012
			p.reshape()
			p.warm = 1.0
			p.look(1.0, PackedFloat32Array([0.6, 0.6, 0.6, 0.6, 0.6, 0.6]))
			Morsels.at(k).tell(p, {done = 1.0, brown = 0.6, how = "pan", heat = 82.0})
		"loaves":
			var t: Dictionary = main.kitchen.get_node("Bakery").loaves.told()
			for it in main.kitchen.items:
				if it is ShapedDough:
					t["slits %d" % it.id] = [it.slits.size(), snappedf(it.global_position.x, 0.01), snappedf(it.global_position.z, 0.01)]
				elif it is Loaf:
					t["slits %d" % it.id] = [it.made.slits.size()]
			print("LOAVES ", JSON.stringify(t))
		"breads":
			for it in main.kitchen.items:
				if it is Loaf or it is ShapedDough:
					var b: Crusting = it.baking
					print("BREAD %d %s at %s baked %s heart %.2f skin %.2f %s" % [it.id, it.kind, it.global_position.snappedf(0.001), b.sum_up(), b.heart, b.skin, "in the oven" if it.shelved else ""])
		_:
			await super(c)
