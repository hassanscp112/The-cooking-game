class_name HouseMason
extends RefCounted
## The stone foot. Every stone is a shape of its own, made for its gap like a mason picks it: the biggest low down and at the corner, small ones in the gaps,
## all of them in lime that lies nearly level with them. Behind them the lime goes all the way through, so there can't be a hole.

const LUMP := 1.2                                            # a wall is made in lumps of this length, so that pulling it remakes only the last
const ROWS := 9
static var _ring := PackedVector2Array()


## the line between two rows, top row 0
static func line(p: HousePlan, r: int, s: float) -> float:
	var y := 0.0
	for i in r:
		y -= row_high(p, i)
	return y if r == 0 else y + 0.045 * p.bumps.get_noise_2d(s * 0.9 + p.seed, r * 7.3) * smoothstep(0.35, 0.9, s)


static func row_high(p: HousePlan, r: int) -> float:
	return minf(0.135 + 0.03 * r, 0.27) * lerpf(0.86, 1.18, p.luck(20, r))


static func quoin(p: HousePlan, w: int, r: int) -> float:
	return lerpf(0.44, 0.58, p.luck(21, r)) if (r + w) % 2 == 0 else lerpf(0.25, 0.33, p.luck(22, r))


## where the joints of a row lie: [from, to, kind], kind 0 a stone, 1 a gap filled with small ones. `inner`: the face towards the room
static func row(p: HousePlan, w: int, r: int, inner: bool, to: float) -> Array:
	var out := []
	var s := HousePlan.THICK if inner else quoin(p, w, r)
	var id := w * 2 + int(inner)
	var above := PackedFloat32Array()
	if r > 0:
		for c: Array in row(p, w, r - 1, inner, to) if r % 2 == 1 else []:
			above.append(c[1])
	var high := row_high(p, r)
	var i := 0
	while s < to - 0.001:
		var wide := 0.0
		var best := -1.0
		for k in 3:                                            # of three stones the one whose joint lies furthest from those above
			var x := p.luck(23, id, r * 100 + i, k)
			var t := lerpf(0.17, 0.46, x * x * 0.55 + x * 0.45) * (0.8 + high * 1.2)
			var d := 1.0
			for a in above:
				d = minf(d, absf(a - s - t))
			d = minf(d, 0.09)
			if d > best:
				best = d
				wide = t
		if p.luck(24, id, r, i) < 0.24 and s + 0.1 < to and i > 0:
			var g := lerpf(0.07, 0.11, p.luck(25, id, r, i))
			out.append([s, s + g, 1, i])
			s += g
			i += 1
		out.append([s, s + wide, 0, i])
		s += wide
		i += 1
	return out


## how many lumps a wall is made of: the last one is at least half a lump long
static func lumps(l: float) -> int:
	return maxi(int(ceil(l / LUMP - 0.5)), 1)


