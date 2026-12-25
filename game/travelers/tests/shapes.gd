class_name Things
## Plain shapes for the stand-ins in things.gd

static func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## round, from its outline [radius, height]
static func turned(line: Array, c: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 14
	for i in line.size() - 1:
		for k in n:
			var a := TAU * k / n
			var b := TAU * (k + 1) / n
			var q := []
			for x in [[i, a], [i + 1, a], [i + 1, b], [i, b]]:
				q.append(Vector3(cos(x[1]) * line[x[0]][0], line[x[0]][1], sin(x[1]) * line[x[0]][0]))
			for j in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2.ZERO)
				st.add_vertex(q[j])
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, _paint(c))
	return out


## a bar along Z with a thicker end at -Z
static func stick(long: float, r: float, r2: float, c: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 16
	var n := 8
	var at := func(i: int, k: int) -> Vector3:
		var t := float(i) / rings
		var w := (r2 if t < 0.2 else r) * (0.001 if i == 0 or i == rings else 1.0)
		return Vector3(cos(TAU * k / n) * w, r + sin(TAU * k / n) * w * 0.7, (t - 0.5) * long)
	for i in rings:
		for k in n:
			for x in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				st.set_uv(Vector2.ZERO)
				st.add_vertex(at.call(x[0], x[1]))
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, _paint(c))
	return out


## a slip of paper, long along X, a bit crooked, with a few lines on it
static func sheet(long: float, deep: float, c: Color) -> ArrayMesh:
	var out := ArrayMesh.new()
	for part in [[c, 0.0, [[-0.5, -0.5, 0.5, 0.5]]], [Color(0.18, 0.13, 0.10), 0.0006, [[-0.38, -0.30, 0.30, -0.24], [-0.38, -0.08, 0.36, -0.02], [-0.38, 0.14, 0.10, 0.20]]]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for q: Array in part[2]:
			for v in [[0, 1], [2, 1], [2, 3], [0, 1], [2, 3], [0, 3]]:
				st.set_uv(Vector2.ZERO)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q[v[0]] * long, part[1], q[v[1]] * deep))
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, _paint(part[0]))
	return out
