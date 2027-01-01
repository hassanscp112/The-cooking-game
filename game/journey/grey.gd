class_name Grey
## Plain shapes in a few greys, for what Hassan hasn't said yes to yet: one mesh and one draw for each thing that moves by itself.
##   var g := Grey.new(); g.box(middle, half, 0.4); g.rod(a, b, radius, 0.3); g.show_on(node)

var _st := SurfaceTool.new()
var on := Transform3D()                      # everything after this is built in here
var row := 0                                 # which colours: 0 stone, 1 autumn leaves, 2 linen, 3 wood
static var _mat: ShaderMaterial
static var _ghost: ShaderMaterial


func _init() -> void:
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://look/world.gdshader")
		var i := Image.create(64, 4, false, Image.FORMAT_RGB8)
		for x in 64:
			var k := (x + 0.5) / 64.0
			i.set_pixel(x, 0, Color(k * 1.03, k, k * 0.94))
			i.set_pixel(x, 1, Color(0.16, 0.07, 0.04).lerp(Color(0.50, 0.19, 0.06), minf(1.0, k * 2.0)).lerp(Color(0.72, 0.47, 0.14), maxf(0.0, k * 2.0 - 1.0)))
			i.set_pixel(x, 2, Color(k * 1.04, k * 0.93, k * 0.74))
			i.set_pixel(x, 3, Color(k * 1.05, k * 0.74, k * 0.48))
		_mat.set_shader_parameter("paint", ImageTexture.create_from_image(i))
	return _mat


## What is still missing: one looks through it. Everything with this belongs on layer 2, so that no ink goes round it
static func ghost() -> ShaderMaterial:
	if _ghost == null:
		_ghost = ShaderMaterial.new()
		_ghost.shader = preload("res://journey/ghost.gdshader")
	return _ghost


func _face(p: Array, how: float) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for i in range(1, p.size() - 1):
		for q: Vector3 in [p[0], p[i], p[i + 1]]:
			_st.set_normal(on.basis.orthonormalized() * n)
			_st.set_uv(Vector2(clampf(how, 0.02, 0.98), (row + 0.5) / 4.0))
			_st.add_vertex(on * q)


func box(at: Vector3, half: Vector3, how: float, turn := Basis()) -> void:
	for axis in 3:
		for s: float in [-1.0, 1.0]:
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			var n := Vector3.ZERO
			n[axis] = half[axis] * s
			u[(axis + 1) % 3] = half[(axis + 1) % 3]
			v[(axis + 2) % 3] = half[(axis + 2) % 3] * s
			_face([at + turn * (n - u - v), at + turn * (n - u + v), at + turn * (n + u + v), at + turn * (n + u - v)], how)


func rod(a: Vector3, b: Vector3, r: float, how: float, sides := 8, r2 := -1.0) -> void:
	var t := Basis(Quaternion(Vector3.UP, (b - a).normalized())) if absf((b - a).normalized().y) < 0.9999 else Basis(Vector3.RIGHT, 0.0 if b.y > a.y else PI)
	var low := []
	var high := []
	for i in sides:
		var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		low.append(a + t * d * r)
		high.append(b + t * d * (r if r2 < 0.0 else r2))
	for i in sides:
		var j := (i + 1) % sides
		_face([low[i], low[j], high[j], high[i]], how)
	low.reverse()
	_face(low, how * 0.9)
	_face(high, how * 1.1)


## a wheel round z: rim, hub and spokes
func wheel(r: float, half: float, how: float) -> void:
	var n := 16
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var ring := func(k: float, rr: float, z: float) -> Vector3: return Vector3(cos(k) * rr, sin(k) * rr, z)
		var i0 := r - 0.055
		_face([ring.call(a, r, -half), ring.call(b, r, -half), ring.call(b, r, half), ring.call(a, r, half)], how * 0.8)
		_face([ring.call(a, i0, half), ring.call(b, i0, half), ring.call(b, i0, -half), ring.call(a, i0, -half)], how * 0.8)
		_face([ring.call(a, r, half), ring.call(b, r, half), ring.call(b, i0, half), ring.call(a, i0, half)], how)
		_face([ring.call(a, i0, -half), ring.call(b, i0, -half), ring.call(b, r, -half), ring.call(a, r, -half)], how)
	for i in 7:                                              # an odd number: no two of them make one straight line
		var a := TAU * i / 7.0 + 0.3
		box(Vector3(cos(a), sin(a), 0) * (r - 0.03) * 0.5, Vector3((r - 0.03) * 0.5, 0.020, 0.015), how * 1.1, Basis(Vector3.BACK, a))
	rod(Vector3(0, 0, -half * 1.7), Vector3(0, 0, half * 1.7), 0.065, how * 0.9)


## one surface out of rows of points, seen from both sides: cloth
func sheet(rows: Array, how: float) -> void:
	for i in rows.size() - 1:
		for k in rows[i].size() - 1:
			var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
			_face(q, how)
			q.reverse()
			_face(q, how * 0.8)


func mesh() -> ArrayMesh:
	return _st.commit()


func show_on(node: Node3D, title := "Grey") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = title
	m.mesh = mesh()
	m.material_override = mat()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(m)
	return m


## a stone: nothing about it is quite round
func rock(at: Vector3, r: float, number: int, how: float) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = 77 + number
	var rings := []
	for k in 3:
		var ring := []
		for i in 7:
			var a := TAU * (i + 0.5 * k) / 7.0
			var w: float = r * [0.72, 1.0, 0.62][k] * g.randf_range(0.82, 1.14)
			ring.append(at + Vector3(cos(a) * w, r * [-0.52, -0.02, 0.50][k] * g.randf_range(0.8, 1.15), sin(a) * w * 0.88))
		rings.append(ring)
	for k in 2:
		for i in 7:
			var j := (i + 1) % 7
			_face([rings[k][i], rings[k][j], rings[k + 1][i]], how * g.randf_range(0.85, 1.12))
			_face([rings[k][j], rings[k + 1][j], rings[k + 1][i]], how * g.randf_range(0.85, 1.12))
	var top: Array = rings[2]
	_face(top, how * 1.15)
	var low: Array = rings[0].duplicate()
	low.reverse()
	_face(low, how * 0.7)


## a dry leaf, curled a little
func leaf(at: Transform3D, s: float, how: float) -> void:
	var p := [at * Vector3(-s, 0, 0), at * Vector3(-0.2 * s, 0.25 * s, 0.55 * s), at * Vector3(s, 0.1 * s, 0), at * Vector3(-0.2 * s, 0.25 * s, -0.55 * s)]
	_face(p, how)
	p.reverse()
	_face(p, how * 0.8)
