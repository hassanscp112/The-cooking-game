class_name HouseThatcher
extends RefCounted
## The straw roof. It is one body, drawn round the corner in one go: from the ridge down its underside, round the cut eave and up its back again.
## Bundles lie in rows like scales, loose stalks stick out everywhere, hazel rods hold the ridge.

const FIRST := 3.0                                           # the corner's own lump ends here, the next ones follow
const LUMP := 1.2
const STEP := 0.12
static var _rows := []
static var _tuft: ArrayMesh


static func lumps(p: HousePlan, w: int) -> int:
	return maxi(int(round((p.long[w] + HousePlan.VERGE - FIRST) / LUMP)), 1)


## the cut through the roof: how far behind the wall's face, how high over the underside's line there, kind (0 under, 1 cut, 2 back, 3 over the ridge), how round at the corner
static func rows() -> Array:
	if not _rows.is_empty():
		return _rows
	var d := HousePlan.DEEP
	var t := HousePlan.STRAW / HousePlan.LEAN
	var mt := -HousePlan.OVER
	var mu := mt + 0.18
	for i in 9:
		_rows.append([lerpf(d + 0.02, mu + 0.06, i / 8.0), 0.0, 0, 0.07])
	_rows.append([mu + 0.012, 0.0, 0, 0.09])
	for i in 9:                                                # the cut: a thick round nose, not a board's edge
		var k: float = [0.05, 0.14, 0.28, 0.44, 0.60, 0.74, 0.86, 0.94, 0.985][i]
		var full := 0.030 * sin(k * PI)                            # it bellies out a little
		var shy := 0.055 * pow(maxf(k - 0.6, 0.0) / 0.4, 2.2) + 0.045 * pow(maxf(0.3 - k, 0.0) / 0.3, 2.0)      # and both its edges are worn round
		_rows.append([lerpf(mu, mt, k) - full * 0.8 + shy * 0.8, k * t - full * 0.5 + shy * (0.5 if k < 0.5 else -0.75), 1, lerpf(0.10, 0.28, k)])
	_rows.append([mt + 0.05, t - 0.016, 2, 0.30])
	var n := 40
	for i in n + 1:
		_rows.append([lerpf(mt + 0.11, d - 0.02, float(i) / n), t, 2, 0.33])
	for r: Array in [[d + 0.05, t - 0.04], [d + 0.12, t - 0.14], [d + 0.17, t - 0.27], [d + 0.18, t - 0.42], [d + 0.13, t - 0.56], [d + 0.03, -0.01]]:
		_rows.append([r[0], r[1], 3, 0.2])
	_rows.append(_rows[0].duplicate())                          # and there the ring is closed, corner on corner
	return _rows


## how far the bundles lift the straw's back at a place: x along, q up the slope
static func lift(p: HousePlan, w: int, x: float, q: float) -> float:
	var c := q / 0.44 + 0.22 * p.bumps.get_noise_2d(x * 2.3 + w * 40.0, 5.0) + 0.10 * p.bumps.get_noise_2d(x * 6.0 + w * 40.0, 9.0)
	var saw := 1.0 - fposmod(c, 1.0)
	return 0.030 * smoothstep(0.0, 0.16, 1.0 - saw) * saw + 0.032 * p.bumps.get_noise_2d(x * 0.8 + w * 60.0, q * 0.7) + 0.011 * p.bumps.get_noise_2d(x * 4.6 + w * 60.0, q * 1.6)


