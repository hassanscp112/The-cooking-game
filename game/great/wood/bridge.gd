class_name ForestBridge
extends MeshInstance3D
## A bridge of the forest road: split planks over two logs, a log along each side so that no wheel slips off, and a rail on posts. Grey old wood, moss where nobody treads.
## Posts end under the rail and legs under the beams, so that nowhere one piece of wood runs across another.
const HALF := 1.75                                           # half as wide as its planks are long
var deck := PackedVector3Array()                             # its middle, every metre

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _u := PackedVector2Array()
var _c := PackedColorArray()
var _r := RandomNumberGenerator.new()
var _long := PackedFloat32Array([0.0])


## way: the road's own points over the water. ground: how high the bed is at a place
func make(way: PackedVector3Array, paint: ShaderMaterial, ground: Callable, luck: int) -> void:
	deck = way
	_r.seed = luck
	position = way[0]
	for i in way.size() - 1:
		_long.append(_long[i] + way[i].distance_to(way[i + 1]))
	var all := _long[-1]
	var d := -0.35
	while d < all + 0.35:
		var w := _r.randf_range(0.19, 0.31)
		_plank(d + w * 0.5, w - _r.randf_range(0.006, 0.022))
		d += w
	for side: float in [-1.0, 1.0]:
		_log(side * 1.12, -0.24, 0.15, -0.9, all + 0.9, 0.55)                 # a beam under the planks
		_log(side * 1.52, 0.10, 0.095, -0.2, all + 0.2, 0.75)                 # and a log on them
		var n := maxi(2, roundi(all / 2.6))
		for i in n + 1:
			_post(all * i / n, side * 1.66, -0.30, 1.0, 0.06)
		_log(side * 1.66, 1.03, 0.055, -0.35, all + 0.35, 0.15)
		for i in range(1, roundi(all / 3.4)):
			var far := all * i / roundi(all / 3.4) + 0.5
			var p := position + at(far) * Vector3(side * 1.12, 0, 0)
			var low: float = ground.call(Vector2(p.x, p.z)) - p.y - 0.5
			if low < -0.7:
				_post(far, side * 1.12, low, -0.30, 0.11)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_COLOR] = _c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = m
	material_override = paint
	extra_cull_margin = 2.0
	visibility_range_end = 200.0


## where one is after so many metres: x to the right, y up from the planks, z back
func at(far: float) -> Transform3D:
	var i := clampi(_long.bsearch(far) - 1, 0, deck.size() - 2)
	var p := deck[i].lerp(deck[i + 1], (far - _long[i]) / maxf(_long[i + 1] - _long[i], 0.01)) - position
	var a := deck[maxi(i - 1, 0)]
	var b := deck[mini(i + 2, deck.size() - 1)]
	return Transform3D(Basis.looking_at(b - a, Vector3.UP), p)


## how high its planks are here, and how far from its middle; x NAN: not on it
func under(p: Vector2, wide := HALF) -> Vector2:
	var o := Vector2(NAN, wide)
	for i in deck.size() - 1:
		var a := Vector2(deck[i].x, deck[i].z)
		var b := Vector2(deck[i + 1].x, deck[i + 1].z)
		var t := (p - a).dot(b - a) / (b - a).length_squared()
		var off := absf((p - a).cross((b - a).normalized()))
		if t >= 0.0 and t <= 1.0 and off < o.y:                  # in a bend more than one piece is beside it
			o = Vector2(lerpf(deck[i].y, deck[i + 1].y, t), off)
	return o


func _plank(far: float, w: float) -> void:
	var t := at(far)
	t.basis = t.basis.rotated(t.basis.y, _r.randf_range(-0.018, 0.018)).rotated(t.basis.z, _r.randf_range(-0.012, 0.012))
	t.origin += t.basis.y * _r.randf_range(-0.012, 0.006)
	var l := -HALF - _r.randf_range(-0.07, 0.09)
	var r := HALF + _r.randf_range(-0.07, 0.09)
	var h := w * 0.5
	var shape := [Vector2(-h, -0.075), Vector2(-h, -0.014), Vector2(-h + 0.014, 0.0), Vector2(h - 0.014, 0.0), Vector2(h, -0.014), Vector2(h, -0.075)]      # z, y
	var u := _r.randf() * 4.0
	var v := _r.randf() * 9.0
	var bright := _r.randf_range(0.80, 1.0)
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		var steps := 3 if i == 2 else 1
		for k in steps:
			var x0 := lerpf(l, r, float(k) / steps)
			var x1 := lerpf(l, r, float(k + 1) / steps)
			var moss := func(x: float) -> float: return 0.62 * smoothstep(1.25, 1.75, absf(x)) * bright
			_quad(t, Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x),
				Vector2(u + a.x, v + x0), Vector2(u + a.x, v + x1), Vector2(u + b.x, v + x1), Vector2(u + b.x, v + x0), bright, moss.call(x0), moss.call(x1))
	for e: float in [l, r]:                                       # the cut ends
		for i in range(1, shape.size() - 1):
			var c := [Vector3(e, shape[0].y, shape[0].x), Vector3(e, shape[i].y, shape[i].x), Vector3(e, shape[i + 1].y, shape[i + 1].x)]
			if e > 0.0:
				c.reverse()
			_tri(t, c, bright * 0.8)


