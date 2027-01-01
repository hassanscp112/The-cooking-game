class_name Lump
extends RefCounted
## The body of a food: a closed skin of triangles that can be cut in two with a flat blade, again and again.
## Every point keeps the place it had in the whole vegetable. That is how a cut face knows what it has to show:
## the shader looks up what is inside at that place, so any cut at any angle shows the right thing.
##
## Cutting is exact and the same on every device: a friend gets the plane of the cut and makes the same two pieces.

const INSIDE := -1.0                      # uv.x of a cut face. Its uv.y is the number of that cut, 1 to FACES - 1, so that a fire can brown one and not the other
const FACES := 32
const STALK := Rect2(0.51, 0.51, 0.22, 0.22)      # where the green of the stalks is on every sheet
const CRUMB := 0.12e-6                    # cubic metres

var p := PackedVector3Array()             # places in the whole vegetable, metres
var n := PackedVector3Array()
var uv := PackedVector2Array()
var t := PackedInt32Array()
var volume := 0.0                         # cubic metres
var middle := Vector3.ZERO                # centre of its weight
var faces := 0                            # so many cuts it has been through
var _outer := PackedVector3Array()        # see hull()


static func from_mesh(m: Mesh) -> Lump:
	var a := m.surface_get_arrays(0)
	var l := Lump.new()
	l.p = a[Mesh.ARRAY_VERTEX]
	l.n = a[Mesh.ARRAY_NORMAL]
	l.uv = a[Mesh.ARRAY_TEX_UV]
	l.t = a[Mesh.ARRAY_INDEX]
	for i in range(0, l.t.size(), 3):                       # the engine turns triangles the other way round than the sums here
		var k := l.t[i + 1]
		l.t[i + 1] = l.t[i + 2]
		l.t[i + 2] = k
	l.weigh()
	return l


## around `at`, ready to be drawn
func to_mesh(at: Vector3) -> ArrayMesh:
	var q := p.duplicate()
	for i in q.size():
		q[i] -= at
	var f := t.duplicate()
	for i in range(0, f.size(), 3):
		var k := f[i + 1]
		f[i + 1] = f[i + 2]
		f[i + 2] = k
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = q
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = f
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## one more closed body in the same place. Call weigh() when all are in
func join(o: Lump) -> void:
	var from := p.size()
	p.append_array(o.p)
	n.append_array(o.n)
	uv.append_array(o.uv)
	faces = maxi(faces, o.faces)
	for k in o.t:
		t.append(k + from)


## the number of a cut as it stands in uv.y. Nobody cuts 31 slices off one thing and still knows how brown the first cut was
static func face_of(cut_: int) -> int:
	return (cut_ - 1) % (FACES - 1) + 1 if cut_ > 0 else 0


func weigh() -> void:
	var v := 0.0
	var c := Vector3.ZERO
	var o := p[0]                                           # close by, so the sums stay exact
	for i in range(0, t.size(), 3):
		var a := p[t[i]] - o
		var b := p[t[i + 1]] - o
		var d := p[t[i + 2]] - o
		var w := a.dot(b.cross(d))
		v += w
		c += (a + b + d) * w
	volume = v / 6.0
	middle = o + c / (v * 4.0) if absf(v) > 1e-12 else o


## how far it goes along a direction: from, to
func along(dir: Vector3) -> Vector2:
	var lo := INF
	var hi := -INF
	for q in p:
		var s := q.dot(dir)
		lo = minf(lo, s)
		hi = maxf(hi, s)
	return Vector2(lo, hi)


