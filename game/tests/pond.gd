extends "res://tests/play.gd"
## Fishing at a stand-in pond, 60 m from the camp. The same small script as play.gd, and:
##   rod (take the first rod), fish S (wait until one bites, S seconds at most), land S (pull and let go until it hangs in the air), report


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	PondKitchen.lay_out()
	main = Main.new()
	main.name = "Main"
	main.kitchen = PondKitchen.new()
	get_tree().root.add_child.call_deferred(main)
	await main.ready
	_pond()
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	for c in a[1].split(";"):
		await _do(c.strip_edges())
	get_tree().quit()


func _pond() -> void:
	var place: Clearing = main.world.get_children().filter(func(n: Node) -> bool: return n is Clearing)[0]
	var w: Node3D = load("res://tests/pond_water.gd").new()
	w.dress(place.night)
	main.world.add_child(w)
	main.kitchen.get_node("Fishing")._waters.clear()
	# the ground round it
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var mid := Vector2(-74.3, -3.0)
	var rings := [0.93, 0.98, 1.02, 1.08, 1.16, 1.3, 1.6, 2.2]
	for ring in rings.size():
		for i in 41:
			var p: Vector2 = mid + (PondKitchen.yard[i % 40] - mid) * rings[ring]
			v.append(Vector3(p.x, PondKitchen.ground(p), p.y))
			nn.append(Vector3.UP)
			uv.append(p * 0.4)
			if ring and i:
				var k: int = ring * 41 + i
				ix.append_array([k - 42, k, k - 41, k - 42, k - 1, k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_part(am, "mud", Transform3D(), Color(0.42, 0.44, 0.36))
	# the jetty: planks on posts
	var way := (PondKitchen.TO - PondKitchen.FROM).normalized()
	var b := Basis(Vector3.UP, atan2(-way.x, -way.y))
	var long := PondKitchen.FROM.distance_to(PondKitchen.TO)
	var plank := BoxMesh.new()
	plank.size = Vector3(1.5, 0.05, 0.19)
	for i in int(long / 0.205) + 1:
		var p := PondKitchen.FROM + way * (i * 0.205 + 0.1)
		_part(plank, "wood", Transform3D(b * Basis(Vector3.UP, 0.02 * sin(i * 5.0)), Vector3(p.x + 0.02 * sin(i * 3.0), PondKitchen.LEVEL + 0.275, p.y)), Color(0.62, 0.55, 0.47) * (0.86 + 0.14 * sin(i * 2.3)))
	var post := CylinderMesh.new()
	post.top_radius = 0.07
	post.bottom_radius = 0.08
	post.height = 1.3
	for i in 3:
		for s: float in [-0.72, 0.72]:
			var p := PondKitchen.FROM + way * (0.5 + i * 1.5) + Vector2(-way.y, way.x) * s
			_part(post, "bark", Transform3D(Basis(), Vector3(p.x, PondKitchen.LEVEL - 0.15, p.y)), Color(0.6, 0.56, 0.5))
	var solid := StaticBody3D.new()
	solid.collision_layer = 1
	for one in [[Vector3(1.5, 0.1, long), Transform3D(b, Vector3((PondKitchen.FROM.x + PondKitchen.TO.x) / 2, PondKitchen.LEVEL + 0.25, (PondKitchen.FROM.y + PondKitchen.TO.y) / 2))], [Vector3(12, 1, 40), Transform3D(Basis(), Vector3(-51.2, -0.62, -3))]]:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = one[0]
		c.transform = one[1]
		solid.add_child(c)
	main.world.add_child(solid)
	# and the camp's own trees once more
	var from: Node = (load("res://assets/place/place.glb") as PackedScene).instantiate()
	var bark := place._wear("Tree")
	var leaf := place._leafy("Leaves")
	var fern := place._leafy("Fern")
	seed(5)
	for k in 90:
		var a2 := randf() * TAU
		var r := 1.12 + randf() * 0.75
		var p := mid + Vector2(cos(a2) * 17.0, sin(a2) * 12.0) * r
		if p.x > -58.5 and absf(p.y + 2.5) < 4.5:
			continue
		var near := k % 5 == 0
		var kind: String = "%s_%d" % ["Mid" if near else "Far", randi() % 3]
		var t := Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * randf_range(0.8, 1.2)), Vector3(p.x, PondKitchen.ground(p) - 0.1, p.y))
		for what in [["Tree_", bark], ["Leaves_", leaf]]:
			var n := MeshInstance3D.new()
			n.mesh = (from.find_child(what[0] + kind, true, false) as MeshInstance3D).mesh
			n.material_override = what[1]
			n.transform = t
			place._still(n)
	for k in 60:
		var a2 := randf() * TAU
		var p := mid + (PondKitchen.yard[randi() % 40] - mid) * randf_range(1.03, 1.2) + Vector2(randf(), randf())
		if PondKitchen.on_jetty(p, 1.0) or PondKitchen.shore(p) < 0.2:
			continue
		var n := MeshInstance3D.new()
		n.mesh = (from.find_child("Fern_%d" % (k % 3), true, false) as MeshInstance3D).mesh
		n.material_override = fern
		n.transform = Transform3D(Basis(Vector3.UP, a2), Vector3(p.x, PondKitchen.ground(p), p.y))
		place._still(n)
	from.free()


func _part(m: Mesh, scan: String, at: Transform3D, tint: Color) -> void:
	var n := MeshInstance3D.new()
	n.mesh = m
	var s := StandardMaterial3D.new()
	s.albedo_texture = load("res://assets/scans/%s.png" % scan)
	s.albedo_color = tint
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	s.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if m is BoxMesh or m is CylinderMesh:
		s.uv1_triplanar = true
		s.uv1_scale = Vector3.ONE * 1.5
	n.material_override = s
	n.transform = at
	main.world.add_child(n)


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
			var way := (PondKitchen.TO - PondKitchen.FROM).normalized()
			var me := main.kitchen.my_cook()
			me.place = PondKitchen.TO - way * float(w[1])
			me.yaw = atan2(-way.x, -way.y)
			me.pitch = -0.24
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