static func lump(p: HousePlan, pen: HousePen, rods: HousePen, w: int, k: int, came: Callable) -> Array:
	var cols := []                                             # [wall, how far between the corner's round and FIRST or -1, place along, turn of the corner]
	var l := p.long[w] + HousePlan.VERGE
	var end := k == lumps(p, w) and k > 0
	if k == 0:
		var n := 20
		for i in n:
			cols.append([0, 1.0 - float(i) / n, 0.0, 0.0])
		for i in 7:
			cols.append([0, -1.0, 0.0, i / 6.0])
		for i in n:
			cols.append([1, (i + 1.0) / n, 0.0, 1.0])
	else:
		var from := FIRST + (k - 1) * LUMP
		var to := l if end else FIRST + k * LUMP
		var xs := PackedFloat32Array()
		var n := int(ceil((minf(to, l - 0.13) - from) / STEP - 0.001))
		for i in n + 1:
			xs.append(minf(from + i * STEP, l - 0.13 if end else to))
		if not end:
			xs[-1] = to                                            # to the very number the next lump begins with
		if end:
			xs.append_array([l - 0.06, l - 0.022, l])
		if w == 0:
			xs.reverse()
		for x in xs:
			cols.append([w, 2.0, x, float(w)])
	var prof := rows()
	var wide := cols.size()
	var ghost := [cols[0], cols[wide - 1]]
	var first := pen.at.size()
	var when: float = came.call("straw%d_%d" % [w, k])
	var long_ := (HousePlan.DEEP + HousePlan.OVER) / HousePlan.LEAN
	var faces := pen.faces.size()
	for r: Array in prof:
		var m0: float = r[0]
		var q := (m0 + HousePlan.OVER) / HousePlan.LEAN
		var kind: int = r[2]
		pen.now = Vector2(when, HousePlan.T.cap + 6.0 if kind == 3 else HousePlan.T.straw + 2.0 + 58.0 * clampf(q / long_, 0.0, 1.0))
		for c: Array in cols:
			pen.dot(Vector3.ZERO, Vector3.UP, Vector2(0, q), Color(1, c[3], 0.5, 0.0 if kind == 1 else 1.0))
			_put(p, pen, pen.at.size() - 1, c, r, q, l)
	pen.net(first, wide, prof.size())
	pen.smoothed(first, faces)
	# where lumps meet, both must see the same slope: a strip beyond the seam is worked out as well, and only its slope is used
	for s in 2:
		var c: Array = ghost[s]
		if c[1] < 0.0 or end and absf(c[2] - l) < 0.001:
			continue
		var x: float = FIRST if c[1] == 1.0 else c[2]
		var i := 0 if s == 0 else wide - 1
		for j in prof.size():
			var q := (float(prof[j][0]) + HousePlan.OVER) / HousePlan.LEAN
			var a := _place(p, [c[0], 2.0, x - 0.06, c[3]], prof[j], q, l)
			var b := _place(p, [c[0], 2.0, x + 0.06, c[3]], prof[j], q, l)
			var jj := mini(j + 1, prof.size() - 1)
			var ii := maxi(j - 1, 0)
			var up := _place(p, [c[0], 2.0, x, c[3]], prof[jj], (float(prof[jj][0]) + HousePlan.OVER) / HousePlan.LEAN, l) - _place(p, [c[0], 2.0, x, c[3]], prof[ii], (float(prof[ii][0]) + HousePlan.OVER) / HousePlan.LEAN, l)
			var n := (b - a).cross(up).normalized()
			pen.side[first + j * wide + i] = n if c[0] == 1 else -n
	# and a lip reaches under the next lump: two bodies that only touch let a hair of light through
	for s in 2:
		if end or k > 0 and s != w:
			continue
		var i := 0 if s == 0 else wide - 1
		var lip := pen.at.size()
		for j in prof.size():
			var a := first + j * wide + i
			var q := (float(prof[j][0]) + HousePlan.OVER) / HousePlan.LEAN
			var under := _place(p, [cols[i][0], 2.0, FIRST + k * LUMP + 0.03, cols[i][3]], prof[j], q, 99.0) - pen.side[a] * 0.007
			pen.now = pen.when[a]
			for b in 2:
				pen.dot(under if (b == 0) == (s == 0) else pen.at[a], pen.side[a], pen.uv[a], pen.tint[a])
		pen.net(lip, 2, prof.size())
	for j in prof.size():
		for i in wide:
			var d := first + j * wide + i
			pen.tint[d].r = _free(p, pen.at[d], pen.side[d], prof[j][2])
	if end:
		var edge := PackedInt32Array()
		for j in prof.size():
			edge.append(first + j * wide + (0 if w == 0 else wide - 1))
		_verge(p, pen, w, edge, when, long_)
	_rods(p, rods, w, k, l, end, came)
	return _loose(p, w, k, l, end, when, long_)


static func _free(p: HousePlan, at: Vector3, n: Vector3, kind: int) -> float:
	if kind == 2 or kind == 3 and n.y > -0.2:
		return 1.0
	if kind == 1:
		return lerpf(0.55, 0.95, clampf((n.y + 0.9), 0.0, 1.0))
	return 0.42 if minf(at.x, at.z) < 0.0 else p.sky(at, n) * 0.85


