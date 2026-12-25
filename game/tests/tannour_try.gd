extends "res://tests/roast_try.gd"
## Plays the tannour by itself for pictures and films. More commands:
##   jar X Y Z TX TY TZ FOV (a view in the jar's own space), wall ANGLE HIGH GOOD (a bread sticks there at once), bakes TIMES, tan (what is known)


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
		"bakes":
			Tannour.haste = float(w[1])
		"tan":
			for s in t.on:
				var o := s.bread.own_baking()
				print("SEE bread %d at %.2f %.2f secs %.1f falls %.2f done %.2f %.2f spot %.2f %.2f ground %.2f %.2f blow %.2f" % [s.bread.id, s.at, s.high, s.secs, s.falls, o.mean(o.done, 0), o.mean(o.done, 1), o.mean(o.spot, 0), o.mean(o.spot, 1), o.mean(o.ground, 0), o.mean(o.ground, 1), s.bread.blow])
			print("SEE tannour hot %.2f cushion %s hook %d" % [t.hot, t.cushion.bread, t.hook.breads.size()])
		_:
			await super(c)


static func raw(k: Kitchen, at: Transform3D, wide := 0.145, grams := 250.0) -> Flatbread:
	var b := k.make("flatbread", k.new_id(), at) as Flatbread
	var rim := PackedByteArray()
	for i in 72:
		var a := TAU * i / 72.0
		rim.append(int(wide * (1.0 + 0.03 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 5.0)) / 0.20 * 255.0))
	b.becomes({rim = rim, thick = 0.0036, grams = grams, mix = {flour = 150.0, water = 90.0, "~salt" = 2.5}, kneaded = 0.8, floury = 0.6})
	return b
