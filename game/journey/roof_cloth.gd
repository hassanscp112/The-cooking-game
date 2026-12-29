class_name RoofCloth
## The shape of the cloth roof's cloth: how it lies over the hoops, how it looks rolled up, and everything between. Out of Linen; see roof.gd for the rest.
## Over the hoops it is one net of points, worked out once. Pulling shows more and more rows of it, so nothing jumps when it is done.
## A place on it: `x` along the cart, `m` 0..1 from the hem at the road (+z) over the top to the hem at the camp.
## Nothing of it is higher than the top of the hoops plus 8 mm: under the village's roofed bridge there is no more room.

const MID := OpenCart.PARKED.origin.z                           # the middle of the cart
const WIDE := JourneyRoof.BENT + 0.045                         # from there to the cloth at the side,
const RISE := JourneyRoof.BOW + JourneyRoof.THICK + 0.008      # and so high it is over JourneyRoof.SIDE
const HANG := 0.105                          # so far it hangs down where it is tied to a hoop,
const LESS := 0.060                          # and so much less in the middle between two
const FLAP := 3                              # rows that hang down, on either side
const ARC := 17                              # and from one side to the other
const ROWS := 2 * FLAP + ARC + 1
const ALONG := 0.86 / (0.86 + 17.7)          # which part of `m` one flap is
const TIE := 0.36                            # where the two ropes go round the roll, from its middle

static var _xs := PackedFloat32Array()
static var _net: Linen                       # the whole cloth, from the road to the camp
static var _still: Linen                     # its ropes: at the road (0), at the camp (1)
static var _sides: Array[Linen] = []
static var _noise := FastNoiseLite.new()


# ------------------------------------------------------------ over the hoops

## between which hoops is this? The nearer hoop, how far that is (metres), and how much in the middle between two (0 at a hoop, 1)
static func _bay(x: float) -> Vector3:
	var near := 9.0
	var at := 0.0
	for h in JourneyRoof.HOOPS:
		if absf(x - h) < near:
			near = absf(x - h)
			at = h
	var mid := 0.0
	var wide := 0.0
	for i in JourneyRoof.HOOPS.size() - 1:
		var a := JourneyRoof.HOOPS[i]
		var b := JourneyRoof.HOOPS[i + 1]
		if x > a and x < b:
			wide = b - a
			mid = sin(PI * (x - a) / wide)
	return Vector3(at, near, mid * wide)


## where the cloth is, without its small folds
static func smooth(x: float, m: float) -> Vector3:
	var b := _bay(x)
	var over := maxf(0.0, (absf(x) - JourneyRoof.FAR) / (JourneyRoof.LONG - JourneyRoof.FAR))
	var s := -1.0 if m > 0.5 else 1.0
	var e := minf(m, 1.0 - m)
	var wide := WIDE - 0.035 * over * over
	if e < ALONG:                                            # it hangs down
		var f := 1.0 - e / ALONG
		return Vector3(x, JourneyRoof.SIDE - f * (HANG - LESS * minf(1.0, pow(b.z, 0.6))), MID + s * (wide + 0.012 * f * minf(b.z, 1.0)))
	var q := PI * 0.5 * (e - ALONG) / (0.5 - ALONG)
	wide -= 0.022 * b.z * cos(q)                             # from hoop to hoop it is pulled straight, and in the middle its own weight pulls it down
	return Vector3(x, JourneyRoof.SIDE + (RISE - 0.035 * over * over) * sin(q) - 0.052 * b.z * sin(q) * sin(q), MID + s * wide * cos(q))


static func out(x: float, m: float) -> Vector3:
	var d := smooth(x, minf(1.0, m + 0.01)) - smooth(x, maxf(0.0, m - 0.01))
	return Vector3(0, -d.z, d.y).normalized()


