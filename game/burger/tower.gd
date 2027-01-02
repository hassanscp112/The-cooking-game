class_name Tower
extends RefCounted
## Food piled on food, as high as anybody likes. The lowest piece stands on the table or lies in the pan and is a thing like any other;
## everything on it rides along. This only does the sums: how high each piece lies on what is under it, how the whole pile sways, and where
## it gives way. It knows no hands and no friends, see towers.gd.
##
## Everything here is seen from the top of the lowest piece: y up, zero where the first piece on it lies.

const CELL := 0.007
const N := 44                    # so many cells wide is the map of how high the pile is by now
const TILT := 0.16               # a piece lies this crooked at most

## one piece of the pile
class Layer:
	var id := 0
	var mass := 0.05
	var half := Vector3.ONE * 0.02     # half its size: along, up, across
	var mid := Vector3.ZERO            # its middle in its own space
	var turn := Basis()                # how it is turned
	var form: Form                     # its top and its underside
	var soft := 0.05                   # how much of its height gives way under a load
	var at := Vector2.ZERO             # where on the pile
	# what follows from all this:
	var y := 0.0                       # its middle, without the sway
	var thick := 1.0                   # pressed together by what lies on it
	var lean := Vector2.ZERO           # it lies crooked: its slope along x and z
	var rest := Vector2.ZERO           # the middle of what carries it
	var hold := 0.03                   # and how far that reaches
	var on := PackedInt32Array()       # what it lies on: places in `layers`, -1 is the lowest piece
	var over := PackedInt32Array()     # what lies on it, or on that, and so on
	var fall := 0.0                    # so far above its place it still is: it is coming down
	var speed := 0.0
	var open := 0.0                    # a lid that somebody lifts on one side to lay something under it, 0 to 1
	var way := Vector2.RIGHT           # the side that goes up
	var kept := 0.0                    # seconds until it falls shut by itself

## how high and how low a piece reaches in each cell, seen from its middle. Empty cells: -INF and INF
class Form:
	var n := 0                         # cells from its middle to its rim
	var up := PackedFloat32Array()
	var low := PackedFloat32Array()

	func _init(far: float) -> void:
		n = clampi(ceili(far / CELL), 1, N / 2 - 1)
		var w := 2 * n + 1
		up.resize(w * w)
		up.fill(-INF)
		low.resize(w * w)
		low.fill(INF)

	## a box or a disc, `long`: which way its first side points, `dome`: how much lower its top is at the rim than in the middle, 0 to 1
	static func plain(half: Vector3, long: Vector2, round_: bool, dome: float, belly := 0.0) -> Form:
		var f := Form.new(Vector2(half.x, half.z).length() if not round_ else maxf(half.x, half.z))
		var w := 2 * f.n + 1
		for z in w:
			for x in w:
				var d := Vector2(x - f.n, z - f.n) * CELL
				var q := Vector2(d.dot(long), d.dot(Vector2(-long.y, long.x))) / Vector2(half.x, half.z)
				var r := q.length() if round_ else maxf(absf(q.x), absf(q.y))
				if r <= 1.0:
					f.up[x + w * z] = half.y - dome * 2.0 * half.y * r * r * r
					f.low[x + w * z] = -half.y + belly * 2.0 * half.y * r * r * r
		return f

	## the net itself, turned as it lies there
	static func of(m: Mesh, t: Transform3D, far: float) -> Form:
		var f := Form.new(far)
		var w := 2 * f.n + 1
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx := PackedInt32Array() if a[Mesh.ARRAY_INDEX] == null else a[Mesh.ARRAY_INDEX] as PackedInt32Array
			for i in range(0, idx.size() if idx else v.size(), 3):
				var p := v[idx[i]] if idx else v[i]
				var q := v[idx[i + 1]] if idx else v[i + 1]
				var r := v[idx[i + 2]] if idx else v[i + 2]
				var d := (q.x - p.x) * (r.z - p.z) - (r.x - p.x) * (q.z - p.z)
				var flat := absf(d) < 1e-9
				for z in range(maxi(0, floori(minf(p.z, minf(q.z, r.z)) / CELL + f.n)), mini(w, ceili(maxf(p.z, maxf(q.z, r.z)) / CELL + f.n) + 1)):
					for x in range(maxi(0, floori(minf(p.x, minf(q.x, r.x)) / CELL + f.n)), mini(w, ceili(maxf(p.x, maxf(q.x, r.x)) / CELL + f.n) + 1)):
						var y := (p.y + q.y + r.y) / 3.0
						if not flat:
							var c := Vector2(x - f.n, z - f.n) * CELL
							var b := ((c.x - p.x) * (r.z - p.z) - (r.x - p.x) * (c.y - p.z)) / d
							var g := ((q.x - p.x) * (c.y - p.z) - (c.x - p.x) * (q.z - p.z)) / d
							if b < -0.02 or g < -0.02 or b + g > 1.02:
								continue
							y = p.y + b * (q.y - p.y) + g * (r.y - p.y)
						var k := x + w * z
						f.up[k] = maxf(f.up[k], y)
						f.low[k] = minf(f.low[k], y)
		return f

