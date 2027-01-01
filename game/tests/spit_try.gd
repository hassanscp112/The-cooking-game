extends "res://tests/roast_try.gd"
## Plays the whole animal by itself for pictures, see tests/roast_try.gd. More commands:
##   hang [KIND] [X]  a raw one from the cart hangs on the spit at once; hangall: the four birds
##   roast SECS SPIN  so long it turns over the embers, so many radians a second
##   embers V         the fire: 0 gentle, 0.5 good (as after start), 1 fierce
##   scam X Y Z TX TY TZ FOV    a view in the spit's own space; bcam the same for the bench

func an() -> Animals:
	return main.kitchen.get_node("Animals")


## every part that turns over the embers gets this much of them at once
func _fire(secs: float) -> void:
	for a in an().turning():
		a._process(0.0)
		for l in a.limbs:
			if is_instance_valid(l) and l.on_body == a:
				l._follow_body()
				an()._cook(a, l, an().spit(), secs)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"start":                                             # a good fire: all of this was measured over that one. A game begins with a gentle one
			await super(c)
			an().spit()._burns_at(0.5)
			an().spit().beds.map(func(b: Coals) -> void: b.settled())
		"embers":                                            # embers 0|0.5|1: gentle, good, fierce, and glowing like that for a while
			an().spit()._burns_at(float(w[1]))
			an().spit().beds.map(func(b: Coals) -> void: b.settled())
		"hang":                                              # hang [KIND] [X]: the sheep if nothing is said
			for a: Animal in an().all:
				if a.kind == (w[1] if w.size() > 1 else "sheep") and a.seat_on == null:
					a.shelve(false)
					a.global_transform = an()._over_bar(a, an().room_at(a, float(w[2])) if w.size() > 2 else 0.0)
					an().put_down(a)
					break
		"fresh":                                             # fresh KIND X Y Z: one more, not from the cart, as when the giant of the pond has lost its kettle
			var ids := range(5).map(func(_i: int) -> int: return main.kitchen.new_id())
			var one := an()._bring(w[1], ids, Transform3D(Basis(), Vector3(float(w[2]), float(w[3]), float(w[4]))))
			one.shelve(false)
		"loose":                                             # loose KIND X Y Z: it falls there
			var it := thing(w[1])
			it.shelve(false)
			it.global_transform = Transform3D(Basis(), Vector3(float(w[2]), float(w[3]), float(w[4])))
		"lies":                                              # lies KIND S: where it is, for so long
			var it := thing(w[1])
			for i in int(float(w[2]) * 5.0):
				print("LIES %.2v tilt %.2f %s fast %.2f shelved %s frozen %s boss %d layer %d mask %d" % [it.global_position, it.global_basis.x.y, it.global_basis.z.snappedf(0.01), it.linear_velocity.length(), it.shelved, it.freeze, it.boss, it.collision_layer, it.collision_mask])
				await get_tree().create_timer(0.2).timeout
		"hangall":                                           # all four birds
			for k: String in ["hen -0.6", "duck -0.2", "hen 0.2", "duck 0.6"]:
				await _do("hang " + k)
		"roast":
			var s := an().spit()
			var step := 0.1
			for k in int(float(w[1]) / step):
				s.angle = fposmod(s.angle + float(w[2]) * step, TAU)
				s.axle.basis = Basis(Vector3.BACK, s.angle)
				_fire(step)
			for a in an().turning():
				for l in a.limbs:
					if is_instance_valid(l) and l.on_body == a:
						l.judged()
			await _do("ask")
		"tidy":
			main.kitchen.tidy()
		"tool":                                              # tool KIND: it is in the right hand at once
			var me := main.kitchen.my_cook()
			for it in main.kitchen.items:
				if it.kind == w[1] and it.holders.is_empty():
					it.shelve(false)
					it.global_position = me.head + me.facing() * Vector3(0.1, -0.3, -0.6)
					main.kitchen.flat._start_take(it)
					break
			await get_tree().create_timer(1.0).timeout
		"job":                                               # what a press would do now
			var f := main.kitchen.flat
			print("MARK job %s, points at %s, at %.2v, place ok %s %.2v, state %d" % [f.job, f._hit.get("collider"), f._hit.get("position", Vector3.ZERO), f._place_ok, f._place.origin, f.state])
		"at_slit":
			var q: Vector3 = an().bench.slit() * Vector3(0, 0, -0.05 if w.size() > 1 else 0.05)
			await super("to %f %f %f 0.4" % [q.x, q.y, q.z])
		"wheel":                                             # wheel S: looks at the front of the wheel
			var q: Vector3 = an().spit().wheel.global_position + Vector3.UP * 0.08
			await super("to %f %f %f %s" % [q.x, q.y, q.z, w[1]])
		"sorbit":                                            # sorbit DIST HIGH FOV FROM TO S [LOOK] [FAST]: softly round what turns on the spit
			var t := 0.0
			while t < float(w[6]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var a := lerpf(float(w[4]), float(w[5]), smoothstep(0.0, 1.0, minf(1.0, t / float(w[6]))))
				if w.size() > 8:
					_fire(get_process_delta_time() * float(w[8]))
				await _do("scam %f %f %f 0 %s 0 %s" % [sin(a) * float(w[1]), float(w[2]), cos(a) * float(w[1]), w[7] if w.size() > 7 else "0.78", w[3]])
		"corbit":                                            # corbit DIST HIGH FOV FROM TO S: the same round the cart where they lie
			var t := 0.0
			while t < float(w[6]):
				await get_tree().process_frame
				t += get_process_delta_time()
				var a := lerpf(float(w[4]), float(w[5]), smoothstep(0.0, 1.0, minf(1.0, t / float(w[6]))))
				var p: Vector3 = an().cart.to_global(Vector3(sin(a) * float(w[1]), float(w[2]), cos(a) * float(w[1])))
				var q: Vector3 = an().cart.to_global(Vector3(0, 0.45, 0))
				await super("cam %f %f %f %f %f %f %s" % [p.x, p.y, p.z, q.x, q.y, q.z, w[3]])
		"bto", "sto":                                        # bto X Y Z S: looks at a place in the bench's own space, sto: in the spit's
			var q: Vector3 = (an().bench if w[0] == "bto" else an().spit()).to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			await super("to %f %f %f %s" % [q.x, q.y, q.z, w[4]])
		"off":                                               # off KIND: it is taken off the body
			for it in main.kitchen.items:
				if it.kind == w[1] and it.on_body:
					main.kitchen.get_node("Cuts").take_off(it)
					break
		"net":                                               # net KIND: how brown every place of its crust is, a row for each step along it
			for it in main.kitchen.items:
				if it.kind == w[1]:
					for j in RoastCrust.ALONG:
						print("NET ", j, " ", Array(it.crust.brown.slice(j * 16, j * 16 + 16)).map(func(x: float) -> String: return "%.2f" % x), " ", it.net.cover.slice(j * 16, j * 16 + 16))
		"now":
			print("MARK now ", w[1])
		"fast":                                              # fast N: the fire works so many times faster
			RoastCrust.haste = float(w[1])
		"limbs":                                             # every part, one line each, to compare what friends see
			for a in an().all:
				print("ANIMAL %d %s %s on spit %s with %d parts" % [a.id, a.kind, a.global_position.snappedf(0.001), a.seat_on != null, a.left_on()])
			for it in main.kitchen.items:
				if it is Limb:
					var b: Array = it.by_crust()
					print("LIMB %d %s of %d at %.3f %.3f %.3f done %.3f brown %.3f says %.3f ml %.1f on %d held %s" % [it.id, it.kind, it.root, it.global_position.x, it.global_position.y, it.global_position.z, b[0], b[1], Morsels.at(main.kitchen).of(it).done, it.volume() * 1e6, it.on_body.id if it.on_body else -1, not it.holders.is_empty()])
		"blade":                                             # blade S: how it goes with the cleaver, for so long
			var t := 0.0
			var f := main.kitchen.flat
			while t < float(w[1]):
				var j = f._job
				if j and "_high" in j:
					print("MARK %.2f %s state %d high %.3f top %.3f floor %.3f prey %s joint %s owes %s here %s dull %s made %d at %.3v want %.3v aim %.3v c %.3v on %s" % [t, j._food.kind, j._state, j._high, j._top, j._floor, j._prey().map(func(x: Food) -> String: return x.kind), j.get("_joint"), j._owes, j._here(), j._dull != Vector3.INF, main.kitchen.get_node("Cuts").made, j._at, j._want, j._aim, j._food.global_transform * j._food.heart(), j._food.on_body != null])
				await get_tree().create_timer(0.1).timeout
				t += 0.1
		"ask":
			for a in an().all:
				for l in a.limbs:
					if is_instance_valid(l):
						var b := l.by_crust()
						print("MARK %s done %.2f brown %.2f (%.2f to %.2f) black %.2f deep %.3f hot %.2f" % [l.kind, b[0], b[1], Array(l.crust.brown).min(), Array(l.crust.brown).max(), b[2], Array(l.crust.deep).max(), l.crust.hot])
		"scam", "bcam":
			var n: Node3D = an().spit() if w[0] == "scam" else an().bench
			var a := n.to_global(Vector3(float(w[1]), float(w[2]), float(w[3])))
			var b := n.to_global(Vector3(float(w[4]), float(w[5]), float(w[6])))
			await super("cam %f %f %f %f %f %f %s" % [a.x, a.y, a.z, b.x, b.y, b.z, w[7]])
		_:
			await super(c)
