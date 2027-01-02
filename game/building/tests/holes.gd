extends Node
## Pulls a house about by chance, hundreds of times, and looks for holes, for poles that stick out of the straw, for anything without a hold, for crosses.
##   xvfb-run -a godot --path game --resolution 64x64 res://building/tests/holes.tscn -- SEED HOW_MANY [OUT_DIR for a picture of every fault]
## Holes: inside every wall and roof hangs a sheet that shines. From within and from without nobody may see it, whatever the size.
## Poles: from above nothing may be seen of them. Then the same house is built anew in one go, and must come out the same as the one that was pulled.
const SIZE := 220
var view := SubViewport.new()
var cam := Camera3D.new()
var house := House.new()
var sheet := MeshInstance3D.new()
var lid := MeshInstance3D.new()
var shine: ShaderMaterial
var dark: ShaderMaterial
var poles: ShaderMaterial
var value := 0
var r := RandomNumberGenerator.new()
var faults := 0
var sparks := 0
var out := ""


static func flat(c: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;\nvoid fragment() { ALBEDO = vec3(%s); }" % c
	var m := ShaderMaterial.new()
	m.shader = s
	return m


func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	r.seed = int(a[0])
	out = a[2] if a.size() > 2 else ""
	RenderingServer.render_loop_enabled = false
	view.size = Vector2i(SIZE, SIZE)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	add_child(view)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.WHITE
	var w := WorldEnvironment.new()
	w.environment = e
	view.add_child(w)
	view.add_child(cam)
	cam.near = 0.02
	cam.fov = 88.0
	view.add_child(house)
	view.add_child(sheet)
	view.add_child(lid)
	shine = flat("0.5, 0.0, 0.0")
	dark = flat("0.0")
	poles = flat("0.0")
	sheet.material_override = shine
	lid.material_override = dark
	lid.mesh = QuadMesh.new()
	(lid.mesh as QuadMesh).size = Vector2(60, 20)
	lid.position = Vector3(0, -1000, 0)
	sheet.mesh = QuadMesh.new()
	cam.look_at_from_position(Vector3(0, 0, 0.3), Vector3.ZERO)
	cam.current = true
	for i in 3:
		await get_tree().process_frame
		value = _seen_at(110, 110)
	if value < 20 or value > 250:
		print("FAULT the shining sheet can't be told from the rest: ", value)
		get_tree().quit(1)
		return
	HouseThatcher.rows()
	HouseThatcher.tuft()
	house._own = {stone = dark, lime = dark, oak = poles, hazel = poles, clay = dark, straw = dark}
	var bumps := FastNoiseLite.new()
	var tilt := Vector2.ZERO
	var n := int(a[1])
	var t0 := Time.get_ticks_msec()
	var p := house.plan
	p.open = [0, 0]
	for i in n:
		var what := r.randf()
		if i == 0 or what < 0.12:                              # another place, another house
			p.seed = r.randi() % 100000
			bumps.seed = p.seed
			bumps.frequency = r.randf_range(0.05, 0.4)
			tilt = Vector2(r.randf_range(-0.045, 0.045), r.randf_range(-0.045, 0.045))
			var high := r.randf_range(0.0, 0.16)
			house.stand(Vector2.ZERO, 0.0, func(q: Vector2) -> float: return q.dot(tilt) + high * bumps.get_noise_2d(q.x, q.y))
			for k: String in house._lumps.keys():
				for m: Node in house._lumps[k][1]:
					m.free()
			house._lumps.clear()
		if what < 0.55 or i == 0:
			p.long[r.randi() % 2] = r.randf_range(HousePlan.LONG.x, HousePlan.LONG.y)
		elif what < 0.75:
			p.long[r.randi() % 2] = [HousePlan.LONG.x, HousePlan.LONG.y, 3.6, 4.2, 4.8, 6.0][r.randi() % 6]      # where lumps begin and end
		else:
			p.tall = r.randf_range(HousePlan.TALL.x, HousePlan.TALL.y)
		var t1 := Time.get_ticks_msec()
		house.build()
		var t2 := Time.get_ticks_msec()
		await _look(i)
		if i < 3:
			print("  built in ", t2 - t1, " ms, looked at in ", Time.get_ticks_msec() - t2)
		_reason(i)
		if i % 12 == 0:
			_same(i)
	print("seed %s: %d houses, %d faults, %d sparks that were nothing, %.1f s" % [a[0], n, faults, sparks, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if faults else 0)


## the engine hands on where a thing stands only once a picture, and here many are drawn in one
func _draw() -> void:
	RenderingServer.camera_set_transform(cam.get_camera_rid(), cam.global_transform)
	for n: MeshInstance3D in [sheet, lid]:
		RenderingServer.instance_set_transform(n.get_instance(), n.global_transform)
	RenderingServer.force_draw(false)


## The same spot through a glass, closer and closer. A true hole stays one: in the last look one dot is a hundredth of a millimetre. What is gone there was only
## the machine's own error, a pole's side seen so exactly from its edge that its one dot comes out at any depth. Keeps a picture with every material in a colour of its own
func _near(img: Image) -> bool:
	var d := img.get_data()
	var k := d.find(value)
	while k % 4 != 0:
		k = d.find(value, k + 1)
	k /= 4
	var at := Vector2(k % SIZE + 0.5, k / SIZE + 0.5) / SIZE * 2.0 - Vector2.ONE
	var t := tan(deg_to_rad(cam.fov * 0.5))
	var was := cam.global_transform
	cam.look_at(was * Vector3(at.x * t, -at.y * t, -1), was.basis.y)
	var there := false
	for f: float in [20.0, 5.0, 1.0, 0.2, 0.02]:
		RenderingServer.camera_set_perspective(cam.get_camera_rid(), f, cam.near, cam.far)
		_draw()
		there = there or view.get_texture().get_image().get_data().count(value) > 0
	if there and out and faults < 12:
		RenderingServer.camera_set_perspective(cam.get_camera_rid(), 2.5, cam.near, cam.far)
		var tones := {stone = "0.5, 0.5, 0.6", lime = "0.9, 0.9, 0.8", oak = "0.4, 0.2, 0.1", hazel = "0.1, 0.7, 0.2", clay = "0.9, 0.6, 0.2", straw = "1.0, 0.9, 0.0", stalks = "0.0, 1.0, 1.0"}
		for n: Node in house.get_children():
			n.set_meta("paint_was", n.material_override)
			n.material_override = flat("vec3(%s) * (0.75 + 0.25 * NORMAL.x)" % tones.get(n.get_meta("paint"), "0.0"))
		_draw()
		view.get_texture().get_image().save_png(out.path_join("near_%d_%d.png" % [r.seed, faults + 1]))
		for n: Node in house.get_children():
			n.material_override = n.get_meta("paint_was")
	cam.global_transform = was
	RenderingServer.camera_set_perspective(cam.get_camera_rid(), cam.fov, cam.near, cam.far)
	sparks += int(not there)
	return there


func _seen_at(x: int, y: int) -> int:
	_draw()
	return view.get_texture().get_image().get_data()[(y * SIZE + x) * 4]


func _fault(i: int, what: String, picture: Image = null) -> void:
	faults += 1
	var p := house.plan
	if faults < 12:
		print("FAULT ", i, " seed ", p.seed, " long ", p.long, " tall ", p.tall, ": ", what)
		if picture and out:
			picture.save_png(out.path_join("fault_%d_%d.png" % [r.seed, faults]))


## the sheet that shines, in the middle of the foot, of the frame and of the straw
func _sheet() -> void:
	var p := house.plan
	var pen := HousePen.new()
	for w in 2:
		var place := HousePlan.wall(w)
		var l := p.long[w]
		for s: Array in [[0.25, l - 0.25, -0.35, -0.03, -0.25], [0.14, l - 0.17, 0.05, p.tall + 0.14, -HousePlan.SET - 0.085]]:
			var b := pen.at.size()
			for c: Vector3 in [Vector3(s[0], s[2], s[4]), Vector3(s[1], s[2], s[4]), Vector3(s[1], s[3], s[4]), Vector3(s[0], s[3], s[4])]:
				pen.dot(place * c, Vector3.UP, Vector2.ZERO, Color.WHITE)
			pen.quad(b, b + 1, b + 2, b + 3)
		var b := pen.at.size()
		var half := 0.5 * HousePlan.STRAW / HousePlan.LEAN
		for c: Array in [[-HousePlan.OVER + 0.22, l + HousePlan.VERGE - 0.10], [HousePlan.DEEP - 0.04, l + HousePlan.VERGE - 0.10], [HousePlan.DEEP - 0.04, HousePlan.DEEP - 0.04], [-HousePlan.OVER + 0.22, -HousePlan.OVER + 0.22]]:
			pen.dot(place * Vector3(c[1], p.straw_under(c[0]) + half, -c[0]), Vector3.UP, Vector2.ZERO, Color.WHITE)
		pen.quad(b, b + 1, b + 2, b + 3)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pen.arrays())
	sheet.mesh = m
	sheet.transform = house.transform


func _look(i: int) -> void:
	await get_tree().process_frame                             # lets go what was taken away
	_sheet()
	sheet.visible = true
	poles.shader.code = dark.shader.code
	var p := house.plan
	for k in 7:
		var from: Vector3
		var to: Vector3
		var w := r.randi() % 2
		var place := HousePlan.wall(w)
		var s := r.randf_range(0.3, p.long[w])
		if k < 4:                                                # from within
			from = place * Vector3(maxf(s, 0.9), r.randf_range(-0.3, p.tall + 0.3), -r.randf_range(0.75, 1.9))
			to = place * Vector3(r.randf_range(0.0, p.long[w]), r.randf_range(-0.4, p.tall + 2.0), 0.0)
		else:                                                    # from without
			from = place * Vector3(r.randf_range(-2.0, p.long[w] + 1.0), r.randf_range(-0.3, 3.5), r.randf_range(0.7, 4.0))
			to = place * Vector3(r.randf_range(0.0, p.long[w]), r.randf_range(-0.3, p.tall + 1.5), -0.2)
		cam.look_at_from_position(house.transform * from, house.transform * to, Vector3.UP)
		_draw()
		var img := view.get_texture().get_image()
		var c := img.get_data().count(value)
		if c > 0 and _near(img):
			_fault(i, "%d shining dots, eye at %s, looks at %s" % [c, from, to], img)
	# from above: no pole may look out of the straw. The rods on the ridge lie on it, they are left out
	sheet.visible = false
	poles.shader.code = shine.shader.code
	for n: Node in house.get_children():
		if str(n.name).begins_with("straw") and n.get_meta("paint") == "hazel" or n.get_meta("paint") == "stalks":
			n.visible = false
	for k in 2:
		var w := k
		var place := HousePlan.wall(w)
		var to := place * Vector3(p.long[w] * 0.5, p.tall + 1.2, -1.0)
		cam.look_at_from_position(house.transform * (to + place * Vector3(r.randf_range(-1.0, 1.0), 6.0, 2.2)), house.transform * to, Vector3.BACK)
		# past the ridge one looks into the open house: a lid lies on that
		lid.transform = house.transform * place * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(5, p.straw_top(HousePlan.DEEP) - 0.35, -HousePlan.DEEP - 0.04 - 10.0))
		_draw()
		var img := view.get_texture().get_image()
		var c := img.get_data().count(value)
		if c > 0 and _near(img):
			_fault(i, "%d dots of wood look out of the straw over wall %d" % [c, w], img)
	lid.transform = Transform3D(Basis(), Vector3(0, -1000, 0))
	for n: Node in house.get_children():
		n.visible = true


