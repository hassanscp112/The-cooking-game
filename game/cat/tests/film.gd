extends "res://tests/play.gd"
## tests/play.gd with a few words more for the kitten:   godot res://cat/tests/film.tscn -- OUT_DIR "start; oncat; click; shot a"
## oncat [S] (look at it), catcam AROUND UP FAR [HIGH] (from its own front, degrees and metres), cat POSE, catat X Z YAW POSE, catsay, eyes (it looks at you), still 1/0 (it decides nothing),
## ride AROUND UP FAR (the camera goes with it), send X Z SPEED (it walks there), meat (a slice of beef in your hand), noaim

var _ride := []


func _process(dt: float) -> void:
	super(dt)
	if _ride:
		_from(main.kitchen.get_node("Cat"), _ride[0], _ride[1], _ride[2], 0.10)


func _from(cat: Cat, around: float, up: float, far: float, high: float) -> void:
	var at := cat.kit.position + Vector3.UP * high
	var way := Basis(Vector3.UP, cat.kit.way + PI + deg_to_rad(around)) * Basis(Vector3.RIGHT, -deg_to_rad(up)) * Vector3.BACK
	main.title_cam.fov = 34
	main.set_process(false)
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.title_cam.look_at_from_position(at + way * far, at)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var cat: Cat = main.kitchen.get_node("Cat") if main and not w.is_empty() else null
	match w[0] if not w.is_empty() else "":
		"oncat":
			await _look(func() -> Vector3: return cat.kit.back(0.35).origin, float(w[1]) if w.size() > 1 else 0.3)
		"catcam":
			_ride = []
			_from(cat, float(w[1]), float(w[2]), float(w[3]), float(w[4]) if w.size() > 4 else 0.10)
		"ride":
			_ride = [float(w[1]), float(w[2]), float(w[3])]
		"send":
			var there := Vector2(float(w[1]), float(w[2]))
			cat._tell(cat._say_go, [cat.ways.way(cat.kit.at(), there), "sit", 0.4, float(w[3]), cat.kit.position])
			cat._bored = -9999.0
		"meat":
			var k := main.kitchen
			var whole: Food = thing("meat")
			var n := Vector3(0, 0, 1)
			var bit: Food = k.get_node("Cuts")._split(whole, n, whole.lump.along(n).y - 0.02, k.new_id(), false, 1)
			await get_tree().create_timer(0.2).timeout
			k.grab(k.flat.hand(), bit, bit.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.3, -0.3)))
		"cat":
			cat._tell(cat._say_be, [w[1]])
			cat._bored = -99.0
		"catat":
			cat.kit.put(Vector2(float(w[1]), float(w[2])), float(w[3]), w[4])
		"eyes":                                             # it looks at you
			cat._look([main.kitchen.my_cook().get_instance_id(), "head"], 9.0)
		"catsay":
			print("CAT at %.2f %.2f pose %s wants %s way %.2f path %d face %s fond %d in the way %s busy %.1f" % [cat.kit.position.x, cat.kit.position.z, cat.kit.pose, cat.kit.wanted, cat.kit.way, cat.kit.path.size(), cat.kit.face.shown, cat.fond, cat._in_the_way(), cat._busy])
		"cost":                                             # what choosing a place costs
			for i in 3:
				var t := Time.get_ticks_usec()
				cat._covers(cat.friend())
				var u := Time.get_ticks_usec()
				cat._move(false)
				print("CAT covers %.2f ms, move %.2f ms" % [(u - t) / 1000.0, (Time.get_ticks_usec() - u) / 1000.0])
		"stroll":                                           # stroll X S: you go along the counter to X, also in a window, where the keys say stand still
			var me := main.kitchen.my_cook()
			var t := create_tween().set_trans(Tween.TRANS_SINE)
			t.tween_method(func(x: float) -> void:
				me.place.x = x
				me.stride.v = Vector2(1.1 * signf(float(w[1]) - x), 0), me.place.x, float(w[1]), float(w[2]))
			await t.finished
			me.stride.v = Vector2.ZERO
		"noaim":
			main.hud._aim.modulate.a = 0.0
		"still":
			cat._bored = -9999.0 if w[1] == "1" else 0.0
		_:
			await super(c)
