class_name Shreds
## One torn bit of cheese: a short bent strip, thicker in the middle. All of them are this one, turned and sized differently.

static var _one: ArrayMesh


static func one() -> ArrayMesh:
	if _one == null:
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var t := PackedInt32Array()
		var line := [[-0.0085, 0.0008, 0.0018, 0.0011], [-0.0030, -0.0009, 0.0034, 0.0021], [0.0035, 0.0006, 0.0031, 0.0019], [0.0088, 0.0030, 0.0014, 0.0010]]      # along, aside, half its width, half its height
		for i in line.size():
			var l: Array = line[i]
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				p.append(Vector3(l[0], sin(a) * l[3] * 1.4 + 0.0006 * sin(i * 2.0), l[1] + cos(a) * l[2] * 1.4))
				n.append(Vector3(0.25 * (i - 1.5), sin(a) * 1.4, cos(a)).normalized())
				uv.append(Vector2(i * 0.05, k * 0.05))
		for i in line.size() - 1:
			for k in 4:
				var a := i * 4 + k
				var b := i * 4 + (k + 1) % 4
				t.append_array([a, b, b + 4, a, b + 4, a + 4])
		var e := (line.size() - 1) * 4
		t.append_array([0, 2, 1, 0, 3, 2, e, e + 1, e + 2, e, e + 2, e + 3])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = t
		_one = ArrayMesh.new()
		_one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _one


## many of them as one thing
static func many(where: Array) -> ArrayMesh:
	var src := one().surface_get_arrays(0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var t := PackedInt32Array()
	for w: Transform3D in where:
		var base := p.size()
		p.append_array(w * (src[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		n.append_array(Transform3D(w.basis, Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		uv.append_array(src[Mesh.ARRAY_TEX_UV])
		for i: int in src[Mesh.ARRAY_INDEX]:
			t.append(i + base)
	out[Mesh.ARRAY_VERTEX] = p
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m