static func _place(p: HousePlan, c: Array, r: Array, q: float, l: float) -> Vector3:
	var m: float = r[0]
	var kind: int = r[2]
	var round_: float = r[3]
	var w: int = c[0]
	var a: float = c[3] * PI * 0.5
	var out := Vector3(-sin(a), 0, -cos(a))
	var at: Vector3
	var x := 0.0
	if c[1] < 0.0:
		at = Vector3(m + round_, 0, m + round_) + out * round_
	else:
		x = c[2] if c[1] > 1.5 else FIRST if c[1] == 1.0 else lerpf(m + round_, FIRST, c[1])
		at = Vector3(x, 0, m) if w == 0 else Vector3(m, 0, x)
	at.y = p.straw_under(m) + r[1]
	var up := Vector3(out.x * 0.766, HousePlan.LEAN, out.z * 0.766)       # away from the slope
	var down := Vector3(out.x * HousePlan.LEAN, -0.766, out.z * HousePlan.LEAN)      # and along it
	var rises := 0.0
	var sags := 0.0
	if c[1] < 0.0:
		rises = lerpf(lift(p, 0, m + round_, q), lift(p, 1, m + round_, q), c[3])
		sags = lerpf(p.bumps.get_noise_2d((m + round_) * 1.4, 71.0), p.bumps.get_noise_2d((m + round_) * 1.4 + 33.0, 71.0), c[3])
	else:
		rises = lift(p, w, x, q)
		sags = p.bumps.get_noise_2d(x * 1.4 + w * 33.0, 71.0)
	if kind == 2:
		var cap := 0.045 * smoothstep(HousePlan.DEEP - 0.62, HousePlan.DEEP - 0.56, m + 0.05 * sags)      # the ridge has a second coat
		at += up * (rises * smoothstep(-0.02, 0.16, q) + cap)
	elif kind == 3:
		at += up * 0.045 * clampf(1.0 - (m - HousePlan.DEEP) / 0.12, 0.0, 1.0) + Vector3(0, 0.012 * sags, 0)
	elif kind == 0:
		at += up * 0.010 * p.bumps.get_noise_2d(x * 3.0 + w * 20.0, q * 3.0 + 40.0)
	at += down * 0.045 * sags * smoothstep(0.35, 0.0, q) * (1.0 if kind != 3 else 0.0)
	if c[1] > 1.5 and x > l - 0.07:                             # the edge at the gable is round too
		var e := (x - (l - 0.07)) / 0.07
		at += up * (-0.085 * e * e if kind == 2 or kind == 3 else 0.02 * e * e if kind == 0 else 0.0)
	return at


static func _put(p: HousePlan, pen: HousePen, i: int, c: Array, r: Array, q: float, l: float) -> void:
	var at := _place(p, c, r, q, l)
	pen.at[i] = at
	var w: int = c[0]
	var x := at.x if c[3] < 0.5 else at.z
	var b := p.luck(100 + int(c[3] > 0.5), int(floor(x / 0.21 + 0.5 * p.bumps.get_noise_2d(x, q))), int(floor(q / 0.44)))
	pen.tint[i].b = clampf(0.5 + (b - 0.5) * 0.7 + 0.35 * p.bumps.get_noise_2d(x * 0.6, q * 0.6 + w * 9.0), 0.0, 1.0) if r[2] != 0 else 0.35


## the gable's side of the straw: stalks that lie along the slope, seen from the side
static func _verge(p: HousePlan, pen: HousePen, w: int, edge: PackedInt32Array, when: float, long_: float) -> void:
	var n := HousePlan.wall(w).basis * Vector3(1, 0, 0)
	var flat := PackedVector2Array()                           # the very corners the body ends with, so the two can't come apart
	for i in edge:
		flat.append(Vector2(pen.at[i].z if w == 0 else pen.at[i].x, pen.at[i].y))
	var first := pen.at.size()
	for i in edge.size():
		var q := (flat[i].x + HousePlan.OVER) / HousePlan.LEAN
		var under := clampf((flat[i].y - p.straw_under(flat[i].x)) / (HousePlan.STRAW / HousePlan.LEAN), 0.0, 1.0)
		pen.now = Vector2(when, HousePlan.T.straw + 2.0 + 58.0 * clampf(q / long_, 0.0, 1.0))
		pen.dot(pen.at[edge[i]], n, Vector2(under * 0.55 - flat[i].y * 0.2, q - under * 0.2), Color(lerpf(0.55, 0.9, under), float(w), lerpf(0.3, 0.6, under), 1))
	# closed like a zip: one side of teeth is the underside from the eave up, the other goes round the cut and up the back. Whatever shape it has, no tooth is left out
	var low := 0
	while int(rows()[low + 1][2]) == 0:
		low += 1
	var high := low
	while low > 0 or high < edge.size() - 2:
		var a := low
		if low == 0 or high < edge.size() - 2 and flat[high + 1].x < flat[low - 1].x:
			high += 1
			_tooth(pen, first + low, first + high - 1, first + high, n)
		else:
			low -= 1
			_tooth(pen, first + a, first + high, first + low, n)


static func _tooth(pen: HousePen, a: int, b: int, c: int, n: Vector3) -> void:
	if (pen.at[c] - pen.at[a]).cross(pen.at[b] - pen.at[a]).dot(n) > 0.0:
		pen.faces.append_array([a, b, c])
	else:
		pen.faces.append_array([a, c, b])


