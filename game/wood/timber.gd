class_name Timber
extends RefCounted
## The shape of one piece of firewood: the outline of its end, seen along the grain, and how long it is.
## All places are measured from the heart of the log it came from, so both halves of a split fit each other exactly,
## the rings go on over the crack, and a friend needs only the log's number and the line of every split.

const PICTURE := Vector2(256, 512)           # the parts of wood.png, see tools/art/wood.py
const BARK := Rect2(0, 0, 256, 112)
const END := Rect2(0, 112, 144, 144)
const FACE := Rect2(144, 112, 112, 144)
const TWIG := Rect2(0, 416, 256, 96)
const ROWS := 5                              # how often a side is divided along the grain: splinters need some
const STEP := 0.028                          # and across a split face, metres
const HEAVY := 640.0                         # dry wood, kilograms in a cubic metre
const THIN := 0.012                          # nothing thinner comes off

var log := 0                                 # the number of its log: bark, bumps and grain follow from it
var thick := 0.09                            # the log's radius
var half := 0.16                             # half its length
var twig := false                            # a branch from the ground
var out := PackedVector2Array()              # the outline, counter-clockwise seen from below (x, z)
var how := PackedInt32Array()                # what the edge from this corner to the next is: 0 bark, or the number of a split
var cuts := {}                               # number of the split -> Vector3(side x, side z, how far from the heart)
static var _wave: FastNoiseLite


static func whole(number: int, radius: float, long: float, is_twig := false) -> Timber:
	var t := Timber.new()
	t.log = number
	t.thick = radius
	t.half = long * 0.5
	t.twig = is_twig
	var n := 6 if is_twig else 14
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(Vector2.from_angle(a) * radius * (1.0 + 0.045 * sin(a * 2.0 + number * 1.7) + 0.03 * sin(a * 3.0 + number * 2.9)))
	t.out = pts
	t.how.resize(n)
	return t


# ------------------------------------------------------------ measuring

func area() -> float:
	var a := 0.0
	for i in out.size():
		a += out[i].cross(out[(i + 1) % out.size()])
	return absf(a) * 0.5


func weight() -> float:
	return area() * half * 2.0 * HEAVY


## the middle of its end, from the heart
func middle() -> Vector2:
	var c := Vector2.ZERO
	var sum := 0.0
	for i in out.size():
		var p := out[i]
		var q := out[(i + 1) % out.size()]
		var a := p.cross(q)
		c += (p + q) * a
		sum += a
	return c / (3.0 * sum) if absf(sum) > 1e-9 else out[0]


## [from, to] seen from this side
func span(side: Vector2) -> Vector2:
	var lo := INF
	var hi := -INF
	for p in out:
		lo = minf(lo, p.dot(side))
		hi = maxf(hi, p.dot(side))
	return Vector2(lo, hi)


## how thin it is, across its thinnest way: this decides whether it burns bright or long
func slim() -> float:
	var best := INF
	for i in 12:
		var s := span(Vector2.from_angle(PI * i / 12.0))
		best = minf(best, s.y - s.x)
	return best


## how wide, across its widest way
func wide() -> float:
	var most := 0.0
	for i in 12:
		var s := span(Vector2.from_angle(PI * i / 12.0))
		most = maxf(most, s.y - s.x)
	return most


## The side of the split a woodcutter would choose: through the middle, across the widest way
func best_split() -> Vector2:
	var most := 0.0
	var way := Vector2.RIGHT
	for i in 24:
		var d := Vector2.from_angle(PI * i / 24.0)
		var s := span(d)
		if s.y - s.x > most:
			most = s.y - s.x
			way = d
	return way


# ------------------------------------------------------------ splitting

## Along the line `side`.p = d. Gives [the piece on that side, the other one], or nothing if one would be a sliver
func split(side: Vector2, d: float, number: int) -> Array[Timber]:
	var s := span(side)
	if d - s.x < THIN or s.y - d < THIN:
		return []
	var a := _part(side, d, number)
	var b := _part(-side, -d, number)
	if a == null or b == null:
		return []
	a.cuts[number] = Vector3(side.x, side.y, d)
	b.cuts[number] = a.cuts[number]
	return [a, b]