var base := 0                    # number of the lowest piece
var foot := Vector2(0.05, 0.05)  # half its size
var foot_form: Form              # its top, as seen from where the pile begins
var layers: Array[Layer] = []
var counted := -1                # so many there were when it got its name
var high := 0.0                  # of the whole pile
var sway := Vector2.ZERO         # how far its top is out of the middle
var sway_v := Vector2.ZERO
var bend := Vector2.ZERO         # and its belly the other way
var bend_v := Vector2.ZERO
var give := 0.0                  # how far it is pressed together right now, 0.1 is a tenth
var give_v := 0.0
var held := false                # by a cook
var calm := 0.0                  # seconds: it is being picked up. How a hand does that is nobody's fault, so it hardly sways from it
var _was := Vector3.INF
var _v := Vector3.ZERO
var _map := PackedFloat32Array()
var _who := PackedInt32Array()


static func _cell(x: float) -> int:
	return clampi(int(x / CELL + N * 0.5), 0, N - 1)


## all heights once more, from the bottom up. Do this whenever a piece came or went
func settle() -> void:
	for l in layers:
		l.over.clear()
		l.thick = 1.0
	for round_ in 2:                                           # first what lies on what, then how much that squeezes it
		_map.resize(N * N)
		_map.fill(-INF)
		_who.resize(N * N)
		_who.fill(-2)
		_print(-1, foot_form, Vector2.ZERO, 0.0, 1.0, Vector2.ZERO)
		high = 0.0
		for i in layers.size():
			_lay(i)
		if round_ == 0:
			for i in range(layers.size() - 1, -1, -1):
				for j in layers[i].on:
					if j >= 0:
						for k in layers[i].over + PackedInt32Array([i]):
							if not k in layers[j].over:
								layers[j].over.append(k)
			for l in layers:
				var load := 0.0
				for k in l.over:
					load += layers[k].mass
				l.thick = 1.0 - l.soft * (1.0 - exp(-load / 0.16))