## a round piece of wood that lies along the bridge
func _log(x: float, y: float, r: float, from: float, to: float, moss: float) -> void:
	var n := maxi(2, roundi((to - from) / 1.3))
	var rings := []
	var turn := _r.randf() * 5.0
	for i in n + 1:
		var far := lerpf(from, to, float(i) / n)
		var t := at(far)
		if far < 0.0 or far > _long[-1]:
			t.origin -= t.basis.z * (far if far < 0.0 else far - _long[-1])
		rings.append([t, r * (1.0 + 0.10 * sin(far * 1.7 + turn) - 0.08 * i / n), far])
	_tube(rings, x, y, moss, true)


func _post(far: float, x: float, from: float, to: float, r: float) -> void:
	var t := at(far)
	var u := Transform3D(Basis(Vector3(t.basis.x.x, 0, t.basis.x.z).normalized(), Vector3.UP, Vector3(t.basis.z.x, 0, t.basis.z.z).normalized()), t * Vector3(x, 0, 0))
	var up := Transform3D(Basis(u.basis.x, u.basis.z, -u.basis.y), Vector3.ZERO)      # the tube's length goes up
	var rings := []
	for i in 3:
		var q := up
		q.origin = u.origin + Vector3(0, lerpf(from, to, i / 2.0), 0)
		rings.append([q, r * (1.06 - 0.07 * i), lerpf(from, to, i / 2.0)])
	_tube(rings, 0.0, 0.0, 0.35, false)


func _tube(rings: Array, x: float, y: float, moss: float, lies: bool) -> void:
	const SIDES := 8
	var u := _r.randf() * 3.0
	var bright := _r.randf_range(0.78, 0.95)
	for i in rings.size() - 1:
		for s in SIDES:
			var p := []
			var uv := []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var ring: Array = rings[i + c.x]
				var w := TAU * (s + c.y) / SIDES
				p.append(ring[0] * Vector3(x + cos(w) * ring[1], y + sin(w) * ring[1], 0))
				uv.append(Vector2(u + (s + c.y) * ring[1] * TAU / SIDES, ring[2] + u))
			var top := maxf(sin(TAU * (s + 0.5) / SIDES), 0.0) if lies else 0.25
			_quad(Transform3D(), p[0], p[1], p[2], p[3], uv[0], uv[1], uv[2], uv[3], bright, moss * top, moss * top)
	for e in 2:                                                   # its cut faces
		var ring: Array = rings[0 if e == 0 else -1]
		for s in range(1, SIDES - 1):
			var c := []
			for k: int in [0, s, s + 1]:
				c.append(ring[0] * Vector3(x + cos(TAU * k / SIDES) * ring[1], y + sin(TAU * k / SIDES) * ring[1], 0))
			if e == 0:
				c.reverse()
			_tri(Transform3D(), c, bright * 0.85)


func _quad(t: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, free: float, m0: float, m1: float) -> void:
	var p := [t * a, t * b, t * c, t * d]
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for k: int in [0, 1, 2, 0, 2, 3]:
		_v.append(p[k])
		_n.append(n)
		_u.append([ua, ub, uc, ud][k])
		_c.append(Color(free, m1 if k == 1 or k == 2 else m0, 0, 1))


func _tri(t: Transform3D, c: Array, free: float) -> void:
	var p := [t * c[0], t * c[1], t * c[2]]
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for k in 3:
		_v.append(p[k])
		_n.append(n)
		_u.append(Vector2(c[k].z + c[k].x, c[k].y) * 1.5)
		_c.append(Color(free * 0.9, 0.0, 0, 1))