## one lump of a wall: the stones that begin between from and to
static func lump(p: HousePlan, w: int, k: int, stones: HousePen, lime: HousePen, came: Callable) -> void:
	var l := p.long[w]
	var from := k * LUMP
	var to := minf(from + LUMP, l)
	var last := k == lumps(l) - 1
	if last:
		to = l
	var place := HousePlan.wall(w)
	stones.flip = place.basis.determinant() < 0.0
	lime.flip = stones.flip
	var low := 0.0
	for i in 7:
		var s := lerpf(from, to, i / 6.0)
		for d in [0.0, HousePlan.THICK]:
			var q := place * Vector3(s, 0, -d)
			low = minf(low, p.ground.call(q.x, q.z))
	var total := 0.0
	for r in ROWS:
		total += row_high(p, r)
	for r in ROWS:
		if line(p, r, from) < low - 0.04:
			break
		for inner: bool in [false, true]:
			var out := -HousePlan.THICK if inner else 0.0
			for c: Array in row(p, w, r, inner, l):
				var a: float = c[0]
				var b: float = c[1]
				if a >= l - 0.20:
					break
				var ends := b > l - 0.20                       # the last one, which turns the wall's end
				if ends:
					b = l
				if a < from or a >= to:
					continue
				var id := 10000 * (w * 2 + int(inner)) + 100 * r + int(c[3])
				var turn := HousePlan.T.foot + 90.0 * clampf(1.0 - (-line(p, r, a) + 0.1 * p.luck(30, id)) / 0.75, 0.0, 1.0)
				stones.now = Vector2(came.call("s%d" % id), turn)
				if ends and b - a > 0.56:                        # too much for one: a stone, and then the one at the end
					var m := a + (b - a) * 0.48
					_face(p, stones, place, inner, out, [Vector2(a, 0), Vector2(m, 0)], r, id)
					_end(p, stones, place, inner, m, b, r, id + 50)
				elif ends:
					_end(p, stones, place, inner, a, b, r, id + 50)
				elif c[2] == 1:
					var y0 := line(p, r + 1, a)
					var y1 := line(p, r, a)
					var many := 2 + int(p.luck(31, id) * 1.7)
					for j in many:
						_stone(p, stones, place, inner, out, [Vector2(a, lerpf(y0, y1, float(j) / many)), Vector2(b, lerpf(y0, y1, float(j) / many)), Vector2(b, lerpf(y0, y1, (j + 1.0) / many)), Vector2(a, lerpf(y0, y1, (j + 1.0) / many))], id * 10 + j, 0.003)
				else:
					_face(p, stones, place, inner, out, [Vector2(a, 0), Vector2(b, 0)], r, id)
		if k == 0 and w == 0:
			_corner(p, stones, r, came)
	_lime(p, lime, place, w, from, to, low, k == 0, last, came.call("l%d_%d" % [w, k]))


static func _face(p: HousePlan, pen: HousePen, place: Transform3D, inner: bool, out: float, at: Array, r: int, id: int) -> void:
	var a: float = at[0].x
	var b: float = at[1].x
	var low := [line(p, r + 1, a), line(p, r + 1, b)]
	var top := [line(p, r, a), line(p, r, b)]
	if top[0] - low[0] > 0.19 and b - a > 0.24 and p.luck(32, id) < 0.22:      # two flat ones on each other
		var m := lerpf(0.38, 0.6, p.luck(33, id))
		var mid := [lerpf(low[0], top[0], m) + 0.02 * (p.luck(34, id) - 0.5), lerpf(low[1], top[1], m)]
		_stone(p, pen, place, inner, out, [Vector2(a, low[0]), Vector2(b, low[1]), Vector2(b, mid[1]), Vector2(a, mid[0])], id * 10 + 7, 0.006)
		_stone(p, pen, place, inner, out, [Vector2(a, mid[0]), Vector2(b, mid[1]), Vector2(b, top[1]), Vector2(a, top[0])], id * 10 + 8, 0.006)
	else:
		_stone(p, pen, place, inner, out, [Vector2(a, low[0]), Vector2(b, low[1]), Vector2(b, top[1]), Vector2(a, top[0])], id * 10, 0.006)


static func colour(p: HousePlan, id: int) -> Color:
	var b := p.luck(41, id)
	return Color(1, 1.0 if p.luck(40, id) < 0.3 else 0.0, b * 0.65 + 0.35 * p.luck(42, id), p.luck(43, id))