## the small folds: how far it stands out there, metres
static func _fold(x: float, m: float) -> float:
	var b := _bay(x)
	var e := minf(m, 1.0 - m)
	var top := sin(PI * 0.5 * clampf((e - ALONG) / (0.5 - ALONG), 0.0, 1.0))
	var free := smoothstep(0.0, 0.16, b.y)
	var long := m * 1.95                                     # metres
	# long ones, from one side to the other, never quite straight
	var bent := x + 0.05 * _noise.get_noise_2d(x * 60.0, long * 90.0)
	var w := _noise.get_noise_2d(bent * 520.0, long * 60.0)
	var d := (1.0 - 2.6 * absf(w)) * lerpf(0.020, 0.008, top) * free
	d += _noise.get_noise_2d(bent * 1300.0, 700.0 + long * 150.0) * 0.007 * free
	# it is tied down at the hoops, and from there folds go up like the ribs of a fan
	var low := (e * 1.95 + 0.04)
	var far := Vector2(b.y, low).length()
	d += sin(atan2(b.y, low) * 13.0 + b.x * 3.0) * 0.015 * exp(-far / 0.30) * smoothstep(0.02, 0.10, b.y)
	# and over the hoops it is gathered a little
	d -= absf(_noise.get_noise_2d(b.x * 900.0, long * 1100.0)) * 0.012 * exp(-pow((b.y - 0.045) / 0.035, 2.0))
	if e < ALONG:                                            # the hem waves
		d += 0.018 * (1.0 - e / ALONG) * sin(x * 24.0 + 2.0 * _noise.get_noise_1d(x * 200.0)) * smoothstep(0.06, 0.25, b.y)
	var over := maxf(0.0, (absf(x) - JourneyRoof.FAR) / (JourneyRoof.LONG - JourneyRoof.FAR))
	if over > 0.0:                                           # at its two ends a cord is drawn through the hem
		d = -0.011 * over * (1.0 + sin(long * 41.0 + 2.5 * _noise.get_noise_1d(long * 300.0)))
	return minf(d, 0.026 * (1.0 - top) - 0.002)


static func _columns() -> PackedFloat32Array:
	if _xs.is_empty():
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		_noise.seed = 11
		var stops := [-JourneyRoof.LONG] + JourneyRoof.HOOPS + [JourneyRoof.LONG]
		for i in stops.size() - 1:
			var many := maxi(3, roundi((stops[i + 1] - stops[i]) / 0.056))
			for k in many:
				_xs.append(lerpf(stops[i], stops[i + 1], float(k) / many))
		_xs.append(JourneyRoof.LONG)
	return _xs


## `m` of a row
static func _row(r: float) -> float:
	if r <= FLAP:
		return ALONG * r / FLAP
	if r >= ROWS - 1 - FLAP:
		return 1.0 - ALONG * (ROWS - 1 - r) / FLAP
	return lerpf(ALONG, 1.0 - ALONG, (r - FLAP) / ARC)


static func _whole() -> Linen:
	if _net:
		return _net
	var xs := _columns()
	_net = Linen.new()
	var folds := PackedFloat32Array()
	for r in ROWS:
		for x in xs:
			folds.append(_fold(x, _row(r)))
	for r in ROWS:
		var m := _row(r)
		for k in xs.size():
			var x := xs[k]
			var b := _bay(x)
			var here := r * xs.size() + k
			var d := folds[here]
			var e := minf(m, 1.0 - m)
			var hem := e * 1.97
			var around := 0.25 * (folds[here - 1 if k else here] + folds[here + 1 if k < xs.size() - 1 else here] + folds[here - xs.size() if r else here] + folds[here + xs.size() if r < ROWS - 1 else here])      # deep in a fold it is darker
			var how := clampf(0.90 + (d - around) * 26.0, 0.50, 1.0)
			var old := 0.30 + 0.55 * _noise.get_noise_2d(x * 95.0, 300.0 + m * 160.0)      # rain has run down it, mud splashed up, and the hoops have rubbed
			old += 0.45 * exp(-hem / 0.10) + 0.40 * exp(-pow(b.y / 0.030, 2.0))
			old += 0.28 * maxf(0.0, _noise.get_noise_2d(x * 700.0, 40.0 + m * 40.0)) * (1.0 - absf(1.0 - 2.0 * e))
			var free := smoothstep(ALONG, 0.0, e) * smoothstep(0.05, 0.4, b.y) + 0.5 * smoothstep(JourneyRoof.FAR, JourneyRoof.LONG, absf(x))
			_net.put(smooth(x, m) + out(x, m) * d, Color(how, minf(free, 1.0), 0, 1), Vector2(x + JourneyRoof.LONG, m * 1.97) / Linen.loom(), hem, clampf(old, 0.0, 1.0))
	_net.net(0, xs.size())
	return _net


