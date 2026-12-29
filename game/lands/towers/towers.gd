extends Node3D
## What only the land of the stone towers has: its river in the mirror, mist that lies on the water, lanterns of woven cane from dusk on.
##   land.own.misty = 1.4; land.show_hour(7.0)       how much mist there is, 0 to 1.6 (1: as the hour wants it)
##   land.own.raining = 0.7; land.show_hour(10.0)    how hard it rains, 0 to 1: fine warm rain that makes the towers behind each other paler and paler

const WARM := Vector3(1.05, 0.56, 0.22)
const SHEETS := [                                            # the short grass that goes with the eye: how wide, how many tufts, half as wide as one is, how tall
	{box = 21.0, many = 4356, card = Vector2(0.19, 0.25)},
	{box = 60.0, many = 4356, card = Vector2(0.46, 0.33)},
]
var land: Land
const DROPS := 1400
const SWIFTS := 52
var misty := 1.0
var raining := 0.0
var lamps: Array[Vector4] = []
var _seen := Vector3.INF
var _lit: Array[ShaderMaterial] = []
var _plain := {}                                            # Throng: [the many it shows close by, their plainer twins in the water]
var _mist: MultiMeshInstance3D
var _rain := MeshInstance3D.new()
var _swifts := MeshInstance3D.new()


func _init(of: Land) -> void:
	land = of
	name = "own"
	var told: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var m := land.mat("river")
	m.set_shader_parameter("river", load(land.path("river.png")))
	land.glass.waters.append(m)
	for l: Array in told.get("lamps", []):
		lamps.append(Vector4(l[0], l[1], l[2], l[3]))
	for what: String in ["near", "tower", "river", "cane", "deck", "drip", "slab", "boulder", "trunk"]:
		_lit.append(land.mat(what))
	for n in land.get_children():                            # towers and banks have a plainer twin that is only in the water
		if n is MeshInstance3D and String(n.name).begins_with("glass"):
			n.layers = Mirror.LAYER
	_banks(told.get("mist", []))
	_grass()
	_rain.mesh = _strewn(DROPS, 6, [Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)], [0, 1, 2, 0, 2, 3], true)
	_swifts.mesh = _strewn(SWIFTS, 8, [Vector3(0, 0, 0.22), Vector3(-1, 0, -0.42), Vector3(0, 0, -0.16), Vector3(1, 0, -0.42)], [0, 1, 2, 0, 2, 3], false)
	for one: Array in [[_rain, "rain"], [_swifts, "swifts"]]:
		one[0].material_override = land.mat(one[1])
		one[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one[0].layers = 2
		one[0].sorting_offset = 95.0
		add_child(one[0])
	for c in land.crowds:
		if c._many.size() > 1 and c._many[0].size() and c._many[1].size() == c._many[0].size():
			_twin(c)


## many small things in one mesh. corners: of each of them. in_box: they lie somewhere in a box one metre wide (VERTEX) and their corners are in UV, or else VERTEX is the corner
func _strewn(many: int, luck: int, corners: Array, order: Array, in_box: bool) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var t := PackedInt32Array()
	for i in many:
		var p := Vector3(g.randf(), g.randf(), g.randf())
		var l := Vector2(g.randf(), float(i) / many)
		for c: Vector3 in corners:
			v.append(p if in_box else c)
			uv.append(Vector2(c.x, c.y))
			uv2.append(l)
		for k: int in order:
			t.append(i * corners.size() + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2600, 4200))
	return m


func _grass() -> void:
	var n := land._n
	var ground := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, land._heights.to_byte_array()))
	for i in SHEETS.size():
		var s: Dictionary = SHEETS[i]
		var m := land.mat("blades") if i == 0 else land.new_mat(land.look, "blades", land.path(""), land.path(""), land.path(""))
		m.set_shader_parameter("ground", ground)
		m.set_shader_parameter("river", load(land.path("river.png")))
		m.set_shader_parameter("box", s.box)
		m.set_shader_parameter("inner", SHEETS[i - 1].box if i else 0.0)
		m.set_shader_parameter("card", s.card)
		m.render_priority = 5 - i
		_lit.append(m)
		var one := MeshInstance3D.new()
		one.mesh = _tufts(s.many, 3 + i)
		one.material_override = m
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one.layers = 2
		add_child(one)


func _tufts(many: int, luck: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	var side := int(sqrt(many))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var t := PackedInt32Array()
	for i in side * side:
		var p := Vector3((i % side + g.randf()) / side, 0.0, (i / side + g.randf()) / side)
		var l := Vector2(g.randf(), g.randf())
		var c := Color(g.randf(), g.randf(), g.randf())
		for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(p)
			uv.append(e)
			uv2.append(l)
			col.append(c)
		for k: int in [0, 1, 2, 0, 2, 3]:
			t.append(i * 4 + k)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-2100, -1000, -2100), Vector3(4200, 2600, 4200))
	return m