func _part(side: Vector2, d: float, number: int) -> Timber:
	var t := Timber.new()
	t.log = log
	t.thick = thick
	t.half = half
	t.twig = twig
	var n := out.size()
	for i in n:
		var p := out[i]
		var q := out[(i + 1) % n]
		var hp := p.dot(side) - d
		var hq := q.dot(side) - d
		if hp >= 0.0:
			t.out.append(p)
			t.how.append(how[i])
			if hq < 0.0:                                     # leaves here: the split begins
				t.out.append(p.lerp(q, hp / (hp - hq)))
				t.how.append(number)
		elif hq >= 0.0:
			t.out.append(p.lerp(q, hp / (hp - hq)))
			t.how.append(how[i])
	# corners that lie on each other
	var i := 0
	while i < t.out.size() and t.out.size() > 3:
		if t.out[i].distance_to(t.out[(i + 1) % t.out.size()]) < 0.0015:
			t.out.remove_at((i + 1) % t.out.size())
			t.how[i] = t.how[(i + 1) % t.how.size()]
			t.how.remove_at((i + 1) % t.how.size())
		else:
			i += 1
	if t.out.size() < 3:
		return null
	for k in t.how:
		if k and cuts.has(k):
			t.cuts[k] = cuts[k]
	return t


# ------------------------------------------------------------ the picture of it

static func _hum(x: float, y: float) -> float:
	if _wave == null:
		_wave = FastNoiseLite.new()
		_wave.noise_type = FastNoiseLite.TYPE_VALUE
		_wave.fractal_type = FastNoiseLite.FRACTAL_NONE
		_wave.frequency = 1.0
		_wave.seed = 3
	return _wave.get_noise_2d(x, y)


## bumps under the bark: how far out this place of it is
func _bump(p: Vector2, y: float) -> Vector2:
	var a := p.angle()
	return p * (0.055 * _hum(cos(a) * 1.3 + log * 7.0, sin(a) * 1.3 + y * 9.0) + 0.030 * _hum(cos(a) * 4.0 + log * 3.0, sin(a) * 4.0 + y * 21.0))


## torn fibres: long ridges that both halves share, one as a hill and the other as a valley
func _torn(c: Vector3, u: float, y: float, number: int) -> Vector2:
	var k := float(log * 13 + number * 31)
	var f := 0.0095 * _hum(u * 34.0 + k, y * 3.5) + 0.0055 * _hum(u * 95.0 + k, y * 11.0) + 0.0060 * _hum(k * 1.3, y * 5.0)
	return Vector2(c.x, c.y) * f * clampf(thick / 0.08, 0.3, 1.2)


static func _on(part: Rect2, u: float, v: float) -> Vector2:
	return (part.position + Vector2(1.5, 1.5) + Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0)) * (part.size - Vector2(3, 3))) / PICTURE


