class_name Patch
extends RefCounted
## A bit of skin: triangles with everything their paint has to know. A straight cut splits it in two, and it tells where the cut ran, so that
## whoever asked can close the hole. The sums are the same on every device.

const FLOATS := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var col := PackedColorArray()
var own := PackedVector3Array()          # its place in the whole vegetable, for things that take a knife; otherwise empty
var t := PackedInt32Array()


func dot(p: Vector3, way: Vector3, a: Vector2, b: Vector2, c: Color, o := Vector3.ZERO) -> int:
	v.append(p)
	n.append(way)
	uv.append(a)
	uv2.append(b)
	col.append(c)
	if own:
		own.append(o)
	return v.size() - 1


## Three corners, turned so that they are seen from where `face` points to
func side(a: int, b: int, c: int, face: Vector3) -> void:
	if (v[c] - v[a]).cross(v[b] - v[a]).dot(face) >= 0.0:
		t.append_array([a, b, c])
	else:
		t.append_array([a, c, b])


func add(o: Patch) -> void:
	var from := v.size()
	v.append_array(o.v)
	n.append_array(o.n)
	uv.append_array(o.uv)
	uv2.append_array(o.uv2)
	col.append_array(o.col)
	if o.own:
		own.append_array(o.own)
	if from == 0:
		t = o.t.duplicate()
		return
	var more := o.t.duplicate()
	for i in more.size():
		more[i] += from
	t.append_array(more)


## ready to be drawn, seen from `at`
func mesh(at: Vector3) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = Transform3D(Basis(), -at) * v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = t
	if own:
		a[Mesh.ARRAY_CUSTOM0] = own.to_byte_array().to_float32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, FLOATS if own else 0)
	return m


## six times what it holds, if it is closed. `near`: a place close by, so that the sums stay exact
func holds_from(near: Vector2) -> float:
	var o := Vector3(near.x, 0.01, near.y)
	var sum := 0.0
	for i in range(0, t.size(), 3):
		sum += (v[t[i]] - o).dot((v[t[i + 1]] - o).cross(v[t[i + 2]] - o))
	return absf(sum)


## Cut by the upright plane  dir.dot(p) = d. Gives back [the part before it, the part behind it, the edge of the cut in the first, and in the
## second]: the edges are pairs of corners, from here to there, going round the first part. A part with nothing in it is null
func split(dir: Vector3, d: float) -> Array:
	var s := PackedFloat32Array()
	s.resize(v.size())
	var less := false
	var more := false
	for i in v.size():
		var x := dir.dot(v[i]) - d
		if absf(x) < 1e-7:
			x = 1e-7
		s[i] = x
		if x > 0.0:
			more = true
		else:
			less = true
	if not more or not less:
		return [self if less else null, self if more else null, PackedInt32Array(), PackedInt32Array()]
	var a := Patch.new()
	var b := Patch.new()
	var to := PackedInt32Array()
	to.resize(v.size())
	for i in v.size():
		to[i] = (b if s[i] > 0.0 else a)._copy(self, i)
	var mids := {}
	var ea := PackedInt32Array()
	var eb := PackedInt32Array()
	var ta := PackedInt32Array()
	var tb := PackedInt32Array()
	for k in range(0, t.size(), 3):
		var i := t[k]
		var j := t[k + 1]
		var l := t[k + 2]
		var oi := s[i] > 0.0
		var oj := s[j] > 0.0
		var ol := s[l] > 0.0
		if oi == oj and oj == ol:
			if oi:
				tb.append(to[i])
				tb.append(to[j])
				tb.append(to[l])
			else:
				ta.append(to[i])
				ta.append(to[j])
				ta.append(to[l])
			continue
		if oi == ol:                                             # the one that is alone comes first
			var x := i
			i = j
			j = l
			l = x
		elif oi == oj:
			var x := l
			l = j
			j = i
			i = x
		var p := _between(i, j, s, mids, a, b)
		var q := _between(l, i, s, mids, a, b)
		if s[i] > 0.0:
			tb.append_array([to[i], p.y, q.y])
			ta.append_array([p.x, to[j], to[l], p.x, to[l], q.x])
			ea.append_array([q.x, p.x])
			eb.append_array([q.y, p.y])
		else:
			ta.append_array([to[i], p.x, q.x])
			tb.append_array([p.y, to[j], to[l], p.y, to[l], q.y])
			ea.append_array([p.x, q.x])
			eb.append_array([p.y, q.y])
	a.t = ta
	b.t = tb
	return [a, b, ea, eb]