## the ropes at one side: the one in the hem, and the ones that tie it to the hoops. `s`: 0 at the road, 1 at the camp
static func _ropes(s: int) -> Linen:
	if _sides.is_empty():
		for q in 2:
			var l := Linen.new()
			var w := _whole()
			var xs := _columns()
			var first := 0 if q == 0 else (ROWS - 1) * xs.size()
			var way := PackedVector3Array()
			for k in xs.size():
				way.append(w.p[first + k] + Vector3(0, -0.003, 0))
			l.rope(way, 0.0095, 0.92, 4)
			var z := 1.0 if q == 0 else -1.0
			for i in JourneyRoof.HOOPS.size():
				var x: float = JourneyRoof.HOOPS[i]
				var hem := smooth(x, float(q))
				var leg := Vector3(x, hem.y - 0.055, MID + z * lerpf(JourneyRoof.FOOT, JourneyRoof.BENT, (hem.y - 0.055 - JourneyRoof.LEG) / (JourneyRoof.SIDE - JourneyRoof.LEG)))
				l.rope(PackedVector3Array([hem + Vector3(0.012, 0.012, 0.004 * z), hem + Vector3(0.012, -0.02, 0.008 * z), leg + Vector3(0.016, 0.014, 0.030 * z)]), 0.0065, 0.86, 3)
				var ring := PackedVector3Array()                 # three times round the hoop
				for k in 22:
					var a := TAU * k / 7.0
					ring.append(leg + Vector3(sin(a) * 0.029, 0.012 - 0.0135 * k / 7.0, cos(a) * 0.029 * z))
				l.rope(ring, 0.007, 0.86, 3)
				var knot := leg + Vector3(0.0, -0.012, 0.034 * z)
				l.rope(PackedVector3Array([knot + Vector3(-0.012, 0.010, 0), knot + Vector3(0, 0, 0.006 * z), knot + Vector3(0.012, -0.010, 0)]), 0.011, 0.95, 4)
				var long: float = [0.15, 0.12, 0.17, 0.13][i]    # its two ends hang down
				l.rope(PackedVector3Array([knot + Vector3(-0.004, -0.004, 0), knot + Vector3(-0.012, -0.05, 0.012 * z), knot + Vector3(-0.016, -long, 0.006 * z)]), 0.0058, 0.88, 3, 0.8)
				l.rope(PackedVector3Array([knot + Vector3(0.006, -0.004, 0), knot + Vector3(0.017, -0.04, 0.016 * z), knot + Vector3(0.014, -long * 0.66, 0.012 * z)]), 0.0058, 0.80, 3, 0.8)
			_sides.append(l)
	return _sides[s]


## So much of it lies over the hoops, `m` from the hem at that side. `side`: 1 it comes from the road, -1 from the camp
static func lay(l: Linen, m: float, side: float) -> void:
	var w := _whole()
	var wide := _columns().size()
	if m >= 1.0:
		l.add(w)
		l.add(_ropes(0))
		l.add(_ropes(1))
		return
	var full := 0                                            # so many rows are all there, and then part of one
	while _row(full + 1) <= m:
		full += 1
	var part := inverse_lerp(_row(full), _row(full + 1), m)
	var first := l.p.size()
	var from := 0 if side > 0.0 else (ROWS - 1 - full) * wide
	var to := from + (full + 1) * wide
	l.p.append_array(w.p.slice(from, to))
	l.n.append_array(w.n.slice(from, to))
	l.c.append_array(w.c.slice(from, to))
	l.uv.append_array(w.uv.slice(from, to))
	l.uv2.append_array(w.uv2.slice(from, to))
	var a := (full if side > 0.0 else ROWS - 1 - full) * wide
	var b := a + (wide if side > 0.0 else -wide)
	var last := l.p.size()
	for k in wide:
		l.p.append(w.p[a + k].lerp(w.p[b + k], part))
		l.n.append(w.n[a + k].lerp(w.n[b + k], part))
		l.c.append(w.c[a + k].lerp(w.c[b + k], part))
		l.uv.append(w.uv[a + k].lerp(w.uv[b + k], part))
		l.uv2.append(Vector2(1.0, w.uv2[a + k].y))
	l.order.append_array(Linen.weave(first, wide, full + 1))
	var end := first + full * wide if side > 0.0 else first      # the row before the part of one
	for k in wide - 1:
		var q := [end + k, end + k + 1, last + k + 1, last + k] if side > 0.0 else [last + k, last + k + 1, end + k + 1, end + k]
		l.order.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	if m * 1.97 > 0.07:                                      # before that the roll still hides them
		l.add(_ropes(0 if side > 0.0 else 1))


# ------------------------------------------------------------ rolled up

