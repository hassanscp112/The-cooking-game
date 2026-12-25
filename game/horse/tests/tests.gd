class_name Tests
## What the horse's test scenes share: plain light and a floor with lines, and numbers about its feet


static func plain(n: Node3D, cam: Camera3D) -> void:
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color(0.30, 0.32, 0.35)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.75, 0.8, 0.9)
	e.environment.ambient_light_energy = 0.7
	n.add_child(e)
	var l := DirectionalLight3D.new()
	l.light_color = Color(1.0, 0.93, 0.82)
	n.add_child(l)
	l.look_at_from_position(Vector3(2, 3, -1), Vector3.ZERO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in range(-40, 40):
		for z in range(-40, 40):
			if (x + z) % 2:
				continue
			for p: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3((x + p.x) * 0.25, 0, (z + p.y) * 0.25))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.36, 0.35)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var f := MeshInstance3D.new()
	f.mesh = st.commit()
	f.material_override = m
	n.add_child(f)
	cam.fov = 32
	n.add_child(cam)
	n.get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED


class Numbers:
	var horse: Horse
	var slid := 0.0               # the farthest a standing hoof moved in one picture, millimetres
	var short := [0.0, 0.0, 0.0, 0.0]              # the farthest a hoof was from where it should be, millimetres
	var jump := 0.0               # the quickest change of a bone's speed, metres a second within one picture
	var jumped := ""
	var turned := 0.0             # the quickest a bone turned, degrees in one picture
	var turned_by := ""
	var down := [9, 0]            # fewest and most hooves on the ground
	var sunk := 0.0               # deepest a sole went into the ground, millimetres
	var bob := Vector2(INF, -INF)
	var _soles := []
	var _was: PackedVector3Array
	var _v: PackedVector3Array
	var _turn: Array[Basis] = []

	func _init(h: Horse) -> void:
		horse = h

	func look() -> void:
		var b := horse.bones
		var n := 0
		var soles := []
		for i in 4:
			var d: Dictionary = b._legs[i]
			var toe := horse.transform * (b.place[d.end] + b.turn[d.end] * (HorseBones.SOLE + Vector3(0, 0, -HorseBones.TOE)))
			var heel := horse.transform * (b.place[d.end] + b.turn[d.end] * (HorseBones.SOLE + Vector3(0, 0, HorseBones.TOE)))
			soles.append(toe if not horse._feet[i].up else null)
			n += 0 if horse._feet[i].up else 1
			sunk = maxf(sunk, -minf(toe.y - horse.ground.call(toe), heel.y - horse.ground.call(heel)) * 1000.0)
			if _soles and _soles[i] != null and soles[i] != null:
				slid = maxf(slid, (soles[i] as Vector3).distance_to(_soles[i]) * 1000.0)
			short[i] = maxf(short[i], b.sole[i].origin.distance_to(b.place[d.end] + b.turn[d.end] * HorseBones.SOLE) * 1000.0)
		_soles = soles
		down = [mini(down[0], n), maxi(down[1], n)]
		var now := PackedVector3Array()
		for i in b.place.size():
			now.append(horse.transform * b.place[i])
			if _turn:
				var q := rad_to_deg(_turn[i].get_rotation_quaternion().angle_to((horse.basis * b.turn[i]).get_rotation_quaternion()))
				if q > turned:
					turned = q
					turned_by = b.bones.get_bone_name(i)
		if _was:
			var v := PackedVector3Array()
			for i in now.size():
				v.append((now[i] - _was[i]) * 60.0)
				if _v and v[i].distance_to(_v[i]) > jump:
					jump = v[i].distance_to(_v[i])
					jumped = b.bones.get_bone_name(i)
			_v = v
		_was = now
		_turn.clear()
		for i in b.turn.size():
			_turn.append(horse.basis * b.turn[i])
		var y: float = b.place[b.at.body].y
		bob = Vector2(minf(bob.x, y), maxf(bob.y, y))

	func say() -> String:
		return "slid %.1f mm, short %s mm, sunk %.1f mm, jump %.2f m/s (%s), turned %.1f deg (%s), down %s, trunk %.0f to %.0f mm" % [slid, short.map(func(x: float) -> float: return snappedf(x, 0.1)), sunk, jump, jumped, turned, turned_by, down, bob.x * 1000, bob.y * 1000]
