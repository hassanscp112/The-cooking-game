extends Node3D
## What only the warm coast has: the pictures its water needs, the creek's mirror (only beside the creek), boats that ride on the lagoon, small fish,
## hermit crabs on the sand (they draw in their legs when somebody comes near), fireflies between the mangroves at night.
##   land.own.glimmers = 0.0      no blue glimmer in the breaking waves at night

const CREEK := Rect2(-128, 124, 260, 124)                     # x, z: where the still water lies
var land: Land
var sea: Sea                                                 # the shared one, outside the reef: sea.high = 2.5 is a storm
var glimmers := 1.0
var _water: ShaderMaterial
var _boats: Array = []
var _crabs := MultiMesh.new()
var _walks: Array = []                                        # of each crab: where it lives, which way it goes, how long it still walks or waits, how fast now
var _flies: MultiMeshInstance3D
var _luck := RandomNumberGenerator.new()
var _twins := {}                                             # Throng: [the many it shows close by, their plainer twins in the water]
var _had := {}


func _init(of: Land) -> void:
	land = of
	name = "own"


func _ready() -> void:
	var near := _table("shore.bin")
	var far := _table("shore_far.bin")
	for paint in ["fish", "crab", "boat", "flies"]:            # those only this script uses do not exist yet
		land.mat(paint)
	for m in land._all:
		if m.shader.resource_path.begins_with("res://lands/beach/"):
			m.set_shader_parameter("coast_map", near)
			m.set_shader_parameter("coast_far", far)
			m.set_shader_parameter("foam_map", load("res://lands/sea/foam.png"))
	_water = land.mat("lagoon")
	_water.set_shader_parameter("faces", load(land.path("near_faces.png")))
	land.glass.waters.append(_water)
	sea = Sea.new(land)
	add_child(sea)
	sea.feed(_water)
	for n in land.get_children():
		if n is MeshInstance3D and n.material_override == _water:
			n.extra_cull_margin = 2.0
			n.sorting_offset = -50.0                              # before mist and leaves with soft edges
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var k: Node = (load(land.path("kinds.glb")) as PackedScene).instantiate()
	for i in (told.boats as Array).size():
		var b: Array = told.boats[i]
		var n := MeshInstance3D.new()
		n.mesh = (k.find_child("boat_%d" % [0, 1, 1][i], true, false) as MeshInstance3D).mesh
		n.material_override = land.mat("boat")
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2 | Mirror.LAYER
		add_child(n)
		_boats.append([n, Vector3(b[0], 0.0, b[1]), float(b[2])])
	_shoals((k.find_child("fish", true, false) as MeshInstance3D).mesh, told.shoals)
	_crabs_in((k.find_child("crab", true, false) as MeshInstance3D).mesh, told.crabs)
	_fireflies(told.flies)
	k.free()
	_water.set_shader_parameter("boats", _boats.map(func(b: Array) -> Vector4: return Vector4(b[1].x, b[1].z, b[2], [2.95, 2.4, 2.4][_boats.find(b)])))
	for c in land.crowds:
		if String(c.name).begins_with("mangrove") and c._many.size() == 2 and c._many[0]:
			_twin(c)


func _many(mm: MultiMesh, mesh: Mesh, many: int, paint: String, room: AABB) -> MultiMeshInstance3D:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = many
	mm.custom_aabb = room
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = land.mat(paint)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)
	return n


func _shoals(mesh: Mesh, them: Array) -> void:
	for s: Array in them:                                    # x, z, how deep, how many, kind
		var mm := MultiMesh.new()
		var n := _many(mm, mesh, int(s[3]), "fish", AABB(Vector3(s[0] - 14.0, -3.0, s[1] - 14.0), Vector3(28, 4, 28)))
		n.visibility_range_end = 60.0
		for i in int(s[3]):
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _luck.randf_range(1.2, 1.9)), Vector3(s[0], s[2], s[1])))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(_luck.randf(), _luck.randf(), _luck.randf(), s[4]))


func _crabs_in(mesh: Mesh, them: Array) -> void:
	_many(_crabs, mesh, them.size(), "crab", AABB(Vector3(-140, -1, -260), Vector3(200, 8, 420))).visibility_range_end = 0.0
	for p: Array in them:
		_walks.append([Vector2(p[0], p[1]), Vector2(p[0], p[1]), _luck.randf() * TAU, _luck.randf_range(0.5, 6.0), 0.0, _luck.randf_range(0.8, 1.35)])