## One straight cut. Gives {over, under, loops}: the piece on the side the blade's normal points to, the other one,
## and the outline of the cut face; or nothing when the blade misses
func cut(dir: Vector3, d: float) -> Dictionary:
	var side := PackedFloat32Array()
	side.resize(p.size())
	var ups := 0
	for i in p.size():
		var s := dir.dot(p[i]) - d
		if absf(s) < 1e-6:
			s = 1e-6
		side[i] = s
		if s > 0.0:
			ups += 1
	if ups == 0 or ups == p.size():
		return {}
	var a := Lump.new()
	var b := Lump.new()
	var in_a := PackedInt32Array()
	in_a.resize(p.size())
	in_a.fill(-1)
	var in_b := in_a.duplicate()
	for i in p.size():
		if side[i] > 0.0:
			in_a[i] = a.p.size()
			a.p.append(p[i])
			a.n.append(n[i])
			a.uv.append(uv[i])
		else:
			in_b[i] = b.p.size()
			b.p.append(p[i])
			b.n.append(n[i])
			b.uv.append(uv[i])
	var mids := {}                                          # crossed edge -> its new point in both pieces
	var next := {}                                          # outline of the cut face, from point to point
	for f in range(0, t.size(), 3):
		var i := t[f]
		var j := t[f + 1]
		var k := t[f + 2]
		var ui := side[i] > 0.0
		var uj := side[j] > 0.0
		var uk := side[k] > 0.0
		if ui and uj and uk:
			a.t.append(in_a[i])
			a.t.append(in_a[j])
			a.t.append(in_a[k])
			continue
		if not ui and not uj and not uk:
			b.t.append(in_b[i])
			b.t.append(in_b[j])
			b.t.append(in_b[k])
			continue
		while ui == uj or ui == uk:                         # turn it until the first corner is alone on its side
			var w := i
			i = j
			j = k
			k = w
			var uw := ui
			ui = uj
			uj = uk
			uk = uw
		var m1 := _mid(i, j, side, mids, a, b)
		var m2 := _mid(i, k, side, mids, a, b)
		var one := a if ui else b
		var two := b if ui else a
		var e := 0 if ui else 1
		var in_two := in_b if ui else in_a
		one.t.append(in_a[i] if ui else in_b[i])
		one.t.append(m1[e])
		one.t.append(m2[e])
		two.t.append(m1[1 - e])
		two.t.append(in_two[j])
		two.t.append(in_two[k])
		two.t.append(m1[1 - e])
		two.t.append(in_two[k])
		two.t.append(m2[1 - e])
		var from: Vector3 = a.p[m2[0]] if ui else a.p[m1[0]]
		var to: Vector3 = a.p[m1[0]] if ui else a.p[m2[0]]
		if from != to:
			if next.has(from):
				next[from].append(to)
			else:
				next[from] = [to]
	if next.is_empty():                                     # the blade goes through the gap between two parts that don't touch
		a.weigh()
		b.weigh()
		return {over = a, under = b, loops = []}
	var loops := _loops(next)
	if loops.is_empty() and (a.t.is_empty() or b.t.is_empty()):      # else the knife went through between two leaves of a bunch
		return {}
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.8 else Vector3.RIGHT).normalized()
	var y := dir.cross(x)
	a.faces = faces + 1
	b.faces = faces + 1
	a._close(loops, x, y, -dir, false)
	b._close(loops, x, y, dir, true)
	a.weigh()
	b.weigh()
	return {over = a, under = b, loops = loops}


func _mid(i: int, j: int, side: PackedFloat32Array, mids: Dictionary, a: Lump, b: Lump) -> Vector2i:
	if side[i] < 0.0:                                       # always counted from the upper side: both triangles at this edge get the same point
		var w := i
		i = j
		j = w
	var key := i * 65536 + j
	if mids.has(key):
		return mids[key]
	var s := side[i] / (side[i] - side[j])
	var q := p[i] + (p[j] - p[i]) * s
	var m := (n[i] + (n[j] - n[i]) * s).normalized()
	var u := uv[i] + (uv[j] - uv[i]) * s
	var out := Vector2i(a.p.size(), b.p.size())
	a.p.append(q)
	a.n.append(m)
	a.uv.append(u)
	b.p.append(q)
	b.n.append(m)
	b.uv.append(u)
	mids[key] = out
	return out


static func _loops(next: Dictionary) -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	while not next.is_empty():
		var start: Vector3 = next.keys()[0]
		var at := start
		var loop := PackedVector3Array()
		while next.has(at):
			loop.append(at)
			var to: Vector3 = next[at].pop_back()
			if next[at].is_empty():
				next.erase(at)
			at = to
			if at == start:
				break
		if loop.size() > 2:
			out.append(loop)
	return out


