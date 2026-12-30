extends Node3D
## What only the green valley has: the high meadow round the eye (sward.gdshader), and that grass gets no ink lines.

const RINGS := [                                              # pieces this wide, from where to where, tufts in a square metre, how big
	[8.0, 0.0, 17.0, 6.0, 0.98],
	[16.0, 15.0, 46.0, 1.15, 1.5],
	[32.0, 41.0, 120.0, 0.20, 2.9]]
var land: Land
var _rings := []
var _at := Vector3.INF
var _way := Vector3.ZERO
var _fov := 0.0


func _init(of: Land) -> void:
	land = of
	name = "own"
	if land.ink:
		var s := Shader.new()
		s.code = (load("res://look/ink.gdshader") as Shader).code.replace("render_mode", "stencil_mode read, compare_not_equal, 7;\nrender_mode")
		land.ink.shader = s


func _ready() -> void:
	var img := Image.create_from_data(1025, 1025, false, Image.FORMAT_RF, FileAccess.get_file_as_bytes(land.path("heights.bin")))
	var high := ImageTexture.create_from_image(img)
	var boxes := PackedVector4Array()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(land.path("places.json")))
	var told: Dictionary = all.boxes
	land.mat("far_trees").set_shader_parameter("tall", PackedFloat32Array(all.tall + [1.0, 1.0, 1.0]))
	for k: String in ["grass", "seed", "low", "hay", "yellow", "white", "violet", "red"]:
		boxes.append(Vector4(told[k][0], told[k][1], told[k][2], told[k][3]))
	for k: String in ["river", "brook"]:
		land.mat(k).set_shader_parameter("wakes", load(land.path("wakes.png")))
	var base := land.mat("sward")
	for i in RINGS.size():
		var r: Array = RINGS[i]
		var m: ShaderMaterial = base if i == 0 else base.duplicate()
		if i > 0:
			land._all.append(m)
		m.set_shader_parameter("heights", high)
		m.set_shader_parameter("faces", load(land.path("near_faces.png")))
		m.set_shader_parameter("sward", load(land.path("sward.png")))
		m.set_shader_parameter("boxes", boxes)
		m.set_shader_parameter("piece", r[0])
		m.set_shader_parameter("from_to", Vector2(r[1], r[2]))
		m.set_shader_parameter("big", r[4])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true                                 # without it this renderer reads rubbish
		mm.mesh = _tufts(int(r[0] * r[0] * r[3]), 31 + i)
		mm.custom_aabb = AABB(Vector3(-300, -100, -300), Vector3(600, 500, 600))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.material_override = m
		n.layers = 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		_rings.append(mm)


## one piece of meadow: cards of one metre, each with its own luck
func _tufts(many: int, seed_: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = seed_
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var t := PackedInt32Array()
	var side := int(ceil(sqrt(many)))
	for k in many:
		var i := v.size()
		var p := Vector2((k % side + g.randf_range(-0.2, 1.2)) / side, (k / side + g.randf_range(-0.2, 1.2)) / ceil(float(many) / side))
		var luck := Color(g.randf(), g.randf(), 0, 1)
		for q: Vector2 in [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 1)]:
			v.append(Vector3(q.x, q.y, 0))
			uv.append(Vector2(q.x + 0.5, 1.0 - q.y))
			uv2.append(p)
			c.append(luck)
		t.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func hour(_now: Dictionary) -> void:
	pass


## which pieces lie before the eye; each stands where its corner is, the tufts find the ground themselves
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var e := cam.global_position
	var w := -cam.global_basis.z
	if e.distance_to(_at) < 0.5 and w.dot(_way) > 0.9995 and absf(cam.fov - _fov) < 0.5:
		return
	_at = e
	_way = w
	_fov = cam.fov
	var over := e.y - land.ground(clampf(e.x, -255, 255), clampf(e.z, -255, 255))
	var half := atan(tan(deg_to_rad(cam.fov) * 0.5) * 1.7778) + 0.12      # get_frustum() still knows the last picture's place here
	for i in RINGS.size():
		var wide: float = RINGS[i][0]
		var mid := Vector2i(floori(e.x / wide), floori(e.z / wide))
		var reach := int(ceil(RINGS[i][2] / wide)) + 1
		var rows := PackedFloat32Array()
		for z in range(mid.y - reach, mid.y + reach + 1):
			for x in range(mid.x - reach, mid.x + reach + 1):
				var m := (Vector2(x, z) + Vector2(0.5, 0.5)) * wide
				var d := Vector2(e.x, e.z).distance_to(m)
				if maxf(absf(m.x), absf(m.y)) > 256.0 or d - wide * 0.71 > RINGS[i][2] or d + wide * 0.71 < RINGS[i][1] * 0.8 or over > RINGS[i][2]:
					continue
				var h := land.ground(m.x, m.y)
				var c := Vector3(m.x, h + 0.4, m.y)
				var to := c - e
				var r := wide * 0.71 + 1.0
				if to.length() < r or w.angle_to(to) < half + asin(r / to.length()):
					rows.append_array([1, 0, 0, x * wide, 0, 1, 0, h, 0, 0, 1, z * wide, 1, 1, 1, 1])
		var mm: MultiMesh = _rings[i]
		mm.instance_count = rows.size() / 16
		if rows.size():
			mm.buffer = rows
