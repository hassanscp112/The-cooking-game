extends "res://tests/film_village.gd"
## Films a visit at the washer's out of a cook's eyes, in the real game.   See tests/film_village.gd; parts: house (from the street in), yard (out at the back)
##   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://village/washer/tests/film.tscn -- WAYS.json washing HOUR house|yard


func washing(more: Array) -> void:
	hour(float(more[0]))
	var h := func(x: float, z: float) -> Vector2: return _house("washer", Vector2(x, z))
	if more[1] == "house":
		var a: Vector2 = h.call(-10.5, 6.0)
		await put(a.x, a.y, h.call(-4.0, 1.2), 0.04)
		await frames(60)
		roll(true)
		await frames(75)
		await walk([h.call(-7.6, 8.0), h.call(-4.5, 8.2), h.call(-1.9, 6.0)], false, 0.0)
		await _look(h.call(-3.0, 1.0), 1.6, -0.06)
		await walk([h.call(0.6, 6.2), h.call(2.1, 5.2), h.call(2.2, 2.6)], false, 0.0)
		await _look(h.call(-3.0, 1.0), 1.5, 0.0)
		await walk([h.call(0.6, 0.9), h.call(-1.0, 1.5)], false, -0.05)
		await _look(h.call(-3.3, 1.75), 2.0, -0.22)
		await _look(h.call(-3.1, -2.1), 1.6, -0.12)
	else:
		var a: Vector2 = h.call(1.2, 0.6)
		await put(a.x, a.y, h.call(4.0, 0.0), 0.0)
		await frames(60)
		roll(true)
		await frames(30)
		await walk([h.call(1.7, -1.6), h.call(1.7, -5.0)], false, 0.0)
		await walk([h.call(1.5, -6.0), h.call(-0.2, -7.5), h.call(-2.0, -7.6)], false, 0.02)
		await walk([h.call(-1.9, -9.4), h.call(-1.6, -12.6)], false, 0.0)
		await _look(h.call(-0.6, 0.0), 3.0, 0.10)
	roll(false)