## what can be told without looking: everything rests on something, no beam is too long, no cross
func _reason(i: int) -> void:
	var p := house.plan
	for w in 2:
		var place := HousePlan.wall(w)
		var l := p.long[w]
		var posts := p.posts(w)
		for k in posts.size() - 1:
			var gap := posts[k + 1] - posts[k]
			if gap < 0.45 or gap > 1.95:
				_fault(i, "posts %.2f apart" % gap)
			var a := p.rails(w, k)
			for y in a:
				if y < HousePlan.SILL + 0.15 or y > p.tall - HousePlan.PLATE - 0.15:
					_fault(i, "a rail without room, at %.2f" % y)
			if k > 0:
				for y in a:
					for z in p.rails(w, k - 1):
						if absf(y - z) < 0.2:
							_fault(i, "two rails make a cross with the post between them: %.2f and %.2f" % [y, z])
		var span := l - 0.16 - (HousePlan.DEEP - 0.09)
		if span / maxi(int(ceil(span / HousePlan.BEAM)), 1) > HousePlan.BEAM + 0.001:
			_fault(i, "the ridge beam is too long")
		for k in 30:                                             # the foot goes into the ground everywhere, and looks out of it everywhere
			var q := place * Vector3(l * k / 29.0, 0, -0.25)
			var g: float = p.ground.call(q.x, q.z)
			if g > -0.2:
				_fault(i, "the foot looks out of the ground only %.2f" % -g)
			var low := INF
			for n: Node in house.get_children():
				if str(n.name).begins_with("foot%d" % w) and str(n.name).contains("lime"):
					var box: AABB = (n as MeshInstance3D).mesh.get_aabb()
					if q.x >= box.position.x - 0.01 and q.x <= box.end.x + 0.01 and q.z >= box.position.z - 0.01 and q.z <= box.end.z + 0.01:
						low = minf(low, box.position.y)
			if low > g - 0.1:
				_fault(i, "the foot hangs over the ground at %.2f" % (l * k / 29.0))
	for n: Node in house.get_children():
		if n is MeshInstance3D and not n.is_queued_for_deletion():
			var box: AABB = (n as MeshInstance3D).mesh.get_aabb()
			if not box.is_finite():
				_fault(i, str(n.name) + " has corners nowhere")


## built anew in one go, the house must be the very same
func _same(i: int) -> void:
	var h := House.new()
	h._own = house._own
	h.plan = house.plan.copy()
	h.transform = house.transform
	h.build()
	for k: String in h._lumps:
		if not house._lumps.has(k):
			_fault(i, "pulled: " + k + " is missing")
			continue
		var a: Array = h._lumps[k][1]
		var b: Array = house._lumps[k][1]
		if a.size() != b.size():
			_fault(i, "pulled: " + k + " has other parts")
			continue
		for j in a.size():
			if a[j] is MeshInstance3D:
				var x: PackedVector3Array = a[j].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var y: PackedVector3Array = b[j].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var d: Vector3 = a[j].position - b[j].position
				if x.size() != y.size() or (x[0] + d).distance_to(y[0]) > 0.002 or (x[-1] + d).distance_to(y[-1]) > 0.002 or (x[x.size() / 2] + d).distance_to(y[x.size() / 2]) > 0.002:
					_fault(i, "pulled: " + k + " differs")
	for k: String in house._lumps:
		if not h._lumps.has(k):
			_fault(i, "pulled: " + k + " was left behind")
	h.free()
