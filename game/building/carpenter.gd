class_name HouseCarpenter
extends RefCounted
## The oak frame and the roof's poles. Every beam is cut from joint to joint and reaches into the wood it meets, so no gap can open between them.
## Places along a wall: how far from the corner, how high, how far out (HousePlan.wall).

const IN := 0.035                                            # so deep a beam's end sits in the next one


## a hewn beam along a way, flat side `face`; `wide` across the way in the face, `deep` away from it. How: {weather, dark, grows, wear}
static func beam(p: HousePlan, pen: HousePen, way: PackedVector3Array, face: Vector3, wide: float, deep: float, id: int, how := {}) -> void:
	var weather: float = how.get("weather", 1.0)
	var dark: float = how.get("dark", p.luck(70, id))
	var grows: float = how.get("grows", 0.0)                  # how much wider towards its end
	var wear: float = how.get("wear", 0.016)
	var pts := PackedVector3Array()                            # a dot every 20 cm
	for i in way.size() - 1:
		var n := maxi(int(ceil(way[i].distance_to(way[i + 1]) / 0.2)), 1)
		for k in n:
			pts.append(way[i].lerp(way[i + 1], float(k) / n))
	pts.append(way[way.size() - 1])
	var off := Vector2(p.luck(71, id), p.luck(72, id))
	var first := pen.at.size()
	var gone := 0.0
	var many := pts.size()
	var c := Color(1, weather, dark, 1)
	for i in many:
		var along := (pts[mini(i + 1, many - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i > 0:
			gone += pts[i].distance_to(pts[i - 1])
		var out := (face - along * face.dot(along)).normalized()
		var right := along.cross(out)                            # seen from the face, along upwards: to the right
		var t := float(i) / (many - 1)
		var a := wide * 0.5 * (1.0 + grows * smoothstep(0.45, 1.0, t))
		var b := deep * 0.5
		var wob := Vector2(p.bumps.get_noise_2d(gone * 1.3, id * 2.17), p.bumps.get_noise_2d(gone * 1.3, id * 2.17 + 50.0)) * 0.007
		var mid := pts[i] + right * wob.x + out * wob.y
		var w := PackedFloat32Array()
		for k in 4:                                              # the four edges are never equally sharp: here and there the tree's round side is left
			w.append(wear * (0.55 + 0.9 * absf(p.bumps.get_noise_2d(gone * 0.9 + k * 20.0, id * 1.31)) + 1.5 * maxf(p.bumps.get_noise_2d(gone * 0.45 + k * 31.0, id * 0.77) - 0.35, 0.0)))
		var around := 0.0
		# face, right side, back, left side; each with the two edges of its own
		var ring := [[Vector2(-a + w[0], b), out], [Vector2(a - w[1], b), out], [Vector2(a, b - w[1]), right], [Vector2(a, -b + w[2]), right],
				[Vector2(a - w[2], -b), -out], [Vector2(-a + w[3], -b), -out], [Vector2(-a, -b + w[3]), -right], [Vector2(-a, b - w[0]), -right], [Vector2(-a + w[0], b), out]]
		for k in 9:
			var q: Vector2 = ring[k][0]
			if k > 0:
				around += q.distance_to(ring[k - 1][0])
			var at := mid + right * q.x + out * q.y
			var n: Vector3 = ring[k][1]
			c.r = p.sky(at, n)
			pen.dot(at, n, off + Vector2(around * 1.05, gone * 0.62), c)
	for i in many - 1:
		for k in 8:
			var a := first + i * 9 + k
			pen.quad(a, a + 1, a + 10, a + 9)
	for last: bool in [false, true]:                           # cut across
		var from := first + ((many - 1) * 9 if last else 0)
		var n := (pts[many - 1] - pts[many - 2]).normalized() if last else (pts[0] - pts[1]).normalized()
		var mid := Vector3.ZERO
		for k in 8:
			mid += pen.at[from + k] / 8.0
		var along := (face - n * face.dot(n)).normalized()
		var right := n.cross(along)
		var f := p.sky(mid, n)
		var one := pen.at.size()
		for k in 8:
			var d := pen.at[from + k] - mid
			pen.dot(pen.at[from + k], n, Vector2(0.5, 0.5) + Vector2(d.dot(right), d.dot(along)) * 2.4, Color(f, weather, dark, 0))
		for k in range(1, 7):
			if last:
				pen.three(one, one + k, one + k + 1)
			else:
				pen.three(one, one + k + 1, one + k)


## a round pole or stick
static func pole(p: HousePlan, pen: HousePen, way: PackedVector3Array, r0: float, r1: float, id: int, around := 7, weather := 0.3, crooked := 0.5, cut := true) -> void:
	var first := pen.at.size()
	var many := way.size()
	var gone := 0.0
	var c := Color(1, weather, p.luck(70, id), 1)
	var off := Vector2(p.luck(71, id), p.luck(72, id))
	for i in many:
		var along := (way[mini(i + 1, many - 1)] - way[maxi(i - 1, 0)]).normalized()
		if i > 0:
			gone += way[i].distance_to(way[i - 1])
		var x := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := x.cross(along)
		var t := float(i) / (many - 1)
		var r := lerpf(r0, r1, t) * (1.0 + 0.16 * p.bumps.get_noise_2d(gone * 4.0, id))
		var mid := way[i] + (x * p.bumps.get_noise_2d(gone * 0.8, id * 3.3) + y * p.bumps.get_noise_2d(gone * 0.8, id * 3.3 + 70.0)) * r * crooked
		for k in around + 1:
			var a := TAU * k / around
			var n := x * cos(a) + y * sin(a)
			var at := mid + n * r
			c.r = p.sky(at, n)
			pen.dot(at, n, off + Vector2(float(k) / around * 0.5, gone * 1.05), c)
	for i in many - 1:
		for k in around:
			var a := first + i * (around + 1) + k
			pen.quad(a + 1, a, a + around + 1, a + around + 2)
	if not cut:
		return
	for last: bool in [false, true]:
		var from := first + ((many - 1) * (around + 1) if last else 0)
		var n := (way[many - 1] - way[many - 2]).normalized() if last else (way[0] - way[1]).normalized()
		var one := pen.at.size()
		for k in around:
			var a := TAU * k / around
			pen.dot(pen.at[from + k], n, Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.3, Color(p.sky(pen.at[from + k], n), weather, c.b, 0))
		for k in range(1, around - 1):
			if last:
				pen.three(one, one + k + 1, one + k)
			else:
				pen.three(one, one + k, one + k + 1)


static func way(place: Transform3D, a: Vector3, b: Vector3) -> PackedVector3Array:
	return PackedVector3Array([place * a, place * b])


## a wooden nail's head
static func peg(p: HousePlan, pen: HousePen, place: Transform3D, s: float, y: float, out: float, id: int) -> void:
	var a := p.luck(75, id) - 0.5
	pole(p, pen, way(place, Vector3(s, y, out - 0.02), Vector3(s + a * 0.004, y, out + 0.006 + 0.012 * p.luck(76, id))), 0.0125, 0.011, id, 6, 0.9, 0.0)


## what stands and lies in one wall. All of it, since it is soon made
static func wall(p: HousePlan, pen: HousePen, w: int, came: Callable) -> void:
	var place := HousePlan.wall(w)
	var l := p.long[w]
	var face := place.basis * Vector3(0, 0, 1)
	var o := -HousePlan.SET                                     # the wood's face
	var top := p.tall
	var id := 2000 * (w + 1)
	# the sill. That of wall 0 goes through at the corner and shows its end, the other one is let into it
	pen.now = Vector2(came.call("sill%d" % w), HousePlan.T.sill + w)
	var sill := 0.215
	beam(p, pen, way(place, Vector3(HousePlan.SET - 0.025 if w == 0 else HousePlan.SET + 0.12, HousePlan.SILL * 0.5 - 0.006, o - sill * 0.5), Vector3(l - 0.03, HousePlan.SILL * 0.5 - 0.006, o - sill * 0.5)), face, HousePlan.SILL, sill, id + 1, {dark = 0.35 + 0.3 * p.luck(77, w), wear = 0.02})
	# posts
	var posts := p.posts(w)
	var n := posts.size()
	for i in n:
		if i == 0 and w == 1:
			continue                                               # the corner post belongs to both
		var wide := p.post_wide(w, i, n - 1)
		var deep := HousePlan.POST if i == 0 else 0.20 if i == n - 1 else 0.165
		pen.now = Vector2(came.call("post%d_%d_%d" % [w, i, int(i == n - 1)]), HousePlan.T.post + (0 if i == 0 else 2 + i * 2 + w))
		var sticks := 0.008 if i == 0 or i == n - 1 else 0.0
		beam(p, pen, way(place, Vector3(posts[i], HousePlan.SILL - IN, o - deep * 0.5 + sticks), Vector3(posts[i], top - HousePlan.PLATE + IN, o - deep * 0.5 + sticks)), face, wide, deep, id + 10 + (i if i < n - 1 else 90),
				{grows = 0.0 if i > 0 else 0.0, wear = 0.02 if i == 0 else 0.014})
		for k in 2:                                              # nails above and below, never side by side
			var j := id + 200 + i * 4 + k
			peg(p, pen, place, posts[i] + (0.035 if k == 0 else -0.03), HousePlan.SILL * (0.36 if k == 0 else 0.62), o, j)
			var now := pen.now
			pen.now.y = HousePlan.T.plate + 4.0                        # these hold the plate, so they come after it
			peg(p, pen, place, posts[i] + (-0.035 if k == 0 else 0.03), top - HousePlan.PLATE * (0.36 if k == 0 else 0.66), o, j + 50)
			pen.now = now
	# the plate on top of them
	pen.now = Vector2(came.call("plate%d" % w), HousePlan.T.plate + w * 2)
	var plate := 0.20
	beam(p, pen, way(place, Vector3(HousePlan.SET + 0.12 if w == 0 else HousePlan.SET - 0.03, top - HousePlan.PLATE * 0.5, o - plate * 0.5 + 0.006), Vector3(l + (0.06 if w == 0 else 0.05), top - HousePlan.PLATE * 0.5, o - plate * 0.5 + 0.006)), face, HousePlan.PLATE, plate, id + 2, {dark = 0.35 + 0.3 * p.luck(78, w), wear = 0.018})
	# between the posts: at the corner a curved brace, further on a rail
	for i in n - 1:
		var a := posts[i] + p.post_wide(w, i, n - 1) * 0.5
		var b := posts[i + 1] - p.post_wide(w, i + 1, n - 1) * 0.5
		pen.now = Vector2(came.call("brace%d_%d" % [w, i]), HousePlan.T.brace + i + w)
		if i == 0:
			beam(p, pen, brace(p, w, place, o), face, 0.145, 0.13, id + 300, {wear = 0.016})
			peg(p, pen, place, a - 0.05, brace_foot(p) + 0.05, o, id + 310)
			peg(p, pen, place, a - 0.075, brace_foot(p) - 0.03, o, id + 311)
		for y in p.rails(w, i):
			beam(p, pen, way(place, Vector3(a - IN, y, o - 0.095), Vector3(b + IN, y + 0.014 * (p.luck(79, id, i) - 0.5), o - 0.095)), face, lerpf(0.115, 0.14, p.luck(80, id, i)), 0.17, id + 320 + i * 3 + int(y > p.tall * 0.5))
			peg(p, pen, place, a - 0.04, y + 0.012, o, id + 340 + i)
			peg(p, pen, place, b + 0.045, y - 0.01, o, id + 360 + i)


static func brace_foot(p: HousePlan) -> float:
	return HousePlan.SILL + (p.tall - HousePlan.PLATE - HousePlan.SILL) * 0.36


## the curved brace at the corner, grown that way: out of the post and up into the plate
static func brace(p: HousePlan, w: int, place: Transform3D, o: float) -> PackedVector3Array:
	var posts := p.posts(w)
	var a := posts[0] + HousePlan.POST * 0.5 - IN
	var free_ := posts[1] - p.post_wide(w, 1, posts.size() - 1) * 0.5 - a
	var y0 := brace_foot(p)
	var y1 := p.tall - HousePlan.PLATE + IN
	var b := a + minf(free_ * 0.72, (y1 - y0) * 0.62)
	var out := PackedVector3Array()
	for i in 9:
		var t := i / 8.0
		var q := Vector2(a, y0).lerp(Vector2(b, y1), t) + Vector2(0.75, -0.66) * 0.075 * sin(t * PI)      # bends outwards like a bow
		out.append(place * Vector3(q.x, q.y, o - 0.07))
	return out


## the roof's wood: inner posts, ridge, the rafter on the corner, the others, and the laths across. All of it is made for plate height 0 and carried up by the roof
static func roof(p: HousePlan, pen: HousePen, laths: HousePen, w: int, came: Callable) -> void:
	var place := HousePlan.wall(w)
	var l := p.long[w]
	var id := 5000 * (w + 1)
	var d := HousePlan.DEEP
	var thick := 0.115
	var half := thick * 0.5 / HousePlan.LEAN                     # from the rafter's upper side down to its middle, straight down
	var ridge_y := p.rafter_top(d - 0.09) - thick / HousePlan.LEAN - 0.085 + 0.03
	# the ridge beam
	pen.now = Vector2(came.call("ridge%d" % w), HousePlan.T.ridge + 2 + w)
	beam(p, pen, way(place, Vector3(d - 0.09 - (0.16 if w == 0 else -0.06), ridge_y, -(d - 0.09)), Vector3(l + 0.12, ridge_y, -(d - 0.09))), Vector3.UP, 0.16, 0.19, id + 1, {weather = 0.15, dark = 0.3})
	# a pair of rafters is a pair of poles, trees of an arm's thickness, a bit bent
	var xs := PackedFloat32Array()
	var s := 0.62
	var i := 0
	while s < l - 0.34:
		xs.append(s)
		s += lerpf(0.50, 0.58, p.luck(81, w, i))
		i += 1
	xs.append(l - 0.055)
	for k in xs.size():
		var x := xs[k]
		var end := minf(x - 0.02, d)                               # near the corner they end at the rafter on the corner
		pen.now = Vector2(came.call("rafter%d_%d_%d" % [w, k, int(k == xs.size() - 1)]), HousePlan.T.rafter + 2 + k * 1.6)
		var m0 := -HousePlan.OVER + 0.23
		var pts := PackedVector3Array()
		var many := maxi(int((end - m0) / 0.5), 1) + 1
		for j in many + 1:
			var m := lerpf(m0, end, float(j) / many)
			pts.append(place * Vector3(x, p.rafter_top(m) - half, -m))
		pole(p, pen, pts, 0.058, 0.050, id + 10 + (k if k < xs.size() - 1 else 90), 10, 0.35, 0.28)
	# laths: one every hand and a half, laid over the rafters, tied. They end a little past the corner's rafter
	var q := 0
	var m := -HousePlan.OVER + 0.27
	while m < d - 0.02:
		laths.now = Vector2(came.call("lath%d_%d" % [w, q]), HousePlan.T.batten + q)
		var y := p.rafter_top(m) + 0.012
		var from := m + 0.0
		var to := l + HousePlan.VERGE - 0.15
		var pts := PackedVector3Array()
		var many := maxi(int((to - from) / 0.45), 2)
		for j in many + 1:
			pts.append(place * Vector3(lerpf(from, to, float(j) / many), y, -m))
		pole(p, laths, pts, 0.017, 0.014, id + 200 + q, 5, 0.3, 0.9)
		m += 0.20
		q += 1


## what belongs to both walls: the rafter on the corner
static func hip(p: HousePlan, pen: HousePen, came: Callable) -> void:
	pen.flip = false
	pen.now = Vector2(came.call("hip"), HousePlan.T.hip)
	var d := HousePlan.DEEP
	var m0 := -HousePlan.OVER + 0.27
	var low := 0.20
	beam(p, pen, PackedVector3Array([Vector3(m0, p.rafter_top(m0) - low * 0.5, m0), Vector3(d - 0.03, p.rafter_top(d - 0.03) - low * 0.5, d - 0.03)]), Vector3(-1, 1.6, -1).normalized(), 0.13, 0.165, 900, {weather = 0.3, dark = 0.35})


## the posts inside that carry the ridge, from the floor up. One under its corner, one at each end, more where the beam would get too long
static func inner(p: HousePlan, pen: HousePen, stones: HousePen, w: int, came: Callable) -> void:
	var place := HousePlan.wall(w)
	var l := p.long[w]
	var d := HousePlan.DEEP - 0.09
	var top := p.rafter_top(d) - 0.115 / HousePlan.LEAN - 0.085 + 0.03 - 0.095 + IN
	var at := PackedFloat32Array([d]) if w == 0 else PackedFloat32Array()
	var span := l - 0.16 - d
	var many := maxi(int(ceil(span / HousePlan.BEAM)), 1)
	for i in many:
		at.append(d + span * (i + 1.0) / many)
	for i in at.size():
		var foot := place * Vector3(at[i], 0, -d)
		var g: float = p.ground.call(foot.x, foot.z)
		pen.now = Vector2(came.call("inner%d_%d_%d" % [w, i, many]), HousePlan.T.ridge + i)
		beam(p, pen, PackedVector3Array([Vector3(foot.x, g + 0.10, foot.z), Vector3(foot.x, top, foot.z)]), place.basis * Vector3(0, 0, 1), 0.19, 0.19, 950 + w * 20 + i, {weather = 0.2, dark = 0.45, wear = 0.024})
		stones.now = Vector2(came.call("pad%d_%d_%d" % [w, i, many]), HousePlan.T.foot + 2)      # it stands on a flat stone, or it would rot
		HouseMason.block(p, stones, Transform3D(Basis(Vector3.UP, p.luck(83, w, i) * 3.0), Vector3(foot.x, g + 0.02, foot.z)), Vector3(0.44, 0.22, 0.38), [true, true, false, true, true, true], 970 + w * 20 + i, HouseMason.colour(p, 970 + w * 20 + i), 0.05)
