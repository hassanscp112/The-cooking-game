class_name HouseDauber
extends RefCounted
## What fills the frame: upright staves, hazel rods woven round them, clay thrown on from both sides, white lime over it.
## Every sheet of clay goes three centimetres into the wood all round it, so there is nothing to see through.

const OUT := 0.018                                           # the clay lies so far behind the wood's face
const BODY := 0.125


static func wall(p: HousePlan, clay: HousePen, sticks: HousePen, w: int, came: Callable) -> void:
	var place := HousePlan.wall(w)
	clay.flip = place.basis.determinant() < 0.0
	var posts := p.posts(w)
	var n := posts.size()
	var id := 3000 * (w + 1)
	for i in n - 1:
		var a := posts[i] + p.post_wide(w, i, n - 1) * 0.5
		var b := posts[i + 1] - p.post_wide(w, i + 1, n - 1) * 0.5
		var left := n - 2 - i                                       # so many more until the end
		var work: int = p.open[w]
		var edge := PackedFloat32Array([HousePlan.SILL])
		edge.append_array(p.rails(w, i))
		edge.append(p.tall - HousePlan.PLATE)
		for k in edge.size() - 1:
			var y0 := edge[k] + (0.062 if k > 0 else 0.0)
			var y1 := edge[k + 1] - (0.062 if k < edge.size() - 2 else 0.0)
			var half_done := left < work and k == edge.size() - 2
			var lime := 1.0 if left >= work + int(work > 0) else 0.0
			var me := id + i * 10 + k
			var t := (i + k * 0.5) / 12.0
			var when := Vector2(came.call("clay%d_%d_%d" % [w, i, k]), 0)
			var bow := HouseCarpenter.brace(p, w, Transform3D.IDENTITY, 0.0) if i == 0 else PackedVector3Array()
			for inner: bool in [false, true]:
				_sheet(p, clay, place, w, a, b, y0, y1, inner, bow, lime if not inner or lime < 1.0 else 0.9, lerpf(0.34, 0.5, p.luck(90, me)) if half_done else 1.0, me, when, t)
			if half_done:
				_woven(p, sticks, place, a, b, y0, y1, lerpf(0.34, 0.5, p.luck(90, me)), me, came, w, i, t)
	# between the plate and the straw, from rafter to rafter
	clay.now = Vector2(came.call("fill%d" % w), HousePlan.T.clay - 2.0)
	var l := p.long[w] - 0.05
	var many := maxi(int(l / 0.16), 4)
	for inner: bool in [false, true]:
		var z := -HousePlan.SET - (0.17 if inner else 0.028)
		var first := clay.at.size()
		var face := clay.faces.size()
		var was := clay.flip
		clay.flip = was != inner
		var side := place.basis * Vector3(0, 0, -1.0 if inner else 1.0)
		for j in 4:
			for i in many + 1:
				var s := lerpf(HousePlan.SET + 0.02, l, float(i) / many)
				var y := lerpf(p.tall - 0.015, p.straw_under(-z) + 0.06, j / 3.0)
				var q := place * Vector3(s, y, z + 0.012 * p.bumps.get_noise_2d(s * 5.0, y * 5.0 + w * 9.0) - (0.03 * j / 3.0 if not inner else 0.0))
				clay.dot(q, side, Vector2(s, y), Color(0.34, 0.3 + 0.2 * j, 0.5, 0))
		clay.net(first, many + 1, 4)
		clay.smoothed(first, face)
		clay.flip = was


## where along an opening the dots lie: close at the wood, where the clay bends in, wider in the middle
static func _steps(a: float, b: float, step := 0.085) -> PackedFloat32Array:
	var out := PackedFloat32Array([a - 0.03, a, a + 0.010, a + 0.028, a + 0.06])
	var n := maxi(int(ceil((b - a - 0.12) / step)), 1)
	for i in range(1, n):
		out.append(lerpf(a + 0.06, b - 0.06, float(i) / n))
	out.append_array([b - 0.06, b - 0.028, b - 0.010, b, b + 0.03])
	return out


