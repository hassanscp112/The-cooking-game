extends "res://tests/roast_try.gd"
## Plays the tannour by itself for pictures and films. More commands:
##   jar X Y Z TX TY TZ FOV (a view in the jar's own space), wall ANGLE HIGH GOOD (a bread sticks there at once), bakes TIMES, tan (what is known)


var _lump: Dough


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	var t := Tannour.at(k)
	match w[0] if w else "":
		"jar":
			var a := t.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			var b := t.to_global(Vector3(float(w[4]), float(w[5]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [a.x, a.y, a.z, b.x, b.y, b.z, w[7]])
		"wall":
			var b := raw(k, t.global_transform * Tannour.on_wall(float(w[1]), float(w[2]), 0.0, 0.05))
			t.cushion.lay(b)
			t.slap(t.cushion, float(w[1]), float(w[2]), 0.0 if float(w[3]) > 0.4 else 0.3, float(w[3]))
		"onit":                                             # a raw one on the cushion
			t.cushion.lay(raw(k, t.cushion.global_transform))
		"onhook":
			for i in int(w[1]):
				t.hook.lay(raw(k, t.hook.global_transform))
		"lump":                                             # lump GRAMS X Z: a kneaded dough on the table there
			_lump = lump(k, float(w[1]), Vector2(float(w[2]), float(w[3])))
			print("SEE lump r %.3f tall %.4f" % [_lump.radius, _lump.tall])
		"lumps":
			for it in k.items:
				if it is Dough and it.global_position.y > 0.7 and it.global_position.distance_to(t.global_position) < 2.2:
					print("SEE dough %d g %.0f r %.3f tall %.4f at %.2v" % [it.id, it.grams(), it.radius, it.tall, it.global_position])
				elif it is Flatbread and it.mix:
					print("SEE bread %d g %.0f half %.3v thick %.4f at %.3v how %s inside %s held %d shelved %s bent %.2v turning %.2f" % [it.id, it.grams, it.half, it.thick, it.global_position, it.how, it.inside.kind if it.inside else "-", it.holders.size(), it.shelved, it.bent, it.turning])
		"onlump":                                           # looks at that dough
			var at := _lump.global_position + Vector3.UP * 0.02 if is_instance_valid(_lump) else Vector3.ZERO
			await _look(func() -> Vector3: return at, float(w[1]) if w.size() > 1 else 0.3)
		"jto":                                              # jto X Y Z S: looks at a place in the jar's own space
			var at := t.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			await _look(func() -> Vector3: return at, float(w[4]) if w.size() > 4 else 0.3)
		"jwall":                                            # jwall ANGLE HIGH S: looks at a place on its wall
			var at := t.global_transform * Tannour.on_wall(float(w[1]), float(w[2])).origin
			await _look(func() -> Vector3: return at, float(w[3]) if w.size() > 3 else 0.3)
		"same":                                             # same WHEN: all there is to compare with my friends
			var out_ := {hot = t.hot, wall = {}, cushion = t.cushion.bread.id if t.cushion.bread else -1, hook = t.hook.breads.map(func(b: Flatbread) -> int: return b.id), breads = {}, doughs = []}
			for s in t.on:
				out_.wall[str(s.bread.id)] = [s.at, s.high, s.tilt, s.falls >= 0.0]
			for it in k.items:
				if it is Flatbread and it.mix:
					var o: Baking = it.own_baking()
					var p: Vector3 = it.global_position
					out_.breads[str(it.id)] = [o.mean(o.done, 1), o.mean(o.spot, 1), o.mean(o.ground, 1), p.x, p.y, p.z, it.grams, it.half.x, it.thick]
				elif it is Dough and it.global_position.y > 0.7:
					out_.doughs.append(it.id)
			var o_: Oven = k.get_node("Oven")
			out_.oven = {}
			for it in o_.lying():
				var p := o_.room.to_local(it.global_position)
				out_.oven[str(it.id)] = [p.x, p.y, p.z]
			print("SAME %s %s" % [w[1], JSON.stringify(out_)])
		"ospot":                                            # ospot X Y Z S: looks at a place in the oven
			var in_ := Vector3(float(w[1]), float(w[2]), float(w[3]))
			await _look(func() -> Vector3: return k.get_node("Oven").room.to_global(in_), float(w[4]) if w.size() > 4 else 0.35)
		"bakes":
			Tannour.haste = float(w[1])
		"tan":
			for s in t.on:
				var o := s.bread.own_baking()
				print("SEE bread %d at %.2f %.2f secs %.1f falls %.2f done %.2f %.2f spot %.2f %.2f ground %.2f %.2f blow %.2f" % [s.bread.id, s.at, s.high, s.secs, s.falls, o.mean(o.done, 0), o.mean(o.done, 1), o.mean(o.spot, 0), o.mean(o.spot, 1), o.mean(o.ground, 0), o.mean(o.ground, 1), s.bread.blow])
			print("SEE tannour hot %.2f cushion %s hook %d" % [t.hot, t.cushion.bread, t.hook.breads.size()])
		_:
			await super(c)


## a kneaded dough on the table there
static func lump(k: Kitchen, g: float, at: Vector2) -> Dough:
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), Vector3(at.x, k.table_at(at).top + 0.001, at.y))) as Dough
	d.new = false
	d.mix = {flour = g * 0.61, water = g * 0.38, "~salt" = g * 0.01}
	d.kneaded = 0.8
	d.floury = 0.4
	d._weigh(d.grams() / Dough.DENSE * 1e-6)
	d._wet = d.wet()
	d._new_body()
	d._specks()
	d._dirty = true
	return d


static func raw(k: Kitchen, at: Transform3D, wide := 0.145, grams := 250.0) -> Flatbread:
	var b := k.make("flatbread", k.new_id(), at) as Flatbread
	var rim := PackedByteArray()
	for i in 72:
		var a := TAU * i / 72.0
		rim.append(int(wide * (1.0 + 0.03 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 5.0)) / 0.20 * 255.0))
	b.becomes({rim = rim, thick = 0.0036, grams = grams, mix = {flour = 150.0, water = 90.0, "~salt" = 2.5}, kneaded = 0.8, floury = 0.6})
	return b
