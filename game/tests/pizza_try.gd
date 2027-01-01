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
		if it is Dough and pizzas().all.has(it.id):
			return it
	for it in main.kitchen.items:
		if it is Dough and not it.shelved:
			return it
	return null


var _was := Vector3.ZERO


## where the pizza is, or was before it was cut
func _mid() -> Vector3:
	if d():
		_was = d().global_position
	return _was


func _bits(kind: String, thick: float, long: float, n: int, right: bool) -> Array:
	var whole := Foods.whole(kind)
	var axis := Vector3.RIGHT if right else Vector3.BACK if Foods.ALL[kind].axis == 2 else Vector3.UP
	var span := whole.along(axis)
	var out := []
	while n > 0:
		var at := _r.randf_range(span.x + 0.012, span.y - 0.012 - thick * 0.001)
		var two := whole.cut(axis, at)
		var slice: Dictionary = two.over.cut(axis, at + thick * 0.001) if two else {}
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
			if l.y - l.x > long * 0.001:
				var h := b.cut(dir, lerpf(l.x, l.y, _r.randf_range(0.42, 0.58)))
				if h:
					bits.append_array([h.over, h.under])
					bits.shuffle()
					continue
			if _r.randf() < 0.3 and bits.size() > 2:
				continue
			n -= 1
			out.append(b)
	return out


