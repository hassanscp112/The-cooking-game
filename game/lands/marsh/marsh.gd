extends Node3D
## What only the reed marsh has: its own water in the mirror, the gusts that run over the reeds, lanterns and hearths that burn when it gets dark.
##   land.own.wind = 0.6; land.show_hour(17.0)

const WARM := Vector3(1.05, 0.56, 0.22)
var land: Land
var wind := 0.6
var lamps: Array[Vector4] = []
var _seen := Vector3.INF
var _lit: Array[ShaderMaterial] = []
var _plain := {}                                            # Throng: [the many it shows close by, their plainer twins in the water]
var _crown: MeshInstance3D
var _beams: MeshInstance3D
var _hall := []
var _much := {}                                             # which of them show at this hour


func _init(of: Land) -> void:
	land = of
	name = "own"
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var map: Texture2D = load(land.path("mere.png"))
	land.mat("mere").set_shader_parameter("mere", map)
	land.glass.waters.append(land.mat("mere"))
	var s := Vector4(1024, 1024, 1024, 1024)
	land.mat("edge").set_shader_parameter("boxes", [Vector4(576.5, 768.5, 223, 127) / s, Vector4(800.5, 768.5, 223, 127) / s, Vector4(576.5, 896.5, 223, 127) / s])
	if told.has("hall"):
		var h: Array = told.hall
		land.mat("woven").set_shader_parameter("mere", map)
		_hall = h
		for what: String in ["woven", "beams"]:
			land.mat(what).set_shader_parameter("hall", Vector4(h[0], h[2], h[3], h[4]))
			land.mat(what).set_shader_parameter("hall_is", Vector4(h[5], h[6], h[7], h[1]))
		var inside := BoxMesh.new()
		inside.size = Vector3(h[5] * 2.0 - 0.3, h[7], h[6] * 2.0)
		_beams = _add("beams", inside, 2)
		_beams.transform = Transform3D(Basis(Vector3.UP, atan2(-h[4], h[3])), Vector3(h[0], h[1] + h[7] * 0.5 + 0.09, h[2]))
	_add("starlings", _crowd_mesh(520, [Vector2(0, 1), Vector2(-1, -0.2), Vector2(0, -0.8), Vector2(1, -0.2)], [0, 1, 2, 0, 2, 3]), 2 | Mirror.LAYER)
	_add("geese", _crowd_mesh(16, [Vector2(0, 1), Vector2(-1, -0.1), Vector2(0, -0.9), Vector2(1, -0.1)], [0, 1, 2, 0, 2, 3]), 2 | Mirror.LAYER)
	_add("motes", _crowd_mesh(170, [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)], [0, 1, 2, 0, 2, 3]), 2)
	_mist(told.get("mist", []))
	for l: Array in told.get("lamps", []):
		lamps.append(Vector4(l[0], l[1], l[2], l[3]))
	for what: String in ["near", "woven", "reeds", "bent"]:
		_lit.append(land.mat(what))
	for c in land.crowds:
		if c._many.size() > 1 and c._many[0].size() and c._many[1].size() == c._many[0].size() and c.get_child(0).material_override in [land.mat("woven")]:
			_twin(c)
	for n: Node in land.get_children():
		if n is MeshInstance3D and String(n.name).begins_with("crown"):
			_crown = n


## a mesh that its own shader moves about
func _add(paint: String, mesh: Mesh, layers: int) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.name = paint
	n.mesh = mesh
	n.material_override = land.mat(paint)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = layers
	add_child(n)
	return n


static func _crowd_mesh(many: int, corners: Array, tris: Array) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var luck := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var l := Vector2(g.randf(), float(i) / many)
		for c: Vector2 in corners:
			v.append(p)
			uv.append(c)
			luck.append(l)
		for k: int in tris:
			t.append(i * corners.size() + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = luck
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
	return m


## each: x, z, how wide, how high
func _mist(them: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = them.size()
	for i in them.size():
		var m: Array = them[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(m[2], m[3], 1.0)), Vector3(m[0], 0.05, m[1])))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), 0, 0, 0))
	mm.custom_aabb = AABB(Vector3(-600, -10, -600), Vector3(1200, 60, 1200))
	var n := MultiMeshInstance3D.new()
	n.name = "mist"
	n.multimesh = mm
	n.material_override = land.mat("mist")
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	n.sorting_offset = 100.0
	add_child(n)


