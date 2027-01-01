class_name BowlMesh
## A bowl of salt, pepper or tea with less in it: the heap lies lower and is flatter, loose pieces on it are fewer, and one sees the wall inside.
## Made out of the full bowl itself. In all those models the bowl is one body, and what lies in it others; where it is one with its heap, the heap is
## what looks up inside the rim.
##   BowlMesh.at("salt_cellar", mesh, 0.3)          of a full one it is the mesh itself

const STEPS := 16
const FLOOR := 0.008             # its wood or clay is so thick below
const NARROW := 0.74             # so wide is it there, of what it is at its rim

static var _done := {}           # [kind, step] -> Mesh
static var _parts := {}          # kind -> Split


class Split:
	var all: Array
	var vessel := PackedInt32Array()
	var heap := PackedInt32Array()
	var loose: Array[PackedInt32Array] = []
	var rim := 0.0                       # inside, and how high
	var high := 0.0
	var edge := 0.0                      # so high the heap begins at the wall
	var paint := Vector2.ZERO            # the place of the wall in the picture
	var ground := FLOOR                  # how high the floor in it is,
	var narrow := NARROW                 # and how wide
	var inside := false                  # its maker has made an inside


static func at(kind: String, full: Mesh, q: float) -> Mesh:
	var step := ceili(clampf(q, 0.0, 1.0) * STEPS - 0.001)
	if step >= STEPS:
		return full
	var key := [kind, step]
	if not _done.has(key):
		if not _parts.has(kind):
			_parts[kind] = _split(full)
		_done[key] = _make(_parts[kind], float(step) / STEPS)
	return _done[key]


static func _split(full: Mesh) -> Split:
	var s := Split.new()
	s.all = full.surface_get_arrays(0)
	var p: PackedVector3Array = s.all[Mesh.ARRAY_VERTEX]
	var t: PackedInt32Array = s.all[Mesh.ARRAY_INDEX]
	var same := {}
	var of := PackedInt32Array()
	for v in p:
		var k := Vector3i((v * 10000.0).round())
		if not same.has(k):
			same[k] = same.size()
		of.append(same[k])
	var up := PackedInt32Array(range(same.size()))
	var root := func(a: int) -> int:
		while up[a] != a:
			up[a] = up[up[a]]
			a = up[a]
		return a
	for i in range(0, t.size(), 3):
		for k: int in [1, 2]:
			up[root.call(of[t[i]])] = root.call(of[t[i + k]])
	var bodies := {}
	for i in range(0, t.size(), 3):
		var b: int = root.call(of[t[i]])
		if not bodies.has(b):
			bodies[b] = PackedInt32Array()
		bodies[b].append_array(t.slice(i, i + 3))
	var list := bodies.values()
	list.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return _low(p, a) < _low(p, b) if absf(_low(p, a) - _low(p, b)) > 0.002 else a.size() > b.size())
	var body: PackedInt32Array = list[0]                     # it stands on the table: nothing in it is lower
	for i in body:
		s.high = maxf(s.high, p[i].y)
	if list.size() > 1:
		s.vessel = body
	var wide := 0.0
	for i in body:
		wide = maxf(wide, Vector2(p[i].x, p[i].z).length())
	if list.size() == 1:
		for i in range(0, body.size(), 3):
			var a := p[body[i]]
			var b := p[body[i + 1]]
			var c := p[body[i + 2]]
			var mid := (a + b + c) / 3.0
			var n := (c - a).cross(b - a).normalized()
			if Vector2(mid.x, mid.z).length() < wide * 0.90 and n.y > 0.15 and mid.y > s.high * 0.45:
				s.heap.append_array(body.slice(i, i + 3))
			else:
				s.vessel.append_array(body.slice(i, i + 3))
	else:
		var inner := list.slice(1)
		inner.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return _wide(p, a) > _wide(p, b))
		var first := _wide(p, inner[0]) > wide * 0.6
		if first:
			s.heap = inner[0]
		s.loose.assign(inner.slice(1) if first else inner)
		s.loose.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return _low(p, a) < _low(p, b))
	s.rim = _wide(p, s.heap) if s.heap else wide * 0.86
	s.edge = s.high * 0.8
	if s.heap:
		s.edge = INF
		for i in s.heap:
			if Vector2(p[i].x, p[i].z).length() > s.rim * 0.9:
				s.edge = minf(s.edge, p[i].y)
	var foot := 0.0
	for i in s.vessel:
		if p[i].y < FLOOR + 0.004:
			foot = maxf(foot, Vector2(p[i].x, p[i].z).length())
	s.narrow = minf(NARROW, foot * 0.86 / s.rim)
	for i in range(0, s.vessel.size(), 3):
		var mid := (p[s.vessel[i]] + p[s.vessel[i + 1]] + p[s.vessel[i + 2]]) / 3.0
		var n := (p[s.vessel[i + 2]] - p[s.vessel[i]]).cross(p[s.vessel[i + 1]] - p[s.vessel[i]]).normalized()
		if n.y > 0.2 and Vector2(mid.x, mid.z).length() < s.rim * 0.66:
			s.ground = maxf(s.ground if s.inside else 0.0, mid.y)
			s.inside = true
	var uv: PackedVector2Array = s.all[Mesh.ARRAY_TEX_UV]
	var near := INF
	for i in s.vessel:
		var d := Vector2(Vector2(p[i].x, p[i].z).length() - s.rim, p[i].y - s.high).length()
		if d < near:
			near = d
			s.paint = uv[i]
	return s


