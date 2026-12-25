class_name Chips
extends MultiMeshInstance3D
## Splinters that fly when the axe goes in. They stay lying round the block for a while. One thing to draw, whatever happens.

const MANY := 72
const STAY := 40.0

var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _turn: Array[Basis] = []
var _spin := PackedVector3Array()
var _size := PackedVector3Array()
var _age := PackedFloat32Array()
var _next := 0
var _busy := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material_override = WoodPiece.paint()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _sliver()
	multimesh.instance_count = MANY
	for i in MANY:
		_p.append(Vector3(0, -9, 0))
		_v.append(Vector3.ZERO)
		_turn.append(Basis())
		_spin.append(Vector3.ZERO)
		_size.append(Vector3.ONE)
		_age.append(99.0)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), _p[i]))
	custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 4, 8))


## a flat, pointed splinter, 1 long
func _sliver() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := [Vector3(-0.5, 0, 0), Vector3(-0.1, 0.06, 0.13), Vector3(0.5, 0, 0.03), Vector3(0.05, 0.05, -0.13), Vector3(0, -0.05, 0)]
	for t in [[0, 1, 3], [1, 2, 3], [0, 4, 1], [1, 4, 2], [2, 4, 3], [3, 4, 0]]:
		for k: int in t:
			st.set_color(Color(1.05, 1, 0))
			st.set_uv(Timber._on(Timber.FACE, 0.5 + a[k].z * 2.0, 0.5 + a[k].x))
			st.set_normal(Vector3(a[t[1]] - a[t[0]]).cross(a[t[2]] - a[t[0]]).normalized() * -1.0)
			st.add_vertex(a[k])
	return st.commit()


## `out`: both ways across the split; `much`: 0..1
func burst(at: Vector3, across: Vector3, much: float) -> void:
	for i in int(5 + much * 13):
		var k := _next
		_next = (_next + 1) % MANY
		_p[k] = at + across * randf_range(-0.02, 0.02) + Vector3(randf_range(-0.05, 0.05), randf_range(-0.03, 0.02), randf_range(-0.05, 0.05))
		_v[k] = across * randf_range(0.5, 1.9) * (1.0 if i % 2 else -1.0) + Vector3(randf_range(-0.5, 0.5), randf_range(0.8, 2.6), randf_range(-0.5, 0.5))
		_v[k] *= 0.6 + 0.6 * much
		_turn[k] = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
		_spin[k] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 22.0
		var long := randf_range(0.018, 0.055)
		_size[k] = Vector3(long, long * randf_range(0.4, 0.8), long * randf_range(0.5, 1.2))
		_age[k] = 0.0
	_busy = 2.0


func _process(dt: float) -> void:
	_busy -= dt
	if _busy < 0.0 and Engine.get_process_frames() % 30:      # nothing in the air: now and then an old one goes
		return
	for k in MANY:
		if _age[k] > STAY + 1.0:
			continue
		_age[k] += dt if _busy > 0.0 else dt * 30.0
		if _v[k] != Vector3.ZERO:
			_v[k].y -= 9.8 * dt
			_p[k] += _v[k] * dt
			_turn[k] = Basis.from_euler(_spin[k] * dt) * _turn[k]
			var floor_y := Clearing.high(Vector2(_p[k].x, _p[k].z)) + 0.004
			if _p[k].y < floor_y:
				_p[k].y = floor_y
				if _v[k].y < -1.2:
					_v[k] = Vector3(_v[k].x * 0.4, -_v[k].y * 0.25, _v[k].z * 0.4)
				else:                                          # lies flat
					_v[k] = Vector3.ZERO
					var x := _turn[k].x
					_turn[k] = Basis(Vector3.UP, atan2(-x.z, x.x))
		var s := clampf(STAY + 1.0 - _age[k], 0.001, 1.0)
		multimesh.set_instance_transform(k, Transform3D(_turn[k].scaled_local(_size[k] * s), _p[k]))