## Piece number `i` comes down until it touches something
func _lay(i: int) -> void:
	var l := layers[i]
	var f := l.form
	var w := 2 * f.n + 1
	var cx := _cell(l.at.x) - f.n
	var cz := _cell(l.at.y) - f.n
	var most := -INF
	for z in range(maxi(0, -cz), mini(w, N - cz)):
		for x in range(maxi(0, -cx), mini(w, N - cx)):
			var low := f.low[x + w * z]
			if low < INF:
				most = maxf(most, _map[cx + x + N * (cz + z)] - low * l.thick)
	if most == -INF:                                           # nothing there at all: it hangs on the edge of the pile
		most = high + l.half.y * l.thick
	# what is near enough to touch: it sinks in a little there, and lies crooked if one side is higher
	var n := 0.0
	var s := 0.0
	var sx := 0.0
	var sz := 0.0
	var xx := 0.000001
	var zz := 0.000001
	var mid := Vector2.ZERO
	var m := 0.0
	var far := 0.0
	l.on.clear()
	for z in range(maxi(0, -cz), mini(w, N - cz)):
		for x in range(maxi(0, -cx), mini(w, N - cx)):
			var low := f.low[x + w * z]
			if low == INF:
				continue
			var k := cx + x + N * (cz + z)
			var gap := most - (_map[k] - low * l.thick)
			if gap > 0.012:
				continue
			var d := Vector2(x - f.n, z - f.n) * CELL
			s += gap
			n += 1.0
			sx -= d.x * gap
			sz -= d.y * gap
			xx += d.x * d.x
			zz += d.y * d.y
			if gap < 0.007:
				m += 1.0
				mid += d
				far += d.length_squared()
				if not _who[k] in l.on:
					l.on.append(_who[k])
	var touching := maxf(1.0, m)
	mid /= touching
	l.rest = l.at + mid
	l.hold = maxf(0.012, sqrt(maxf(0.0, far / touching - mid.length_squared()) * 2.0) + CELL * 0.5)
	l.lean = (Vector2(sx / xx, sz / zz) * 0.8).limit_length(TILT) if n > 3.0 else Vector2.ZERO
	if l.on.is_empty():
		l.on.append(i - 1)
	l.y = most - minf(0.0025, s / maxf(1.0, n) * 0.25)
	_print(i, f, l.at, l.y, l.thick, l.lean)
	high = maxf(high, l.y + l.half.y * l.thick)


## it is in the map now
func _print(i: int, f: Form, at: Vector2, y: float, thick: float, lean: Vector2) -> void:
	var w := 2 * f.n + 1
	var cx := _cell(at.x) - f.n
	var cz := _cell(at.y) - f.n
	for z in range(maxi(0, -cz), mini(w, N - cz)):
		for x in range(maxi(0, -cx), mini(w, N - cx)):
			var up := f.up[x + w * z]
			if up > -INF:
				var h := y + up * thick + lean.dot(Vector2(x - f.n, z - f.n) * CELL)
				var k := cx + x + N * (cz + z)
				if h > _map[k]:
					_map[k] = h
					_who[k] = i


## how high the pile is here
func top_at(p: Vector2) -> float:
	var h := _map[_cell(p.x) + N * _cell(p.y)] if _map else 0.0
	return h if h > -INF else 0.0


# ---------------------------------------------------------------- swaying

## how fast it sways: low and firm it shivers, high up it swings like a tree
func _quick() -> float:
	return 3.4 + 1.5 / (high + 0.055)


## one drawn frame. `at`: the top of the lowest piece in the world, y up
func frame(at: Transform3D, dt: float) -> void:
	if _was == Vector3.INF:
		_was = at.origin
	var v := (at.origin - _was) / maxf(dt, 0.0001)
	_was = at.origin
	var push := v - _v
	_v = v
	if push.length() > 4.0:                                    # it was put somewhere else, nobody carried it there
		push = Vector3.ZERO
	var feels := 1.0 - 0.85 * smoothstep(0.0, 0.3, calm)
	calm = maxf(0.0, calm - dt)
	var own := at.basis.inverse() * push * feels
	var pull := at.basis.inverse() * Vector3.DOWN * 9.8
	pull *= Vector3(feels, 1.0, feels)
	var tall := smoothstep(0.02, 0.30, high)
	sway_v -= Vector2(own.x, own.z) * (0.35 + 0.65 * tall)
	bend_v += Vector2(own.x, own.z) * 0.35 * tall
	give_v += clampf(own.y, -1.5, 1.5) * 0.9
	var to := heavy() * smoothstep(0.03, 0.35, high) * 0.8
	var w := _quick()
	var steps := clampi(ceili(dt / 0.006), 1, 24)
	var h := dt / steps
	for i in steps:
		sway_v += (-(sway - to) * w * w - sway_v * 2.0 * w * lerpf(0.16, 0.07, tall) + Vector2(pull.x, pull.z) * 0.8) * h
		sway += sway_v * h
		bend_v += (-bend * w * w * 6.0 - bend_v * 2.0 * w * 2.45 * 0.11) * h
		bend += bend_v * h
		give_v += (-give * 900.0 - give_v * 2.0 * 30.0 * 0.20) * h
		give += give_v * h
	give = clampf(give, -0.10, 0.30)
	var most := 0.02 + high * 0.8
	if sway.length() > most:
		sway = sway.limit_length(most)
		sway_v *= 0.5
	for l in layers:
		if l.fall > 0.0:
			l.speed += 9.8 * dt
			l.fall -= l.speed * dt
	if layers and layers[-1].open > 0.0:
		var lid := layers[-1]
		lid.kept -= dt
		if lid.kept <= 0.0:
			lid.open = move_toward(lid.open, 0.0, dt * 5.5)