## what stands close by is in the water in its plainer shape: nobody sees the difference there, and it costs half
func _twin(c: Throng) -> void:
	var pairs := []
	for i: int in c._many[0].size():
		var fine: MultiMeshInstance3D = c.get_child(i)
		var plain: MultiMeshInstance3D = c.get_child(c._many[0].size() + i)
		if not fine.layers & Mirror.LAYER:
			continue
		var twin: MultiMeshInstance3D = plain.duplicate()
		twin.multimesh = plain.multimesh.duplicate()
		twin.layers = Mirror.LAYER
		fine.layers &= ~Mirror.LAYER
		add_child(twin)
		pairs.append([fine, twin])
	_plain[c] = pairs


func hour(now: Dictionary) -> void:
	for m in land._all:
		m.set_shader_parameter("wind_much", wind)
	var up: Vector3 = now.up
	var dark := smoothstep(0.50, 0.30, up.y)
	land.mat("woven").set_shader_parameter("flame", dark)
	for m in _lit:
		m.set_shader_parameter("lamp_light", WARM * dark * 2.4)
	var sun: Vector3 = now.sun
	var low: float = smoothstep(0.62, 0.18, now.to.y) * smoothstep(0.10, 0.45, sun.x) * (1.0 - dark)      # the sun stands low
	var evening: bool = now.to.x < 0.0
	_much = {starlings = low if evening else 0.0, geese = 1.0 - dark, motes = maxf(low * 0.9, dark), mist = smoothstep(0.24, 0.62, now.mist), beams = low}
	for what: String in _much:
		var n: Node3D = get_node_or_null(what)
		if n:
			n.visible = _much[what] > 0.02
			land.mat(what).set_shader_parameter("much", _much[what])
	land.mat("motes").set_shader_parameter("night", dark)


## the eight lanterns nearest to the eye; the last ones are faded, so that none of them jumps on or off
func _process(_dt: float) -> void:
	for c in land.crowds:                                    # an empty crowd would still be counted (and drawn?) once
		for n: MultiMeshInstance3D in c.get_children():
			n.visible = n.multimesh.instance_count > 0
		for p: Array in _plain.get(c, []):
			var many: int = p[0].multimesh.instance_count
			p[1].visible = many > 0
			if many and (p[1].multimesh.instance_count != many or c._at != p[1].get_meta("at", Vector3.INF)):
				p[1].multimesh.instance_count = many
				p[1].multimesh.buffer = p[0].multimesh.buffer
				p[1].set_meta("at", c._at)
	var cam := get_viewport().get_camera_3d()
	if cam and _beams:
		var at := cam.global_position - Vector3(_hall[0], _hall[1], _hall[2])
		var u := at.x * float(_hall[3]) + at.z * float(_hall[4])
		var w := at.z * float(_hall[3]) - at.x * float(_hall[4])
		_beams.visible = _much.get("beams", 0.0) > 0.02 and absf(u) < _hall[5] and absf(w) < _hall[6] and at.y < _hall[7]
	if cam and _crown:                                        # the tops of the reeds as one sheet: only for whoever looks over them
		_crown.visible = cam.global_position.y > 3.2
	if cam == null or cam.global_position.distance_to(_seen) < 1.0:
		return
	_seen = cam.global_position
	var p := _seen - cam.global_basis.z * 9.0                 # rather those before the eye than those behind it
	var near := lamps.duplicate()
	var away := func(l: Vector4) -> float: return Vector3(l.x, l.y, l.z).distance_to(p) / sqrt(l.w)      # a hearth counts from further away than a lantern
	near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return away.call(a) < away.call(b))
	var last: float = away.call(near[8]) if near.size() > 8 else 1e6
	var out: Array[Vector4] = []
	for i in mini(8, near.size()):
		var l: Vector4 = near[i]
		l.w *= smoothstep(0.0, 0.18, 1.0 - away.call(l) / last)
		out.append(l)
	for m in _lit:
		m.set_shader_parameter("lamps", out)

