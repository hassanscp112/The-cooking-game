class_name Shreds
## One strand of grated cheese, a little bent. All of them are this one, turned and sized differently. And a whole heap of it.

const LIGHT := Vector2(0.013, 0.013)     # the plain corner of strewn.png

static var _one: ArrayMesh
static var _few: ArrayMesh


## Three thin strands that fell together, lying across each other: one piece of grated cheese on a pizza and in the air. 42 triangles
static func few() -> ArrayMesh:
	if _few == null:
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var t := PackedInt32Array()
		# where its middle is, which way it lies, half its length, how much it bends, how high
		for l: Array in [[Vector2(-0.0030, -0.0042), 0.10, 0.0104, 0.0022, 0.0], [Vector2(0.0042, 0.0010), -0.24, 0.0088, -0.0018, 0.0009], [Vector2(-0.0022, 0.0048), 0.40, 0.0076, 0.0016, 0.0003]]:
			var base := p.size()
			for i in 3:
				var e := i - 1.0
				var thin := 0.00125 if i != 1 else 0.00165
				for k in 3:
					var a := TAU * (k + 0.75) / 3.0
					var q := Vector3(e * l[2], sin(a) * thin * 1.1 + l[4] + 0.0005 * absf(e), l[3] * (0.6 - absf(e)) + cos(a) * thin * 1.25)
					p.append(q.rotated(Vector3.UP, l[1]) + Vector3(l[0].x, 0.0, l[0].y))
					n.append(Vector3(0.3 * e, sin(a) * 1.3, cos(a)).rotated(Vector3.UP, l[1]).normalized())
					uv.append(Vector2(i * 0.05, k * 0.05 + base * 0.011))
			for i in 2:
				for k in 3:
					var a := base + i * 3 + k
					var b := base + i * 3 + (k + 1) % 3
					t.append_array([a, b, b + 3, a, b + 3, a + 3])
			t.append_array([base, base + 2, base + 1, base + 6, base + 7, base + 8])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = p
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = t
		_few = ArrayMesh.new()
		_few.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _few


static func one() -> ArrayMesh:
	if _one == null:
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var t := PackedInt32Array()
		var line := [[-0.0112, 0.0014, 0.0013, 0.0011], [-0.0038, -0.0004, 0.0018, 0.0015], [0.0040, -0.0004, 0.0018, 0.0014], [0.0112, 0.0018, 0.0012, 0.0010]]      # along, aside, half its width, half its height
		for i in line.size():
			var l: Array = line[i]
			for k in 4:
				var a := TAU * (k + 0.5) / 4.0
				p.append(Vector3(l[0], sin(a) * l[3] * 1.4 + 0.0004 * sin(i * 2.0), l[1] + cos(a) * l[2] * 1.4))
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


## A heap: a mound with the strands painted on it (strewn.png, 240 mm wide), and real ones lying on it and over its edge
## `piece`: of what, if it isn't cheese. `shade`: where the picture has the dark between them
static func heap(wide: float, high: float, many: int, seed_ := 4, piece: ArrayMesh = null, shade := Vector2.ZERO) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 1.0
	var up := func(q: Vector2) -> float:
		var e := minf(1.0, q.length() / wide)
		return high * (1.0 - e * e) * (1.0 + 0.35 * n.get_noise_2dv(q / wide * 2.2)) + high * 0.16 * n.get_noise_2dv(q / wide * 6.0) * (1.0 - e)
	var p := PackedVector3Array([Vector3(0, up.call(Vector2.ZERO), 0)])
	var t := PackedInt32Array()
	var turns := 18
	var rings := 5
	for i in rings:
		for k in turns:
			var a := TAU * (k + 0.5 * (i % 2)) / turns
			var q := Vector2(cos(a), sin(a)) * wide * (i + 1.0) / rings * (1.0 + 0.10 * n.get_noise_2d(cos(a) * 1.7 + 9.0, sin(a) * 1.7))
			p.append(Vector3(q.x, up.call(q), q.y))
			var on := k + 1 if k < turns - 1 else 0
			if i == 0:
				t.append_array([0, 1 + k, 1 + on])
			else:
				var a0 := 1 + (i - 1) * turns
				var b0 := a0 + turns
				if i % 2 == 1:
					t.append_array([a0 + k, b0 + k, a0 + on, a0 + on, b0 + k, b0 + on])
				else:
					t.append_array([a0 + k, b0 + k, b0 + on, a0 + k, b0 + on, a0 + on])
	var nn := PackedVector3Array()
	nn.resize(p.size())
	for i in range(0, t.size(), 3):
		var f := (p[t[i + 2]] - p[t[i]]).cross(p[t[i + 1]] - p[t[i]])
		if f.y < 0.0:
			f = -f
			var x := t[i + 1]
			t[i + 1] = t[i + 2]
			t[i + 2] = x
		for j in 3:
			nn[t[i + j]] += f
	var uv := PackedVector2Array()
	for i in p.size():
		nn[i] = nn[i].normalized()
		uv.append(Vector2(p[i].x, p[i].z) / 0.250 + Vector2(0.5, 0.5) if piece == null else shade)
	var src := (piece if piece else one()).surface_get_arrays(0)
	for i in many:
		var a := i * 2.4 + r.randf() * 0.5
		var q := Vector2(cos(a), sin(a)) * wide * sqrt((i + 0.5) / many) * 0.98
		var w := Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.35, 0.35), r.randfn(0.6, 0.6), r.randf_range(-0.30, 0.30))).scaled(Vector3.ONE * r.randf_range(0.85, 1.25)), Vector3(q.x, up.call(q) + 0.0005, q.y))
		if piece:                                                # they lie on its slope, a little across each other
			var slope := Vector3(up.call(q - Vector2(0.004, 0)) - up.call(q + Vector2(0.004, 0)), 0.008, up.call(q - Vector2(0, 0.004)) - up.call(q + Vector2(0, 0.004))).normalized()
			w = Transform3D(Basis(Quaternion(Vector3.UP, slope)) * Basis.from_euler(Vector3(r.randfn(0, 0.30), r.randf() * TAU, r.randfn(0, 0.30))).scaled(Vector3.ONE * r.randf_range(0.9, 1.1)), Vector3(q.x, up.call(q) - 0.0008, q.y))
		var base := p.size()
		p.append_array(w * (src[Mesh.ARRAY_VERTEX] as PackedVector3Array))
		nn.append_array(Transform3D(w.basis.orthonormalized(), Vector3.ZERO) * (src[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		for k: Vector2 in src[Mesh.ARRAY_TEX_UV]:
			uv.append(LIGHT + k * 0.05 if piece == null else k)
		var of: PackedInt32Array = src[Mesh.ARRAY_INDEX]
		for k in range(0, of.size(), 3):                         # nobody sees what looks down, or lies in the mound
			var a_ := base + of[k]
			var b_ := base + of[k + 1]
			var c_ := base + of[k + 2]
			var mid := (p[a_] + p[b_] + p[c_]) / 3.0
			if nn[a_].y + nn[b_].y + nn[c_].y > -0.75 and mid.y > up.call(Vector2(mid.x, mid.z)) - 0.0012:
				t.append_array([a_, b_, c_])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = p
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = t
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m
