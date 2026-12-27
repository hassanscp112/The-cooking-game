class_name Dice
extends RefCounted
## A slice that was chopped further: many small chips that are still one thing. It is carried, swept up, cooked and counted as one,
## so a whole pile chopped fine costs hardly more than the slices did.
##
## The chips are real. Every chop goes through each chip its blade meets, exactly there, and the cut faces show what is inside
## at that place. All sums here are the same on every device: friends get the planes of the chops and make the same chips.
## Nothing in here touches the scene, so it runs on another core.

const ROWS := 64                          # so many chips can move by themselves; more than that go along with a neighbour
const LEAST := 0.055e-6                   # cubic metres: a chip this small is not cut any more, nobody would see it
const MANY := 300                         # and one slice never has many more chips than this
const TINY := 0.16e-6                     # smaller ones are a dot or two of the picture: they are drawn with four corners only
const LEAF := 0.006e-6                    # leaves are thin: their chips weigh next to nothing and are still big enough to see
const LEAF_TINY := 0.045e-6
const BULKY := 3.2                        # and a heap of them is mostly air
const SEEDS := 1.9                        # seeds lie closer
const THIN := 0.0014                      # and nothing thinner than this comes off, metres
const GAP := 0.0007                       # how far each half moves away from the blade
const STIR := 0.035                       # and how much it turns, radians: no two cuts make one straight line
const BENT := 0.90                        # skin that bends less than this (a cosine) is drawn as one flat face
const STRAIGHT := 0.00025                 # metres a corner may be off the straight line and still not be missed

## one chip. Never changed once it is made
class Chip:
	var p := PackedVector3Array()         # corners, face after face, where they were in the slice
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var f := PackedInt32Array()           # how many corners each face has
	var volume := 0.0
	var middle := Vector3.ZERO
	var far := 0.0                        # no corner is further from its middle
	var leaf := false                     # a bit of a leaf
	var tri_p := PackedVector3Array()     # the same as triangles, ready to be drawn
	var tri_n := PackedVector3Array()
	var tri_uv := PackedVector2Array()

	func face(q: PackedVector3Array, m: PackedVector3Array, u: PackedVector2Array) -> void:
		if q.size() < 3:
			return
		p.append_array(q)
		n.append_array(m)
		uv.append_array(u)
		f.append(q.size())

	func done() -> void:
		var o := p[0]
		var v := 0.0
		var c := Vector3.ZERO
		var from := 0
		for k in f:
			var a := p[from] - o
			for i in range(from + 1, from + k - 1):
				var b := p[i] - o
				var d := p[i + 1] - o
				var w := a.dot(b.cross(d))
				v += w
				c += (a + b + d) * w
			from += k
		volume = v / 6.0
		middle = o + c / (v * 4.0) if absf(v) > 1e-15 else o
		for q in p:
			far = maxf(far, q.distance_squared_to(middle))
		far = sqrt(far)
		if volume < (LEAF_TINY if leaf else TINY) and not (leaf and f.size() > 5 and far > 0.005):      # a bit of a feather is light and wide all the same
			_dot()
		else:
			_all_faces()

	func _all_faces() -> void:
		var from := 0
		for k in f:
			for i in range(from + 1, from + k - 1):
				for j: int in [from, i + 1, i]:                # the engine turns triangles the other way round
					tri_p.append(p[j])
					tri_n.append(n[j])
					tri_uv.append(uv[j])
			from += k

	## only its four most distant corners. A side that was skin keeps the colour of the skin
	func _dot() -> void:
		var q: Array[Vector3] = []
		var far_from := middle
		for k in 4:
			var best := p[0]
			var most := -INF
			for v in p:
				var s := v.distance_squared_to(far_from) if k < 2 else (v - q[0]).cross(q[1] - q[0]).length_squared() if k == 2 else absf((v - q[0]).dot((q[1] - q[0]).cross(q[2] - q[0])))
				if s > most:
					most = s
					best = v
			q.append(best)
			far_from = best
		var mid := (q[0] + q[1] + q[2] + q[3]) * 0.25
		for k in 4:                                           # four corners hold less than all of them did
			q[k] = mid + (q[k] - mid) * 1.18 + (middle - mid) * 0.5
		var skin := Vector3.ZERO
		var look := Vector2.ZERO
		var from := 0
		for k in f:
			if uv[from].x > -0.5:
				skin = n[from]
				look = uv[from]
				break
			from += k
		for k in 4:
			var a := q[(k + 1) % 4]
			var b := q[(k + 2) % 4]
			var d := q[(k + 3) % 4]
			var out := (b - a).cross(d - a).normalized()
			if out.dot(a - mid) < 0.0:
				out = -out
				var w := b
				b = d
				d = w
			var u := look if skin != Vector3.ZERO and out.dot(skin) > 0.6 else Vector2(Lump.INSIDE, 0)
			for v: Vector3 in [a, d, b]:
				tri_p.append(v)
				tri_n.append(out)
				tri_uv.append(u)


