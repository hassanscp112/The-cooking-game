extends "res://tests/play.gd"
## The same little script as play.gd, with more words for the mortar:
##   mortar KIND N            so many of them fall into it (KIND: see Crush.KINDS)
##   bed [VESSEL]             what is in there, as numbers
##   into CAM                 a camera right over a vessel: into VESSEL [HEIGHT] [DISTANCE]
##   pound N, grind TURNS     hits and circles without a hand
##   stand, at X Z [S]        at my table; look at a place on it
##   lump VESSEL ML           some of what is in the mortar falls into another vessel
##   chop KIND TIMES VESSEL   one of it, cut again and again by itself, falls into a vessel
##   liquid VESSEL WHAT ML    poured in from above
##   dish VESSEL              what the judges would read about it
##   sauce VESSEL TURNS       the spoon turns in it without a hand
##   things                   what there is, with its numbers
##   lay KIND X Z             one more of it on my table
##   nth KIND                 the newest one of it, called KIND#it from now on
##   cost                     what the busy scripts take


var _loud := {}                                               # what goes on -> how loud it got

func _process(dt: float) -> void:
	super._process(dt)
	for k: String in Sfx._going:
		_loud[k] = snappedf(maxf(_loud.get(k, 0.0), Sfx._going[k].now), 0.01)


func part() -> Mortars:
	return main.kitchen.get_node("Mortars")


var _nth := 0


func _do(c: String) -> void:
	c = c.replace("#it", "#%d" % _nth)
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
			print("BED %s pieces %d fine %s raw %s wets %s over %s wet %.2f mill %.2f all fine %.2f volume %.1f ml colour %s" % [m.vessel.kind, m.grains.size(), m.fine, m.raw, m.wets, m.over, m.wetness(), m.mill, m.fineness(), m.volume(), m.colour().to_html(false)])
		"stand":                                             # stand [X]: at my table, so far to the right of its middle
			var t := main.kitchen.bring_table(Mortars.SPOT)
			var q := t.out(-Vector2(float(w[1]) if w.size() > 1 else 0.0, t.half.y + 0.40))
			await super._do("go %f %f" % [q.x, q.y])
			await _do("at 0 0.1")
		"at":                                                # at X Z [S]: look at a place on my table
			var t := main.kitchen.bring_table(Mortars.SPOT)
			var q := t.out(-Vector2(float(w[1]), float(w[2])))
			await super._do("to %f %f %f %s" % [q.x, t.top, q.y, w[3] if w.size() > 3 else "0.35"])
		"chop":
			var v := thing(w[3])
			var k := main.kitchen
			var at := v.global_position + Vector3.UP * 0.5
			var o := k.make(w[1], k.new_id(), Transform3D(Basis(), at)) as Food
			o.freeze = true
			var all: Array[Food] = [o]
			seed(5)
			for n in int(w[2]):                              # always the biggest one
				all.sort_custom(func(a: Food, b: Food) -> bool: return a.volume() > b.volume())
				var half: Array = all[0].box()
				var i := (half[0] as Vector3).max_axis_index()
				var side: Vector3 = all[0].global_basis * (half[1] as Basis)[i]
				var pc: Food = k.get_node("Cuts").part(all[0], side, all[0].global_transform * all[0].heart() + side * randf_range(-0.002, 0.002))
				if pc:
					pc.freeze = true
					all.append(pc)
			for n in all.size():
				var a := n * 2.4
				all[n].freeze = false
				all[n].global_position = v.global_position + Vector3(cos(a) * 0.035, 0.10 + 0.022 * n, sin(a) * 0.035)
				all[n].linear_velocity = Vector3.ZERO
			print("CHOPPED ", all.size())
		"liquid":
			part().pour_in(thing(w[1]), {w[2]: float(w[3])}, 18.0, thing(w[1]).global_position + Vector3(0.02, 0.05, 0.0))
		"drip":                                              # drip VESSEL WHAT ML TIMES: a little, work it in, a little ...
			for n in int(w[4]):
				await _do("liquid %s %s %s" % [w[1], w[2], w[3]])
				await _do("grind 1.5")
		"dish":
			var d := Dish.of(main.kitchen, thing(w[1]))
			for n: String in ["colour", "parts"]:
				d.erase(n)
			print("DISH ", d)
		"mix":
			print("MIX ", part().mix_of(thing(w[1])))
		"sauce":
			var v := thing(w[1])
			var m := part().bed(v)
			var r := m.reach * 0.42
			var was := Vector2(r, 0)
			var many := int(float(w[2]) * 24)
			for n in many:
				var to := Vector2.from_angle(TAU * n / 24.0) * r * (0.45 + 0.55 * absf(sin(n * 0.11)))
				part().draw(v, was, to, Mortars.FOLD)
				was = to
				if n % 2 == 0:
					await get_tree().process_frame
			print("SAUCE wet %.2f runs %.2f seized %.2f whipped %.2f split %.2f" % [m.wetness(), m.runs(), m.seized(), m.whipped(), m.split])
		"heights":                                           # across the middle, millimetres
			var m := part().bed(thing(w[1]))
			var t := ""
			for z in range(3, m.N - 3, 2):
				for x in m.N:
					t += "%4d" % roundi(m.h[x + z * m.N] * 10000.0)
				t += "\n"
			print("run %d slope %s\n%s" % [m._run, m._slope(), t])
		"lump":                                              # lump VESSEL ML: some of what is in the mortar falls into it
			var got := part().bed(thing("stone_mortar")).scoop(float(w[2]))
			var v := thing(w[1])
			part().crumbs.fly(part().loads.as_lump(got), v.global_position + Vector3(0, 0.15, 0), Vector3.ZERO, part().bed(v))
		"lay":                                               # lay KIND X Z: one more of it on my table
			var t := main.kitchen.bring_table(Mortars.SPOT)
			var q := t.out(-Vector2(float(w[2]), float(w[3])))
			main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(Vector3.UP, 0.6), Vector3(q.x, t.top + 0.03, q.y)))
			await _do("nth " + w[1])
		"sounds":                                            # what has been heard so far, and what is heard right now
			print("SOUNDS ", " ".join(Sfx._last.keys()), " | loudest:", _loud)
			Sfx._last.clear()
			_loud.clear()
		"coat":
			for k_ in ["stone_pestle", "mixing_spoon"]:
				var c_ := Coat.of(thing(k_))
				print("COAT ", k_, " ", c_.amount, " want ", c_._want, " tone ", c_._tone, " goal ", c_._goal)
			print("COLOUR ", part().bed(thing("stone_mortar")).colour())
		"things":
			var t := ""
			for it in main.kitchen.items:
				t += " %d:%s" % [it.id, it.kind]
			print("THINGS", t)
		"nth":                                               # nth KIND: the newest one of it, from now on called KIND#it
			_nth = -1
			for it in main.kitchen.items:
				_nth += 1 if it.kind == w[1] else 0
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
			await super._do("cam %f %f %f %f %f %f 36" % [p.x, p.y + (float(w[2]) if w.size() > 2 else 0.42), p.z - (float(w[3]) if w.size() > 3 else 0.2), p.x, p.y + 0.04, p.z])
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
