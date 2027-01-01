class_name Letters
## Letters rolled out of dough, like in alphabet soup: every stroke is a little roll, and they are pressed together where they meet.
## `of("C")` gives the mesh: 1 high, lying flat with its top towards +Y of its own page and its thickness towards +Z. `wide("C")` its width.

const R := 0.118                         # how thick a roll is, half
const ROUND := 18                         # corners round a roll
static var _kept := {}

## strokes: points on the page, x to the right, y up. "o" at the end of a stroke closes it
static func _strokes(c: String) -> Array:
	var bow := func(x: float, y: float, rx: float, ry: float, from: float, to: float, n := 12) -> Array:
		return range(n + 1).map(func(i: int) -> Vector2:
			var a := deg_to_rad(lerpf(from, to, float(i) / n))
			return Vector2(x + cos(a) * rx, y + sin(a) * ry))
	match c:
		"C": return [bow.call(0.45, 0.5, 0.34, 0.39, 52, 308)]
		"O": return [bow.call(0.46, 0.5, 0.35, 0.39, 90, 450, 16)]
		"K": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.68, 0.90), Vector2(0.42, 0.62), Vector2(0.14, 0.42)], [Vector2(0.33, 0.56), Vector2(0.50, 0.34), Vector2(0.72, 0.10)]]
		"J": return [[Vector2(0.50, 0.90), Vector2(0.51, 0.6), Vector2(0.50, 0.36)] + bow.call(0.30, 0.33, 0.20, 0.23, 0, -150, 7)]
		"I": return [[Vector2(0.12, 0.90), Vector2(0.13, 0.5), Vector2(0.12, 0.10)]]
		"N": return [[Vector2(0.12, 0.10), Vector2(0.12, 0.5), Vector2(0.12, 0.88)], [Vector2(0.12, 0.88), Vector2(0.38, 0.50), Vector2(0.64, 0.12)], [Vector2(0.64, 0.12), Vector2(0.64, 0.5), Vector2(0.64, 0.90)]]
		"S": return [bow.call(0.36, 0.69, 0.25, 0.20, 25, 270, 9) + bow.call(0.36, 0.295, 0.27, 0.195, 90, -155, 9).slice(1)]
		"E": return [[Vector2(0.56, 0.89), Vector2(0.30, 0.90), Vector2(0.13, 0.89)], [Vector2(0.12, 0.89), Vector2(0.12, 0.5), Vector2(0.12, 0.11)], [Vector2(0.13, 0.11), Vector2(0.32, 0.10), Vector2(0.58, 0.11)], [Vector2(0.14, 0.51), Vector2(0.30, 0.52), Vector2(0.48, 0.51)]]
		"T": return [[Vector2(0.10, 0.88), Vector2(0.38, 0.90), Vector2(0.66, 0.88)], [Vector2(0.38, 0.86), Vector2(0.38, 0.5), Vector2(0.37, 0.10)]]
		"G": return [bow.call(0.45, 0.5, 0.34, 0.39, 55, 330) + [Vector2(0.76, 0.46)], [Vector2(0.76, 0.46), Vector2(0.62, 0.47), Vector2(0.50, 0.46)]]
		"Q": return [bow.call(0.46, 0.5, 0.35, 0.39, 90, 450, 16), [Vector2(0.52, 0.30), Vector2(0.66, 0.18), Vector2(0.84, 0.04)]]
		"U": return [[Vector2(0.12, 0.90), Vector2(0.12, 0.6), Vector2(0.12, 0.40)] + bow.call(0.38, 0.38, 0.26, 0.28, 180, 360, 9) + [Vector2(0.64, 0.42), Vector2(0.64, 0.6), Vector2(0.64, 0.90)]]
		"A": return [[Vector2(0.10, 0.10), Vector2(0.26, 0.5), Vector2(0.41, 0.90)], [Vector2(0.41, 0.90), Vector2(0.56, 0.5), Vector2(0.72, 0.10)], [Vector2(0.23, 0.33), Vector2(0.41, 0.34), Vector2(0.60, 0.33)]]
		"B": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.14, 0.89)] + bow.call(0.34, 0.70, 0.21, 0.19, 90, -90, 7) + [Vector2(0.14, 0.51)], [Vector2(0.16, 0.51)] + bow.call(0.36, 0.305, 0.25, 0.205, 90, -90, 7) + [Vector2(0.14, 0.10)]]
		"H": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.66, 0.90), Vector2(0.67, 0.5), Vector2(0.66, 0.10)], [Vector2(0.14, 0.50), Vector2(0.39, 0.52), Vector2(0.64, 0.51)]]
		"D": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.14, 0.89)] + bow.call(0.30, 0.50, 0.40, 0.39, 90, -90, 9) + [Vector2(0.14, 0.11)]]
		"L": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.11)], [Vector2(0.13, 0.11), Vector2(0.32, 0.10), Vector2(0.58, 0.12)]]
		"F": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.13, 0.89), Vector2(0.32, 0.90), Vector2(0.56, 0.89)], [Vector2(0.14, 0.51), Vector2(0.30, 0.52), Vector2(0.47, 0.51)]]
		"M": return [[Vector2(0.12, 0.10), Vector2(0.13, 0.5), Vector2(0.15, 0.89)], [Vector2(0.15, 0.89), Vector2(0.29, 0.62), Vector2(0.44, 0.36)], [Vector2(0.44, 0.36), Vector2(0.59, 0.62), Vector2(0.73, 0.89)], [Vector2(0.73, 0.89), Vector2(0.75, 0.5), Vector2(0.76, 0.10)]]
		"P": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.14, 0.89)] + bow.call(0.35, 0.66, 0.24, 0.23, 90, -90, 7) + [Vector2(0.14, 0.43)]]
		"Y": return [[Vector2(0.09, 0.90), Vector2(0.22, 0.70), Vector2(0.37, 0.50)], [Vector2(0.66, 0.90), Vector2(0.52, 0.70), Vector2(0.37, 0.50)], [Vector2(0.37, 0.50), Vector2(0.38, 0.30), Vector2(0.37, 0.10)]]
		"R": return [[Vector2(0.12, 0.90), Vector2(0.11, 0.5), Vector2(0.12, 0.10)], [Vector2(0.14, 0.89)] + bow.call(0.35, 0.68, 0.23, 0.21, 90, -90, 7) + [Vector2(0.14, 0.47)], [Vector2(0.34, 0.45), Vector2(0.50, 0.28), Vector2(0.64, 0.10)]]
		"W": return [[Vector2(0.10, 0.90), Vector2(0.18, 0.5), Vector2(0.27, 0.12)], [Vector2(0.27, 0.12), Vector2(0.38, 0.40), Vector2(0.49, 0.68)], [Vector2(0.49, 0.68), Vector2(0.60, 0.40), Vector2(0.71, 0.12)], [Vector2(0.71, 0.12), Vector2(0.80, 0.5), Vector2(0.88, 0.90)]]
	return []