## As it is brought and carried: folded together, rolled up, two ropes round it. It lies along x, its zero on the ground under its middle
static func roll(l: Linen) -> void:
	_columns()
	var long := JourneyRoof.HALF
	var r := JourneyRoof.ROLL
	var mid := Vector3(0, r, 0)
	var many := 34
	var round_ := 20
	var lip := 1.15                                          # where the outermost layer ends: in front, a bit above the middle. One sees its hem
	var thick := func(x: float) -> float:
		var d := absf(absf(x) - TIE)
		return r * (0.985 - 0.17 * exp(-pow(d / 0.030, 2.0)) - 0.05 * exp(-d / 0.10) - 0.07 * smoothstep(long - 0.10, long, absf(x)))
	var at := func(x: float, a: float) -> Vector3:
		var d := absf(absf(x) - TIE)
		var rr: float = thick.call(x)
		rr += 0.0075 * (a / TAU - 1.0)                       # layer upon layer: outwards it gets thicker
		rr -= 0.0050 * absf(sin(a * 4.5 + signf(x) * 0.7)) * exp(-d / 0.075)      # the ropes pull it into folds
		rr -= 0.0065 * absf(_noise.get_noise_2d(x * 260.0, cos(a) * 130.0 + sin(a) * 90.0))
		var q := mid + Vector3(x, sin(a + lip) * rr, cos(a + lip) * rr)
		return Vector3(q.x, maxf(q.y, 0.004), q.z)
	var first := l.p.size()
	for k in round_ + 1:
		var a := TAU * k / round_
		for i in many + 1:
			var x := lerpf(-long, long, float(i) / many)
			var d := absf(absf(x) - TIE)
			var how := 0.94 - 0.42 * exp(-pow(d / 0.028, 2.0)) - 0.22 * absf(sin(a * 4.5 + signf(x) * 0.7)) * exp(-d / 0.075)
			how -= 0.45 * exp(-a / 0.09)                     # dark where the next layer lies on it
			l.put(at.call(x, a), Color(clampf(how, 0.3, 1.0), 0, 0.3, 1), Vector2(x / Linen.loom() + 2.93, a * r / Linen.loom()), maxf((TAU - a) * r, 0.0), clampf(0.30 + 0.6 * _noise.get_noise_2d(x * 130.0, a * 60.0), 0.0, 1.0))
	l.net(first, many + 1, true)
	first = l.p.size()                                       # the step from the outermost layer down to the next
	for k: float in [TAU, 0.0]:
		for i in many + 1:
			l.put(at.call(lerpf(-long, long, float(i) / many), k), Color(0.5 if k else 0.3, 0, 0.3, 1), Vector2(2.4, 0.2), 1.0, 0.4)
	l.net(first, many + 1, true)
	for s: float in [-1.0, 1.0]:                             # one looks into its ends: dark, and in it the edges of all the layers
		first = l.p.size()
		var end := r * 0.915
		for q: float in [0.0, 1.0]:
			for k in 15:
				var a := TAU * k / 14.0
				l.put(mid + Vector3(s * (long - 0.012), sin(a) * end * q, cos(a) * end * q), Color(0.26, 0, 0.3, 1), Vector2(2.4 + 0.1 * cos(a), 0.3 + 0.1 * sin(a)), 1.0, 0.7)
		l.net(first, 15, s < 0.0)
		first = l.p.size()
		var turns := 4.0
		var steps := 60
		for q: float in [0.0, 1.0]:
			for k in steps + 1:
				var a := TAU * turns * k / steps
				var rr := lerpf(0.012, end - 0.006, float(k) / steps) + 0.0025 * sin(a * 2.3)
				var deep := 0.004 * sin(a * 0.9 + 1.0)
				var how := 0.86 + 0.14 * sin(a * 0.31)
				l.put(mid + Vector3(s * (long + deep), sin(a + lip) * (rr + q * 0.0115), cos(a + lip) * (rr + q * 0.0115)), Color(how, 0, 0.3, 1), Vector2(2.3 + fmod(a * 0.05, 0.5), 0.31 + q * 0.012), 1.0, 0.25)
		l.net(first, steps + 1, s < 0.0)
	for s: float in [-1.0, 1.0]:
		_bind(l, mid + Vector3(s * TIE, 0, 0), r * 0.80, s)


## hung up at the side of the cart: from each of its ropes one goes up to the nearest hoop. `s`: 1 at the road, -1 at the camp
static func hang(l: Linen, s: float) -> void:
	for q: float in [-1.0, 1.0]:
		var from := smooth(0.0, 0.0 if s > 0.0 else 1.0) + Vector3(q * TIE, 0.6 * JourneyRoof.ROLL, s * JourneyRoof.ROLL * 0.45)
		var leg := Vector3(q * JourneyRoof.NEAR, JourneyRoof.SIDE + 0.02, MID + s * JourneyRoof.BENT)
		l.rope(PackedVector3Array([from, from.lerp(leg, 0.5) + Vector3(0, -0.02, 0), leg + Vector3(-q * 0.012, 0, 0.030 * s)]), 0.0082, 0.90, 4)
		var ring := PackedVector3Array()
		for k in 15:
			var a := TAU * k / 7.0
			ring.append(leg + Vector3(sin(a) * 0.029, 0.007 - 0.014 * k / 7.0, cos(a) * 0.029 * s))
		l.rope(ring, 0.0075, 0.88, 4)