static func _sheet(p: HousePlan, pen: HousePen, place: Transform3D, w: int, a: float, b: float, y0: float, y1: float, inner: bool, bow: PackedVector3Array, lime: float, full: float, id: int, when: Vector2, t: float) -> void:
	var xs := _steps(a, b, 0.085 if full == 1.0 else 0.03)
	var ys := _steps(y0, y1)
	var wide := xs.size()
	var first := pen.at.size()
	var face := pen.faces.size()
	var was := pen.flip
	pen.flip = was != inner
	var z0 := -HousePlan.SET - (BODY + OUT if inner else OUT)
	var out := -1.0 if inner else 1.0
	var n := place.basis * Vector3(0, 0, out)
	var luck := p.luck(91, id, int(inner))
	var rows := ys.size()
	for j in rows:
		for i in wide:
			var x := xs[i]
			var y := ys[j]
			var back := 0.0
			if full < 1.0:                                         # not full yet: up to a torn edge, where the clay thins out to the rods
				var cut := y0 + (y1 - y0) * (full + 0.13 * p.bumps.get_noise_2d(x * 2.0 + id, 3.0) + 0.045 * p.bumps.get_noise_2d(x * 7.0 + id, 8.0))
				var u := float(j) / (rows - 1)
				y = lerpf(y0 - 0.03, cut, 1.0 - (1.0 - u) * (1.0 - u) * 0.6 - (1.0 - u) * 0.4)
				back = 0.052 * pow(clampf(1.0 - (cut - y) / 0.05, 0.0, 1.0), 1.6)
			var near := minf(minf(x - a, b - x), minf(y - y0, y1 - y))
			for k in bow.size() - 1:
				near = minf(near, _far(Vector2(x, y), Vector2(bow[k].x, bow[k].y), Vector2(bow[k + 1].x, bow[k + 1].y)) - 0.0725)
			near = maxf(near, 0.0)
			var belly := 0.020 * (1.0 - exp(-near / 0.10)) - 0.008 * exp(-near / 0.008)
			belly += 0.012 * p.bumps.get_noise_2d(x * 1.9 + id * 3.0, y * 1.9) * smoothstep(0.0, 0.1, near)
			belly += 0.004 * p.bumps.get_noise_2d(x * 6.5 + id * 5.0, y * 5.0) * smoothstep(0.0, 0.05, near)
			var q := place * Vector3(x, y, z0 + (belly - back) * out)
			pen.now = Vector2(when.x, (HousePlan.T.clay + 50.0 * (t * 0.6 + 0.4 * (y - HousePlan.SILL) / p.tall)))
			pen.dot(q, n, Vector2(x + w * 1.7 + float(inner) * 0.6, -y), Color(p.sky(q, n), clampf(near / 0.2, 0.0, 1.0), luck, lime))
	pen.net(first, wide, rows)
	pen.smoothed(first, face)
	pen.flip = was


static func _far(q: Vector2, a: Vector2, b: Vector2) -> float:
	var d := b - a
	return (q - a - d * clampf((q - a).dot(d) / d.length_squared(), 0.0, 1.0)).length()


## rods that go in front of one stave and behind the next
static func _woven(p: HousePlan, pen: HousePen, place: Transform3D, a: float, b: float, y0: float, y1: float, full: float, id: int, came: Callable, w: int, i: int, t: float) -> void:
	var z := -HousePlan.SET - OUT - BODY * 0.5
	var many := maxi(int(round((b - a) / 0.25)), 2)
	var xs := PackedFloat32Array()
	for k in many:
		var x := lerpf(a, b, (k + 0.5) / many) + 0.03 * (p.luck(92, id, k) - 0.5)
		xs.append(x)
		pen.now = Vector2(came.call("stave%d_%d_%d" % [w, i, k]), HousePlan.T.stave + t)
		HouseCarpenter.pole(p, pen, PackedVector3Array([place * Vector3(x, y0 - 0.02, z), place * Vector3(x + 0.01, (y0 + y1) * 0.5, z), place * Vector3(x, y1 + 0.03, z)]), 0.017, 0.015, id * 40 + k, 6, 0.25, 0.7, false)
	var y := y0 + (y1 - y0) * maxf(full - 0.24, 0.0)
	var j := 0
	while y < y1 + 0.005:
		pen.now = Vector2(came.call("rod%d_%d_%d" % [w, i, j]), HousePlan.T.rod + 20.0 * (y - y0) / (y1 - y0) + t)
		var pts := PackedVector3Array([place * Vector3(a - 0.02, y, z)])
		for k in many:
			var s := 1.0 if (k + j) % 2 == 0 else -1.0
			var last := a if k == 0 else xs[k - 1]
			pts.append(place * Vector3((last + xs[k]) * 0.5, y + 0.006 * (p.luck(93, id, j, k) - 0.5), z + (0.0 if k > 0 else 0.008 * s)))
			pts.append(place * Vector3(xs[k], y + 0.008 * (p.luck(94, id, j, k) - 0.5), z + 0.025 * s))
		pts.append(place * Vector3(b + 0.02, y, z))
		HouseCarpenter.pole(p, pen, pts, lerpf(0.0085, 0.0125, p.luck(95, id, j)), 0.0085, id * 40 + 100 + j, 5, 0.25, 0.3, false)
		y += lerpf(0.021, 0.026, p.luck(96, id, j))
		j += 1