## Its mesh, with `mid` as zero. Colours: r shade, g 1 = flat splinters, 0 = round bark, b how much it has burnt
func arrays(mid: Vector2) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var ix := PackedInt32Array()
	var rows := 4 if twig else ROWS
	var top := PackedVector2Array()                          # the outline at both ends, with everything that sticks out
	var low := PackedVector2Array()
	var count := out.size()
	var shade := 0.90 + 0.20 * fposmod(log * 0.618, 1.0)
	for i in count:
		var p := out[i]
		var q := out[(i + 1) % count]
		var number := how[i]
		var bark := number == 0
		var c: Vector3 = cuts.get(number, Vector3())
		var parts := 1 if bark else clampi(ceili(p.distance_to(q) / STEP), 1, 7)
		var p_bark := bark or how[(i - 1 + count) % count] == 0
		var q_bark := bark or how[(i + 1) % count] == 0
		var ua := fposmod(p.angle(), TAU) / TAU
		var ub := fposmod(q.angle(), TAU) / TAU
		if ub < ua - 0.0001 and bark:
			ub = 1.0
		var flat := Vector2(q.y - p.y, p.x - q.x).normalized()
		var dir := Vector2(-c.y, c.x)
		var turn := 1.0 if (log + number) % 2 else -1.0
		var first := v.size()
		for r in rows + 1:
			var y := lerpf(half, -half, float(r) / rows)
			var a := _bump(p, y) if p_bark else Vector2.ZERO
			var b := _bump(q, y) if q_bark else Vector2.ZERO
			for k in parts + 1:
				var t := float(k) / parts
				var at := p.lerp(q, t)
				var off := a.lerp(b, t)
				if not bark:
					off = a * maxf(0.0, 1.0 - t * 3.0) + b * maxf(0.0, t * 3.0 - 2.0)
					if k > 0 and k < parts:
						off += _torn(c, at.dot(dir), y, number)
				at += off
				if twig:                                       # grown crooked, and thinner towards its tip
					at = at * lerpf(0.62, 1.0, float(r) / rows) + _sway(y)
				if r == 0 and k < parts:
					top.append(at)
				if r == rows and k < parts:
					low.append(at)
				v.append(Vector3(at.x - mid.x, y, at.y - mid.y))
				if bark:
					var o := at.normalized()
					n.append(Vector3(o.x, 0, o.y))
					var w := lerpf(ua, ub, t)
					uv.append(_on(TWIG if twig else BARK, w * 0.4 + 0.1 if twig else w, 0.5 - y / 0.34 if not twig else absf(fposmod(y * 3.0, 2.0) - 1.0)))
				else:
					n.append(Vector3(flat.x, 0, flat.y))
					uv.append(_on(FACE, 0.5 + turn * at.dot(dir) / 0.23, 0.5 - y / 0.36))
				col.append(Color(shade * (1.0 if r > 0 and r < rows else 0.86), 0.0 if bark else 1.0, 0.0, 1.0))
		for r in rows:
			for k in parts:
				var o := first + r * (parts + 1) + k
				var w := o + parts + 1
				ix.append_array([o, w, o + 1, o + 1, w, w + 1])
	for e in 2:                                              # the sawn ends
		var ring := low if e else top
		var tri := Geometry2D.triangulate_polygon(ring)
		if tri.is_empty():
			continue
		var first := v.size()
		var up := -1.0 if e else 1.0
		var spin := Vector2.from_angle(log * 2.4)
		for p in ring:
			v.append(Vector3(p.x - mid.x, half * up, p.y - mid.y))
			n.append(Vector3(0, up, 0))
			var far := p.length() / rim(p.angle())
			var w := p.normalized().rotated(spin.angle()) * far * 0.47
			uv.append(_on(END, 0.5 + w.x, 0.5 + w.y))
			col.append(Color(shade, 1.0, 0.0, 1.0))
		for k in range(0, tri.size(), 3):
			var a := ring[tri[k]]
			var b := ring[tri[k + 1]]
			var c := ring[tri[k + 2]]
			var left := (b - a).cross(c - a) > 0.0
			if left == (e == 0):
				ix.append_array([first + tri[k], first + tri[k + 1], first + tri[k + 2]])
			else:
				ix.append_array([first + tri[k], first + tri[k + 2], first + tri[k + 1]])
	if twig:                                                 # where a side branch broke off
		var a := log * 1.9
		var y := half * 0.5 * sin(log * 1.3)
		var o := Vector2.from_angle(a)
		var foot := _sway(y) - mid
		for k in 3:
			var first := v.size()
			for e in 2:
				var g := TAU * (k + e) / 3.0
				v.append(Vector3(foot.x, y, foot.y) + Vector3(-o.y * cos(g), sin(g) * 1.6, o.x * cos(g)) * thick * 0.55)
			v.append(Vector3(foot.x + o.x * thick * 3.6, y + thick * 3.2, foot.y + o.y * thick * 3.6))
			var out_n := (v[first + 1] - v[first]).cross(v[first + 2] - v[first]).normalized()
			for e in 3:
				n.append(-out_n)
				uv.append(_on(TWIG, 0.15 + 0.1 * e, 0.4 + 0.2 * k))
				col.append(Color(shade * 0.92, 1.0, 0.0, 1.0))
			ix.append_array([first, first + 1, first + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = ix
	return arr


## how far a branch is out of line here
func _sway(y: float) -> Vector2:
	var t := y / half
	return Vector2(0.25 * sin(log * 2.1), 1.0) * (0.030 * (1.0 - t * t) * (1.0 if log % 2 else -1.0) + 0.016 * sin(t * 3.4 + log)) * half / 0.25


## how far out the bark is on this side of the whole log
func rim(a: float) -> float:
	return thick * (1.0 + 0.045 * sin(a * 2.0 + log * 1.7) + 0.03 * sin(a * 3.0 + log * 2.9))


func mesh(mid: Vector2) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(mid))
	return m


## a simple solid for the physics
func hull(mid: Vector2) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var skip := 1 if out.size() <= 9 else 2
	for i in range(0, out.size(), skip):
		var p := out[i] - mid
		pts.append(Vector3(p.x, half, p.y))
		pts.append(Vector3(p.x, -half, p.y))
	return pts


# ------------------------------------------------------------ for friends

func pack(b: StreamPeerBuffer) -> void:
	b.put_u16(log)
	b.put_float(thick)
	b.put_float(half)
	b.put_u8(int(twig))
	b.put_u8(out.size())
	for i in out.size():
		b.put_float(out[i].x)
		b.put_float(out[i].y)
		b.put_u16(how[i])
	b.put_u8(cuts.size())
	for k: int in cuts:
		b.put_u16(k)
		for x in 3:
			b.put_float(cuts[k][x])


static func unpack(b: StreamPeerBuffer) -> Timber:
	var t := Timber.new()
	t.log = b.get_u16()
	t.thick = b.get_float()
	t.half = b.get_float()
	t.twig = b.get_u8() > 0
	for i in b.get_u8():
		t.out.append(Vector2(b.get_float(), b.get_float()))
		t.how.append(b.get_u16())
	for i in b.get_u8():
		var k := b.get_u16()
		t.cuts[k] = Vector3(b.get_float(), b.get_float(), b.get_float())
	return t