## A clove out of its paper: the long dry neck stayed behind, only a short point is left above `high`
func peeled(high: float) -> Lump:
	var l := Lump.new()
	l.faces = faces
	l.p = p.duplicate()
	l.n = n.duplicate()
	l.uv = uv
	l.t = t
	for i in p.size():
		if p[i].y > high:
			l.p[i].y = high + (p[i].y - high) * 0.28
			l.n[i] = Vector3(n[i].x, n[i].y / 0.28, n[i].z).normalized()
	l.weigh()
	return l


## What does not hang together any more after a cut, biggest first: a strip out of the middle of a hollow pepper is two strips.
## A stalk has a skin of its own, but it stays with what it grows on, and so does a room inside. Crumbs too small to see are gone
func islands() -> Array[Lump]:
	var at := {}                                             # place -> number of the first corner there
	var up := PackedInt32Array()                             # corner -> another one it hangs together with
	up.resize(p.size())
	for i in p.size():
		up[i] = at.get_or_add(p[i], i)
	for f in range(0, t.size(), 3):
		var a := _root(up, t[f])
		for k: int in [t[f + 1], t[f + 2]]:
			var b := _root(up, k)
			if a != b:
				up[maxi(a, b)] = mini(a, b)
				a = mini(a, b)
	var all := {}
	for f in range(0, t.size(), 3):
		all.get_or_add(_root(up, t[f]), PackedInt32Array()).append_array(t.slice(f, f + 3))
	if all.size() < 2:
		return [self]
	var own: Array[Lump] = []
	var guests: Array[Lump] = []
	for r: int in all:
		var l := _some(all[r])
		var spot := uv[r]
		if l.volume <= 0.0 or spot.x > STALK.position.x and spot.y > STALK.position.y and spot.x < STALK.end.x and spot.y < STALK.end.y:
			guests.append(l)
		else:
			own.append(l)
	if own.is_empty():
		return [self]
	var out: Array[Lump] = []
	var with: Array[PackedInt32Array] = []
	for l in own:
		with.append(PackedInt32Array())
	for g in guests.size():
		var best := 0
		var near := INF
		for i in own.size():
			for q in own[i].p:
				var d := q.distance_squared_to(guests[g].middle)
				if d < near:
					near = d
					best = i
		with[best].append(g)
	for i in own.size():
		var l := own[i]
		for g in with[i]:
			l.join(guests[g])
		if with[i]:
			l.weigh()
		if l.volume > CRUMB:
			out.append(l)
	if out.size() < 2 and guests.size() + 1 >= all.size():
		return [self]
	out.sort_custom(func(a: Lump, b: Lump) -> bool: return a.volume > b.volume)
	if out.is_empty():                                       # nothing but crumbs
		out.append(self)
	return out


static func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i


## a body of its own from these triangles
func _some(those: PackedInt32Array) -> Lump:
	var l := Lump.new()
	l.faces = faces
	var to := {}
	for i in those:
		if not to.has(i):
			to[i] = l.p.size()
			l.p.append(p[i])
			l.n.append(n[i])
			l.uv.append(uv[i])
		l.t.append(to[i])
	l.weigh()
	return l


## the cut face: every outline becomes a flat lid. An outline that runs the other way is a hole in the one around it
func _close(loops: Array[PackedVector3Array], x: Vector3, y: Vector3, out: Vector3, back: bool) -> void:
	var flat: Array[PackedVector2Array] = []
	var area: Array[float] = []
	for l in loops:
		var q := PackedVector2Array()
		for v in l:
			q.append(Vector2(v.dot(x), v.dot(y)) * 1000.0)            # millimetres: the engine's sums are too rough for smaller numbers
		var s := 0.0
		for i in q.size():
			s += q[i].cross(q[(i + 1) % q.size()])
		flat.append(q)
		area.append(s * 0.5)
	const way := -1.0                                       # this way round runs the outline of anything solid, seen along x and y. A room in it runs the other way
	var used := {}                                          # a hole -> the outline it is in: the closest one around it, leaves can lie in one another
	for h in loops.size():
		if area[h] * way < 0.0:
			for i in loops.size():
				if area[i] * way > 0.0 and Geometry2D.is_point_in_polygon(flat[h][0], flat[i]) and (not used.has(h) or absf(area[i]) < absf(area[used[h]])):
					used[h] = i
	for i in loops.size():
		if area[i] * way <= 0.0:
			continue
		var ring := loops[i].duplicate()
		var q := flat[i].duplicate()
		for h in loops.size():                              # holes are joined to the outline by a cut to the nearest point
			if used.get(h, -1) == i:
				var bi := 0
				var bj := 0
				var near := INF
				for u in q.size():
					for w in flat[h].size():
						var g := q[u].distance_squared_to(flat[h][w])
						if g < near:
							near = g
							bi = u
							bj = w
				var ring2 := ring.slice(0, bi + 1)
				var q2 := q.slice(0, bi + 1)
				for w in flat[h].size() + 1:
					ring2.append(loops[h][(bj + w) % flat[h].size()])
					q2.append(flat[h][(bj + w) % flat[h].size()])
				ring2.append_array(ring.slice(bi))
				q2.append_array(q.slice(bi))
				ring = ring2
				q = q2
		_lid(ring, q, way, out, back)
	for h in loops.size():                                  # a corner was only just touched: so thin that it looks like a hole, but there is nothing around it
		if area[h] * way <= 0.0 and not used.has(h):
			_splinter(loops[h], out, (way > 0.0) != back)