## long hazel rods that hold the ridge's coat, all of them along it. Never crossed ones
static func _rods(p: HousePlan, pen: HousePen, w: int, k: int, l: float, end: bool, came: Callable) -> void:
	for side in ([0, 1] if k == 0 else [w]):
		var from := 0.0 if k == 0 else FIRST + (k - 1) * LUMP
		var to := FIRST if k == 0 else l - 0.05 if end else from + LUMP
		for j in 2:
			var m: float = HousePlan.DEEP - [0.47, 0.20][j]
			var r := [m, HousePlan.STRAW / HousePlan.LEAN, 2, 0.33]
			var q := (m + HousePlan.OVER) / HousePlan.LEAN
			var pts := PackedVector3Array()
			var many := maxi(int((to - from) / 0.2), 2)
			for i in many + 1:
				var c := [side, 2.0, lerpf(maxf(from, m + 0.42), to, float(i) / many), float(side)]
				var out := Vector3(0, 0, -1) if side == 0 else Vector3(-1, 0, 0)
				pts.append(_place(p, c, r, q, 99.0) + (out * 0.766 + Vector3.UP * HousePlan.LEAN) * 0.004)
			pen.now = Vector2(came.call("holds%d_%d_%d" % [side, k, j]), HousePlan.T.cap + 8.0)
			HouseCarpenter.pole(p, pen, pts, 0.016, 0.014, 7000 + side * 50 + j, 5, 0.5, 0.0, end)


static func tuft() -> ArrayMesh:
	if _tuft == null:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var pen := HousePen.new()
		for i in 9:
			var x := r.randf_range(-0.045, 0.045)
			var z := r.randf_range(-0.004, 0.004)
			var a := r.randf_range(-0.16, 0.16)
			var long_ := r.randf_range(0.13, 0.26)
			var w := r.randf_range(0.0022, 0.0040)
			var lifts := r.randf_range(0.01, 0.055)
			var first := pen.at.size()
			var tone := r.randf()
			pen.dot(Vector3(x - w, 0, z), Vector3(0, 0, 1), Vector2(tone, 0), Color.WHITE)
			pen.dot(Vector3(x + w, 0, z), Vector3(0, 0, 1), Vector2(tone, 0), Color.WHITE)
			pen.dot(Vector3(x + a * long_ + w * 0.5, long_, z + lifts), Vector3(0, 0, 1), Vector2(tone, 1), Color.WHITE)
			pen.three(first, first + 1, first + 2)
		_tuft = ArrayMesh.new()
		_tuft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pen.arrays())
	return _tuft


## loose stalks over the whole back and along the cut eave: their places, and the four numbers each of them carries
static func _loose(p: HousePlan, w: int, k: int, l: float, end: bool, when: float, long_: float) -> Array:
	var all := PackedFloat32Array()
	var t := HousePlan.STRAW / HousePlan.LEAN
	for side in ([0, 1] if k == 0 else [w]):
		var from := 0.0 if k == 0 else FIRST + (k - 1) * LUMP
		var to := FIRST if k == 0 else l if end else from + LUMP
		var id: int = 200 + int(side) * 50 + k
		var many := int((to - from) * 78.0)
		for i in many:
			var at_eave := i % 3 == 0
			var q := 0.02 + 0.05 * p.luck(id, i, 1) if at_eave else long_ * p.luck(id, i, 1)
			var m := q * HousePlan.LEAN - HousePlan.OVER
			var x := lerpf(maxf(from, -HousePlan.OVER - 0.05), to, p.luck(id, i, 2)) if k > 0 else lerpf(-HousePlan.OVER, FIRST, p.luck(id, i, 2))
			if x < m + 0.25:
				continue
			var c := [side, 2.0, x, float(side)]
			var deep_ := p.luck(id, i, 6) if at_eave and i % 2 == 0 else 1.0     # how high in the cut
			var at := _place(p, c, [m, t, 2, 0.33] if deep_ == 1.0 else [lerpf(-HousePlan.OVER + 0.18, -HousePlan.OVER, deep_) + 0.02, deep_ * t, 1, 0.2], q, l)
			var out := Vector3(0, 0, -1) if side == 0 else Vector3(-1, 0, 0)
			var up := out * 0.766 + Vector3.UP * HousePlan.LEAN
			var down := (out * HousePlan.LEAN - Vector3.UP * 0.766)
			down = down.rotated(up, (p.luck(id, i, 3) - 0.5) * 0.5)
			var b := Basis(down.cross(up).normalized(), down, up) * lerpf(0.7, 1.25, p.luck(id, i, 4))
			at -= down * (0.09 if at_eave else 0.0) + up * 0.006
			all.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z,
					when, HousePlan.T.straw + 4.0 + 58.0 * clampf(q / long_, 0.0, 1.0), p.luck(id, i, 5), 1.0])
	return [all]
