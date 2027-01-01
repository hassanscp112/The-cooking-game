extends "res://tests/drive.gd"
## Can the cart be rolled home from everywhere around the camp? headless:  godot --headless --fixed-fps 60 res://tests/roll.tscn -- all journey


func all() -> void:
	await at_place(Vector2(9.2, 4.6), Vector2(-0.3, 0.95))
	await secs(0.5)
	t._around(Vector2(0, 0))
	var home := RollPath.flat(t.base())
	print("home ", home)
	var ok := 0
	var n := 0
	var worst := 0
	var longest := 0.0
	for x in range(-8, 12, 2):
		var row := ""
		for z in range(-10, 14, 2):
			var free := 0
			var good := 0
			for a in 8:
				var from := Vector3(x, z, a * TAU / 8.0 + 0.1)
				if not [-1.5, 0.0, 1.5].all(func(e: float) -> bool: return t.coach.room(Vector2(from.x, from.y) + Vector2.from_angle(from.z) * e) >= 0.0):
					continue
				free += 1
				var r := RollPath.new(from, home, t.coach.room, [-1.4, -0.5, 0.5, 1.4])
				r.man = RollHome.MAN
				var t0 := Time.get_ticks_usec()
				r.look(100000000)
				worst = maxi(worst, Time.get_ticks_usec() - t0)
				n += 1
				if r.found:
					ok += 1
					good += 1
					longest = maxf(longest, r.long())
					var e := r.at[-1] - home
					if Vector2(e.x, e.y).length() > 0.001 or absf(angle_difference(r.at[-1].z, home.z)) > 0.001 or r.at[0].distance_to(from) > 0.01 and absf(angle_difference(r.at[0].z, from.z)) > 0.01:
						print("ENDS WRONG ", from, " ", r.at[0], " ", r.at[-1])
			row += " %d/%d" % [good, free]
		print("x %3d: %s" % [x, row])
	print("found %d of %d, longest %.1f m, slowest search %.0f ms" % [ok, n, longest, worst / 1000.0])


func one() -> void:
	await at_place(Vector2(9.2, 4.6), Vector2(-0.3, 0.95))
	await secs(0.5)
	t._around(Vector2(0, 0))
	for from: Vector3 in [Vector3(6, 4, 0.1), Vector3(8, 4, 0.1), Vector3(6, 0, 0.1), Vector3(4, 0, 0.1)]:
		var r := RollPath.new(from, RollPath.flat(t.base()), t.coach.room, [-1.4, -0.5, 0.5, 1.4])
		r.man = RollHome.MAN
		r.look(100000000)
		var near := INF
		var k := -1
		for i in r._x.size():
			var d := r._x[i].distance_to(Vector2(from.x, from.y))
			if d < near:
				near = d
				k = i
		print("ONE ", from, " found ", r.found, " places ", r._x.size(), " rows ", r._heap.size(), " low ", r._low, " nearest ", near, " ", (r._h[k] if k >= 0 else 0))