## a lid far too thin to be seen, but without it the skin would be open there
func _splinter(ring: PackedVector3Array, out: Vector3, swap: bool) -> void:
	var from := p.size()
	for q in ring:
		p.append(q)
		n.append(out)
		uv.append(Vector2(INSIDE, face_of(faces)))
	for i in range(1, ring.size() - 1):
		t.append_array([from, from + (i + 1 if swap else i), from + (i if swap else i + 1)])


func _lid(ring: PackedVector3Array, q: PackedVector2Array, way: float, out: Vector3, back: bool) -> void:
	var from := p.size()
	var c := Vector2.ZERO
	var c3 := Vector3.ZERO
	for i in ring.size():
		c += q[i]
		c3 += ring[i]
		p.append(ring[i])
		n.append(out)
		uv.append(Vector2(INSIDE, face_of(faces)))
	c /= ring.size()
	c3 /= ring.size()
	var star := true
	for i in q.size():
		if (q[i] - c).cross(q[(i + 1) % q.size()] - c) * way < 0.0:
			star = false
			break
	var tri := PackedInt32Array()
	if not star:
		tri = Geometry2D.triangulate_polygon(q)
		if tri.size() != (q.size() - 2) * 3:                # it leaves out corners that are nearly straight; then the skin would have a hole
			tri = _ears(q, way)
	if tri.is_empty():                                      # a fan around the middle
		p.append(c3)
		n.append(out)
		uv.append(Vector2(INSIDE, face_of(faces)))
		for i in q.size():
			tri.append(q.size())
			tri.append(i)
			tri.append((i + 1) % q.size())
		q.append(c)
	var along_ := true                                      # do its triangles run the way the outline runs? Asked at an edge of it, for the area of the thinnest ones is only noise
	for i in range(0, tri.size(), 3):
		var step := 0
		for k in 3:
			var go := posmod(tri[i + (k + 1) % 3] - tri[i + k], ring.size()) if maxi(tri[i + k], tri[i + (k + 1) % 3]) < ring.size() else 0
			step += 1 if go == 1 else (-1 if go == ring.size() - 1 else 0)
		if step != 0:
			along_ = step > 0
			break
	var swap := ((way > 0.0) != back) == along_             # all triangles of a lid run the same way round, even the thinnest
	for i in range(0, tri.size(), 3):
		var a := tri[i]
		var b := tri[i + 1]
		var d := tri[i + 2]
		if swap:
			var w := b
			b = d
			d = w
		t.append(from + a)
		t.append(from + b)
		t.append(from + d)


## cuts a flat outline into triangles corner by corner. Slower than the engine's own, but never leaves a corner out
static func _ears(q: PackedVector2Array, way: float) -> PackedInt32Array:
	var left := range(q.size())
	var out := PackedInt32Array()
	while left.size() > 2:
		var n_left := left.size()
		var pick := -1
		var flattest := INF
		var second := 0
		for i in n_left:
			var a := q[left[(i + n_left - 1) % n_left]]
			var b := q[left[i]]
			var c := q[left[(i + 1) % n_left]]
			var size := (b - a).cross(c - a) * way
			if absf(size) < flattest:
				flattest = absf(size)
				second = i
			if size <= 0.0:
				continue
			var free := true
			for k in left:
				var z := q[k]
				if z != a and z != b and z != c and (b - a).cross(z - a) * way >= 0.0 and (c - b).cross(z - b) * way >= 0.0 and (a - c).cross(z - c) * way >= 0.0:
					free = false
					break
			if free:
				pick = i
				break
		if pick < 0:
			pick = second
		out.append(left[(pick + n_left - 1) % n_left])
		out.append(left[pick])
		out.append(left[(pick + 1) % n_left])
		left.remove_at(pick)
	return out


