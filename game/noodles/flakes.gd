class_name Shells
extends MultiMeshInstance3D
## Bits of egg shell: they hop off, fall, and lie there for a while. Only for the eye.

const MOST := 36
const STAYS := 12.0

var kitchen: Kitchen
var _p: PackedVector3Array
var _v: PackedVector3Array
var _t: PackedFloat32Array       # seconds, below 0: none
var _q: Array[Basis] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_p.resize(MOST)
	_v.resize(MOST)
	_t.resize(MOST)
	_t.fill(-1.0)
	for i in MOST:
		_q.append(Basis())
	var s := SurfaceTool.new()                               # a small bent flake with five corners
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	s.set_normal(Vector3.UP)
	s.add_vertex(Vector3(0, 0.0009, 0))
	for k in 5:
		var a := TAU * k / 5.0
		s.add_vertex(Vector3(cos(a), 0, sin(a)) * [0.0052, 0.0036, 0.0048, 0.0041, 0.0032][k])
	for k in 5:
		for j: int in [0, 1 + k, 1 + (k + 1) % 5]:           # its bright side up, the other way round they looked like gravel
			s.add_index(j)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = s.commit()
	multimesh.instance_count = MOST
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.66, 0.50, 0.36)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func off(at: Vector3, out: Vector3, many: int) -> void:
	for i in many:
		_p[_next] = at + Vector3(_rng.randfn(0, 0.008), _rng.randfn(0, 0.008), _rng.randfn(0, 0.008))
		_v[_next] = out * _rng.randf_range(0.2, 0.7) + Vector3(_rng.randfn(0, 0.22), _rng.randf_range(0.1, 0.5), _rng.randfn(0, 0.22))
		_q[_next] = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.3))
		_t[_next] = 0.0
		_next = (_next + 1) % MOST
	visible = true


func _process(dt: float) -> void:
	if not visible:
		return
	var any := false
	for i in MOST:
		if _t[i] < 0.0:
			multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
			continue
		any = true
		_t[i] += dt
		if _t[i] > STAYS:
			_t[i] = -1.0
			continue
		if _v[i] != Vector3.ZERO:
			_v[i].y -= 9.8 * dt
			var q := _p[i] + _v[i] * dt
			var flat := Vector2(q.x, q.z)
			var ground := (kitchen.top_at(flat) if kitchen.table_gap(flat) <= 0.0 else kitchen.floor_at(flat, 0.0)) + 0.0015
			if q.y < ground and _p[i].y > ground - 0.08:
				q.y = ground
				_v[i] = Vector3.ZERO
				_q[i] = Basis(Vector3.UP, _rng.randf() * TAU).scaled(_q[i].get_scale())
			_p[i] = q
		multimesh.set_instance_transform(i, Transform3D(_q[i].scaled(Vector3.ONE * minf(1.0, (STAYS - _t[i]) * 3.0)), _p[i]))
	custom_aabb = AABB(_p[(_next + MOST - 1) % MOST] - Vector3.ONE * 1.5, Vector3.ONE * 3.0)
	visible = any
