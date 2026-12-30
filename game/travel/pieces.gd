class_name Pieces
extends RefCounted
## Takes a mesh apart into what hangs together in it, and puts meshes together to one. For things that were made as one picture and now have to move,
## like the three poles of the tripod.


## All that hangs together is one piece, in no order
static func split(from: Mesh) -> Array[ArrayMesh]:
	var a := from.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		ix = a[Mesh.ARRAY_INDEX]
	else:
		ix.resize(v.size())
		for i in v.size():
			ix[i] = i
	var at := {}                                             # place -> number, so that corners with several normals are one
	var one := PackedInt32Array()
	for p in v:
		var k := Vector3i((p * 5000.0).round())
		if not at.has(k):
			at[k] = at.size()
		one.append(at[k])
	var up := range(at.size())
	for i in range(0, ix.size(), 3):
		var r := _root(up, one[ix[i]])
		for n: int in [1, 2]:
			up[_root(up, one[ix[i + n]])] = r
	var lists := {}
	for i in ix.size():
		var r := _root(up, one[ix[i - i % 3]])
		if not lists.has(r):
			lists[r] = PackedInt32Array()
		lists[r].append(ix[i])
	var out: Array[ArrayMesh] = []
	for r: int in lists:
		var st := SurfaceTool.new()
		var b := a.duplicate()
		b[Mesh.ARRAY_INDEX] = lists[r]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		st.create_from(m, 0)
		st.deindex()                                         # only its own corners are left
		st.index()
		out.append(st.commit())
	return out


static func _root(up: Array, i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i


## Closes a round thing at its lower end, along y. What stands in the earth was never made there, and one looked into a hollow pole
static func closed(m: Mesh, up_to: float) -> ArrayMesh:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var flat := PackedVector2Array()
	var who := {}
	for i in v.size():
		if v[i].y < up_to:
			var q := Vector2(v[i].x, v[i].z)
			flat.append(q)
			who[q] = i
	var ring := Geometry2D.convex_hull(flat)                 # its last corner is the first one again
	var b := a.duplicate(true)
	var had := v.size()
	for kind in a.size():
		if a[kind] == null or kind == Mesh.ARRAY_INDEX:
			continue
		var per: int = a[kind].size() / had
		for n in ring.size() - 1:
			for j in per:
				b[kind].append(Vector3.DOWN if kind == Mesh.ARRAY_NORMAL else a[kind][who[ring[n if kind == Mesh.ARRAY_VERTEX else 0]] * per + j])      # one colour all over: the picture goes round the pole, not across
	var ix := PackedInt32Array(a[Mesh.ARRAY_INDEX]) if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(had))
	for n in range(1, ring.size() - 2):
		var turns: bool = (ring[n] - ring[0]).cross(ring[n + 1] - ring[0]) > 0.0      # x to z, seen from above
		ix.append_array([had, had + n + 1, had + n] if turns else [had, had + n, had + n + 1])
	b[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	return out


static func moved(m: Mesh, by: Transform3D) -> ArrayMesh:
	return joined([[m, by]])


## `all`: [mesh, where it goes], .. to one mesh with one surface
static func joined(all: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for n: Array in all:
		st.append_from(n[0], 0, n[1])
	return st.commit()


## Round rods as one mesh, for the iron shader: [from, to, how thick], ..
static func rods(all: Array, sides := 6) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n: Array in all:
		var a: Vector3 = n[0]
		var b: Vector3 = n[1]
		var y := (b - a).normalized()
		var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.8 else Vector3.UP).normalized()
		var z := x.cross(y)
		a -= y * float(n[2]) * 0.5                             # they run into each other at a bend
		b += y * float(n[2]) * 0.5
		for i in sides:
			var d := []
			for k: int in [i, i + 1]:
				d.append(x * cos(TAU * k / sides) + z * sin(TAU * k / sides))
			for q: Array in [[a, 0], [b, 0], [b, 1], [a, 0], [b, 1], [a, 1]]:
				_corner(st, q[0] + d[q[1]] * n[2], d[q[1]], q[1])
			for e: Array in [[a, -y, 1, 0], [b, y, 0, 1]]:
				_corner(st, e[0], e[1], 0)
				_corner(st, e[0] + d[e[2]] * n[2], e[1], 0)
				_corner(st, e[0] + d[e[3]] * n[2], e[1], 1)
	return st.commit()


static func _corner(st: SurfaceTool, p: Vector3, n: Vector3, u: int) -> void:
	st.set_normal(n)
	st.set_color(Color(1, 0.25, 0, 0))
	st.set_uv(Vector2(u, p.length() * 4.0))
	st.add_vertex(p)
