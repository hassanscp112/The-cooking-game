class_name Rings
## A slice of onion is not a disc but rings that only lie in each other. Raw they hold, soft they slide apart, and whoever stirs scatters them.
## Made on another core out of the slice's own outline, half slices too: then they are arcs. The shader moves each by itself (UV2.x is its number, UV2.y
## 0 at its inner edge and 1 at its outer one), see soft.gdshaderinc.

const AT := [0.0, 0.27, 0.42, 0.57, 0.71, 0.85, 1.0]        # where one ends and the next begins, from the middle out: as on the picture of its inside
const ROUND := 26
const THIN := 0.018              # a thicker piece is no slice

## is this piece a slice right across its rings? `a`: the axis it is thinnest along
static func can(food: Food, a: Vector3, half: float) -> bool:
	return Nature.of(food.kind).rings and food.form == Basis() and half * 2.0 < THIN and absf(a[Foods.ALL[food.kind].axis]) > 0.94 and food.lump != Foods.whole(food.kind)


## arrays for a mesh around `at`, or an empty array: its middle is not in it
static func make(l: Lump, at: Vector3, axis: int, spine: Array, from: float, to: float) -> Array:
	var x := (axis + 1) % 3
	var z := (axis + 2) % 3
	var t := clampf((l.middle[axis] - from) / maxf(to - from, 0.001), 0.0, 1.0) * (spine.size() - 1.0)
	var s: Vector3 = (spine[int(t)] as Vector3).lerp(spine[mini(int(t) + 1, spine.size() - 1)], fposmod(t, 1.0))
	var mid := Vector3.ZERO
	mid[axis] = l.middle[axis]
	# the spine gives x and z of an upright food, x and y of one that lies
	if axis == 1:
		mid.x = s.x
		mid.z = s.y
	else:
		mid.x = s.x
		mid.y = s.y
	var tops := [PackedFloat32Array(), PackedFloat32Array()]      # how far the upper and the lower face reach, for every direction
	var high := [0.0, 0.0]
	var n_ := [0, 0]
	for side in 2:
		tops[side].resize(ROUND)
	var skin: Array[Vector2] = []
	var near := PackedFloat32Array()
	skin.resize(ROUND)
	near.resize(ROUND)
	near.fill(9.0)
	for i in range(0, l.t.size(), 3):
		var c := [l.t[i], l.t[i + 1], l.t[i + 2]]
		if l.uv[c[0]].x > -0.5:
			for k: int in c:
				var v := l.p[k] - mid
				var a := atan2(v[z], v[x])
				var w := posmod(roundi(a / TAU * ROUND), ROUND)
				var off := absf(angle_difference(a, TAU * w / ROUND))
				if off < near[w]:
					near[w] = off
					skin[w] = l.uv[k]
			continue
		var up: float = l.n[c[0]][axis]
		if absf(up) < 0.85:
			continue
		var side := 0 if up > 0.0 else 1
		for k: int in c:
			high[side] += l.p[k][axis]
			n_[side] += 1
		for k in 3:
			var a := Vector2(l.p[c[k]][x] - mid[x], l.p[c[k]][z] - mid[z])
			var b := Vector2(l.p[c[(k + 1) % 3]][x] - mid[x], l.p[c[(k + 1) % 3]][z] - mid[z])
			for w in ROUND:
				var d := Vector2.from_angle(TAU * w / ROUND)
				var p := d.cross(a)
				var q := d.cross(b)
				if (p < 0.0) == (q < 0.0) or absf(p - q) < 1e-9:
					continue
				var r := a.lerp(b, p / (p - q)).dot(d)
				if r > tops[side][w]:
					tops[side][w] = r
	if n_[0] == 0 or n_[1] == 0:
		return []
	high[0] /= n_[0]
	high[1] /= n_[1]
	var open := 0
	for w in ROUND:
		open += 1 if minf(tops[0][w], tops[1][w]) > 0.006 else 0
	if open < ROUND * 0.4:
		return []
	var wide := 0.0
	for w in ROUND:
		wide = maxf(wide, tops[0][w])
	var at_: Array = AT if wide > 0.018 else [0.0, 0.34, 0.62, 1.0]
	var o := {v = PackedVector3Array(), n = PackedVector3Array(), u = PackedVector2Array(), r = PackedVector2Array(), i = PackedInt32Array()}
	var place := func(w: int, f: float, side: int) -> Vector3:
		var d := Vector2.from_angle(TAU * (w % ROUND) / ROUND) * float(tops[side][w % ROUND]) * f
		var v := mid
		v[x] += d.x
		v[z] += d.y
		v[axis] = high[side]
		return v - at
	var up := Vector3.ZERO
	up[axis] = 1.0
	for ring in at_.size() - 1:
		var a: float = at_[ring]
		var b: float = at_[ring + 1]
		for w in ROUND:
			var ok := minf(tops[0][w], tops[1][w]) > 0.006
			var next := minf(tops[0][(w + 1) % ROUND], tops[1][(w + 1) % ROUND]) > 0.006
			if not ok or not next:
				continue
			var d := Vector2.from_angle(TAU * (w + 0.5) / ROUND)
			var out_ := Vector3.ZERO
			out_[x] = d.x
			out_[z] = d.y
			var along := Vector3.ZERO
			along[x] = -d.y
			along[z] = d.x
			_quad(o, place.call(w, a, 0), place.call(w + 1, a, 0), place.call(w + 1, b, 0), place.call(w, b, 0), up, ring)
			_quad(o, place.call(w, a, 1), place.call(w + 1, a, 1), place.call(w + 1, b, 1), place.call(w, b, 1), -up, ring)
			var u0 := skin[w]
			var u1 := skin[(w + 1) % ROUND]
			if absf(u0.x - u1.x) > 0.5:
				u1.x = u0.x
			var last: bool = ring == at_.size() - 2
			_quad(o, place.call(w, b, 0), place.call(w + 1, b, 0), place.call(w + 1, b, 1), place.call(w, b, 1), out_, ring, u0 if last else Vector2(-1, 0), u1 if last else Vector2(-1, 0), Vector2.ONE)
			if a > 0.0:
				_quad(o, place.call(w, a, 0), place.call(w + 1, a, 0), place.call(w + 1, a, 1), place.call(w, a, 1), -out_, ring, Vector2(-1, 0), Vector2(-1, 0), Vector2.ZERO)
			if minf(tops[0][posmod(w - 1, ROUND)], tops[1][posmod(w - 1, ROUND)]) <= 0.006:      # where a half slice was cut
				_quad(o, place.call(w, a, 0), place.call(w, b, 0), place.call(w, b, 1), place.call(w, a, 1), -along, ring)
			if minf(tops[0][(w + 2) % ROUND], tops[1][(w + 2) % ROUND]) <= 0.006:
				_quad(o, place.call(w + 1, a, 0), place.call(w + 1, b, 0), place.call(w + 1, b, 1), place.call(w + 1, a, 1), along, ring)
	var m := []
	m.resize(Mesh.ARRAY_MAX)
	m[Mesh.ARRAY_VERTEX] = o.v
	m[Mesh.ARRAY_NORMAL] = o.n
	m[Mesh.ARRAY_TEX_UV] = o.u
	m[Mesh.ARRAY_TEX_UV2] = o.r
	m[Mesh.ARRAY_INDEX] = o.i
	return m


static func _quad(o: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ring: int, u0 := Vector2(-1, 0), u1 := Vector2(-1, 0), across := Vector2(0.0, 1.0)) -> void:
	var k: int = o.v.size()
	o.v.append_array([a, b, c, d])
	o.n.append_array([n, n, n, n])
	o.u.append_array([u0, u1, u1, u0])
	for y: float in [across.x, across.x, across.y, across.y]:
		o.r.append(Vector2(ring + 1, y))
	var turn := (b - a).cross(c - a).dot(n)
	if absf(turn) < 1e-12:
		turn = (c - a).cross(d - a).dot(n)
	o.i.append_array([k, k + 1, k + 2, k, k + 2, k + 3] if turn < 0.0 else [k, k + 2, k + 1, k, k + 3, k + 2])
