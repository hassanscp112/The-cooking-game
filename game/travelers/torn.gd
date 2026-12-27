class_name Torn
## What teeth leave of a bread: the bites lie side by side as shallow bows with a small mark for every tooth, and the soft inside stands out
## a little between the upper and the lower ones, because it tears. The skin is cut there and a new face is put in, so its edge is as fine as
## the bite, whatever the thing's own net looks like. It depends on nothing but the share that is gone: everybody sees the same.

const BOW := 0.046               # metres: how wide a mouth is
const DEEP := 0.0125             # how far its middle goes further in than its corners
const TOOTH := 0.0078
const NET := 0.0055              # how fine the new face is

var from := Vector3.ZERO         # all in the space of the net that is bitten
var way := Vector3.BACK
var side := Vector3.RIGHT
var up := Vector3.UP
var deep := 0.0
var high := 0.04                 # half as thick as the thing is
var middle := 0.0                # and where the middle of that is
var turn := 0.0


## so far in it is gone, `u` metres beside the middle and `v` over it
func edge(u: float, v: float) -> float:
	var x := (u + turn * BOW) / BOW
	var n := floorf(x)
	var into := x - n - 0.5
	var own := fposmod(sin(n * 12.99 + turn * 7.0) * 437.5, 1.0)                # no two bites go equally far
	var bow := DEEP * (0.5 + 0.5 * cos(TAU * into)) * (0.75 + 0.5 * own)        # round, also between two: the ink would draw a line into a kink
	var tooth := 0.0021 * absf(sin(PI * (u + (0.002 if v > middle else 0.0)) / TOOTH))
	var h := clampf((v - middle) / high, -1.0, 1.0)
	var torn := -0.0085 * (1.0 - h * h) + 0.0011 * sin(u * 170.0 + turn * 9.0) * sin(v * 210.0 + turn * 5.0) * (1.0 - h * h)
	return deep + bow - 0.006 + tooth * absf(h) + torn


func _far(p: Vector3) -> float:
	var q := p - from
	return q.dot(way) - edge(q.dot(side), q.dot(up))


## [what is left of its skin, the new face]. The face: UV.x is how far under the skin it lies, metres, UV2 where on it
func meshes(whole: Mesh) -> Array[ArrayMesh]:
	var rest := ArrayMesh.new()
	var rim: Array[PackedVector2Array] = []                  # pieces of the outline, seen along the bite
	for k in whole.get_surface_count():
		var a := whole.surface_get_arrays(k)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var t: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(p.size()))
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		for i in range(0, ix.size(), 3):
			_skin([p[ix[i]], p[ix[i + 1]], p[ix[i + 2]]], [n[ix[i]], n[ix[i + 1]], n[ix[i + 2]]], [t[ix[i]], t[ix[i + 1]], t[ix[i + 2]]], points, normals, uvs, rim, 0)
		if points.is_empty():
			continue
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = points
		b[Mesh.ARRAY_NORMAL] = normals
		b[Mesh.ARRAY_TEX_UV] = uvs
		rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		rest.surface_set_material(rest.get_surface_count() - 1, whole.surface_get_material(k))
	return [rest, _face(rim)]


## One triangle of the skin. Where the bite goes through a large one it is halved first, or the marks would be straight lines
func _skin(p: Array, n: Array, t: Array, points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, rim: Array[PackedVector2Array], depth: int) -> void:
	var d := [_far(p[0]), _far(p[1]), _far(p[2])]
	var least := minf(d[0], minf(d[1], d[2]))
	var most := maxf(d[0], maxf(d[1], d[2]))
	if most < -0.03 or depth > 8:
		if most < -0.03:
			return
	var longest := 0
	var long := 0.0
	for i in 3:
		var l: float = (p[i] as Vector3).distance_squared_to(p[(i + 1) % 3])
		if l > long:
			long = l
			longest = i
	if least < 0.022 and most > -0.022 and long > 0.0042 * 0.0042 and depth < 9:
		var i := longest
		var j := (i + 1) % 3
		var o := (i + 2) % 3
		var mp: Vector3 = (p[i] + p[j]) * 0.5
		var mn: Vector3 = ((n[i] + n[j]) as Vector3).normalized()
		var mt: Vector2 = (t[i] + t[j]) * 0.5
		_skin([p[i], mp, p[o]], [n[i], mn, n[o]], [t[i], mt, t[o]], points, normals, uvs, rim, depth + 1)
		_skin([mp, p[j], p[o]], [mn, n[j], n[o]], [mt, t[j], t[o]], points, normals, uvs, rim, depth + 1)
		return
	if most <= 0.0:
		return
	var cp := []
	var cn := []
	var ct := []
	var cut := PackedVector2Array()
	for i in 3:
		var j := (i + 1) % 3
		if d[i] > 0.0:
			cp.append(p[i])
			cn.append(n[i])
			ct.append(t[i])
		if (d[i] > 0.0) != (d[j] > 0.0):
			var s: float = d[i] / (d[i] - d[j])
			var m: Vector3 = (p[i] as Vector3).lerp(p[j], s)
			cp.append(m)
			cn.append((n[i] as Vector3).lerp(n[j], s))
			ct.append((t[i] as Vector2).lerp(t[j], s))
			cut.append(Vector2((m - from).dot(side), (m - from).dot(up)))
	for i in range(1, cp.size() - 1):
		for j: int in [0, i, i + 1]:
			points.append(cp[j])
			normals.append(cn[j])
			uvs.append(ct[j])
	if cut.size() == 2 and cut[0].distance_squared_to(cut[1]) > 1e-12:
		rim.append(cut)


