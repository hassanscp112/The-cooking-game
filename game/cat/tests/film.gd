extends "res://tests/play.gd"
## tests/play.gd with a few words more for the kitten:   godot res://cat/tests/film.tscn -- OUT_DIR "start; oncat; click; shot a"
## oncat [S] (look at it), catcam AROUND UP FAR (from its own front, degrees and metres), cat POSE, catat X Z YAW POSE, catsay, still 1/0 (it decides nothing)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var cat: Cat = main.kitchen.get_node("Cat") if main and not w.is_empty() else null
	match w[0] if not w.is_empty() else "":
		"oncat":
			await _look(func() -> Vector3: return cat.kit.back(0.35).origin, float(w[1]) if w.size() > 1 else 0.3)
		"catcam":
			var at := cat.kit.position + Vector3.UP * 0.10
			var way := Basis(Vector3.UP, cat.kit.way + PI + deg_to_rad(float(w[1]))) * Basis(Vector3.RIGHT, -deg_to_rad(float(w[2]))) * Vector3.BACK
			main.title_cam.fov = 34
			main.set_process(false)
			main.title_cam.make_current()
			main.view.use_camera(main.title_cam)
			main.title_cam.look_at_from_position(at + way * float(w[3]), at)
		"cat":
			cat._tell(cat._say_be, [w[1]])
			cat._bored = -99.0
		"catat":
			cat.kit.put(Vector2(float(w[1]), float(w[2])), float(w[3]), w[4])
		"catdbg":
			var s: Skeleton3D = cat.kit.bones
			print("DBG ", cat.kit.gaze.turn, cat.kit.gaze._speed, " clip ", cat.kit.player.current_animation, " head ", s.get_bone_global_pose(s.find_bone("head")), " neck ", s.get_bone_global_pose(s.find_bone("neck")).origin)
		"catsay":
			print("CAT at %.2f %.2f pose %s wants %s way %.2f path %d face %s fond %d in the way %s busy %.1f" % [cat.kit.position.x, cat.kit.position.z, cat.kit.pose, cat.kit.wanted, cat.kit.way, cat.kit.path.size(), cat.kit.face.shown, cat.fond, cat._in_the_way(), cat._busy])
		"still":
			cat._bored = -9999.0 if w[1] == "1" else 0.0
		_:
			await super(c)
