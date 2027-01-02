class_name TurnoverForm
extends RefCounted
## The body of something wrapped in dough, as a few numbers: a sheet folded over its filling (MOON), its edge gathered up over it (BAG), rolled up with
## it (ROLL), or only a flat piece of dough with nothing in it (FLAT). BALL has no dough round it: a handful of any mix, see Clump. It lies on y = 0. MOON: the fold runs along X, the closed edge looks to +Z.
## ROLL: along X. dough/turnover_form.gdshaderinc knows the same sums, so that a cut shows dough where the dough is and the filling inside.

enum { MOON, BAG, ROLL, FLAT, BALL }
const RINGS := [14, 15, 18, 12, 11]
const SPOKES := [44, 52, 20, 30, 22]

var as_ := MOON
var wide := 0.04                 # half of it along X
var deep := 0.04                 # MOON: from the fold to the edge. The others: half of it along Z
var high := 0.02
var wall := 0.002                # so thick is the dough round it, metres
var seam := 0.007                # MOON: so wide is the edge that was pressed together
var folds := 13.0                # pleats
var turns := 1.0                 # ROLL: how often it goes round


## Out of a round sheet `r` wide with `dough` cubic metres of dough and `inside` cubic metres of filling on it. `spread`: 0 the filling lay in a heap .. 1 all over it
static func out_of(as_what: int, r: float, dough: float, inside: float, spread := 0.0) -> TurnoverForm:
	var f := TurnoverForm.new()
	f.as_ = as_what
	f.wall = clampf(dough / (PI * r * r), 0.0008, 0.012)
	match as_what:
		MOON:
			f.wide = r * 0.96
			f.deep = r * 0.97
			f.seam = clampf(r * 0.17, 0.005, 0.016)
			f.folds = roundf(clampf(r * 190.0, 9.0, 23.0)) + 0.5
			f.high = f._solve(dough + inside, func(k: float) -> void: f.high = k, 0.001, r * 2.2)
		BAG:
			f.folds = 13.0 if r < 0.1 else 17.0
			f._solve(dough + inside, func(k: float) -> void: f.wide = k; f.deep = k; f.high = k * 1.42, 0.004, 0.2)
			f.wall *= 1.25
		ROLL:
			f.turns = lerpf(1.15, clampf(r * 2.0 / 0.05, 1.5, 3.3), spread)
			f.wide = r * (0.80 if spread < 0.5 else 0.88)
			f._solve(dough + inside, func(k: float) -> void: f.deep = k; f.high = k * 1.84, 0.003, 0.2)
			if spread > 0.5:                                         # as often as so thick a sheet fits in there
				f.turns = clampf(f.deep / (f.wall * (1.0 + inside / dough)), 1.4, 5.5)
		FLAT:
			f.wide = r
			f.deep = r
			f.high = f._solve(dough, func(k: float) -> void: f.high = k, 0.001, r * 2.0)
	return f


## A handful of something, `all` cubic metres of it. `flat`: 0 a ball .. 1 a patty. `long`: 0 .. 1 a little roll along X
static func ball(all: float, flat: float, long: float) -> TurnoverForm:
	var f := TurnoverForm.new()
	f.as_ = BALL
	f.wall = 0.0
	f.seam = 0.001
	var x := lerpf(1.0, 1.42, flat) * lerpf(1.0, 2.5, long)
	var z := lerpf(1.0, 1.42, flat) * lerpf(1.0, 0.86, long)
	var y := lerpf(1.90, 0.66, flat) * lerpf(1.0, 0.90, long)
	f._solve(all, func(k: float) -> void: f.wide = k * x; f.deep = k * z; f.high = k * y, 0.002, 0.2)
	return f


## a lump that broke off something
static func ragged(all: float, flat: float, long: float, which: float) -> TurnoverForm:
	var f := ball(all, flat, long)
	f.wall = 0.02
	f.folds = clampf(which, 1.0, 40.0)
	var was := Vector3(f.wide, f.deep, f.high)
	f._solve(all, func(k: float) -> void: f.wide = was.x * k; f.deep = was.y * k; f.high = was.z * k, 0.5, 2.0)
	return f


## so much of it in the shape of the round thing it set in, `r` wide at most
static func cake(all: float, r: float) -> TurnoverForm:
	var f := ball(all, 1.0, 0.0)
	if f.wide < r:                                           # it ran out to the wall
		f.wide = r
		f.deep = r
		f._solve(all, func(k: float) -> void: f.high = k, 0.002, 0.2)
	elif f.wide > r:
		f.wide = r
		f.deep = r
		f._solve(all, func(k: float) -> void: f.high = k, 0.002, 0.4)
	return f


## can it be closed at all round so much?
static func closes(as_what: int, r: float, dough: float, inside: float) -> bool:
	match as_what:
		MOON:
			return inside < r * r * r * 0.42
		BAG:
			var ball := pow((dough + inside) * 3.0 / (4.0 * PI), 1.0 / 3.0)
			return ball < r * 0.56
	return inside < r * r * r * 0.5