## a stone that shows one face: round it a rim that goes back into the lime, its front bulging, tilted a little and chipped flat in places
static func _stone(p: HousePlan, pen: HousePen, place: Transform3D, inner: bool, out: float, q: Array, id: int, joint: float) -> void:
	const AROUND := 16
	const RINGS := [[1.0, -0.11], [1.0, -0.012], [0.982, 0.42], [0.925, 0.80], [0.62, 0.95], [0.28, 1.0]]
	if _ring.is_empty():
		for i in AROUND:                                       # a square with round corners, its dots crowded at the corners
			var t := TAU * (i + 0.5) / AROUND
			var c := Vector2(cos(t), sin(t))
			var e := 11.0
			_ring.append(c / pow(pow(absf(c.x), e) + pow(absf(c.y), e), 1.0 / e))
	var c := colour(p, id)
	var mid: Vector2 = (q[0] + q[1] + q[2] + q[3]) * 0.25
	var size := Vector2(q[1].x - q[0].x, q[3].y - q[0].y)
	var small := minf(size.x, size.y)
	var corner := []
	for i in 4:
		var j := Vector2(p.luck(44, id, i), p.luck(45, id, i)) * minf(small * 0.13, 0.019)
		corner.append(q[i] + Vector2([1, -1, -1, 1][i], [1, 1, -1, -1][i]) * (j + Vector2(joint, joint)))
	var bulge := minf(lerpf(0.010, 0.030, p.luck(46, id)), small * 0.25)
	var tilt := Vector2(p.luck(47, id) - 0.5, p.luck(48, id) - 0.5) * 0.16
	var chips := []
	for i in 3:
		var t := p.luck(49, id, i) * TAU
		chips.append([Vector2(cos(t), sin(t)), lerpf(0.25, 0.62, p.luck(50, id, i)), lerpf(0.35, 0.9, p.luck(51, id, i))])
	var spin := p.luck(52, id) * TAU
	var ux := Vector2(cos(spin), sin(spin)) * 0.62
	var uy := Vector2(-sin(spin), cos(spin)) * 0.62
	var off := Vector2(p.luck(53, id), p.luck(54, id))
	var first := pen.at.size()
	var face := pen.faces.size()
	var was := pen.flip
	if inner:
		pen.flip = not was
	var turned := -1.0 if inner else 1.0
	for g in RINGS.size():
		for i in AROUND:
			var d: Vector2 = _ring[i] * (1.0 + 0.13 * p.bumps.get_noise_2d(id * 3.7 + i * 0.7, id * 1.3)) * RINGS[g][0]
			d = d.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))
			var h: Vector2 = (d + Vector2.ONE) * 0.5
			var s: Vector2 = (corner[0] as Vector2).lerp(corner[1], h.x).lerp((corner[3] as Vector2).lerp(corner[2], h.x), h.y)
			var z: float = RINGS[g][1]
			if g > 1:
				z *= bulge
				for k: Array in chips:
					z = minf(z, bulge * (1.15 - k[2] * maxf(d.dot(k[0]) - k[1], 0.0) * 2.0))
				z += (s - mid).dot(tilt) + 0.006 * p.bumps.get_noise_3d(s.x * 16.0, s.y * 16.0, id)
				z = maxf(z, -0.012)
			c.r = 0.0
			pen.dot(place * Vector3(s.x, s.y, out + z * turned), Vector3.ZERO, off + ux * s.x + uy * s.y, c)
	c.r = 0.0
	pen.dot(place * Vector3(mid.x, mid.y, out + (bulge + 0.006 * p.bumps.get_noise_3d(mid.x * 16.0, mid.y * 16.0, id)) * turned), Vector3.ZERO, off + ux * mid.x + uy * mid.y, c)
	for g in RINGS.size() - 1:
		for i in AROUND:
			var a := first + g * AROUND + i
			var b := first + g * AROUND + (i + 1) % AROUND
			pen.quad(a, b, b + AROUND, a + AROUND)
	var top := first + (RINGS.size() - 1) * AROUND
	for i in AROUND:
		pen.three(top + i, top + (i + 1) % AROUND, first + RINGS.size() * AROUND)
	pen.smoothed(first, face)
	pen.flip = was
	var outward := place.basis * Vector3(0, 0, turned)
	for i in range(first, pen.at.size()):
		var f := p.sky(pen.at[i], outward)
		pen.tint[i].r = f * (0.55 if i < first + AROUND * 2 else 1.0)


