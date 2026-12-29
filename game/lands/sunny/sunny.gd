extends Node3D
## What only the sunny hills have: fields with rows, fog that lies in the hollows at dawn, butterflies and swifts by day, fireflies at night.

const BUTTERFLIES := 130
const SWIFTS := 18
const FIREFLIES := 520
var land: Land
var _wings: MeshInstance3D
var _glow: MeshInstance3D
var _fog: Node3D


## one row for each kind of field, in the order of tools/art/lands/sunny_ground.py: dry meadow, ripe wheat, stubble, turned earth, lavender, olive grove, fallow.
## its tile, metres from row to row, how wide a row is, how much it stands up
const ROW := [[0, 9.0, 0.0, 0.0], [0, 5.2, 0.86, 0.10], [0, 3.4, 0.52, 0.10], [7, 1.5, 0.55, 0.55], [4, 1.9, 0.60, 0.70], [4, 9.0, 0.0, 0.0], [3, 6.0, 0.70, 0.05]]
const BETWEEN := [Vector3(1, 1, 1), Vector3(0.80, 0.74, 0.60), Vector3(0.92, 0.90, 0.82), Vector3(0.80, 0.74, 0.68), Vector3(0.92, 0.88, 0.80), Vector3(0.98, 0.93, 0.82), Vector3(0.80, 0.82, 0.66)]
const IN_ROW := [Vector3(1, 1, 1), Vector3(1.10, 1.02, 0.80), Vector3(1.22, 1.18, 1.05), Vector3(1.0, 0.93, 0.85), Vector3(1.0, 1.0, 1.0), Vector3(1, 1, 1), Vector3(0.88, 0.92, 0.72)]
## the tile of the row itself, how much the wind shows in it, and up to how many metres from the eye real plants stand on it (only on the near ground)
const MORE := [[0, 0.0], [0, 0.30], [0, 0.0], [7, 0.0], [8, 0.10, 116], [4, 0.0], [3, 0.12]]


func _init(of: Land) -> void:
	land = of
	name = "own"
	var row := PackedVector4Array()
	var more := PackedVector4Array()
	for i in 7:
		row.append(Vector4(ROW[i][0], ROW[i][1], ROW[i][2], ROW[i][3]))
		more.append(Vector4(MORE[i][0], MORE[i][1], MORE[i][2] if MORE[i].size() > 2 else 0, 0))
	for which: String in ["near", "far"]:
		var m := land.mat(which)
		m.set_shader_parameter("fields", load(land.path(which + "_fields.png")))
		m.set_shader_parameter("kind_row", row)
		m.set_shader_parameter("kind_more", more)
		m.set_shader_parameter("planted", 1.0 if which == "near" else 0.0)
		m.set_shader_parameter("kind_tint", PackedVector3Array(BETWEEN))
		m.set_shader_parameter("row_tint", PackedVector3Array(IN_ROW))
	for what: String in ["grass", "leaves", "silver", "bloom", "far_silver", "far_dark"]:
		land.mat(what).render_priority = 110                 # after the ink


func _ready() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 7
	var bed: Vector3 = land.spots.dome
	var way: Array = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json"))).line
	var fly := func(at: Vector3, corners: Array, kind: float, into: Array) -> void:
		var luck := Vector2(g.randf(), kind if kind >= 0.0 else g.randf())
		var n: int = into[0].size()
		for c: Vector2 in corners:
			into[0].append(at)
			into[1].append(c)
			into[2].append(luck)
		for i in range(1, corners.size() - 1):
			for k: int in [0, i, i + 1]:
				into[3].append(n + k)
	var day := [PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
	for i in BUTTERFLIES:
		var p: Vector3
		if i % 3 > 0:                                          # over the lavender, the others beside the way
			var a := g.randf() * TAU
			p = bed + Vector3(cos(a), 0, sin(a)) * sqrt(g.randf()) * 74.0
		else:
			var w: Array = way[g.randi() % way.size()]
			p = Vector3(w[0] + g.randf_range(-9, 9), 0, w[2] + g.randf_range(-9, 9))
		p.y = land.floor_at(p.x, p.z) + g.randf_range(1.1, 1.9)
		fly.call(p, [Vector2(0, 0.45), Vector2(1, 1), Vector2(0.9, -0.7), Vector2(0, -0.5)], 0.0, day)
		var t: Vector2 = day[2][-1]
		var luck := t.x                                        # its other wing goes with it
		var n: int = day[0].size()
		for c: Vector2 in [Vector2(0, 0.45), Vector2(-1, 1), Vector2(-0.9, -0.7), Vector2(0, -0.5)]:
			day[0].append(p)
			day[1].append(c)
			day[2].append(Vector2(luck, 0.0))
		for k: int in [0, 1, 2, 0, 2, 3]:
			day[3].append(n + k)
	for i in SWIFTS:
		var p := Vector3(g.randf_range(-70, 90), 0, g.randf_range(-60, 120))
		p.y = land.floor_at(p.x, p.z) + g.randf_range(34, 62)
		var luck := g.randf()
		for side: float in [-1.0, 1.0]:
			var n: int = day[0].size()
			for c: Vector2 in [Vector2(0, 0.30), Vector2(side, 0.05), Vector2(0, -0.16)]:
				day[0].append(p)
				day[1].append(c)
				day[2].append(Vector2(luck, 1.0))
			for k in 3:
				day[3].append(n + k)
	_wings = _made(day, "wings")
	var night := [PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
	for i in FIREFLIES:
		var w: Array = way[int(g.randf_range(0.05, 0.62) * way.size())]
		var p := Vector3(w[0] + g.randfn(0, 15), 0, w[2] + g.randfn(0, 15))
		p.y = land.floor_at(p.x, p.z) + g.randf_range(0.5, 2.1)
		fly.call(p, [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)], -1.0, night)
	_glow = _made(night, "glow")
	for n in land.get_children():
		if n is MultiMeshInstance3D and n.material_override == land.mat("veil"):
			_fog = n


func _made(what: Array, paint: String) -> MeshInstance3D:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = what[0]
	a[Mesh.ARRAY_TEX_UV] = what[1]
	a[Mesh.ARRAY_TEX_UV2] = what[2]
	a[Mesh.ARRAY_INDEX] = what[3]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 400, 800))
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = land.mat(paint)
	(n.material_override as ShaderMaterial).render_priority = 112
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 2
	add_child(n)
	return n


func hour(now: Dictionary) -> void:
	if not _wings:
		return
	var dark: float = smoothstep(0.35, 0.9, now.stars)
	_glow.visible = dark > 0.0
	land.mat("glow").set_shader_parameter("much", dark)
	_wings.visible = now.stars < 0.03
	land.mat("wings").set_shader_parameter("much", 1.0 - smoothstep(0.2, 0.8, now.mist))
	if _fog:
		_fog.visible = now.mist > 0.12
	land.mat("veil").set_shader_parameter("thick", smoothstep(0.12, 0.95, now.mist) * 0.85)