var chips: Array[Chip] = []
var seats: Array[Transform3D] = []        # where each chip lies now, from where it was in the slice
var row := PackedInt32Array()             # which chip it goes along with
var lead: Array[Transform3D] = []         # the seat of each row
var was: Array[Transform3D] = []          # and where that was before the last change, to move there softly
var heart := PackedVector3Array()         # middle of each row, where it was in the slice
var wide := PackedFloat32Array()      # and how far its chips reach from there, see arrays()
var middle := Vector3.ZERO                # of the whole
var volume := 0.0
var hollow := false                       # a chop may leave more than two chips of one, see islands()
var leaves := false                       # a bunch: every leaf in it is a chip of its own from the start
var bulky := 1.0                          # how much more room they take in a heap than they are big
var flat := {}                            # after loosen(): {up, reach, high, low}


static func from_lump(l: Lump, form: Basis, mid: Vector3, bunch := false, bulk := 1.0) -> Dice:
	var d := Dice.new()
	d.leaves = bunch
	d.bulky = bulk
	d.hollow = bunch
	var c := Chip.new()
	c.leaf = bunch
	var bend := form != Basis()
	var tilt := form.inverse().transposed()
	var lids := {}                                          # flat faces: their triangles become one outline again
	for i in range(0, l.t.size(), 3):
		var q := PackedVector3Array([l.p[l.t[i]], l.p[l.t[i + 1]], l.p[l.t[i + 2]]])
		var m := PackedVector3Array([l.n[l.t[i]], l.n[l.t[i + 1]], l.n[l.t[i + 2]]])
		for k in 3:
			q[k] -= mid
			if bend:
				q[k] = form * q[k]
				m[k] = (tilt * m[k]).normalized()
		if l.uv[l.t[i]].x < -0.5:
			lids.get_or_add(m[0].snappedf(0.0001), []).append([q, m[0]])
		else:
			c.face(q, m, PackedVector2Array([l.uv[l.t[i]], l.uv[l.t[i + 1]], l.uv[l.t[i + 2]]]))
	for key: Vector3 in lids:
		var next := {}
		for tri: Array in lids[key]:
			for k in 3:
				var a: Vector3 = tri[0][k]
				var b: Vector3 = tri[0][(k + 1) % 3]
				if a == b:
					continue
				if next.has(b) and a in next[b]:              # two triangles meet here: not an edge of the outline
					next[b].erase(a)
					if next[b].is_empty():
						next.erase(b)
				else:
					next.get_or_add(a, []).append(b)
		var loops := Lump._loops(next)
		if loops.size() == 1 and _round(loops[0], lids[key][0][1]):
			_lid(c, loops[0], lids[key][0][1])
		else:
			for tri: Array in lids[key]:
				_lid(c, tri[0], tri[1])
	c.done()
	for one: Chip in islands(c) if bunch else [c]:
		d.chips.append(one)
		d.seats.append(Transform3D())
		if d.lead.size() < ROWS:
			d.row.append(d.lead.size())
			d.lead.append(Transform3D())
			d.was.append(Transform3D())
			d.heart.append(one.middle)
		else:                                                 # it goes along with the one beside it
			var best := 0
			for r in ROWS:
				if d.heart[r].distance_squared_to(one.middle) < d.heart[best].distance_squared_to(one.middle):
					best = r
			d.row.append(best)
	d.middle = c.middle
	d.volume = c.volume
	return d


