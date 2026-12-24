extends "res://travelers/tests/film.gd"
## film.gd with more than one traveler to look at:
##   say KIND FACE                  only this one shows a face        near KIND DX DY DZ HIGH FOV   as `self`, before this one
##   stand KIND X Z DEGREES         without a walk: stands there       where                         who sits where
##   shut KIND                      its loose visor falls and stays shut

func one(kind: String) -> Traveler:
	for t: Traveler in g.who.values():
		if t.kind == kind:
			return t
	return null


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w.size() == 3 and w[0] == "say":
		one(w[1]).face.say(w[2])
	elif w.size() and w[0] == "near":
		var t := one(w[1])
		await super("cam 0 0 0 0 0 1 " + w[6])
		main.title_cam.look_at_from_position(t.global_transform * Vector3(float(w[2]), float(w[3]), float(w[4])), t.global_transform * Vector3(0, float(w[5]), 0))
		main.title_cam.reset_physics_interpolation()
		for i in 3:
			await get_tree().process_frame
	elif w.size() and w[0] == "stand":
		await super("who " + w[1])
		var k := g.call_one()
		await get_tree().process_frame
		var t: Traveler = g.who[k]
		t.new_run()
		t.stand_at(Vector3(float(w[2]), 0, float(w[3])), deg_to_rad(float(w[4])))
		t.visible = true
		t.state = "waiting"
	elif w.size() and w[0] == "shut":
		one(w[1])._fallen = true
	elif w.size() and w[0] == "where":
		for t: Traveler in g.who.values():
			print(t.kind, " ", t.spot, " ", rad_to_deg(t.yaw), " ", t.state)
	else:
		await super(c)
