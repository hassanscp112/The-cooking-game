class_name Straw
extends Node3D
## Long grass as far as one sees, in three finenesses. Only a few square patches are kept, one shape each; every frame they are laid out
## before the eye. Heights and where it grows come from pictures of the land: NAME_high.bin, NAME_grows.png (see savanna.py), so no tuft has a place in memory.

const RINGS := [                                              # patch: metres, gap: between two tufts, from, until: metres from the eye
	{patch = 6.0, gap = 0.43, from = Vector2(-2, -1), until = Vector2(15, 21), size = Vector2(0.98, 1.16), sheet = "straw_a.png", cells = Vector2(4, 1), cards = 2},
	{patch = 12.0, gap = 0.92, from = Vector2(12, 18), until = Vector2(56, 76), size = Vector2(2.1, 1.04), sheet = "straw_b.png", cells = Vector2(1, 4), cards = 1},
	{patch = 32.0, gap = 4.0, from = Vector2(52, 72), until = Vector2(230, 320), size = Vector2(7.0, 0.95), sheet = "straw_c.png", cells = Vector2(1, 4), cards = 1},
]
var land: Land
var tufts := 0
var _rings := []


func _init(of: Land) -> void:
	land = of


func _ready() -> void:
	var near := _high("near_high.bin")
	var far := _high("far_high.bin")
	for r: Dictionary in RINGS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _patch(r)
		mm.custom_aabb = AABB(Vector3(-2100, -400, -2100), Vector3(4200, 1600, 4200))
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.layers = 2
		var paint: ShaderMaterial = land.mat("straw").duplicate()
		land._all.append(paint)
		paint.render_priority = -90                           # after the sky, before smoke, flames and steam
		paint.set_shader_parameter("sheet", load(land.path(r.sheet)))
		paint.set_shader_parameter("near_high", near)
		paint.set_shader_parameter("far_high", far)
		paint.set_shader_parameter("near_grows", load(land.path("near_grows.png")))
		paint.set_shader_parameter("far_grows", load(land.path("far_grows.png")))
		paint.set_shader_parameter("from", r.from)
		paint.set_shader_parameter("until", r.until)
		paint.set_shader_parameter("size", r.size)
		paint.set_shader_parameter("cells", r.cells)
		paint.set_shader_parameter("patch_", r.patch)
		paint.set_shader_parameter("even", 0.0 if r.patch < 30.0 else 1.0)
		paint.set_shader_parameter("turns", 1.0 if r.cards == 1 else 0.0)
		n.material_override = paint
		add_child(n)
		_rings.append([r, mm, paint])


func _high(file: String) -> ImageTexture:
	var b := FileAccess.get_file_as_bytes(land.path(file))
	var n := int(sqrt(b.size() / 2.0))
	return ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RH, b))


static func _patch(r: Dictionary) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 11
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var luck := PackedVector2Array()
	var t := PackedInt32Array()
	var many := int(r.patch / r.gap)
	var step: float = r.patch / many
	for i in many:
		for j in many:
			var p := Vector3((i + g.randf()) * step - r.patch * 0.5, 0.0, (j + g.randf()) * step - r.patch * 0.5)
			var l := Vector2(g.randf(), g.randf())
			for c in int(r.cards):
				var k := v.size()
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					v.append(p)
					uv.append(q + Vector2(2.0 * c, 0.0))
					luck.append(l)
				for q: int in [0, 1, 2, 0, 2, 3]:
					t.append(k + q)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = luck
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		lay(cam)


## puts the patches where one looks
func lay(cam: Camera3D) -> void:
	var p := cam.global_position
	var w := -cam.global_basis.z
	var flat := Vector2(w.x, w.z)
	var down := absf(w.y) > 0.75
	flat = flat.normalized() if flat.length() > 0.01 else Vector2.RIGHT
	var wide := atan(tan(deg_to_rad(cam.fov) * 0.5) * 1.7778 / maxf(cos(asin(clampf(w.y, -0.99, 0.99))), 0.3)) + 0.06
	tufts = 0
	for one: Array in _rings:
		var r: Dictionary = one[0]
		var s: float = r.patch
		var round_: float = s * 0.75
		var last: float = r.until.y
		var got := PackedFloat32Array()
		var i0 := int(floor((p.x - last) / s))
		var j0 := int(floor((p.z - last) / s))
		for i in range(i0, i0 + int(2.0 * last / s) + 3):
			for j in range(j0, j0 + int(2.0 * last / s) + 3):
				var mid := Vector2((i + 0.5) * s, (j + 0.5) * s)
				var to := mid - Vector2(p.x, p.z)
				var d := to.length()
				if d - round_ > last or d + round_ < r.from.x or absf(mid.x) > 500.0 or absf(mid.y) > 500.0:
					continue
				if not down and d > round_ and absf(flat.angle_to(to)) > wide + asin(round_ / d):
					continue
				got.append_array([1.0, 0.0, 0.0, mid.x, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, mid.y])
		var mm: MultiMesh = one[1]
		mm.instance_count = got.size() / 12
		if got.size():
			mm.buffer = got
		tufts += mm.instance_count * int(s / r.gap) ** 2
		(one[2] as ShaderMaterial).set_shader_parameter("walker", p)