static func wide(c: String) -> float:
	if c == " ":
		return 0.36
	var most := 0.0
	for s: Array in _strokes(c):
		for p: Vector2 in s:
			most = maxf(most, p.x)
	return most + R


static func of(c: String) -> ArrayMesh:
	if not _kept.has(c):
		_kept[c] = _roll(c)
	return _kept[c]


static func forget() -> void:
	_kept.clear()


static func _roll(c: String) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = c.unicode_at(0) * 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := Vector2(wide(c) * 0.5, 0.5)
	for s: Array in _strokes(c):
		var closed: bool = s[0].distance_to(s[-1]) < 0.01
		var n := s.size() - (1 if closed else 0)
		# rounded ends: two more rings, drawn in
		var rings := []
		for i in n:
			var before: Vector2 = s[(i - 1 + n) % n] if closed or i > 0 else s[0] * 2.0 - s[1]
			var after: Vector2 = s[(i + 1) % n] if closed or i < n - 1 else s[n - 1] * 2.0 - s[n - 2]
			var along := (after - before).normalized()
			var r := R * rng.randf_range(0.90, 1.10)
			if not closed and i == 0:
				rings.append([s[0] - along * r * 0.85, along, r * 0.35])
				rings.append([s[0] - along * r * 0.45, along, r * 0.82])
			rings.append([s[i], along, r])
			if not closed and i == n - 1:
				rings.append([s[i] + along * r * 0.45, along, r * 0.82])
				rings.append([s[i] + along * r * 0.85, along, r * 0.35])
		var m := rings.size()
		var gone := rng.randf()
		for i in (m if closed else m - 1):
			var a: Array = rings[i]
			var b: Array = rings[(i + 1) % m]
			var long: float = (b[0] - a[0]).length()
			for k in ROUND:
				var q := [_on(a, k, half), _on(a, k + 1, half), _on(b, k + 1, half), _on(b, k, half)]
				var uv := [Vector2(gone, float(k) / ROUND * 0.5), Vector2(gone, (k + 1.0) / ROUND * 0.5), Vector2(gone + long, (k + 1.0) / ROUND * 0.5), Vector2(gone + long, float(k) / ROUND * 0.5)]
				for j: int in [0, 2, 1, 0, 3, 2]:
					st.set_normal(q[j][1])
					st.set_uv(uv[j])
					st.add_vertex(q[j][0])
			gone += long
		if not closed:
			for e: Array in [[rings[0], -1.0], [rings[-1], 1.0]]:
				var mid: Vector2 = e[0][0] - half
				for k in ROUND:
					var p := [_on(e[0], k, half), _on(e[0], k + 1, half)]
					if e[1] < 0.0:
						p.reverse()
					var tip: Vector2 = e[0][1] * float(e[1])
					for v: Vector3 in [p[1][0], p[0][0], Vector3(mid.x, mid.y, 0) + Vector3(tip.x, tip.y, 0) * R * 0.1]:
						st.set_normal(Vector3(tip.x, tip.y, 0))
						st.set_uv(Vector2(0.1, 0.1))
						st.add_vertex(v)
	st.index()
	return st.commit()


## a corner of a ring, and which way it faces. The rolls are pressed a little flat
static func _on(ring: Array, k: int, half: Vector2) -> Array:
	var a := TAU * k / ROUND + 0.35
	var side := Vector2(-ring[1].y, ring[1].x)
	var out := Vector3(side.x * cos(a), side.y * cos(a), sin(a))
	var r: float = ring[2]
	var p: Vector2 = ring[0] - half
	return [Vector3(p.x, p.y, 0) + Vector3(out.x * r, out.y * r, out.z * r * 0.72), out]