## a few outer points, enough for the physics: the farthest ones in evenly spread directions, as if its box were a cube
func hull(at: Vector3) -> PackedVector3Array:
	if _outer.is_empty():
		_outer = _find_outer(26)
	var out := _outer.duplicate()
	for i in out.size():
		out[i] -= at
	return out


func _find_outer(count: int) -> PackedVector3Array:
	var best := PackedInt32Array()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for q in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var even := Vector3.ONE / (hi - lo).max(Vector3.ONE * 1e-5)
	for k in count + 6:
		var y := 1.0 - 2.0 * (k + 0.5) / count
		var a := k * 2.39996
		var dir: Vector3 = Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) if k < count else [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][k - count]
		dir *= even
		var far := -INF
		var i := 0
		for j in p.size():
			var s := p[j].dot(dir)
			if s > far:
				far = s
				i = j
		if not best.has(i):
			best.append(i)
	var out := PackedVector3Array()
	for i in best:
		out.append(p[i])
	return out


## The same body with corners no further than `edge` from each other, as arrays ready to be drawn around `at`: something limp can only lie down over
## what is under it where it has corners. An edge is halved for the triangles on both sides of it alike, so there is never a gap.
## Touches nothing but this lump: it runs on another core
func fine(at: Vector3, edge: float) -> Array:
	var q := p.duplicate()
	var m := n.duplicate()
	var u := uv.duplicate()
	var f := t
	var far := edge * edge * 1.69
	for turn in 4:
		var out := PackedInt32Array()
		var mids := {}
		var more := false
		for i in range(0, f.size(), 3):
			var c := [f[i], f[i + 1], f[i + 2]]
			var h := [-1, -1, -1]
			var cuts_ := 0
			for k in 3:
				var a: int = c[k]
				var b: int = c[(k + 1) % 3]
				if q[a].distance_squared_to(q[b]) > far:
					var key := Vector2i(mini(a, b), maxi(a, b))
					if not mids.has(key):
						mids[key] = q.size()
						q.append((q[a] + q[b]) * 0.5)
						m.append((m[a] + m[b]).normalized() if (m[a] + m[b]).length_squared() > 0.01 else m[a])
						u.append((u[a] + u[b]) * 0.5)
					h[k] = mids[key]
					cuts_ += 1
			if cuts_ == 0:
				out.append_array(c)
				continue
			more = true
			if cuts_ == 3:
				out.append_array([c[0], h[0], h[2], h[0], c[1], h[1], h[2], h[1], c[2], h[0], h[1], h[2]])
			elif cuts_ == 1:
				var k := 0 if h[0] >= 0 else 1 if h[1] >= 0 else 2
				out.append_array([c[k], h[k], c[(k + 2) % 3], h[k], c[(k + 1) % 3], c[(k + 2) % 3]])
			else:
				var k := 0 if h[0] < 0 else 1 if h[1] < 0 else 2       # the side that stays whole
				var a: int = c[k]
				var b: int = c[(k + 1) % 3]
				var d: int = c[(k + 2) % 3]
				var bd: int = h[(k + 1) % 3]
				var da: int = h[(k + 2) % 3]
				out.append_array([d, da, bd])
				if q[a].distance_squared_to(q[bd]) < q[b].distance_squared_to(q[da]):
					out.append_array([a, b, bd, a, bd, da])
				else:
					out.append_array([a, b, da, b, bd, da])
		f = out
		if not more:
			break
	for i in q.size():
		q[i] -= at
	for i in range(0, f.size(), 3):                         # the engine turns them the other way round
		var k := f[i + 1]
		f[i + 1] = f[i + 2]
		f[i + 2] = k
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = q
	a[Mesh.ARRAY_NORMAL] = m
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = f
	return a
