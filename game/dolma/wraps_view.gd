class_name WrapsView
extends Node3D
## Draws many leaves at once, flat, half rolled or finished: one picture call for all leaves, one for what is in them.

static var _fine: ArrayMesh
static var _light: ArrayMesh
static var _finger: ArrayMesh

var leaves := MultiMeshInstance3D.new()
var stuff := MultiMeshInstance3D.new()
var mat := ShaderMaterial.new()
var stuff_mat := ShaderMaterial.new()
var lit := 0.0


## `light`: for a pot full of them, where nobody sees one being rolled
func _init(many: int, light := false) -> void:
	if _fine == null:
		_fine = _sheet([0.0, 0.08, 0.138, 0.182, 0.218, 0.245, 0.264, 0.2756, 0.31, 0.37, 0.43, 0.5], 20)
		_light = _sheet([0.0, 0.11, 0.182, 0.226, 0.259, 0.2756, 0.5], 14)
		_finger = _sausage()
	mat.shader = preload("res://dolma/wrap.gdshader")
	mat.set_shader_parameter("leaf", preload("res://dolma/leaf.png"))
	stuff_mat.shader = preload("res://dolma/stuffing.gdshader")
	stuff_mat.set_shader_parameter("grains", preload("res://grains/grains.png"))
	for v: Array in [[leaves, _light if light else _fine, mat], [stuff, _finger, stuff_mat]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = v[1]
		mm.instance_count = many
		mm.visible_instance_count = 0
		v[0].multimesh = mm
		v[0].material_override = v[2]
		add_child(v[0])
	stuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ready() -> void:
	for m: MultiMeshInstance3D in [leaves, stuff]:           # they move with the picture, not with the physics
		RenderingServer.multimesh_set_physics_interpolated(m.multimesh.get_rid(), false)


## see VegView
func no_shade() -> void:
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func count(n: int) -> void:
	leaves.multimesh.visible_instance_count = n
	stuff.multimesh.visible_instance_count = n


func room(box: AABB) -> void:
	leaves.custom_aabb = box
	stuff.custom_aabb = box


## number `i` lies there and is rolled so far. `lies`: 1 flat on the board .. 0 it hangs from the fingers that hold it at its stalk
func put(i: int, at: Transform3D, w: Wrap, s: float, shown := 1.0, lies := 1.0) -> void:
	if w.kind == "onion":                                    # the same, only smaller
		at = at * Transform3D(Basis.from_scale(Vector3.ONE * w.scale()), Vector3.ZERO)
	leaves.multimesh.set_instance_transform(i, at)
	var so := w.numbers(s)
	so.a = lies
	leaves.multimesh.set_instance_custom_data(i, so)
	leaves.multimesh.set_instance_color(i, w.looks())
	var fat := w.numbers(s)
	fat.g *= shown * (1.0 + 0.16 * w.burst)                # it swells out of the tear
	stuff.multimesh.set_instance_transform(i, at if fat.g > 0.004 else Transform3D(Basis().scaled(Vector3.ZERO), at.origin))
	stuff.multimesh.set_instance_custom_data(i, fat)
	stuff.multimesh.set_instance_color(i, Color(clampf(w.done, 0.0, 1.0), clampf(w.meat, 0.0, 1.0), clampf(w.meat - 1.0, 0.0, 1.0), w.sauce))


func hide_leaf(i: int) -> void:
	leaves.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))


## looked at: a little brighter, like every other thing
func light_up(on: float) -> void:
	lit = on
	mat.set_shader_parameter("lit", on)
	stuff_mat.set_shader_parameter("lit", on)


## the filling has the colours of the bowl it comes from
func dress(h: Dictionary) -> void:
	colour(stuff_mat, h)


static func colour(m: ShaderMaterial, h: Dictionary) -> void:
	if h.is_empty():
		return
	var s: Color = h.share
	m.set_shader_parameter("share", Vector4(s.r, s.g, s.b, s.a) / maxf(s.r + s.g + s.b + s.a, 0.001))
	m.set_shader_parameter("dye", Vector2(h.tint.r, h.tint.g))
	for i in 4:                                              # what it is made of: raw, and done
		var raw := Vector4.ZERO
		var done := Vector4.ZERO
		for k: String in h.parts:
			if k.begins_with("~") or Grain.line(k).has("dye") or Grain.line(k).what != i:
				continue
			var g := Grain.line(k)
			raw += Vector4(g.raw.r, g.raw.g, g.raw.b, 1.0) * float(h.parts[k])
			done += Vector4(g.done.r, g.done.g, g.done.b, 1.0) * float(h.parts[k])
		if raw.w > 0.0:
			m.set_shader_parameter("col%d" % i, Color(raw.x / raw.w, raw.y / raw.w, raw.z / raw.w))
			m.set_shader_parameter("end%d" % i, Color(done.x / raw.w, done.y / raw.w, done.z / raw.w))


# ---------------------------------------------------------------- the nets

## `half`: where its columns are, from the middle out. Close together where a finished roll ends
static func _sheet(half: Array, nz: int) -> ArrayMesh:
	var nx := half.size() * 2 - 2
	var m := half.size() - 1
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for z in nz + 1:
		for x in nx + 1:
			var p := Vector2(0.5 + (float(half[x - m]) if x >= m else -float(half[m - x])), float(z) / nz)
			v.append(Vector3(p.x - 0.5, 0, p.y - 0.5))
			uv.append(p)
			n.append(Vector3.UP)
	for z in nz:
		for x in nx:
			var a := z * (nx + 1) + x
			ix.append_array([a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1])
	return _mesh(v, n, uv, ix)


static func _sausage() -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	var along := [[-1.0, 0.0], [-0.96, 0.55], [-0.80, 0.93], [-0.3, 1.0], [0.3, 1.0], [0.80, 0.93], [0.96, 0.55], [1.0, 0.0]]
	for i in along.size():
		for k in 9:
			var a := TAU * k / 8.0
			var r: float = along[i][1]
			v.append(Vector3(along[i][0], cos(a) * r, sin(a) * r))
			n.append(Vector3(along[i][0] * (1.0 - r), cos(a) * r, sin(a) * r).normalized())
			uv.append(Vector2(float(along[i][0]) * 0.5 + 0.5, k / 8.0))
	for i in along.size() - 1:
		for k in 8:
			var a := i * 9 + k
			ix.append_array([a, a + 9, a + 1, a + 1, a + 9, a + 10])
	return _mesh(v, n, uv, ix)


static func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
