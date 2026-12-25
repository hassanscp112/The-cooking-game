extends "res://tests/roast_try.gd"
## Plays the whole animal by itself for pictures, see tests/roast_try.gd. More commands:
##   hang             the raw one from the bench hangs on the spit at once
##   roast SECS SPIN  so long it turns over the embers, so many radians a second
##   scam X Y Z TX TY TZ FOV    a view in the spit's own space; bcam the same for the bench

func an() -> Animals:
	return main.kitchen.get_node("Animals")


func _do(c: String) -> void:
	var w := c.split(" ", false)
	match w[0] if w else "":
		"hang":
			var a: Animal = an().all[0]
			a.shelve(false)
			a.global_transform = an()._over_bar(a)
			an().put_down(a)
		"roast":
			var a := an().on_spit()
			var s := an().spit()
			var step := 0.1
			for k in int(float(w[1]) / step):
				s.angle = fposmod(s.angle + float(w[2]) * step, TAU)
				s.axle.basis = Basis(Vector3.BACK, s.angle)
				a._process(0.0)
				for l in a.limbs:
					if is_instance_valid(l) and l.on_body == a:
						l._follow_body()
						an()._cook(a, l, s, step)
			for l in a.limbs:
				if is_instance_valid(l) and l.on_body == a:
					an()._say_done(l)
			await _do("ask")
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