func _food(kind: String, b: Lump, p: Vector3, right: bool) -> Food:
	var it := Food.new()
	it.lump = b
	it.root = -5
	var flat := Vector3(0, 0, PI / 2) if right else Vector3(PI / 2, 0, 0) if Foods.ALL[kind].axis == 2 else Vector3.ZERO
	it.setup(kind, main.kitchen.new_id(), Transform3D(Basis.from_euler(Vector3(_r.randfn(0, 0.3), _r.randf() * TAU, _r.randfn(0, 0.3)) + flat), p), main.kitchen)
	main.kitchen.add_item(it)
	return it


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k: Kitchen = main.kitchen
	match w[0] if w else "":
		"bto":                                              # bto X Y Z [S]: looks at a place, seen from the middle of the bakers' table (y from its top)
			var bt := k.bring_table("end_left")
			var bo := bt.out(Vector2(float(w[1]), float(w[3])))
			var by := float(w[2]) + k.top_at(bo)
			await _look(func() -> Vector3: return Vector3(bo.x, by, bo.y), float(w[4]) if w.size() > 4 else 0.3)
		"bcam":                                             # bcam X Y Z TX TY TZ FOV: like cam, seen from there
			var bt := k.bring_table("end_left")
			var ba := bt.out(Vector2(float(w[1]), float(w[3])))
			var bb := bt.out(Vector2(float(w[4]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [ba.x, Table.HIGH + float(w[2]), ba.y, bb.x, Table.HIGH + float(w[5]), bb.y, w[7]])
		"cue":                                              # cue NAME: which picture of the film this is
			if "film" in w:                                 # cue NAME film, cue NAME_ film: only what lies between them is drawn
				RenderingServer.render_loop_enabled = not w[1].ends_with("_")
			print("MARK cue %s %d" % [w[1], Engine.get_process_frames()])
		"steamy":                                           # how warm it still is, and how many cards of steam
			print("MARK warm %.2f cards %d" % [z.warm, main.kitchen.get_node("Pizzas")._steam.multimesh.visible_instance_count])
		"eyes":                                             # after bcam: the cook's own again
			main.set_process(true)
			k.my_cook().camera.make_current()
			main.view.use_camera(k.my_cook().camera)
		"flat":
			var o := d()
			var by := float(w[1]) / o.radius
			var round_ := PackedFloat32Array()
			for i in 72:
				round_.append(o.radius / o.edge_at(Vector2.from_angle(TAU * i / 72)))      # a lump is never quite round
			for i in o.N:
				var way := atan2(o.z[i], o.x[i])
				var to := by * round_[int(fposmod(way, TAU) / TAU * 72) % 72] * (1.0 + 0.02 * sin(way * 2.0 + 1.0) + 0.012 * sin(way * 5.0))
				o.x[i] *= to
				o.z[i] *= to
				o.v[i] *= 0.52
			for i in 60:
				o._level(0.2)
			o._dirty = true
			o.kneaded = 1.0
			o.new = false
			o._new_body()
			if w.size() > 3:
				var at := Vector2(float(w[2]), float(w[3]))
				o.global_position = Vector3(at.x, k.top_at(at) + 0.002, at.y)
			if k.linked():
				k._say_dough.rpc(o.id, o.pack())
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
		"strewn":                                           # strewn KIND ML
			var some := float(w[2])
			while some > 0.0:
				var ml := _r.randf_range(Strewn.KINDS[w[1]].ml[0], Strewn.KINDS[w[1]].ml[1])
				some -= ml
				z.strew(_place(0.036), ml, _r.randf() * TAU, w[1])
		"scatter":                                          # scatter KIND THICK LONG N: slices, cut on until no bit is longer than LONG
			for b: Lump in _bits(w[1], float(w[2]), float(w[3]), int(w[4]), w.size() > 5):
				var p := _place(0.038)
				var it := _food(w[1], b, z.dough.global_position + Vector3(p.x, 0.05, p.y), w.size() > 5)
				z.lay(it, z.rest(it), false)
		"bits":                                             # bits KIND THICK LONG N X Z WIDE: they lie there on the table
			var i := 0
			for b: Lump in _bits(w[1], float(w[2]), float(w[3]), int(w[4]), false):
				var q := Vector2(float(w[5]), float(w[6])) + Vector2.from_angle(i * 2.4) * sqrt((i + 0.5) / int(w[4])) * float(w[7])
				i += 1
				_food(w[1], b, Vector3(q.x, k.top_at(q) + 0.012, q.y), false)
		"heat":
			var secs := float(w[1])
			var hot := float(w[2])
			while secs > 0.0:
				z.bake(0.2, func(p: Vector3, _f: Vector3) -> float: return hot * (0.85 + 0.15 * sin(p.x * 14.0)))
				secs -= 0.2
		"spiral":                                           # spiral TURNS S R0 R1: circles that get wider, metres
			var f := main.kitchen.flat
			var t := 0.0
			var was := Vector2(float(w[3]), 0)
			while t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var e := minf(1.0, t / float(w[2]))
				var to := Vector2.from_angle(e * TAU * float(w[1])) * lerpf(float(w[3]), float(w[4]), e)
				f.drag += (to - was) / 0.55
				was = to
		"slide_to":                                         # slide_to DX DZ S: the hand goes so many metres on the table, softly
			var t := 0.0
			var was := 0.0
			while t < float(w[3]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var e := smoothstep(0.0, 1.0, minf(1.0, t / float(w[3])))
				main.kitchen.flat.drag += Vector2(float(w[1]), float(w[2])) * (e - was) / 0.55
				was = e
		"known":                                            # no more pictures about how to move
			for n in ["take", "pour", "stir", "knead", "spread", "scatter", "put"]:
				main.kitchen.flat.done[n] = true
		"ospot":                                            # ospot X Y Z S: looks at a place in the oven
			var room: Node3D = main.kitchen.get_node("Oven").room
			var spot := Vector3(float(w[1]), float(w[2]), float(w[3]))
			await _look(func() -> Vector3: return room.to_global(spot), float(w[4]) if w.size() > 4 else 0.35)
		"tub":
			await _look(func() -> Vector3: return pizzas().tubs[int(w[1]) if w.size() > 1 else 0].global_position + Vector3.UP * (0.07 if w.size() < 2 else 0.045), 0.35)
		"inside":                                           # inside X Z TURN: it lies on the oven's floor there
			var o: Oven = main.kitchen.get_node("Oven")
			var dd := d()
			dd.freeze = true
			dd.global_transform = o.room.global_transform * Transform3D(Basis(Vector3.UP, float(w[3])), Vector3(float(w[1]), 0.003, float(w[2])))
			dd.reset_physics_interpolation()
		"swivel":                                           # swivel RADIANS S
			var t := 0.0
			var from := d().rotation.y
			while t < float(w[2]):
				await get_tree().process_frame
				t += get_process_delta_time()
				d().rotation.y = from + float(w[1]) * smoothstep(0.0, 1.0, minf(1.0, t / float(w[2])))
		"back":                                             # back X Z: and on the table again
			var q := Vector2(float(w[1]), float(w[2]))
			d().global_transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(q.x, k.top_at(q) + 0.002, q.y))
			d().reset_physics_interpolation()
			d().freeze = false
		"orbit":                                            # orbit DIST HIGH FOV FROM TO S: round the pizza, softly
			var t := 0.0
			while t < float(w[6]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var a := lerpf(float(w[4]), float(w[5]), smoothstep(0.0, 1.0, minf(1.0, t / float(w[6]))))
				var p := _mid()
				await super("cam %f %f %f %f %f %f %s" % [p.x + cos(a) * float(w[1]), p.y + float(w[2]), p.z + sin(a) * float(w[1]), p.x, p.y + 0.012, p.z, w[3]])
		"near":                                             # near NAME: puts it here on the table: near ladle X Z TURN
			var it := thing(w[1])
			var q := Vector2(float(w[2]), float(w[3]))
			it.global_transform = Transform3D(Basis(Vector3.UP, float(w[4])) * it.home.basis, Vector3(q.x, k.top_at(q) + it.home.origin.y - Kitchen.TOP, q.y))
			it.reset_physics_interpolation()
		"now":                                              # now WORD: that far, with this in the hand
			print("MARK %s: %s" % [w[1], main.kitchen.flat.hand().held.kind if main.kitchen.flat.hand().held else "-"])
		"tell":
			print("MARK at %s in %d pieces %d cheese %.1f sauce %.1f melted %.2f held %s job %s" % [z.dough.global_position.snappedf(0.01), z.dough.inside.id if z.dough.inside else -1, z.laid.size(), z.amount("melting_cheese"), z.sauce_ml(), z.melt[0], main.kitchen.flat.hand().held.kind if main.kitchen.flat.hand().held else "-", main.kitchen.flat.job])
		"brew":                                             # what is in it: brew KIND
			var l := main.kitchen.get_node("Liquids") as Liquids
			var b: Brew = l.brews.get(thing(w[1]).id)
			print("MARK brew %s %s" % [w[1], b.parts if b else null])
		"strays":                                           # which shreds lie over the edge, and how high
			for kind: String in z.strewn:
				for i: int in z.strewn[kind].n:
					var o: Vector3 = z.strewn[kind].heap.get_instance_transform(i).origin
					var over := Vector2(o.x, o.z).length() - z.far(Vector2(o.x, o.z).angle())
					if over > -0.015 or o.y > 0.03:
						print("MARK stray %s %d at %s over by %.3f" % [kind, i, o, over])
			var lo := INF
			var hi := 0.0
			for q in 72:
				var way := Vector2.from_angle(TAU * q / 72)
				var off := z.far(way.angle()) - d().edge_at(way)
				lo = minf(lo, off)
				hi = maxf(hi, off)
			print("MARK outline differs ", lo, " to ", hi, " dough turned ", d().global_rotation, " pizza ", z.transform)
		"time":
			var t := Time.get_ticks_usec()
			z._shape()
			print("COST shape ", Time.get_ticks_usec() - t)
		"slice":                                            # slice DEGREES X Z: straight through all of it, X Z beside its middle
			var p := _mid()
			var on: Array[Item] = []
			for it in k.items:
				if it is PizzaSlice or it is Dough and pizzas().all.has(it.id):
					on.append(it)
			var was := Time.get_ticks_usec()
			var n := pizzas().cut(on, p + Vector3(float(w[2]) if w.size() > 2 else 0.0, 0, float(w[3]) if w.size() > 3 else 0.0), Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(w[1]))))
			print("COST cut %d in %d us" % [n, Time.get_ticks_usec() - was])
		"off":                                              # off N X Y Z TURN: slice number N is held there, seen from where the pizza is
			var all := k.items.filter(func(it: Item) -> bool: return it is PizzaSlice)
			var o: PizzaSlice = all[int(w[1])]
			o.shelve(true)
			o.global_transform = Transform3D(Basis(Vector3.UP, float(w[5]) if w.size() > 5 else 0.0), _mid() + Vector3(float(w[2]), float(w[3]), float(w[4])))
			o.reset_physics_interpolation()
		"pull":                                             # pull N X Y Z S: slice N goes so far from where it lies, softly, and its tip hangs
			var all := k.items.filter(func(it: Item) -> bool: return it is PizzaSlice)
			var o: PizzaSlice = all[int(w[1])]
			o.shelve(true)
			var from := o.global_position
			var t := 0.0
			while t < float(w[5]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var e := smoothstep(0.0, 1.0, minf(1.0, t / float(w[5])))
				o.global_position = from + Vector3(float(w[2]), float(w[3]), float(w[4])) * e
				o.reset_physics_interpolation()
				o.sag = 1.1 * e
				for m in o._mats:
					m.set_shader_parameter("sag", o.sag)
		"slices":
			for it in k.items:
				if it is PizzaSlice:
					print("MARK slice %d at %s, %.0f g, things %d, up %.2f, eats %s" % [it.id, it.global_position.snappedf(0.001), it.grams(), it.piece.things.size(), it.global_basis.y.y, it.bites().map(func(b: Dictionary) -> String: return "%s %.1fg d%.2f b%.2f" % [b.kind, b.grams, b.done, b.brown])])
		"above":                                            # above DIST HIGH FOV: looks at the pizza
			var p := _mid()
			await super("cam %f %f %f %f %f %f %s" % [p.x + 0.03, p.y + float(w[2]), p.z + float(w[1]), p.x, p.y + 0.01, p.z, w[3]])
		_:
			await super(c)