func _solve(ml: float, put: Callable, from: float, to: float) -> float:
	for i in 13:
		var k := (from + to) * 0.5
		put.call(k)
		if _volume() < ml:
			from = k
		else:
			to = k
	put.call((from + to) * 0.5)
	return (from + to) * 0.5


## roughly, out of fewer corners
func _volume() -> float:
	var n := 9
	var m := 16
	if as_ == ROLL:
		n = 11
	var sum := 0.0
	var last := PackedVector3Array()
	for i in n + 1:
		var now := PackedVector3Array()
		for k in m:
			now.append(at(float(i) / n, TAU * k / m))
		if last:
			for k in m:
				var b := (k + 1) % m
				sum += last[k].dot(now[k].cross(now[b])) + last[k].dot(now[b].cross(last[b]))
		last = now
	return absf(sum) / 6.0


static func _round(x: float) -> float:                       # 0 to 1 along a quarter of a circle
	var q := 1.0 - clampf(x, 0.0, 1.0)
	return sqrt(1.0 - q * q)


## A place on its skin. t: 0 the middle of its underside .. 1 the middle of its top (ROLL: from one end to the other). a: round it
func at(t: float, a: float) -> Vector3:
	match as_:
		MOON:
			var c := 0.42                                        # seen from there, in parts of how deep it is; x in parts of how wide
			for tip: float in [atan2(-c, 1.0), atan2(-c, -1.0)]:    # one row of corners runs exactly to each tip
				if absf(angle_difference(a, tip)) < PI / SPOKES[MOON]:
					a = tip
			var d := Vector2(cos(a), sin(a))
			var fold := c / maxf(-d.y, 0.0001)
			var arc := -d.y * c + sqrt(maxf(d.y * d.y * c * c + 1.0 - c * c, 0.0))
			var far := pow(pow(fold, -24.0) + pow(arc, -24.0), -1.0 / 24.0) if d.y < 0.0 else arc
			var q := d * far * sin(PI * t) + Vector2(0, c)
			var y := moon(q)
			return Vector3(q.x * wide, y.x if t < 0.5 else y.y, (q.y - 0.45) * deep)
		BAG:
			var phi := PI * t
			var r := pow(sin(phi), 0.80)
			var y := maxf(0.0, (1.0 - cos(phi)) * 0.5 - 0.05) / 0.95
			var knot := 0.15 * (1.0 - smoothstep(0.975, 1.0, t))
			if t > 0.8:
				r = maxf(r, knot)
			r *= 1.0 - pleats(y) * (0.5 + 0.5 * cos(folds * a + y * 2.0))
			return Vector3(cos(a) * r * wide, (y * 0.93 + 0.07 * smoothstep(0.90, 1.0, t)) * high, sin(a) * r * deep)
		ROLL:
			var s := clampf((t - 0.10) / 0.80, 0.0, 1.0) * 2.0 - 1.0
			var end := 1.0
			var out := 0.0
			if t < 0.10 or t > 0.90:
				var q := clampf((t if t < 0.5 else 1.0 - t) / 0.10, 0.0, 1.0)
				end = sin(q * PI * 0.5)
				out = (1.0 - q) * 0.22 * deep * signf(t - 0.5)
			return Vector3(s * (wide - deep * 0.22) + out, maxf(0.0, (0.5 + 0.5 * sin(a) * end - 0.04) / 0.96) * high, cos(a) * end * deep)
	if as_ == BALL:
		var up := -cos(PI * t)
		var q := pow(sin(PI * t), lerpf(0.55, 0.88, clampf(high / maxf(deep, 0.001) - 0.5, 0.0, 1.0)))      # the flatter, the steeper its edge
		q *= 1.0 + 0.030 * sin(3.0 * a + 1.0 + t * 2.0) + 0.022 * sin(5.0 * a + t * 5.0)
		if wall > 0.0:                                       # nobody shaped it, it broke off: `wall` how ragged (here it is no dough), `folds` which one
			var wild := wall / 0.02
			q *= 1.0 + wild * (0.17 * sin(2.0 * a + folds) + 0.15 * sin(3.0 * a + folds * 2.3 + t * 6.0) + 0.13 * sin(5.0 * a - folds * 1.7 + t * 9.0))
			up *= 1.0 + wild * (0.22 * sin(2.0 * a + folds * 3.1) + 0.18 * sin(3.0 * a - folds * 0.9)) * sin(PI * t)
		return Vector3(cos(a) * q * wide, maxf(0.0, (0.5 + 0.5 * up - 0.03) / 0.97) * high, sin(a) * q * deep)
	var k := sin(PI * t)
	var thick := high * 0.5 * pow(maxf(1.0 - pow(k, 5.0), 0.0), 0.5)
	return Vector3(cos(a) * k * wide, high * 0.5 + (thick if t > 0.5 else -thick), sin(a) * k * deep)


static func pleats(y: float) -> float:
	return 0.20 * smoothstep(0.34, 0.90, y)