## a rope twice round the roll and its knot. Its ends lie along the way it goes round, never across it
static func _bind(l: Linen, at: Vector3, r: float, s: float) -> void:
	for turn: float in [-1.0, 1.0]:
		var ring := PackedVector3Array()
		for k in 17:
			var a := TAU * k / 16.0
			var q := at + Vector3(turn * 0.0085, sin(a) * r, cos(a) * r)
			ring.append(Vector3(q.x, maxf(q.y, 0.008), q.z))
		l.rope(ring, 0.0082, 0.92, 5)
	var on := func(a: float, up: float, x: float) -> Vector3: return at + Vector3(x, sin(a) * (r + up), cos(a) * (r + up))
	l.rope(PackedVector3Array([on.call(1.05, 0.010, -0.013), on.call(1.13, 0.019, -0.003), on.call(1.21, 0.019, 0.004), on.call(1.29, 0.010, 0.013)]), 0.0115, 0.98, 6)
	l.rope(PackedVector3Array([on.call(1.18, 0.016, 0.002), on.call(1.42, 0.026, 0.012 * s), on.call(1.75, 0.027, 0.020 * s), on.call(2.15, 0.020, 0.016 * s)]), 0.0070, 0.90, 4)
	l.rope(PackedVector3Array([on.call(1.18, 0.016, -0.002), on.call(0.95, 0.026, -0.010 * s), on.call(0.62, 0.028, -0.016 * s), on.call(0.40, 0.022, -0.010 * s)]), 0.0070, 0.84, 4)


## What is still rolled up while it is pulled. `open` 0..1: how far it is drawn apart, `m`: how far over the hoops, `r`: how thick
static func rolled(l: Linen, open: float, m: float, r: float, side: float) -> void:
	_columns()
	var long := lerpf(JourneyRoof.HALF, JourneyRoof.LONG, open)
	var many := 72
	var round_ := 12
	var turned := m * 1.97 / maxf(r, 0.03) * 0.8              # it rolls on, one sees its hem come round
	var first := l.p.size()
	var where := m if side > 0.0 else 1.0 - m
	var spine := PackedVector3Array()
	var up := PackedVector3Array()
	for i in many + 1:
		var x := lerpf(-long, long, float(i) / many)
		var q := Vector3.ZERO                                # a thick roll doesn't bend as sharply over a hoop as the cloth does
		for d: float in [-0.15, -0.08, 0.0, 0.08, 0.15]:
			q += smooth(clampf(x + d, -JourneyRoof.LONG, JourneyRoof.LONG), where) * 0.2
		up.append(out(x, where))
		spine.append(Vector3(x, q.y, q.z) + up[i] * (r * 0.80 - 0.010 * open))
	for k in round_ + 1:
		var a := TAU * k / round_
		for i in many + 1:
			var u := float(i) / many * 2.0 - 1.0             # which part of the cloth
			var ring := absf(sin(u * 37.0 + 3.0 * _noise.get_noise_1d(u * 300.0) + 0.6 * sin(a)))      # drawn together it lies in rings, like a sleeve pushed up
			var gather := lerpf(0.30, 0.05, open)
			var rr := r * (1.0 - gather * ring - 0.06 * absf(_noise.get_noise_2d(u * 420.0, 50.0 + a * 40.0)))
			rr *= 1.0 - 0.55 * smoothstep(0.985, 1.0, absf(u))
			var dir := up[i].rotated(Vector3.RIGHT, a)
			var how := 0.97 - lerpf(0.42, 0.12, open) * ring - 0.35 * exp(-pow(wrapf(a - turned, -PI, PI) / 0.30, 2.0))
			l.put(spine[i] + dir * rr, Color(clampf(how, 0.3, 1.0), 0, 0.3, 1), Vector2((u + 1.0) * JourneyRoof.LONG, a * r + m * 1.97) / Linen.loom(), absf(wrapf(a - turned, -PI, PI)) * r + 0.004 if r > 0.03 else 1.0, 0.35)
	l.net(first, many + 1, true)
