extends "res://tests/play.gd"
## The same little script as play.gd, with more words for the mortar:
##   mortar KIND N            so many of them fall into it (KIND: see Crush.KINDS)
##   bed [VESSEL]             what is in there, as numbers
##   into CAM                 a camera right over a vessel: into VESSEL [HEIGHT] [DISTANCE]
##   pound N, grind TURNS     hits and circles without a hand
##   stand, at X Z [S]        at my table; look at a place on it
##   lump VESSEL ML           some of what is in the mortar falls into another vessel
##   cost                     what the busy scripts take


func part() -> Mortars:
	return main.kitchen.get_node("Mortars")


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"mortar":
			var v := thing(w[3] if w.size() > 3 else "stone_mortar")
			var k: Dictionary = Crush.KINDS[w[1]]
			for i in int(w[2]):
				var g := part().crumbs.make(w[1], k.shape, k.size * randf_range(0.88, 1.12), k.one)
				g.b = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
				var a := randf() * TAU
				part().crumbs.fly(g, v.global_position + Vector3(cos(a) * 0.04, 0.20 + 0.01 * i, sin(a) * 0.04) * Vector3(sqrt(randf()), 1, sqrt(randf())), Vector3.ZERO, part().bed(v))
		"bed":
			var m := part().bed(thing(w[1] if w.size() > 1 else "stone_mortar"))
			print("BED %s pieces %d fine %s raw %s wets %s over %s wet %.2f mill %.2f all fine %.2f volume %.1f ml" % [m.vessel.kind, m.grains.size(), m.fine, m.raw, m.wets, m.over, m.wetness(), m.mill, m.fineness(), m.volume()])
		"stand":                                             # at my table
			var t := main.kitchen.bring_table(Mortars.SPOT)
			var q := t.out(Vector2(0, t.half.y + 0.40))
			await super._do("go %f %f" % [q.x, q.y])
			await _do("at 0 0.1")
		"at":                                                # at X Z [S]: look at a place on my table
			var t := main.kitchen.bring_table(Mortars.SPOT)
			var q := t.out(Vector2(float(w[1]), float(w[2])))
			await super._do("to %f %f %f %s" % [q.x, t.top, q.y, w[3] if w.size() > 3 else "0.35"])
		"heights":                                           # across the middle, millimetres
			var m := part().bed(thing(w[1]))
			var t := ""
			for z in range(3, m.N - 3, 2):
				for x in m.N:
					t += "%3d" % roundi(m.h[x + z * m.N] * 1000.0)
				t += "\n"
			print("run %d slope %s\n%s" % [m._run, m._slope(), t])
		"lump":                                              # lump VESSEL ML: some of what is in the mortar falls into it
			var got := part().bed(thing("stone_mortar")).scoop(float(w[2]))
			var v := thing(w[1])
			part().crumbs.fly(part().loads.as_lump(got), v.global_position + Vector3(0, 0.15, 0), Vector3.ZERO, part().bed(v))
		"job":
			var h_: Item = main.kitchen.flat.hand().held
			if h_ == null and w.size() > 1:
				h_ = thing(w[1])
			if h_:
				var l_: Node = main.kitchen.get_node("Liquids")
				print("POURS ", main.kitchen.ask("pours", h_), " ", l_.brews[h_.id].parts if l_.brews.has(h_.id) else "no brew", " ", Hollow.of(h_), " vessel ", l_._vessels.has(h_))
			print("JOB ", main.kitchen.flat.job, " over ", main.kitchen.flat.over, " held ", main.kitchen.flat.hand().held)
		"into":
			var p := thing(w[1]).global_position
			await super._do("cam %f %f %f %f %f %f 36" % [p.x, p.y + (float(w[2]) if w.size() > 2 else 0.42), p.z + (float(w[3]) if w.size() > 3 else 0.2), p.x, p.y + 0.04, p.z])
		"pound":
			var v := thing("stone_mortar")
			var m := part().bed(v)
			var at := Vector2.ZERO
			for i in int(w[1]):
				at = m.whole_one(at).limit_length(m.reach - 0.044)
				part().strike(v, at, 0.8)
				await get_tree().create_timer(0.3).timeout
		"grind":
			var v := thing("stone_mortar")
			var at := Vector2(0.03, 0)
			for i in int(float(w[1]) * 24):
				var to := Vector2.from_angle(TAU * i / 24.0) * (0.03 + 0.012 * sin(i * 0.21))
				part().rub(v, at, to, 1.0)
				at = to
				await get_tree().process_frame
		"cost":
			var m := part().bed(thing("stone_mortar"))
			for g in m.grains:
				g.still = 0
			var out := {}
			for n: String in ["_roll", "_settle", "_show"]:
				m._dirty = true
				m._dyed = true
				m._run = 9999
				var t := Time.get_ticks_usec()
				for i in 20:
					m._dirty = true
					m._dyed = true
					match n:
						"_roll": m._roll(0.016)
						"_settle": m._settle()
						"_show": m._show()
				out[n] = (Time.get_ticks_usec() - t) / 20000.0
			var t := Time.get_ticks_usec()
			m.strike(0.01, 0.01, 0.8, 5)
			out.strike = (Time.get_ticks_usec() - t) / 1000.0
			t = Time.get_ticks_usec()
			m.rub(Vector2(0.01, 0.01), Vector2(0.018, 0.01), 0.8, 5)
			out.rub = (Time.get_ticks_usec() - t) / 1000.0
			print("COST ms with %d pieces " % m.grains.size(), out)
		_:
			await super._do(c)
