class_name Sawdust
extends Node3D
## What a saw throws out: a fine trickle on both sides of the trunk, and the little heaps that grow under it. Two things to draw.

const MANY := 90
const HEAPS := 24
const COLOUR := Color(1.12, 1, 0)

var _bits := MultiMesh.new()
var _heap := MultiMesh.new()
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _age := PackedFloat32Array()
var _high := PackedFloat32Array()
var _next := 0
var _busy := 0.0
var _much := PackedFloat32Array()
var _at := PackedVector3Array()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for e: Array in [[_bits, _grain(), MANY], [_heap, _mound(), HEAPS]]:
		var m: MultiMesh = e[0]
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = e[1]
		m.instance_count = e[2]
		var i := MultiMeshInstance3D.new()
		i.multimesh = m
		i.material_override = WoodPiece.paint()
		if m == _heap:
			var dust := ShaderMaterial.new()
			dust.shader = load("res://wood/sawdust.gdshader")
			i.material_override = dust
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(i)
		for k: int in e[2]:
			m.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -9, 0)))
	_p.resize(MANY)
	_v.resize(MANY)
	_age.resize(MANY)
	_age.fill(9.0)
	_high.resize(MANY)
	_much.resize(HEAPS)
	_at.resize(HEAPS)
	_bits.visible_instance_count = 0


func _corner(st: SurfaceTool, p: Vector3, n: Vector3, u: Vector2) -> void:
	st.set_color(COLOUR)
	st.set_uv(Timber._on(Timber.FACE, u.x, u.y))
	st.set_normal(n)
	st.add_vertex(p)


func _grain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector3(0, 0.5, 0), Vector3(0.5, -0.3, 0.3), Vector3(-0.5, -0.3, 0.3), Vector3(0, -0.3, -0.5)]
	for t: Array in [[0, 1, 2], [0, 3, 1], [0, 2, 3], [1, 3, 2]]:
		for k: int in t:
			_corner(st, c[k], (c[t[0]] + c[t[1]] + c[t[2]]).normalized(), Vector2(0.72, 0.2 + 0.1 * k))
	return st.commit()


## a flat heap of 1 m across. Where its crumbs lie thin is up to the shader
func _mound() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.085], [0.13, 0.066], [0.29, 0.022], [0.5, 0.008]]     # how far out, how high
	var n := 10
	for k in n:
		for r in 3:
			var q := []
			for o: Array in [[r, k], [r, k + 1], [r + 1, k], [r + 1, k + 1]]:
				var a := TAU * float(int(o[1]) % n) / n
				q.append(Vector3(cos(a) * rings[o[0]][0], rings[o[0]][1], sin(a) * rings[o[0]][0]))
			for i: int in [2, 3, 1] if r == 0 else [2, 3, 1, 2, 1, 0]:
				st.set_normal(Vector3(q[i].x * 0.9, 1.0, q[i].z * 0.9).normalized())
				st.add_vertex(q[i])
	return st.commit()


## it falls from here; heap number `k` grows by `share`, one whole cut is 1
func fall(from: Vector3, k: int, share: float, side: Vector3) -> void:
	for i in clampi(int(share * 90.0), 2, 9):
		var j := _next
		_next = (_next + 1) % MANY
		var s := 1.0 if randf() < 0.5 else -1.0
		_p[j] = from + side * s * randf_range(0.075, 0.105) + Vector3(randf_range(-0.012, 0.012), randf_range(-0.03, 0.03), randf_range(-0.012, 0.012))
		_v[j] = side * s * randf_range(0.10, 0.55) + Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.5), randf_range(-0.12, 0.12))
		_age[j] = 0.0
		_high[j] = Clearing.high(Vector2(_p[j].x, _p[j].z)) + 0.004
	_busy = 1.5
	if _much[k] <= 0.0:
		_at[k] = Vector3(from.x, Clearing.high(Vector2(from.x, from.z)), from.z)
	_much[k] = minf(1.0, _much[k] + share)
	var w := 0.52 * pow(_much[k], 0.45)
	_heap.set_instance_transform(k, Transform3D(Basis(Vector3.UP, k * 1.7).scaled_local(Vector3(w, w * (0.4 + 0.6 * _much[k]), w * 1.2)), _at[k]))


func clear() -> void:
	_much.fill(0.0)
	for k in HEAPS:
		_heap.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -9, 0)))


func _process(dt: float) -> void:
	if _busy <= 0.0:
		return
	_busy -= dt
	var n := 0
	for i in MANY:
		_age[i] += dt
		if _age[i] > 1.2:
			continue
		_v[i].y -= 7.0 * dt
		_p[i] += _v[i] * dt
		if _p[i].y < _high[i]:
			_p[i].y = _high[i]
			_v[i] = Vector3.ZERO
		_bits.set_instance_transform(n, Transform3D(Basis(Vector3(0.6, 0.8, 0), i + _age[i] * 9.0 * float(_v[i] != Vector3.ZERO)).scaled_local(Vector3.ONE * (0.006 + 0.004 * (i % 3))), _p[i]))
		n += 1
	_bits.visible_instance_count = n if _busy > 0.0 else 0
