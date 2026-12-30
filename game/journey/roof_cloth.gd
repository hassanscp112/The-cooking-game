class_name RoofCloth
## The shape of the cloth roof's cloth: how it lies over the hoops, how it looks folded together, and everything between. Out of Linen; see roof.gd for the rest.
## Over the hoops it is one net of points, worked out once. Pulling shows more and more of it along the cart, so nothing jumps when it is done.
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
const FOLDS := 9                             # as it is brought and carried: so many, over all four hoops

static var _xs := PackedFloat32Array()
static var _net: Linen                       # the whole cloth, from the road to the camp
static var _hem: Linen                       # the rope in its hem
static var _ties: Array[Linen] = []          # and by hoop, what it is tied with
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


## the ropes that tie it to one hoop, at both sides. `i`: which hoop
static func _tied(i: int) -> Linen:
	if _ties.is_empty():
		for h in JourneyRoof.HOOPS.size():
			var l := Linen.new()
			var x: float = JourneyRoof.HOOPS[h]
			for z: float in [1.0, -1.0]:
				var hem := smooth(x, 0.0 if z > 0.0 else 1.0)
				var leg := Vector3(x, hem.y - 0.055, MID + z * lerpf(JourneyRoof.FOOT, JourneyRoof.BENT, (hem.y - 0.055 - JourneyRoof.LEG) / (JourneyRoof.SIDE - JourneyRoof.LEG)))
				l.rope(PackedVector3Array([hem + Vector3(0.012, 0.012, 0.004 * z), hem + Vector3(0.012, -0.02, 0.008 * z), leg + Vector3(0.016, 0.014, 0.030 * z)]), 0.0065, 0.86, 3)
				var ring := PackedVector3Array()                 # three times round the hoop
				for k in 22:
					var a := TAU * k / 7.0
					ring.append(leg + Vector3(sin(a) * 0.029, 0.012 - 0.0135 * k / 7.0, cos(a) * 0.029 * z))
				l.rope(ring, 0.007, 0.86, 3)
				var knot := leg + Vector3(0.0, -0.012, 0.034 * z)
				l.rope(PackedVector3Array([knot + Vector3(-0.012, 0.010, 0), knot + Vector3(0, 0, 0.006 * z), knot + Vector3(0.012, -0.010, 0)]), 0.011, 0.95, 4)
				var long: float = [0.15, 0.12, 0.17, 0.13][h]    # its two ends hang down
				l.rope(PackedVector3Array([knot + Vector3(-0.004, -0.004, 0), knot + Vector3(-0.012, -0.05, 0.012 * z), knot + Vector3(-0.016, -long, 0.006 * z)]), 0.0058, 0.88, 3, 0.8)
				l.rope(PackedVector3Array([knot + Vector3(0.006, -0.004, 0), knot + Vector3(0.017, -0.04, 0.016 * z), knot + Vector3(0.014, -long * 0.66, 0.012 * z)]), 0.0058, 0.80, 3, 0.8)
			_ties.append(l)
	return _ties[i]


## the rope in the hem at both sides
static func _hems() -> Linen:
	if _hem == null:
		_hem = Linen.new()
		var w := _whole()
		var xs := _columns()
		for first: int in [0, (ROWS - 1) * xs.size()]:
			var way := PackedVector3Array()
			for k in xs.size():
				way.append(w.p[first + k] + Vector3(0, -0.003, 0))
			_hem.rope(way, 0.0095, 0.92, 4)
	return _hem