## MOON: how high its underside and its top are there. q: x -1 to 1 along the fold, y 0 the fold .. 1 the edge
func moon(q: Vector2) -> Vector2:
	var e := 1.0 - q.length()
	var g := _round(q.y / 0.30)
	var w := seam / deep
	var full := pow(smoothstep(w * 0.8, w + 0.50, e), 0.75)
	var rim := wall * 2.1 * _round(e / 0.045 + 0.10) * (1.0 + 0.34 * cos(folds * atan2(q.y, q.x)) * smoothstep(w * 1.5, w * 0.7, e))
	var low := high * 0.10 * (1.0 - full)
	var half := high * 0.34
	return Vector2(lerpf(half, low, g), lerpf(half, low + rim + high * full * 0.96, g))


## its closed body for the knife, on every device the same
func lump() -> Lump:
	var l := Lump.new()
	var n: int = RINGS[as_]
	var m: int = SPOKES[as_]
	l.p.append(at(0.0, 0.0))
	for i in range(1, n):
		for k in m:
			l.p.append(at(float(i) / n, TAU * k / m))
	l.p.append(at(1.0, 0.0))
	var end := l.p.size() - 1
	for k in m:
		var b := (k + 1) % m
		l.t.append_array([0, 1 + b, 1 + k])
		for i in n - 2:
			var o := 1 + i * m
			l.t.append_array([o + k, o + b, o + m + k, o + b, o + m + b, o + m + k])
		var o := 1 + (n - 2) * m
		l.t.append_array([o + k, o + b, end])
	l.weigh()
	if l.volume < 0.0:
		for i in range(0, l.t.size(), 3):
			var s := l.t[i + 1]
			l.t[i + 1] = l.t[i + 2]
			l.t[i + 2] = s
		l.weigh()
	var sum := PackedVector3Array()
	sum.resize(l.p.size())
	for i in range(0, l.t.size(), 3):
		var c := (l.p[l.t[i + 1]] - l.p[l.t[i]]).cross(l.p[l.t[i + 2]] - l.p[l.t[i]])
		for j in 3:
			sum[l.t[i + j]] += c
	for i in sum.size():
		l.n.append(sum[i].normalized())
		l.uv.append(Vector2(0.5, 0.25))
	return l


## The same body as it goes from the open sheet to the closed one, for dough/turnover_open.gdshader: in CUSTOM0 is where each of its places lies on the open
## sheet, `r` wide. w: 1 on the half that is laid over the other
func opened(r: float) -> ArrayMesh:
	var l := lump()
	var n: int = RINGS[as_]
	var m: int = SPOKES[as_]
	var far := PackedFloat32Array([0.0])                     # BAG: how long the way is over its skin from the middle of its underside
	for i in range(1, n + 1):
		far.append(far[-1] + at((i - 1.0) / n, 0.3).distance_to(at(float(i) / n, 0.3)))
	var own := PackedFloat32Array()
	for j in l.p.size():
		var i := 0 if j == 0 else n if j == l.p.size() - 1 else 1 + (j - 1) / m
		var a := 0.0 if j == 0 or i == n else TAU * ((j - 1) % m) / m
		var p := l.p[j]
		if as_ == MOON:
			var over := i * 2 > n
			own.append_array([p.x, 0.0, p.z if not over else -0.90 * deep - p.z, float(over)])
		else:
			var q := far[i] / far[-1] * r
			own.append_array([cos(a) * q, 0.0, sin(a) * q, far[i] / far[-1]])
	var arrays := l.to_mesh(Vector3.ZERO).surface_get_arrays(0)
	if arrays[Mesh.ARRAY_VERTEX].size() != l.p.size():
		return null
	arrays[Mesh.ARRAY_CUSTOM0] = own
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	out.custom_aabb = AABB(Vector3(-r, -0.01, -r) * 1.3, Vector3(r * 2.0, r + 0.02, r * 2.0) * 1.3)
	return out


func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("as_", as_)
	m.set_shader_parameter("size", Vector3(wide, high, deep))
	m.set_shader_parameter("wall", wall)
	m.set_shader_parameter("seam", seam)
	m.set_shader_parameter("folds", folds)
	m.set_shader_parameter("turns", turns)


func pack() -> PackedFloat32Array:
	return PackedFloat32Array([as_, wide, deep, high, wall, seam, folds, turns])


static func from(a: PackedFloat32Array) -> TurnoverForm:
	var f := TurnoverForm.new()
	if a.size() == 8 and Array(a).all(func(x: float) -> bool: return is_finite(x)):
		f.as_ = clampi(int(a[0]), 0, 4)
		f.wide = clampf(a[1], 0.004, 0.25)
		f.deep = clampf(a[2], 0.003, 0.25)
		f.high = clampf(a[3], 0.001, 0.25)
		f.wall = clampf(a[4], 0.0, 0.02)
		f.seam = clampf(a[5], 0.001, 0.03)
		f.folds = clampf(a[6], 1.0, 40.0)
		f.turns = clampf(a[7], 0.0, 6.0)
	return f