## the same once more, so that this one can go on being shown while the other is worked on
func twin() -> Dice:
	var d := Dice.new()
	d.chips = chips.duplicate()
	d.seats = seats.duplicate()
	d.row = row.duplicate()
	d.lead = lead.duplicate()
	d.was = lead.duplicate()
	d.heart = heart.duplicate()
	d.middle = middle
	d.volume = volume
	d.flat = flat
	d.hollow = hollow
	d.leaves = leaves
	d.bulky = bulky
	return d


static func _lid(c: Chip, q: PackedVector3Array, out: Vector3) -> void:
	var m := PackedVector3Array()
	m.resize(q.size())
	m.fill(out)
	var u := PackedVector2Array()
	u.resize(q.size())
	u.fill(Vector2(Lump.INSIDE, 0))
	c.face(q, m, u)


## an outline without dents
static func _round(q: PackedVector3Array, out: Vector3, dent := 1e-3) -> bool:
	var k := q.size()
	for i in k:
		var a := q[(i + 1) % k] - q[i]
		var b := q[(i + 2) % k] - q[(i + 1) % k]
		if a.cross(b).dot(out) < -dent * a.length() * b.length():
			return false
	return true


# ---------------------------------------------------------------- chopping

## one chop: the blade's side and where it is, in the slice's own space. How many chips it went through
func chop(n: Vector3, d: float) -> int:
	var made := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = chips.size() * 7919 + int(absf(d) * 1e5)
	var least := maxf(LEAF if leaves else LEAST, volume / MANY)
	for i in chips.size():
		var c := chips[i]
		if c.volume < least * 2.0:
			continue
		var s := seats[i]
		var own := n * s.basis
		var at := d - n.dot(s.origin)
		if absf(own.dot(c.middle) - at) > c.far - THIN:
			continue
		var two := cut(c, own, at)
		if two.is_empty() or two[0].volume < least * 0.5 or two[1].volume < least * 0.5:
			continue
		made += 1
		if hollow:
			_one_by_one(i, two, n, rng)
			continue
		var side := _nudge(s, two[0], n * GAP * rng.randf_range(0.7, 1.5), rng)
		s = _nudge(s, two[1], -n * GAP * rng.randf_range(0.7, 1.5), rng)
		var r := row[i]
		chips[i] = two[1]
		chips.append(two[0])
		if lead.size() < ROWS:                               # the upper half goes its own way from now on
			var old := lead[r]
			row.append(lead.size())
			lead.append(side)
			was.append(old)
			heart.append(two[0].middle)
			if s_lead(i, r):
				lead[r] = s
				heart[r] = two[1].middle
		else:
			row.append(r)
			if s_lead(i, r):
				lead[r] = s
		seats[i] = s
		seats.append(side)
	return made


## the same for what has a room inside: each half can be several chips now
func _one_by_one(i: int, two: Array[Chip], n: Vector3, rng: RandomNumberGenerator) -> void:
	var s := seats[i]
	var r := row[i]
	var first := s_lead(i, r)
	var old := lead[r]
	var mine := true
	for k: int in [1, 0]:
		for c in islands(two[k]):
			var to := _nudge(s, c, n * GAP * rng.randf_range(0.7, 1.5) * (1.0 if k == 0 else -1.0), rng)
			if mine:
				mine = false
				chips[i] = c
				seats[i] = to
				if first:
					lead[r] = to
					heart[r] = c.middle
				continue
			chips.append(c)
			seats.append(to)
			if lead.size() < ROWS:
				row.append(lead.size())
				lead.append(to)
				was.append(old)
				heart.append(c.middle)
			else:
				row.append(r)