## What of it lies over the hoops: from `a` to `b` along the cart, a < b. Where it isn't there yet it hangs over a hoop that somebody holds, so the cloth
## comes up to that. `ties`: these hoops stand already
static func lay(l: Linen, a: float, b: float, ties: Array) -> void:
	var w := _whole()
	for i: int in ties:
		l.add(_tied(i))
	if a <= 0.001 - JourneyRoof.LONG and b >= JourneyRoof.LONG - 0.001:
		l.add(w)
		l.add(_hems())
		return
	if b - a < 0.01:
		return
	var xs := _columns()
	var wide := xs.size()
	var i := 0                                               # the first whole column, and the last one
	while i < wide and xs[i] <= a:
		i += 1
	var j := wide - 1
	while j >= 0 and xs[j] >= b:
		j -= 1
	var ends := [[maxi(i - 1, 0), inverse_lerp(xs[maxi(i - 1, 0)], xs[mini(i, wide - 1)], a) if i > 0 else 0.0], [mini(j, wide - 2), inverse_lerp(xs[mini(j, wide - 2)], xs[mini(j, wide - 2) + 1], b)]]
	var first := l.p.size()
	var cols := maxi(j - i + 1, 0) + 2
	var held := [a > 0.001 - JourneyRoof.LONG, b < JourneyRoof.LONG - 0.001]
	for r in ROWS:
		var row := r * wide
		for e in 2:
			var q: int = row + ends[e][0]
			var t := clampf(ends[e][1], 0.0, 1.0)
			l.p.append(w.p[q].lerp(w.p[q + 1], t))
			l.n.append(w.n[q].lerp(w.n[q + 1], t).normalized())
			l.c.append(w.c[q].lerp(w.c[q + 1], t))
			l.uv.append(w.uv[q].lerp(w.uv[q + 1], t))
			l.uv2.append(w.uv2[q].lerp(w.uv2[q + 1], t))
			if e == 0 and j >= i:
				l.p.append_array(w.p.slice(row + i, row + j + 1))
				l.n.append_array(w.n.slice(row + i, row + j + 1))
				l.c.append_array(w.c.slice(row + i, row + j + 1))
				l.uv.append_array(w.uv.slice(row + i, row + j + 1))
				l.uv2.append_array(w.uv2.slice(row + i, row + j + 1))
		var bow := over_hoop(_row(r))
		var here := first + r * cols
		for k in cols:                                       # near a hoop in somebody's hands it is as high as that
			var x := l.p[here + k].x
			var near := minf(x - a if held[0] else 9.0, b - x if held[1] else 9.0)
			if near < 0.8:
				var s := smooth(x, _row(r))
				l.p[here + k] += Vector3(0, bow.y - s.y, bow.z - s.z) * exp(-pow(near / 0.34, 2.0))
	l.order.append_array(Linen.weave(first, cols, ROWS))


## the same row right over a hoop, wherever that is just now: y and z
static func over_hoop(m: float) -> Vector3:
	return smooth(JourneyRoof.HOOPS[0], m) * Vector3(0, 1, 1)


## What of it is still folded together on the hoops that are pushed together: fold beside fold, over the bow and down both sides.
## `a`, `b`: from where to where along the cart, `from`, `to`: which part of the cloth that is, `high`: so far the folds stand out
static func gather(l: Linen, a: float, b: float, from: float, to: float, high: float) -> void:
	_columns()
	var many := FOLDS * 5
	var first := l.p.size()
	for r in ROWS:
		var m := _row(r)
		var e := minf(m, 1.0 - m)
		var bow := over_hoop(m)
		var d := over_hoop(minf(1.0, m + 0.01)) - over_hoop(maxf(0.0, m - 0.01))
		var out_ := Vector3(0, -d.z, d.y).normalized()
		var side := cos(PI * clampf((e - ALONG) / (1.0 - 2.0 * ALONG), 0.0, 1.0))      # 1 at the sides, 0 on top
		for i in many + 1:
			var u := float(i) / many
			var fold := u * FOLDS
			var ridge := 0.5 - 0.5 * cos(TAU * fold)                    # round where it turns, outside and inside: cloth has no edges
			var own := _noise.get_noise_2d(fold * 74.0 + 40.0, m * 150.0)      # none is like the next one: here one sinks in between two others, there one falls over
			var up := high * (0.12 + ridge * clampf(0.62 + 1.25 * own, 0.10, 1.25)) * lerpf(1.0, 0.72, side)
			var over := sin(PI * u) * (0.16 * _noise.get_noise_2d(500.0 + m * 190.0, fold * 30.0) + 0.05 * ridge * signf(own))
			var x := lerpf(a, b, u) + (b - a) * over
			var lower := -0.035 * (1.0 - e / ALONG) * (0.5 + 1.4 * _noise.get_noise_2d(fold * 52.0, 700.0)) if e < ALONG else 0.0      # and they hang down unevenly at the sides
			l.put(Vector3(x, bow.y + lower, bow.z) + out_ * up, Color(lerpf(0.46, 0.98, ridge), 0.0, 0.3, 1), Vector2((lerpf(from, to, u) + JourneyRoof.LONG) / Linen.loom(), m * 1.97 / Linen.loom()), e * 1.97, clampf(0.30 + 0.5 * own + 0.4 * exp(-e * 1.97 / 0.10), 0.0, 1.0))
	l.net(first, many + 1, b < a)
