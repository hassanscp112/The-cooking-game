class_name OpenSea
extends Node3D
## Open water to the edge of the world: a sheet that goes with the eye, and its waves.
##   var sea := OpenSea.new(land); add_child(sea)        in a land's own script; its look has a paint "open" (lands/water/open.gdshader)
##   sea.waves.wind = 18.0                               see waves.gd
## Settings in the paint: cells (across each ring), finest (metres), rings.

const WIDE := 4950.0
var land: Land
var waves := Waves.new()
var stir := Stir.new()
var glass: Skyglass
var _cells := 128
var _finest := 0.4
var _rings := 8
var hulls: Array[Floater] = []                               # what floats and is hollow: no water stands in it, and it leaves a wake
var _sheet: Array[MeshInstance3D] = []


func _init(of: Land) -> void:
	land = of
	name = "open_sea"


func _ready() -> void:
	var p: Dictionary = land.look.paints.open
	_cells = p.get("cells", _cells)
	_finest = p.get("finest", _finest)
	_rings = p.get("rings", _rings)
	var m := land.mat("open")
	m.set_shader_parameter("foam_map", load("res://lands/sea/foam.png"))
	m.set_shader_parameter("half_", _cells / 2.0)
	m.set_shader_parameter("finest", _finest)
	waves.feed(m)
	stir.feed(m)
	add_child(stir)
	glass = Skyglass.new(land)
	add_child(glass)
	glass.feed(m)
	for r in _rings:                                          # every ring is four pieces, so that what lies behind one's back is left out
		for q in 4:
			var n := MeshInstance3D.new()
			n.mesh = _piece(q, r)
			n.material_override = m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.layers = 2
			n.set_meta("ring", r)
			add_child(n)
			_sheet.append(n)


## a quarter of ring r
func _piece(q: int, r: int) -> ArrayMesh:
	var sx := 1.0 if q % 2 == 0 else -1.0
	var sz := 1.0 if q < 2 else -1.0
	var v := PackedVector3Array()
	var o := PackedVector2Array()
	var t := PackedInt32Array()
	var half := _cells / 2
	var cell := _finest * pow(2.0, r)
	var from := 0 if r == 0 else half / 2
	var last := r == _rings - 1
	for i in half + 1:
		for j in half + 1:
			v.append(Vector3(j * cell * sx, 0.0, i * cell * sz))
			var e := Vector2.ZERO
			if not last:
				if j == half and i % 2 == 1:
					e = Vector2(0.0, cell)
				elif i == half and j % 2 == 1:
					e = Vector2(cell, 0.0)
			o.append(e)
	var tri := func(a: int, b: int, c: int) -> void:
		t.append_array([a, b, c] if sx * sz > 0.0 else [a, c, b])
	for i in half:
		for j in half:
			if i < from and j < from:
				continue
			var a := i * (half + 1) + j
			var b := a + half + 1
			if (i + j) % 2 == 0:
				tri.call(a, a + 1, b + 1)
				tri.call(a, b + 1, b)
			else:
				tri.call(a, a + 1, b)
				tri.call(a + 1, b + 1, b)
	var w := cell * half
	if last and w < WIDE:
		var k := v.size()
		for p: Vector2 in [Vector2(w, 0), Vector2(WIDE, 0), Vector2(w, w), Vector2(WIDE, WIDE), Vector2(0, w), Vector2(0, WIDE)]:
			v.append(Vector3(p.x * sx, 0.0, p.y * sz))
			o.append(Vector2.ZERO)
		for c: Array in [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]]:
			tri.call(k + c[0], k + c[1], k + c[2])
		w = WIDE
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV2] = o
	a[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(minf(sx, 0.0) * w - 12.0, -16, minf(sz, 0.0) * w - 12.0), Vector3(w + 24.0, 32, w + 24.0))
	return m


func _process(dt: float) -> void:
	waves.step(dt)
	_hulls()
	var cam := land.eye()
	if not cam:
		return
	# all of it moves on in steps of two of the coarsest near cells, so its corners stay where they are on the water; further out no wave is shorter than three cells, and one doesn't see them move
	var snap := _finest * 8.0
	for f in hulls:
		var way := Vector2(cos(f.yaw), -sin(f.yaw))
		stir.touch(f, f.still, way, f.long * 0.46, f.wide * 0.46, f.wet())
	stir.step(Vector2(cam.global_position.x, cam.global_position.z), dt)
	position = Vector3(roundf(cam.global_position.x / snap) * snap, 0.0, roundf(cam.global_position.z / snap) * snap)


func _hulls() -> void:
	var m := land.mat("open")
	var dry := PackedVector4Array()
	var wake := PackedVector4Array()
	var low := Vector2.INF
	var top := -Vector2.INF
	for f in hulls.slice(0, 4):
		var b: Transform3D = f.hull.affine_inverse() * Transform3D(f.global_basis, f.global_position - land.place).affine_inverse()
		for r in 3:
			dry.append(Vector4(b.basis.x[r], b.basis.y[r], b.basis.z[r], b.origin[r]))
		for i in f.trail.size():
			var t: Vector4 = f.trail[i]
			wake.append(Vector4(t.x, t.y, t.z, 0.0 if i == 0 else t.w))
			low = low.min(Vector2(t.x, t.y))
			top = top.max(Vector2(t.x, t.y))
	m.set_shader_parameter("hulls", dry.size() / 3)
	dry.resize(12)
	m.set_shader_parameter("dry", dry)
	var many := mini(wake.size(), 32)
	wake.resize(32)
	m.set_shader_parameter("wake", wake)
	m.set_shader_parameter("waked", many)
	m.set_shader_parameter("wake_in", Vector4(low.x - 22, low.y - 22, top.x + 22, top.y + 22) if many else Vector4.ZERO)
