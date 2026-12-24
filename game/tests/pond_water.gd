extends MeshInstance3D
## The stand-in pond's water: the stream's own picture on a still, big surface.

var _rings: Array[Vector4] = [Vector4(), Vector4(), Vector4(), Vector4()]
var _next := 0
var _m := ShaderMaterial.new()


func dress(night: Night) -> void:
	add_to_group("water")
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var mid := Vector2(-74.3, -3.0)
	var n := PondKitchen.yard.size()
	for ring in 7:
		var r: float = [1.02, 0.97, 0.92, 0.84, 0.66, 0.36, 0.02][ring]
		for i in n + 1:
			var p := mid + (PondKitchen.yard[i % n] - mid) * r
			v.append(Vector3(p.x, PondKitchen.LEVEL, p.y))
			c.append(Color(0.9, [0.0, 0.06, 0.22, 0.5, 0.85, 1.0, 1.0][ring], 0.0, 0.0))
			uv.append(p)
			if ring and i:
				var k := ring * (n + 1) + i
				ix.append_array([k - n - 2, k - n - 1, k, k - n - 2, k, k - 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = am
	_m.shader = preload("res://look/stream.gdshader")
	_m.set_shader_parameter("bed", load("res://assets/scans/stone.png"))
	_m.set_shader_parameter("grit", load("res://assets/scans/moss.png"))
	_m.set_shader_parameter("mist", Night.dial(Night.AIR))
	_m.set_shader_parameter("evening", Night.dial(Clearing.EVENING_LIGHT))
	_m.set_shader_parameter("lamps", PackedVector3Array(Clearing.LANTERNS))
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
	material_override = _m
	night.lit(_m)


func water_at(p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return PondKitchen.LEVEL if p.x < -50.0 and Geometry2D.is_point_in_polygon(q, PondKitchen.yard) and not PondKitchen.on_jetty(q) else -INF


func touched(p: Vector3, strength: float) -> void:
	_rings[_next] = Vector4(p.x, p.z, 0.0, clampf(strength, 0.0, 1.0))
	_next = (_next + 1) % 4


func _process(dt: float) -> void:
	for i in 4:
		_rings[i].z = minf(_rings[i].z + dt, 2.6)
	_m.set_shader_parameter("rings", PackedVector4Array(_rings))