## a stone that shows several sides: a box with worn edges. size along x, y, z; `shows`: which sides, -x +x -y +y -z +z
static func block(p: HousePlan, pen: HousePen, place: Transform3D, size: Vector3, shows: Array, id: int, c: Color, wear := 0.035, repeats := 0.62) -> void:
	var half := size * 0.5
	var r := minf(wear, minf(half.x, minf(half.y, half.z)) * 0.8)
	var cuts := []
	for i in 4:
		var n := Vector3(p.luck(60, id, i) - 0.5, p.luck(61, id, i) - 0.5, p.luck(62, id, i) - 0.5).normalized()
		cuts.append([n, n.abs().dot(half) * lerpf(0.72, 0.92, p.luck(63, id, i))])
	var off := Vector2(p.luck(64, id), p.luck(65, id))
	for f in 6:
		if not shows[f]:
			continue
		var x := f / 2
		var sign_ := 1.0 if f % 2 == 1 else -1.0
		var a := [1, 2, 0][x] as int
		var b := [2, 0, 1][x] as int
		var ga := [-1.0, r / half[a] * 0.55 - 1.0, r / half[a] * 1.1 - 1.0, -0.2, 0.2, 1.0 - r / half[a] * 1.1, 1.0 - r / half[a] * 0.55, 1.0]
		var gb := [-1.0, r / half[b] * 0.55 - 1.0, r / half[b] * 1.1 - 1.0, -0.2, 0.2, 1.0 - r / half[b] * 1.1, 1.0 - r / half[b] * 0.55, 1.0]
		var first := pen.at.size()
		for j in 8:
			for i in 8:
				var q := Vector3.ZERO
				q[x] = sign_ * half[x]
				q[a] = ga[i] * half[a]
				q[b] = gb[j] * half[b]
				var core := q.clamp(Vector3(r, r, r) - half, half - Vector3(r, r, r))
				var d := (q - core).normalized()
				var s := core + d * r
				for k: Array in cuts:
					var over: float = (k[0] as Vector3).dot(s) - k[1]
					if over > 0.0:
						s -= k[0] * over * 0.8
				s += d * 0.010 * p.bumps.get_noise_3d(s.x * 9.0 + id, s.y * 9.0, s.z * 9.0)
				var w := place * s
				var n := (place.basis * d).normalized()
				c.r = p.sky(w, n)
				pen.dot(w, n, off + Vector2(s[a], s[b]) * repeats, c)
		var was := pen.flip
		pen.flip = was != (sign_ < 0.0)
		var face := pen.faces.size()
		pen.net(first, 8, 8)
		pen.flip = was
		var keep := pen.side.slice(first)
		pen.smoothed(first, face)
		for i in keep.size():                                  # at the rim the round edge knows better, both faces must agree there
			var g := i % 8
			var h := i / 8
			if g == 0 or g == 7 or h == 0 or h == 7:
				pen.side[first + i] = keep[i]


## the corner: long stones that go by turns into one wall and into the other, and hold both together
static func _corner(p: HousePlan, pen: HousePen, r: int, came: Callable) -> void:
	var was := pen.flip
	pen.flip = false
	var x := quoin(p, 0, r)
	var z := quoin(p, 1, r)
	var low := line(p, r + 1, 0.0)
	var high := line(p, r, 0.0) - low
	var id := 90000 + r
	pen.now = Vector2(came.call("q%d" % r), HousePlan.T.foot + 90.0 * clampf(1.0 + line(p, r, 0.0) / 0.75, 0.0, 1.0))
	var j := 0.013
	var out := 0.014 + 0.018 * p.luck(66, r)
	var turn := Basis(Vector3.UP, 0.05 * (p.luck(67, r) - 0.5)) * Basis(Vector3.RIGHT, 0.04 * (p.luck(68, r) - 0.5))
	block(p, pen, Transform3D(turn, Vector3((x - out - j) * 0.5, low + high * 0.5, (z - out - j) * 0.5)), Vector3(x + out - j, high - j * 1.7, z + out - j), [true, true, true, true, true, true], id, colour(p, id))
	pen.flip = was