## the parts of a chip that don't touch each other any more
static func islands(c: Chip) -> Array[Chip]:
	var at := {}                                             # place -> the first face there
	var up := PackedInt32Array()
	up.resize(c.f.size())
	var from := 0
	for k in c.f.size():
		up[k] = k
		for i in range(from, from + c.f[k]):
			var a := Lump._root(up, at.get_or_add(c.p[i], k))
			var b := Lump._root(up, k)
			if a != b:
				up[maxi(a, b)] = mini(a, b)
		from += c.f[k]
	var all := {}
	from = 0
	for k in c.f.size():
		var r := Lump._root(up, k)
		if not all.has(r):
			all[r] = Chip.new()
			all[r].leaf = c.leaf
		all[r].face(c.p.slice(from, from + c.f[k]), c.n.slice(from, from + c.f[k]), c.uv.slice(from, from + c.f[k]))
		from += c.f[k]
	if all.size() < 2:
		return [c]
	var out: Array[Chip] = []
	for r: int in all:
		all[r].done()
		if all[r].volume > (LEAF if c.leaf else LEAST) * 0.3:
			out.append(all[r])
	return out if out else [c] as Array[Chip]


static func _nudge(s: Transform3D, c: Chip, by: Vector3, rng: RandomNumberGenerator) -> Transform3D:
	var m := s * c.middle
	var b := Basis.from_euler(Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * STIR) * s.basis
	return Transform3D(b, m + by - b * c.middle)


## is this chip the one its row is named after?
func s_lead(i: int, r: int) -> bool:
	return row.find(r) == i


static func cut(c: Chip, n: Vector3, d: float) -> Array[Chip]:
	var count := c.p.size()
	var side := PackedFloat32Array()
	side.resize(count)
	var hi := 0.0
	var lo := 0.0
	for i in count:
		var s := n.dot(c.p[i]) - d
		if absf(s) < 1e-6:
			s = 1e-6
		side[i] = s
		hi = maxf(hi, s)
		lo = minf(lo, s)
	if hi < THIN or -lo < THIN:
		return []
	var a := Chip.new()
	var b := Chip.new()
	a.leaf = c.leaf
	b.leaf = c.leaf
	var next := {}
	var from := 0
	for k in c.f:
		var ups := 0
		for i in range(from, from + k):
			if side[i] > 0.0:
				ups += 1
		if ups == k or ups == 0:
			(a if ups else b).face(c.p.slice(from, from + k), c.n.slice(from, from + k), c.uv.slice(from, from + k))
			from += k
			continue
		var qa := PackedVector3Array()
		var na := PackedVector3Array()
		var ua := PackedVector2Array()
		var qb := PackedVector3Array()
		var nb := PackedVector3Array()
		var ub := PackedVector2Array()
		var down := Vector3.INF                              # where the outline goes down through the blade, and where it comes up again
		var up := Vector3.INF
		for i in range(from, from + k):
			var j := i + 1 if i + 1 < from + k else from
			var over := side[i] > 0.0
			if over:
				qa.append(c.p[i])
				na.append(c.n[i])
				ua.append(c.uv[i])
			else:
				qb.append(c.p[i])
				nb.append(c.n[i])
				ub.append(c.uv[i])
			if over != (side[j] > 0.0):
				var x := i if over else j                    # always counted from the upper side: both faces at this edge get the same point
				var y := j if over else i
				var t := side[x] / (side[x] - side[y])
				var q := c.p[x] + (c.p[y] - c.p[x]) * t
				var m := (c.n[x] + (c.n[y] - c.n[x]) * t).normalized()
				var u := c.uv[x] + (c.uv[y] - c.uv[x]) * t
				qa.append(q)
				na.append(m)
				ua.append(u)
				qb.append(q)
				nb.append(m)
				ub.append(u)
				if over:
					down = q
				else:
					up = q
		a.face(qa, na, ua)
		b.face(qb, nb, ub)
		if up != down:
			next.get_or_add(up, []).append(down)              # the lid of the upper half runs the other way than its faces
		from += k
	var loops := Lump._loops(next)
	if loops.is_empty():
		return []
	if loops.size() == 1 and _round(loops[0], -n):
		_lid(a, loops[0], -n)
		var back := loops[0].duplicate()
		back.reverse()
		_lid(b, back, n)
	else:                                                    # dents, holes or several islands
		var x := n.cross(Vector3.UP if absf(n.y) < 0.8 else Vector3.RIGHT).normalized()
		var y := n.cross(x)
		for k in 2:
			var l := Lump.new()
			l._close(loops, x, y, n if k else -n, k == 1)
			for i in range(0, l.t.size(), 3):
				_lid(b if k else a, PackedVector3Array([l.p[l.t[i]], l.p[l.t[i + 1]], l.p[l.t[i + 2]]]), n if k else -n)
	for q: Chip in [a, b]:
		_tidy(q)
		if q.f.is_empty():                                   # only the very tip of a thread: nothing comes off
			return []
		q.done()
	return [a, b]


