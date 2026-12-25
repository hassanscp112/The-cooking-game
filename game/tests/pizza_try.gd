extends "res://tests/roast_try.gd"
## Plays the pizza by itself for pictures, see tests/roast_try.gd. More commands:
##   flat RADIUS       the dough is rolled out
##   sauce ML N, cheese ML, scatter KIND THICK N, heat SECONDS HEAT, oval

var _r := RandomNumberGenerator.new()
var z: Pizza:
	get:
		return pizzas().at(d())


func _place(inside: float) -> Vector2:
	var a := _r.randf() * TAU
	return Vector2(cos(a), sin(a)) * sqrt(_r.randf()) * (d().radius - inside)


func pizzas() -> Pizzas:
	return main.kitchen.get_node("Pizzas")


func d() -> Dough:
	for it in main.kitchen.items:
		if it is Dough:
			return it
	return null


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	match w[0] if w else "":
		"flat":
			var o := d()
			var by := float(w[1]) / o.radius
			for i in o.N:
				o.x[i] *= by * (1.0 + 0.03 * sin(atan2(o.z[i], o.x[i]) * 2.0 + 1.0))
				o.z[i] *= by
				o.v[i] *= 0.52
			for i in 60:
				o._level(0.2)
			o._dirty = true
			o.kneaded = 1.0
			o._new_body()
			if w.size() > 3:
				var at := Vector2(float(w[2]), float(w[3]))
				o.global_position = Vector3(at.x, k.top_at(at) + 0.002, at.y)
		"sauce":
			var n := int(w[2])
			for i in n:
				z.pour(_place(0.07), float(w[1]) / n, Color(0.60, 0.10, 0.035))
			var from := Vector2.ZERO
			for i in 150:
				var a := i * 0.16
				var to := Vector2(cos(a), sin(a)) * minf(0.0009 * i + 0.004, d().radius - 0.034)
				z.spread(from, to)
				from = to
		"cheese":
			var left := float(w[1])
			while left > 0.0:
				var ml := _r.randf_range(0.3, 0.8)
				left -= ml
				z.strew(_place(0.032), ml, _r.randf() * TAU)
		"scatter":                                          # scatter KIND THICK LONG N: slices, cut on until no bit is longer than LONG
			var whole := Foods.whole(w[1])
			var axis := Vector3.BACK if Foods.ALL[w[1]].axis == 2 else Vector3.UP
			if w.size() > 5:
				axis = Vector3.RIGHT
			var span := whole.along(axis)
			var n := int(w[4])
			while n > 0:
				var at := _r.randf_range(span.x + 0.012, span.y - 0.012 - float(w[2]) * 0.001)
				var two := whole.cut(axis, at)
				var slice: Dictionary = two.over.cut(axis, at + float(w[2]) * 0.001) if two else {}
				if slice.is_empty():
					continue
				var bits := [slice.under]
				while bits and n > 0:
					var b: Lump = bits.pop_back()
					var side := axis.cross(Vector3(0.31, 0.8, 0.52)).normalized().rotated(axis, _r.randfn(0, 0.12))
					var up := axis.cross(side)
					var la := b.along(side)
					var lb := b.along(up)
					var dir := side if la.y - la.x > lb.y - lb.x else up
					var l := la if dir == side else lb
					if l.y - l.x > float(w[3]) * 0.001:
						var h := b.cut(dir, lerpf(l.x, l.y, _r.randf_range(0.42, 0.58)))
						if h:
							bits.append_array([h.over, h.under])
							bits.shuffle()
							continue
					if _r.randf() < 0.3 and bits.size() > 2:
						continue
					n -= 1
					var it := Food.new()
					it.lump = b
					it.root = -5
					var p := _place(0.038)
					it.setup(w[1], k.new_id(), Transform3D(Basis.from_euler(Vector3(_r.randfn(0, 0.5), _r.randf() * TAU, _r.randfn(0, 0.5)) + (Vector3(PI / 2, 0, 0) if axis == Vector3.BACK else Vector3(0, 0, PI / 2) if axis == Vector3.RIGHT else Vector3.ZERO)), z.dough.global_position + Vector3(p.x, 0.05, p.y)), k)
					k.add_item(it)
					z.lay(it, z.rest(it), false)
		"heat":
			var secs := float(w[1])
			var hot := float(w[2])
			while secs > 0.0:
				z.bake(0.2, func(p: Vector3, _f: Vector3) -> float: return hot * (0.85 + 0.15 * sin(p.x * 14.0)))
				secs -= 0.2
		"near":                                             # near NAME: puts it here on the table: near ladle X Z TURN
			var it := thing(w[1])
			var q := Vector2(float(w[2]), float(w[3]))
			it.global_transform = Transform3D(Basis(Vector3.UP, float(w[4])) * it.home.basis, Vector3(q.x, k.top_at(q) + it.home.origin.y - Kitchen.TOP, q.y))
			it.reset_physics_interpolation()
		"tell":
			print("MARK pieces %d cheese %.1f sauce %.1f held %s job %s" % [z.laid.size(), z.cheese, z.sauce_ml(), main.kitchen.flat.hand().held.kind if main.kitchen.flat.hand().held else "-", main.kitchen.flat.job])
		"time":
			var t := Time.get_ticks_usec()
			z._shape()
			print("COST shape ", Time.get_ticks_usec() - t)
		"above":                                            # above DIST HIGH FOV: looks at the pizza
			var p := d().global_position
			await super("cam %f %f %f %f %f %f %s" % [p.x + 0.03, p.y + float(w[2]), p.z + float(w[1]), p.x, p.y + 0.01, p.z, w[3]])
		_:
			await super(c)
