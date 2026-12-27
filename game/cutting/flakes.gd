class_name Flakes
extends MultiMeshInstance3D
## Dry paper that flies up when a bulb of garlic bursts or an onion gets its first cut, sails down, lies there for a moment and is gone. Everybody has their own: they are only to
## look at. All of them are drawn at once.

const MOST := 48
const EACH := 13                 # for one bulb
const LIES := 5.0                # seconds
const SLOWS := 5.5               # paper is light: how quickly the air stops it

var kitchen: Kitchen
var _at := PackedVector3Array()
var _v := PackedVector3Array()
var _turn: Array[Quaternion] = []
var _spin := PackedVector3Array()
var _size := PackedFloat32Array()
var _age := PackedFloat32Array()
var _down := PackedFloat32Array()       # how high the ground is under it
var _next := 0


func _ready() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = _scrap()
	m.instance_count = MOST
	m.visible_instance_count = 0
	multimesh = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p := ShaderMaterial.new()
	p.shader = preload("res://cutting/flake.gdshader")
	material_override = p
	_at.resize(MOST)
	_v.resize(MOST)
	_spin.resize(MOST)
	_size.resize(MOST)
	_age.resize(MOST)
	_down.resize(MOST)
	_age.fill(99.0)
	for i in MOST:
		_turn.append(Quaternion())
	set_process(false)


## a torn, curled bit of skin, about two centimetres long
static func _scrap() -> ArrayMesh:
	var v := PackedVector3Array([Vector3(-0.009, 0.0030, -0.002), Vector3(-0.003, 0, -0.006), Vector3(0.005, 0.0010, -0.005), Vector3(0.010, 0.0045, 0.001),
			Vector3(0.004, 0.0010, 0.006), Vector3(-0.004, 0.0004, 0.005), Vector3(0, 0, 0)])
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	for p in v:
		n.append(Vector3(-p.x * 60.0, 1, 0).normalized())
		u.append(Vector2(0.5 + p.z * 60.0, 0.5 + p.x * 50.0).clamp(Vector2.ZERO, Vector2.ONE))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([6, 0, 1, 6, 1, 2, 6, 2, 3, 6, 3, 4, 6, 4, 5, 6, 5, 0])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func throw(at: Vector3, traits: Dictionary, kind := "") -> void:
	(material_override as ShaderMaterial).set_shader_parameter("paint", load(traits.get("paint", "res://assets/food/%s.png" % kind)))
	var ground := kitchen.top_at(Vector2(at.x, at.z))
	for it in kitchen.items:
		if it.kind == "board" and Vector2(it.global_position.x - at.x, it.global_position.z - at.z).length() < 0.2:
			ground = maxf(ground, it.global_position.y + 0.02)
	for k in EACH:
		var i := _next
		_next = (_next + 1) % MOST
		var a := TAU * (k + randf()) / EACH
		_at[i] = at + Vector3(cos(a), randf_range(-0.6, 0.8), sin(a)) * 0.022
		_v[i] = Vector3(cos(a), 0, sin(a)) * randf_range(0.35, 1.15) + Vector3.UP * randf_range(0.5, 1.7)
		_turn[i] = Quaternion(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), randf() * TAU)
		_spin[i] = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 34.0
		_size[i] = randf_range(0.7, 1.5)
		_age[i] = 0.0
		_down[i] = ground + 0.0012 + 0.0006 * randf()
		multimesh.set_instance_custom_data(i, Color(randf_range(0.0, 0.9), randf_range(0.08, 0.36), 0, 0))
	custom_aabb = AABB(at - Vector3(0.8, 0.3, 0.8), Vector3(1.6, 1.0, 1.6))
	set_process(true)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var some := false
	for i in MOST:
		if _age[i] > LIES + 1.0:
			multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), Vector3(0, -5, 0)))
			continue
		some = true
		_age[i] += dt
		var p := _at[i]
		if p.y > _down[i]:
			var v := _v[i]
			v *= exp(-SLOWS * dt)
			v.y -= 4.6 * dt                                     # it sinks at less than a metre a second
			v += Vector3(sin(_age[i] * 9.0 + i), 0, cos(_age[i] * 7.0 + i * 2.0)) * 0.7 * dt
			_v[i] = v
			p += v * dt
			var s := _spin[i] * exp(-1.6 * _age[i])
			if s.length() > 0.01:
				_turn[i] = Quaternion(s.normalized(), s.length() * dt) * _turn[i]
			if p.y <= _down[i]:
				p.y = _down[i]
			_at[i] = p
		else:                                                    # it comes to lie on its belly
			var up := _turn[i] * Vector3.UP
			var to := Vector3.UP if up.y >= 0.0 else Vector3.DOWN
			if up.dot(to) < 0.999:
				_turn[i] = Quaternion(up, to).slerp(Quaternion(), exp(-14.0 * dt)) * _turn[i]
		var big := _size[i] * (1.0 - smoothstep(LIES, LIES + 0.9, _age[i]))
		multimesh.set_instance_transform(i, Transform3D(Basis(_turn[i]).scaled(Vector3.ONE * maxf(big, 0.0001)), p))
	multimesh.visible_instance_count = MOST if some else 0
	set_process(some)