static func _low(p: PackedVector3Array, t: PackedInt32Array) -> float:
	var y := INF
	for i in t:
		y = minf(y, p[i].y)
	return y


static func _wide(p: PackedVector3Array, t: PackedInt32Array) -> float:
	var r := 0.0
	for i in t:
		r = maxf(r, Vector2(p[i].x, p[i].z).length())
	return r


static func _make(s: Split, q: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add(st, s, s.vessel, Transform3D.IDENTITY)
	var down := (1.0 - q) * maxf(s.edge - s.ground - 0.002, 0.0)
	var wide := lerpf(s.narrow, 1.0, q) * 0.99
	if q > 0.0:
		var tall := lerpf(0.55, 1.0, q)
		_add(st, s, s.heap, Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), Vector3(0, s.edge * (1.0 - tall) - down, 0)))
		for i in ceili(s.loose.size() * q):
			_add(st, s, s.loose[i], Transform3D(Basis(), Vector3(0, -minf(down, maxf(_low(s.all[Mesh.ARRAY_VERTEX], s.loose[i]) - s.ground, 0.0)), 0)), wide)
	if s.inside:
		return st.commit()
	# the wall inside, and its floor
	const N := 20
	var ring := func(k: int, r: float, y: float) -> Vector3: return Vector3(cos(TAU * k / N) * r, y, sin(TAU * k / N) * r)
	for k in N:
		for w: Array in [[s.rim * 1.02, s.high * 0.97, s.rim * s.narrow, FLOOR], [s.rim * s.narrow, FLOOR, 0.0, FLOOR]]:
			var a: Vector3 = ring.call(k, w[0], w[1])
			var b: Vector3 = ring.call(k + 1, w[0], w[1])
			var c: Vector3 = ring.call(k, w[2], w[3])
			var d: Vector3 = ring.call(k + 1, w[2], w[3])
			var n := Vector3.UP if w[2] == 0.0 else (-Vector3(a.x, 0, a.z).normalized() + Vector3.UP * 0.3).normalized()
			for v: Vector3 in [a, b, c, b, d, c]:
				st.set_normal(n)
				st.set_uv(s.paint)
				st.add_vertex(v)
	return st.commit()


static func _add(st: SurfaceTool, s: Split, t: PackedInt32Array, by: Transform3D, narrow := 1.0) -> void:
	var p: PackedVector3Array = s.all[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = s.all[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = s.all[Mesh.ARRAY_TEX_UV]
	var shift := Vector3.ZERO
	if narrow != 1.0 and t:                                  # a whole piece moves inwards and keeps its shape
		for i in t:
			shift += p[i] / t.size()
		shift = Vector3(shift.x, 0, shift.z) * (narrow - 1.0)
	for i in t:
		st.set_normal((by.basis * n[i]).normalized())
		st.set_uv(uv[i])
		st.add_vertex(by * p[i] + shift)