## A small chip needs few faces: what is left of its skin becomes one, the triangles of a cut face become one,
## and corners in the middle of a straight edge go
static func _tidy(c: Chip) -> void:
	var groups := {}                                          # which way they look -> [first corner, how many] of each face
	var from := 0
	var sum := Vector3.ZERO
	var skin := 0
	for k in c.f:
		if c.uv[from].x > -0.5:
			sum += c.n[from]
			skin += 1
		from += k
	sum = sum.normalized()
	var small := skin > 1
	from = 0
	for k in c.f:
		if c.uv[from].x > -0.5 and c.n[from].dot(sum) < BENT:
			small = false
			break
		from += k
	from = 0
	var many := false
	for k in c.f:
		var key: Vector3 = c.n[from].snappedf(0.001) if c.uv[from].x < -0.5 else Vector3.ZERO if small else Vector3(from + 2, 0, 0)
		if groups.has(key):
			groups[key].append(Vector2i(from, k))
			many = true
		else:
			groups[key] = [Vector2i(from, k)]
		from += k
	if not many:
		return
	var faces: Array[PackedVector3Array] = []
	var looks: Array = []                                     # for skin: corner -> where it was
	var out: Array[Vector3] = []
	for key: Vector3 in groups:
		var all: Array = groups[key]
		var rim := PackedVector3Array()
		if all.size() > 1:
			var next := {}
			for g: Vector2i in all:
				for i in g.y:
					var a := c.p[g.x + i]
					var b := c.p[g.x + (i + 1) % g.y]
					if a == b:
						continue
					if next.has(b) and a in next[b]:
						next[b].erase(a)
						if next[b].is_empty():
							next.erase(b)
					else:
						next.get_or_add(a, []).append(b)
			var loops := Lump._loops(next)
			if loops.size() == 1 and _round(loops[0], sum if key == Vector3.ZERO else key, 0.12):
				rim = loops[0]
		var inside := c.uv[all[0].x].x < -0.5
		var look := {}
		if not inside:
			for g: Vector2i in all:
				for i in g.y:
					look[c.p[g.x + i]] = g.x + i
		if rim.is_empty():
			for g: Vector2i in all:
				faces.append(c.p.slice(g.x, g.x + g.y))
				looks.append(look)
				out.append(c.n[g.x])
		else:
			faces.append(rim)
			looks.append(look)
			out.append(key)
	var used := {}                                            # corner -> in how many faces it is
	for q in faces:
		for v in q:
			used[v] = used.get(v, 0) + 1
	var drop := {}
	for q in faces:
		for v in q.size():                                      # between two faces only, and nearly straight: nobody misses it
			var b := q[v]
			if used[b] == 2 and not drop.has(b):
				var a := q[(v + q.size() - 1) % q.size()]
				var d := q[(v + 1) % q.size()]
				if not drop.has(a) and not drop.has(d) and (b - a).cross(d - a).length() < STRAIGHT * (d - a).length():
					drop[b] = true
	var n := c.n
	var uv := c.uv
	c.p = PackedVector3Array()
	c.n = PackedVector3Array()
	c.uv = PackedVector2Array()
	c.f = PackedInt32Array()
	for i in faces.size():
		var q := PackedVector3Array()
		for v in faces[i]:
			if not drop.has(v):
				q.append(v)
		if q.size() < 3:
			continue
		if looks[i].is_empty():
			_lid(c, q, out[i])
			continue
		var m := PackedVector3Array()
		var u := PackedVector2Array()
		for v in q:
			m.append(n[looks[i][v]])
			u.append(uv[looks[i][v]])
		c.face(q, m, u)


