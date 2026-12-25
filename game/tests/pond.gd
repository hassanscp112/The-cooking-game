extends "res://tests/play.gd"
## Fishing in the pond. The same small script as play.gd, and:
##   rod (take the first rod), cast [HARD], put KIND X Y Z (a live fish there), have KIND (one in your hands), tails (where every fish is), fish S (wait until one bites, S seconds at most), land S (pull and let go until it hangs in the air), report


var FROM := Vector2(Clearing.camp().jetty.from[0], Clearing.camp().jetty.from[1])
var TO := Vector2(Clearing.camp().jetty.to[0], Clearing.camp().jetty.to[1])


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.is_empty():
		return
	var f := main.kitchen.flat
	var part: Fishing = main.kitchen.get_node("Fishing")
	match w[0]:
		"fast":                                             # fast X: time runs so many times as fast
			Engine.time_scale = float(w[1])
		"rod":                                              # into the hands, from wherever it is
			var r := part.rods[0]
			main.kitchen.my_cook().place = Vector2(r.global_position.x + 0.7, r.global_position.z)
			f.look_to(r.global_position)
			await _do("wait 0.2")
			f._spot = Vector3.INF
			f._start_take(r)
			await _do("wait 0.6")
		"jetty":                                            # jetty BACK: stand on its end, so far back from it, and look out
			var way := (TO - FROM).normalized()
			var me := main.kitchen.my_cook()
			me.place = TO - way * float(w[1])
			me.yaw = atan2(-way.x, -way.y)
			me.pitch = -0.24
		"cast":
			await _do("down")
			await _do("drag 0 0.42 0.35")
			await _do("drag 0 %.2f 0.10" % -(float(w[1]) if w.size() > 1 else 0.36))
			await _do("up")
			await _do("wait 1.4")
		"put", "have":
			var at := Vector3(float(w[2]), float(w[3]), float(w[4])) if w.size() > 4 else main.kitchen.my_cook().head + main.kitchen.my_cook().facing() * Vector3(0, -0.4, -0.6)
			var one: Catch = main.kitchen.make(w[1], main.kitchen.new_id(), Transform3D(Basis(), at))
			one.fishing = part
			one.set_boss(main.kitchen.me())
			if w[0] == "have":
				f._start_take(one)
		"tame":                                             # they are tired
			for o in main.kitchen.items:
				if o is Catch:
					o.life = 0.0
		"tails":
			for o in main.kitchen.items:
				if o is Catch:
					print("TAIL %s at %.2v life %.2f held %d pail %s" % [o.kind, o.global_position, o.life, o.holders.size(), o.pail])
		"fish":
			var t := 0.0
			while t < float(w[1]) and part.rods[0].bite <= 0.0:
				await get_tree().process_frame
				t += get_process_delta_time()
			print("BITE after %.1f" % t)
		"land":
			var r := part.rods[0]
			var t := 0.0
			while t < float(w[1]) and r.state == FishingRod.FISH:
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				f.grip = fmod(t, 1.7) < 1.15 and r.slip < 0.6
				if f.grip:
					f.drag.y += dt * 0.7
			f.grip = false
			print("LAND after %.1f state %d fresh %.2f" % [t, r.state, r.fresh])
		"report":
			var r := part.rods[0]
			print("ROD state %d long %.2f tip %.2v float %.2v bite %.2f fish %d fresh %.2f slip %.2f pull %.2f job %s flat %d" % [r.state, r.line.long, r.line.at[0], r.float_at, r.bite, r.number, r.fresh, r.slip, r.pull, f.job, f.state])
			print("SHOAL ", part.shoal.fish.map(func(s: Shoal.Swimmer) -> String: return "%d:%d(%.1f %.1f)" % [s.size, s.mode, s.at.x, s.at.y]))
		_:
			await super(c)