func _fireflies(them: Array) -> void:
	var mm := MultiMesh.new()
	_flies = _many(mm, Throng._quad(), them.size(), "flies", AABB(Vector3(-130, 0, 120), Vector3(260, 9, 130)))
	for i in them.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(them[i][0], them[i][1], them[i][2])))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(_luck.randf(), _luck.randf(), 0, 0))
	_flies.layers = 2 | Mirror.LAYER
	_flies.visible = false


func _walk(dt: float, eye: Vector3) -> void:
	for i in _walks.size():
		var w: Array = _walks[i]                              # home, place, direction, time left, speed now, size
		var p: Vector2 = w[1]
		var d := p.distance_to(Vector2(eye.x, eye.z))
		if d > 45.0 and _crabs.get_instance_custom_data(i).a > 0.5:
			continue
		w[3] -= dt
		var goes: bool = fmod(w[3] + 100.0, 9.0) > 4.0 and d > 2.6      # it waits, and it hides when somebody stands beside it
		if w[3] < 0.0:
			w[3] = _luck.randf_range(3.0, 9.0)
			w[2] = ((w[0] as Vector2) - p).angle() + _luck.randf_range(-1.2, 1.2)
		w[4] = move_toward(w[4], 1.0 if goes else 0.0, dt * 3.0)
		p += Vector2.from_angle(w[2]) * 0.13 * w[4] * dt
		w[1] = p
		var y := land.ground(p.x, p.y)
		var n := Vector3(land.ground(p.x - 0.4, p.y) - land.ground(p.x + 0.4, p.y), 0.8, land.ground(p.x, p.y - 0.4) - land.ground(p.x, p.y + 0.4)).normalized()
		var x := Vector3(cos(w[2]), 0.0, sin(w[2]))
		x = (x - n * x.dot(n)).normalized()
		_crabs.set_instance_transform(i, Transform3D(Basis(x, n, x.cross(n)) * float(w[5]), Vector3(p.x, y, p.y)))
		_crabs.set_instance_color(i, Color.WHITE)
		_crabs.set_instance_custom_data(i, Color(fmod(i * 0.37, 1.0), fmod(i * 0.61, 1.0), w[4], 1.0))


## in the mirror even the mangroves close by are plain ones: their roots are dear
func _twin(c: Throng) -> void:
	var pairs := []
	for i: int in c._many[0].size():
		var fine: MultiMeshInstance3D = c.get_child(i)
		var plain: MultiMeshInstance3D = c.get_child(c._many[0].size() + i)
		var twin: MultiMeshInstance3D = plain.duplicate()
		twin.multimesh = plain.multimesh.duplicate()
		twin.layers = Mirror.LAYER
		fine.layers &= ~Mirror.LAYER
		add_child(twin)
		pairs.append([fine, twin])
	_twins[c] = pairs


func _table(file: String) -> ImageTexture:
	var a := FileAccess.get_file_as_bytes(land.path(file))
	var n := int(sqrt(a.size() / 8.0))
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBAH, a))


func hour(now: Dictionary) -> void:
	if _water:
		for paint: String in ["lagoon", "near"]:
			land.mat(paint).set_shader_parameter("shines", now.glimmer * glimmers)
		_flies.visible = now.glimmer > 0.05
		land.mat("flies").set_shader_parameter("much", minf(now.glimmer * 2.5, 1.0))


func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_walk(dt, cam.global_position)
	var p := Vector2(cam.global_position.x, cam.global_position.z)
	var off := p.distance_to(p.clamp(CREEK.position, CREEK.end))
	var to := CREEK.get_center() - p
	var way := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z)
	var on := off < 60.0 and (off < 1.0 or to.dot(way) > -0.2 * to.length())
	_water.set_shader_parameter("mirrors", smoothstep(60.0, 40.0, off) if on else 0.0)
	land.glass.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on:
		for c: Throng in _twins:
			var has: PackedInt32Array = c._has[0] if c._has else PackedInt32Array()
			if _had.get(c) == has:
				continue
			_had[c] = has
			for p2: Array in _twins[c]:
				var mm: MultiMesh = p2[1].multimesh
				mm.instance_count = p2[0].multimesh.instance_count
				p2[1].visible = has.size() > 0
				if has:
					mm.buffer = p2[0].multimesh.buffer
	var t := Time.get_ticks_msec() * 0.001
	for i in _boats.size():
		var b: Array = _boats[i]
		var s := t * (0.9 + 0.13 * i) + i * 2.1
		var n: MeshInstance3D = b[0]
		n.transform = Transform3D(Basis.from_euler(Vector3(sin(s) * 0.035, b[2] + sin(s * 0.31) * 0.05, sin(s * 0.77 + 1.0) * 0.022)), b[1] + Vector3(0, 0.17 + 0.035 * sin(s * 0.9 + 0.6), 0))