# ---------------------------------------------------------------- lying loose

## Pushed about by a hand: every chip turns a little and slides a little, but they stay about where they were
func shake(up: Vector3, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for r in lead.size():
		var m := lead[r] * heart[r]
		var off := m - middle
		off -= up * off.dot(up)
		var slide := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.0016
		slide -= up * slide.dot(up)
		var b := Basis(up, rng.randfn(0.0, 0.20)) * lead[r].basis
		lead[r] = Transform3D(b, m + off * rng.randf_range(0.02, 0.16) + slide - b * heart[r])
	for i in seats.size():
		seats[i] = lead[row[i]] * was[row[i]].affine_inverse() * seats[i]


## The chips are no longer in the order they were cut in: they lie on each other in a low mound. `up`: which way is up, in the
## slice's own space. `wide`: how much wider than high it gets, 1 as it falls together, 2 spread out
func loosen(up: Vector3, wide: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.7 else Vector3.BACK).normalized()
	var z := x.cross(up)
	var low := INF
	var now := Vector3.ZERO
	var bulk := 0.0
	for i in chips.size():
		var m := seats[i] * chips[i].middle
		now += m * chips[i].volume
		bulk += chips[i].volume
	now /= bulk
	if flat:
		low = flat.low
	else:
		for i in chips.size():
			for q in chips[i].p:
				low = minf(low, up.dot(seats[i] * q))
	var count := lead.size()
	var reach := Dice.reach(volume, wide, bulky)
	var order := range(count)
	for i in range(count - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var k: int = order[i]
		order[i] = order[j]
		order[j] = k
	var first := PackedInt32Array()
	first.resize(count)
	first.fill(-1)
	for i in chips.size():
		if first[row[i]] < 0:
			first[row[i]] = i
	const W := 24
	var cell := reach * 2.6 / W
	var map := PackedFloat32Array()
	map.resize(W * W)
	var top := 0.0
	var old := lead.duplicate()
	for k in count:
		var r: int = order[k]
		var c := chips[first[r]]
		var way := _thinnest(c)
		var half: float = way[1]
		var side: float = way[2]
		var a := k * 2.39996 + rng.randf() * 0.9
		var far := sqrt((k + 0.5) / count) * reach * rng.randf_range(0.82, 1.06)
		var at := Vector2(cos(a), sin(a)) * maxf(0.0, far - side * 0.4)
		# how high it is there already
		var most := 0.0
		var sum := 0.0
		for i in 7:
			var e := at + (Vector2.ZERO if i == 0 else Vector2(cos(i * 1.047), sin(i * 1.047)) * side * 0.6)
			var h := map[clampi(int(e.x / cell + W * 0.5), 0, W - 1) + W * clampi(int(e.y / cell + W * 0.5), 0, W - 1)]
			most = maxf(most, h)
			sum += h
		var y := lerpf(sum / 7.0, most, 0.55)
		var cells := maxi(1, int(ceilf(side / cell)))
		var ci := int(at.x / cell + W * 0.5)
		var cj := int(at.y / cell + W * 0.5)
		for j in range(maxi(0, cj - cells), mini(W, cj + cells + 1)):
			for i in range(maxi(0, ci - cells), mini(W, ci + cells + 1)):
				if Vector2(i - ci, j - cj).length() * cell <= side * 0.9:
					map[i + W * j] = maxf(map[i + W * j], y + half * 1.8)
		top = maxf(top, y + half * 2.0)
		var lean := 0.10 + 0.5 * minf(1.0, y / maxf(side, 0.001))
		if leaves:                                              # they don't lie flat on each other
			lean += 0.22
			y += half * 0.4
		var b := Basis(up, rng.randf() * TAU) * Basis(x, rng.randfn(0.0, lean * 0.6)) * Basis(z, rng.randfn(0.0, lean * 0.6)) * Basis(_arc(way[0], up))
		var stem := _stem(c, half) if leaves else Vector3.ZERO
		if stem != Vector3.ZERO:                                # stems stay side by side, more or less: thrown about they would lie in crosses
			var along := seats[first[r]].basis * stem
			var to := along - up * along.dot(up)
			to = (to if to.length() > 0.3 else x).normalized().rotated(up, clampf(rng.randfn(0.0, 0.20), -0.4, 0.4))
			b = Basis(to.cross(up), rng.randfn(0.0, 0.07)) * Basis(_arc(along, to)) * seats[first[r]].basis
		b = b.orthonormalized()
		var place := now + x * at.x + z * at.y
		place += up * (low + y + half - place.dot(up))
		lead[r] = Transform3D(b, place - b * c.middle)
	for i in chips.size():
		var r := row[i]
		if first[r] == i:
			seats[i] = lead[r]
			continue
		var c := chips[i]                                       # those that go along lie loosely around the first one
		var m := seats[i] * c.middle
		var b := Basis(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randfn(0.0, 0.7)) * seats[i].basis
		seats[i] = lead[r] * (old[r].affine_inverse() * Transform3D(b, m - b * c.middle))
	flat = {up = up, reach = reach, high = top, low = low, at = now + up * (low - now.dot(up))}
	middle = flat.at + up * top * 0.42


## how far from its middle the heap goes
static func reach(vol: float, wide: float, bulk := 1.0) -> float:
	return pow(vol * bulk * 1.1, 1.0 / 3.0) * 1.05 * wide


static func _arc(a: Vector3, b: Vector3) -> Quaternion:
	return Quaternion(a, b) if a.dot(b) > -0.999 else Quaternion(a.cross(Vector3.RIGHT if absf(a.x) < 0.7 else Vector3.UP).normalized(), PI)


## Which way a chip of a bunch runs, if it is a long bit of stem. Otherwise zero.
## The stems of every bunch have their colours in the lower right quarter of its picture, the leaves have the upper half
static func _stem(c: Chip, half: float) -> Vector3:
	var stem := false
	for u in c.uv:
		if u.x > 0.5 and u.y > 0.5:
			stem = true
			break
	if not stem:
		return Vector3.ZERO
	var a := c.p[0]
	for k in 2:                                               # its two ends
		var b := a
		for q in c.p:
			if q.distance_squared_to(a) > b.distance_squared_to(a):
				b = q
		if k == 0:
			a = b
		else:
			var long := a.distance_to(b)
			if long > half * 4.0:
				return (b - a) / long
	return Vector3.ZERO


## [its thinnest way, half its thickness there, half its width across]
static func _thinnest(c: Chip) -> Array:
	var best := Vector3.UP
	var least := INF
	var from := 0
	var seen: Array[Vector3] = []
	for k in c.f:
		var m := c.n[from]
		if (c.uv[from].x < -0.5 or c.leaf or c.f.size() < 9) and seen.size() < (12 if c.leaf else 5) and not seen.any(func(s: Vector3) -> bool: return absf(s.dot(m)) > (0.93 if c.leaf else 0.98)):
			seen.append(m)
			var lo := INF
			var hi := -INF
			for q in c.p:
				var s := q.dot(m)
				lo = minf(lo, s)
				hi = maxf(hi, s)
			if hi - lo < least:
				least = hi - lo
				best = m
		from += k
	if least > 0.012 and least < INF:                         # crumbs off a bumpy rim are one chip far apart: none of its faces says how flat it lies
		for m: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			var lo := INF
			var hi := -INF
			for q in c.p:
				lo = minf(lo, q.dot(m))
				hi = maxf(hi, q.dot(m))
			if hi - lo < least:
				least = hi - lo
				best = m
	if least == INF:
		least = pow(c.volume, 1.0 / 3.0)
	return [best, least * 0.5, sqrt(c.volume / maxf(least, 0.0004)) * 0.56]


# ---------------------------------------------------------------- to be drawn

const FORMAT := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT

## the arrays of its mesh: every chip as it lies towards its row, where it was in the slice, and the number of its row.
## And for a pan, where every chip goes its own way: the middle of the chip, and its number
## `most`: draws no more chips than this, each a little bigger instead, for where a great many of them lie on top of each other
func arrays(most := 0) -> Array:
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var who := PackedVector2Array()
	var place := PackedVector3Array()
	var single := PackedVector4Array()
	var back: Array[Transform3D] = []
	for t in lead:
		back.append(t.affine_inverse())
	var reach_ := PackedFloat32Array()
	reach_.resize(lead.size())
	var all := chips.size()
	var some := mini(all, most) if most else all
	var grown := pow(float(all) / some, 1.0 / 3.0)
	for j in some:
		var i := j * all / some
		var c := chips[i]
		var tri := c.tri_p
		if grown > 1.0:
			tri = Transform3D(Basis.from_scale(Vector3.ONE * grown), c.middle * (1.0 - grown)) * tri
		var off := back[row[i]] * seats[i]
		var mid := off * c.middle
		reach_[row[i]] = maxf(reach_[row[i]], mid.distance_to(heart[row[i]]) + c.far)
		p.append_array(off * tri)
		n.append_array(Transform3D(off.basis, Vector3.ZERO) * c.tri_n)
		uv.append_array(c.tri_uv)
		place.append_array(c.tri_p)
		var w := PackedVector2Array()
		w.resize(c.tri_p.size())
		w.fill(Vector2(row[i], 0.0))
		who.append_array(w)
		var s := PackedVector4Array()
		s.resize(c.tri_p.size())
		s.fill(Vector4(mid.x, mid.y, mid.z, j))
		single.append_array(s)
	if some == all:                                           # the light one is made beside the game, while this is in use
		wide = reach_
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = who
	a[Mesh.ARRAY_CUSTOM0] = place.to_byte_array().to_float32_array()
	a[Mesh.ARRAY_CUSTOM1] = single.to_byte_array().to_float32_array()
	return a


## where every row is, for the shader: [middle, turn] of `t`
func places(t: Array[Transform3D]) -> Array:
	var p := PackedVector4Array()
	var q := PackedVector4Array()
	p.resize(ROWS)
	q.resize(ROWS)
	for i in t.size():
		var m := t[i] * heart[i]
		var k := t[i].basis.get_rotation_quaternion()
		p[i] = Vector4(m.x, m.y, m.z, 0.0)
		q[i] = Vector4(k.x, k.y, k.z, k.w)
	return [p, q]


## the middle of every row, and how far it reaches from there
func hearts() -> PackedVector4Array:
	var p := PackedVector4Array()
	p.resize(ROWS)
	for i in heart.size():
		p[i] = Vector4(heart[i].x, heart[i].y, heart[i].z, wide[i] if i < wide.size() else 0.0)
	return p


## 0 one slice, 0.3 sticks, 0.45 cubes, 0.6 a fine chop: what the soup and the travelers make of it
func fine() -> float:
	if chips.size() < 2:
		return 0.0
	var few := maxf(1.6e-6, volume / 4.0) if not leaves else volume / 24.0      # as big as this: hardly cut
	var many := maxf((LEAF if leaves else LEAST) * 2.0, volume / MANY * 2.5)         # and as small as they get
	return clampf(remap(log(volume / chips.size()), log(few), log(many), 0.2, 0.6), 0.15, 0.6)