## low banks of mist, each: x, z, how wide, how high
func _banks(them: Array) -> void:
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
	mm.custom_aabb = AABB(Vector3(-900, -10, -900), Vector3(1800, 60, 1800))
	_mist = MultiMeshInstance3D.new()
	_mist.name = "mist"
	_mist.multimesh = mm
	_mist.material_override = land.mat("mist")
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mist.layers = 2
	_mist.sorting_offset = 90.0
	add_child(_mist)


## what stands close by is in the water in its plainer shape: nobody sees the difference there, and it costs half
func _twin(c: Throng) -> void:
	var pairs := []
	for i: int in c._many[0].size():
		var fine: MultiMeshInstance3D = c._many[0][i][0]
		var plain: MultiMeshInstance3D = c._many[1][i][0]
		if not fine.layers & Mirror.LAYER:
			continue
		var twin: MultiMeshInstance3D = plain.duplicate()
		twin.multimesh = plain.multimesh.duplicate()
		twin.layers = Mirror.LAYER
		fine.layers &= ~Mirror.LAYER
		add_child(twin)
		pairs.append([fine, twin])
	if pairs:
		_plain[c] = pairs


func before(now: Dictionary) -> void:
	var s := raining
	if s > 0.0:                                              # rain takes the sun and what is far away
		var dull: Vector3 = now.up * 0.70 + now.sun * 0.05
		now.air = (now.air as Vector3).lerp(dull, s * 0.85)
		now.glow *= 1.0 - s
		now.sun *= 1.0 - 0.92 * s
		now.up *= 1.0 - 0.10 * s
		now.far = lerpf(now.far, 420.0, pow(s, 0.4))
		now.mist = lerpf(now.mist, 0.42, s)
	land.sky.set_shader_parameter("hidden", minf(s * 1.4, 0.90))
	now.mist *= misty
	now.far = now.far / lerpf(1.0, 1.5, clampf(misty - 1.0, 0.0, 1.0)) * lerpf(1.8, 1.0, clampf(misty, 0.0, 1.0))


func hour(now: Dictionary) -> void:
	_rain.visible = raining > 0.01
	land.mat("rain").set_shader_parameter("much", raining)
	land.mat("river").set_shader_parameter("raining", raining)
	for what: String in ["near", "tower", "far_tower", "cane", "deck", "slab", "boulder", "trunk"]:
		land.mat(what).set_shader_parameter("wet", raining)
	var up: Vector3 = now.up
	var dark := smoothstep(0.70, 0.50, up.y / (land.look.light as Vector2).x)      # half at a quarter to seven in the evening
	land.mat("lamp").set_shader_parameter("lit", dark)
	for m in _lit:
		m.set_shader_parameter("lamp_light", WARM * dark * 3.0)
	_swifts.visible = dark < 0.5 and raining < 0.3
	var much: float = smoothstep(0.16, 0.60, now.mist)
	_mist.visible = much > 0.02
	land.mat("mist").set_shader_parameter("much", much)
	land.mat("veil").set_shader_parameter("thick", 0.35 + 0.65 * smoothstep(0.05, 0.6, now.mist))


## the eight lanterns nearest to the eye; the last ones are faded, so that none of them jumps on or off
func _process(_dt: float) -> void:
	for c: Throng in _plain:
		for p: Array in _plain[c]:
			var many: int = p[0].multimesh.instance_count if p[0].visible else 0
			p[1].visible = many > 0
			if many and (p[1].multimesh.instance_count != many or c._at != p[1].get_meta("at", Vector3.INF)):
				p[1].multimesh.instance_count = many
				p[1].multimesh.buffer = p[0].multimesh.buffer
				p[1].set_meta("at", c._at)
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(_seen) < 1.0:
		return
	_seen = cam.global_position
	var p := _seen - cam.global_basis.z * 9.0                 # rather those before the eye than those behind it
	var near := lamps.duplicate()
	var away := func(l: Vector4) -> float: return Vector3(l.x, l.y, l.z).distance_to(p) / sqrt(l.w)
	near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return away.call(a) < away.call(b))
	var last: float = away.call(near[8]) if near.size() > 8 else 1e6
	var out: Array[Vector4] = []
	for i in mini(8, near.size()):
		var l: Vector4 = near[i]
		l.w *= smoothstep(0.0, 0.18, 1.0 - away.call(l) / last)
		out.append(l)
	for m in _lit:
		m.set_shader_parameter("lamps", out)
