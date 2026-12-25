extends "res://tests/play.gd"
## Plays the breads for the oven for pictures and films. More commands than tests/play.gd has:
##   oven HOT BURNS, ospot X Y Z [S]                     how hot it is, and a look at a place in it
##   raw X Z GRAMS LONG [DEGREES] [slant|leaf|long N]    dough in its shape on the table, risen
##   loaves                                              the same in one line, for scripts with several players
##   the name "big" means the heaviest of them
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
		"oven":
			var o: Oven = main.kitchen.get_node("Oven")
			o.hot = float(w[1])
			o.burns = float(w[2])
		"ospot":
			var room: Node3D = main.kitchen.get_node("Oven").room
			await _look(func() -> Vector3: return room.to_global(Vector3(float(w[1]), float(w[2]), float(w[3]))), float(w[4]) if w.size() > 4 else 0.35)
		"peel":                                             # it is in the hand
			var p := thing("peel") as Peel
			main.kitchen.my_cook().place = Vector2(2.72, 0.1)
			p.lean()
			await get_tree().create_timer(0.2).timeout
			main.kitchen.flat._start_take(p)
			await get_tree().create_timer(1.2).timeout
		"known":                                            # no more pictures about how to move
			for n in ["take", "score", "put", "slice", "roll", "pull"]:
				main.kitchen.flat.done[n] = true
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