## where the weight of all of it is, seen from the middle of the lowest piece
func heavy() -> Vector2:
	var s := Vector2.ZERO
	var m := 0.0
	for l in layers:
		s += l.at * l.mass
		m += l.mass
	return s / m if m > 0.0 else s


## so far a place this high is pushed aside by the sway, and how much it leans there
func shift(y: float) -> Array:
	var s := clampf(y / maxf(high, 0.02), 0.0, 1.2)
	var one := s * s * (3.0 - s) * 0.5
	var one_ := s * (6.0 - 3.0 * s) * 0.5
	var two := s * s * (1.0 - s) * 5.0
	var two_ := (2.0 * s - 3.0 * s * s) * 5.0
	return [sway * one + bend * two, (sway * one_ + bend * two_) / maxf(high, 0.06)]


## where piece number `i` is right now, seen from the top of the lowest
func place(i: int) -> Transform3D:
	var l := layers[i]
	var y := l.y * (1.0 - give * 0.8)
	var s := shift(l.y)
	var b := Basis(_tip(s[1] - l.lean * 0.9)) * l.turn
	var t := Transform3D(b, Vector3(l.at.x + s[0].x, y + maxf(l.fall, 0.0), l.at.y + s[0].y) - b * l.mid)
	return _swung(l, t) if l.open > 0.0 else t


const OPENS := 1.25              # radians, a lid that is quite open

## a lid stands up on its far edge, and a little away from there
func _swung(l: Layer, t: Transform3D) -> Transform3D:
	var k := smoothstep(0.0, 1.0, l.open)
	var out := Vector3(l.way.x, 0, l.way.y)
	var edge := t * l.mid - out * l.half.x * 0.92 - Vector3.UP * l.half.y * 0.8
	var turn := Basis(out.cross(Vector3.UP).normalized(), OPENS * k)
	return Transform3D(turn, edge - turn * edge - out * 0.022 * k + Vector3.UP * 0.012 * k) * t


## how high the pile is without its lid
func under_lid() -> float:
	if layers.is_empty():
		return 0.0
	var l := layers[-1]
	return maxf(0.0, l.y - l.half.y * l.thick)


## leans so that up goes this way
static func _tip(d: Vector2) -> Quaternion:
	var up := Vector3(d.x, 1.0, d.y).normalized()
	return Quaternion(Vector3.UP, up)


## Which piece slides off, with all that lies on it, or -1. Its weight and that of everything above has got past the edge of what carries it
func gives_way() -> int:
	var worst := -1
	var most := 1.0
	for i in layers.size():
		var l := layers[i]
		if l.fall > 0.0:
			continue
		var s: Vector2 = l.at * l.mass
		var m := l.mass
		var here: Vector2 = shift(l.y - l.half.y)[0]
		s += (shift(l.y)[0] - here) * l.mass
		for k in l.over:
			var o := layers[k]
			s += (o.at + shift(o.y)[0] - here) * o.mass
			m += o.mass
		var off := (s / m - l.rest).length() / l.hold
		if off > most:
			most = off
			worst = i
	return worst


func find(id: int) -> int:
	for i in layers.size():
		if layers[i].id == id:
			return i
	return -1