## the wall's end: the stone shows its face and its side
static func _end(p: HousePlan, pen: HousePen, place: Transform3D, inner: bool, a: float, b: float, r: int, id: int) -> void:
	var low := line(p, r + 1, (a + b) * 0.5)
	var high := line(p, r, (a + b) * 0.5) - low
	var split := HousePlan.THICK * lerpf(0.38, 0.62, p.luck(69, r, int(a * 0.0)))
	var from := 0.0 if not inner else split
	var to := split if not inner else HousePlan.THICK
	var j := 0.012
	var out := 0.012 + 0.016 * p.luck(66, id)
	var z0 := from + j - (out if not inner else 0.0)
	var z1 := to - j + (out if inner else 0.0)
	block(p, pen, place * Transform3D(Basis(Vector3.UP, 0.05 * (p.luck(67, id) - 0.5)), Vector3((a + b) * 0.5 + j, low + high * 0.5, -(z0 + z1) * 0.5)), Vector3(b - a - j + out, high - j * 1.7, z1 - z0), [true, true, true, true, true, true], id, colour(p, id))


## the lime: a body of its own from face to face and from under the ground to the sill
static func _lime(p: HousePlan, pen: HousePen, place: Transform3D, w: int, from: float, to: float, low: float, first_: bool, last: bool, came: float) -> void:
	var deep := low - 0.22
	if not last:
		to += 0.025                                              # lumps overlap a little, or a hair of light falls through their seam
	var wide := int(ceil((to - from) / 0.09)) + 1
	var rows := int(ceil(-deep / 0.08)) + 1
	var was := pen.flip
	for inner: bool in [false, true]:
		var a := HousePlan.THICK - 0.02 if inner and first_ else from
		var first := pen.at.size()
		var face := pen.faces.size()
		pen.flip = was != inner
		var z := -HousePlan.THICK if inner else 0.0
		var n := place.basis * Vector3(0, 0, -1.0 if inner else 1.0)
		for j in rows:
			var y := deep * (1.0 - float(j) / (rows - 1))
			pen.now = Vector2(came, HousePlan.T.foot + 90.0 * clampf(1.0 + y / 0.75, 0.0, 1.0))
			for i in wide:
				var s := lerpf(a, to, float(i) / (wide - 1))
				var b := 0.0 if (i == 0 and first_) or j == rows - 1 else 0.008 * p.bumps.get_noise_2d(s * 7.0 + w * 31.0, y * 7.0 + float(inner) * 9.0) - 0.003
				var q := place * Vector3(s, y, z + (-b if inner else b))
				pen.dot(q, n, Vector2(s + w * 0.4, y) * 0.8, Color(p.sky(q, n) * 0.92, 0, 0.5, 0.5))
		pen.net(first, wide, rows)
		var keep := n
		pen.smoothed(first, face)
		for j in rows:                                         # where the next lump goes on
			pen.side[first + j * wide] = keep
			pen.side[first + j * wide + wide - 1] = keep
	pen.flip = was
	pen.now = Vector2(came, HousePlan.T.foot + 91.0)
	var first := pen.at.size()
	var up := Vector3.UP
	for j in 6:                                                # its top, smoothed down outwards so that the rain runs off
		for i in wide:
			var s := lerpf(from, to, float(i) / (wide - 1))
			var z: float = [0.004, 0.003, -0.035, -HousePlan.THICK + 0.03, -HousePlan.THICK - 0.003, -HousePlan.THICK - 0.004][j]      # it grips over both edges
			var q := place * Vector3(s, [-0.035, 0.0, 0.012, 0.012, 0.0, -0.035][j], z)
			pen.dot(q, up, Vector2(s, z) * 0.8, Color(p.sky(q, up), 0, 0.5, 0.5))
	pen.net(first, wide, 6)
	if last:
		var n := place.basis * Vector3(1, 0, 0)
		first = pen.at.size()
		for j in rows:
			var y := deep * (1.0 - float(j) / (rows - 1))
			pen.now = Vector2(came, HousePlan.T.foot + 90.0 * clampf(1.0 + y / 0.75, 0.0, 1.0))
			for i in 6:
				var z := -HousePlan.THICK * i / 5.0
				var q := place * Vector3(to, y, z)
				pen.dot(q, n, Vector2(z, y) * 0.8, Color(p.sky(q, n), 0, 0.5, 0.5))
		pen.net(first, 6, rows)
