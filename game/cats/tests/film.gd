extends "res://cat/tests/film.gd"
## The kitten's film with words for the cats round the camp:   godot res://cats/tests/film.tscn -- OUT_DIR "start; near Smoke 30 20 1.2; shot a"
## near NAME AROUND UP FAR [HIGH] (the camera, from its own front, degrees and metres), along NAME AROUND UP FAR (and it goes with it),
## place NAME X Z YAW POSE [log], walk_to NAME X Z SPEED POSE, does NAME PLAN (as if it had thought of it), extra NAME CLIP, freeze 0|1 (they think of nothing),
## glide X Y Z TX TY TZ FOV S (the camera goes there in so many seconds, the script goes on), game (the kittens play), cats (what each is up to), oncamp NAME [S] (you look at it)

var _along := []


func _process(dt: float) -> void:
	super(dt)
	if _along:
		_from_cat(_along[0], _along[1], _along[2], _along[3], 0.14)


func _from_cat(n: String, around: float, up: float, far: float, high: float) -> void:
	var kit: Kitten = (main.kitchen.get_node("Cats") as Cats).cat(n).kit
	var at := kit.position + Vector3.UP * high
	var way := Basis(Vector3.UP, kit.way + PI + deg_to_rad(around)) * Basis(Vector3.RIGHT, -deg_to_rad(up)) * Vector3.BACK
	main.title_cam.fov = 34
	main.set_process(false)
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.title_cam.look_at_from_position(at + way * far, at)


## a friend who is already there sees it there, too
@rpc("authority", "reliable")
func _placed(n: String, w: Array) -> void:
	(main.kitchen.get_node("Cats") as Cats).cat(n).unpack(w)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var all: Cats = main.kitchen.get_node("Cats") if main and not w.is_empty() else null
	match w[0] if not w.is_empty() else "":
		"near":
			_along = []
			_from_cat(w[1], float(w[2]), float(w[3]), float(w[4]), float(w[5]) if w.size() > 5 else 0.14)
		"along":
			_along = [w[1], float(w[2]), float(w[3]), float(w[4])]
		"glide":
			_along = []
			var cam := main.title_cam
			var to := Transform3D(Basis(), Vector3(float(w[1]), float(w[2]), float(w[3]))).looking_at(Vector3(float(w[4]), float(w[5]), float(w[6])))
			var from := cam.global_transform
			var fov := cam.fov
			create_tween().set_trans(Tween.TRANS_SINE).tween_method(func(t: float) -> void:
				cam.global_transform = from.interpolate_with(to, t)
				cam.fov = lerpf(fov, float(w[7]), t), 0.0, 1.0, float(w[8]))
		"loose":
			_along = []
		"place":
			all.cat(w[1]).starts(Vector2(float(w[2]), float(w[3])), float(w[4]), w[5], w.size() > 6)
			if main.kitchen.linked() and multiplayer.get_peers():
				_placed.rpc(w[1], all.cat(w[1]).pack())
		"walk_to":
			all.cat(w[1])._walk(Vector2(float(w[2]), float(w[3])), w[5], 0.0, float(w[4]))
		"does":
			var x: CampCat = all.cat(w[1])
			x.stays = 0.0
			print("CATS ", w[1], " goes: ", x.call("_goes_" + w[2]))
		"extra":
			all.cat(w[1])._tell(all.cat(w[1])._say_extra, [w[2]])
		"freeze":
			for x in all.cats:
				x.stays = 9999.0
				x._bored = -9999.0 if w[1] == "1" else 0.0
				x.full = 9999.0 if w[1] == "1" else 0.0
			all._next_game = 9999.0 if w[1] == "1" else 20.0
		"game":
			all._next_game = 0.0
		"oncamp":
			await _look(func() -> Vector3: return all.cat(w[1]).kit.back(0.3).origin, float(w[2]) if w.size() > 2 else 0.3)
		"cats":
			for x in all.cats:
				print("CATS %s %s %s at %s stays %.0f bored %.1f of %.1f face %s" % [x.name, x.plan if x.plan else "-", x.kit.pose, x.kit.position.snapped(Vector3.ONE * 0.001), x.stays, x._bored, x._patience, x.kit.face.shown])
		_:
			await super(c)