func _face(rim: Array[PackedVector2Array]) -> ArrayMesh:
	var out := ArrayMesh.new()
	var loops := _loops(rim)
	if loops.is_empty():
		return out
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for loop in loops:
		var box := Rect2(loop[0], Vector2.ZERO)
		for q in loop:
			box = box.expand(q)
		var first := (box.position / NET).floor()
		var last := (box.end / NET).floor()
		for i in range(int(first.x), int(last.x) + 1):
			for j in range(int(first.y), int(last.y) + 1):
				var c := Vector2(i, j) * NET
				var cell := PackedVector2Array([c, c + Vector2(NET, 0), c + Vector2(NET, NET), c + Vector2(0, NET)])
				for bit in Geometry2D.intersect_polygons(cell, loop):
					var three := Geometry2D.triangulate_polygon(bit)
					for x in range(0, three.size(), 3):
						var abc := [bit[three[x]], bit[three[x + 1]], bit[three[x + 2]]]
						if (abc[1] - abc[0]).cross(abc[2] - abc[0]) * side.cross(up).dot(way) < 0.0:      # so that one sees it from the mouth
							abc = [abc[0], abc[2], abc[1]]
						for q: Vector2 in abc:
							points.append(from + side * q.x + up * q.y + way * edge(q.x, q.y))
							normals.append(_normal(q))
							uvs.append(Vector2(_under(q, loop), 0.0))
							uv2.append(q)
	if points.is_empty():
		return out
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_TEX_UV2] = uv2
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


func _normal(q: Vector2) -> Vector3:
	const E := 0.0015
	var du := (edge(q.x + E, q.y) - edge(q.x - E, q.y)) / (2.0 * E)
	var dv := (edge(q.x, q.y + E) - edge(q.x, q.y - E)) / (2.0 * E)
	return (side * du + up * dv - way).normalized()


static func _under(q: Vector2, loop: PackedVector2Array) -> float:
	var least := 1.0
	for i in loop.size():
		least = minf(least, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, loop[i], loop[(i + 1) % loop.size()])))
	return sqrt(least)


## the pieces of the outline, put together. What doesn't close becomes the line round all of it
static func _loops(rim: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var at := {}
	var key := func(q: Vector2) -> Vector2i: return Vector2i((q * 20000.0).round())
	for i in rim.size():
		for q in rim[i]:
			var w: Vector2i = key.call(q)
			if not at.has(w):
				at[w] = []
			at[w].append(i)
	var used := {}
	var all := PackedVector2Array()
	var closed := true
	for i in rim.size():
		all.append_array(rim[i])
		if used.has(i):
			continue
		used[i] = true
		var line := PackedVector2Array([rim[i][0]])
		var end := rim[i][1]
		var start: Vector2i = key.call(rim[i][0])
		while key.call(end) != start:
			line.append(end)
			var next := -1
			for o: int in at[key.call(end)]:
				if not used.has(o):
					next = o
					break
			if next < 0:
				closed = false
				break
			used[next] = true
			end = rim[next][1] if key.call(rim[next][0]) == key.call(end) else rim[next][0]
		if not closed:
			break
		if line.size() > 2:
			out.append(line)
	if not closed:
		out = [Geometry2D.convex_hull(all)]
		out[0].remove_at(out[0].size() - 1)
	return out