func _copy(o: Patch, i: int) -> int:
	v.append(o.v[i])
	n.append(o.n[i])
	uv.append(o.uv[i])
	uv2.append(o.uv2[i])
	col.append(o.col[i])
	if o.own:
		own.append(o.own[i])
	return v.size() - 1


## the new corner between two, in both parts
func _between(i: int, j: int, s: PackedFloat32Array, mids: Dictionary, a: Patch, b: Patch) -> Vector2i:
	if i > j:
		var x := i
		i = j
		j = x
	var key := i * 1000003 + j
	if mids.has(key):
		return mids[key]
	var f := s[i] / (s[i] - s[j])
	var p := v[i].lerp(v[j], f)
	var way := n[i].lerp(n[j], f).normalized()
	var out := Vector2i(a.v.size(), b.v.size())
	for o: Patch in [a, b]:
		o.v.append(p)
		o.n.append(way)
		o.uv.append(uv[i].lerp(uv[j], f))
		o.uv2.append(uv2[i].lerp(uv2[j], f))
		o.col.append(col[i].lerp(col[j], f))
		if own:
			o.own.append(own[i].lerp(own[j], f))
	mids[key] = out
	return out


## Pairs of corners in the right order: lists of corners, each from where it begins to where it ends. Corners in the same place are the same
func chains(edge: PackedInt32Array) -> Array[PackedInt32Array]:
	var next := {}
	var before := {}
	for k in range(0, edge.size(), 2):
		var x := _key(v[edge[k]])
		var y := _key(v[edge[k + 1]])
		if x != y:
			next[x] = [y, edge[k], edge[k + 1]]
			before[y] = true
	var out: Array[PackedInt32Array] = []
	var starts := next.keys().filter(func(x: Vector3i) -> bool: return not before.has(x))
	while next:
		var x: Vector3i = starts.pop_back() if starts else next.keys()[0]
		var line := PackedInt32Array()
		while next.has(x):
			var e: Array = next[x]
			next.erase(x)
			if line.is_empty():
				line.append(e[1])
			line.append(e[2])
			x = e[0]
		if line.size() > 1:
			out.append(line)
	return out


static func _key(p: Vector3) -> Vector3i:
	return Vector3i((p * 50000.0).round())


## close what the cut has opened. `edge`: as split() gave it back; `face`: outwards. `inside`: food shows there what it has inside
## `push`: so far outwards, metres
func close(edge: PackedInt32Array, face: Vector3, inside: bool, push := 0.0) -> void:
	var along := face.cross(Vector3.UP).normalized()
	for line in chains(edge):
		var flat := PackedVector2Array()
		var from := v.size()
		if _key(v[line[0]]) == _key(v[line[-1]]):
			line.remove_at(line.size() - 1)
		if line.size() < 3:
			continue
		for i in line:
			flat.append(Vector2(v[i].dot(along), v[i].y) * 100.0)
			dot(v[i] + face * push, face, Vector2(-1.0, 0.0) if inside else uv[i], uv2[i], col[i], own[i] if own else Vector3.ZERO)
		var three := Geometry2D.triangulate_polygon(flat)
		if three.is_empty():
			for i in range(1, line.size() - 1):
				three.append_array([0, i, i + 1])
		for i in range(0, three.size(), 3):
			side(from + three[i], from + three[i + 1], from + three[i + 2], face)
