class_name Batch
extends MeshInstance3D
## What lies loose in the trough: flour, water, and the crumbs they turn into under a hand. A net of little columns that knows for each how much
## flour lies there, how much water is in it, how much still stands on top and how much it was worked. Nothing gets lost: what a hand pushes away goes
## somewhere else. Flour drinks, wet flour becomes crumbs, crumbs that are worked catch each other and draw together into one lump, and
## that lump is a Dough then (see lump()), over the very same shape.
## Everything is in the trough's own space: metres, grams and millilitres. A Dough in the trough takes up what lies around it as it is kneaded.

const N := 27                    # columns across
const REACH := 0.160             # so far out it can lie
const CELL := 2.0 * REACH / (N - 1)
const RISE := 1e-6 / (CELL * CELL)      # one millilitre lifts a column by this
const BOWL := [[0.0, 0.012], [0.030, 0.012], [0.070, 0.0125], [0.104, 0.016], [0.126, 0.026], [0.146, 0.044], [0.160, 0.066], [0.166, 0.081]]
const HAND := 0.036              # half as wide as what a hand moves
const LOOSE := 1.82              # millilitres of a gram of flour
const DENSE := 0.87              # and of a gram of dough
const DRINKS := 1.05             # so much water a gram of flour can hold at most
const PLENTY := 1100.0           # grams: more than that nobody kneads by hand

var f := PackedFloat32Array()    # flour, grams
var w := PackedFloat32Array()    # water in it
var p := PackedFloat32Array()    # and on top of it
var k := PackedFloat32Array()    # 0 never touched .. 1 worked
var h := PackedFloat32Array()    # how thick it lies there, metres
var more := {}                   # salt and whatever else fell in, kind -> grams
var changes := 0
var one := 0.0                   # how much of what is moist lies in one place and holds together, 0..1
var off := 1.0                   # how far that is from being a round lump

static var _in := PackedByteArray()
static var _spots := PackedInt32Array()
static var _ground := PackedFloat32Array()
static var _net: ArrayMesh
var _ux := PackedFloat32Array()  # how far its picture was pushed along
var _uz := PackedFloat32Array()
var _leave := PackedFloat32Array()      # the shape of a lump that has just become a Dough, for the eye: it sinks away beneath it
var _leaving := 0.0
var _next := 0
var _slant := false
var _run := 0                    # columns still to be looked after
var _dirty := true
var _slid := true
var _mat := ShaderMaterial.new()
var _img: Image
var _tex: ImageTexture
var _img2: Image
var _tex2: ImageTexture
var _was := Vector3.INF


static func floor_at(r: float) -> float:
	for i in BOWL.size() - 1:
		if r <= float(BOWL[i + 1][0]):
			return lerpf(BOWL[i][1], BOWL[i + 1][1], (r - float(BOWL[i][0])) / (float(BOWL[i + 1][0]) - float(BOWL[i][0])))
	return BOWL[-1][1]


static func place(i: int) -> Vector2:
	return Vector2(i % N - N / 2, i / N - N / 2) * CELL


static func _lay_out() -> void:
	_in.resize(N * N)
	_ground.resize(N * N)
	for i in N * N:
		var r := place(i).length()
		_ground[i] = floor_at(r)
		_in[i] = int(r <= REACH * 1.001)
		if _in[i]:
			_spots.append(i)
	const R := 20
	const S := 44
	var v := PackedVector3Array([Vector3.ZERO])
	var t := PackedInt32Array()
	for r in R:
		for s in S:
			var a := TAU * (s + 0.5 * (r % 2)) / S
			v.append(Vector3(cos(a), 0, sin(a)) * pow((r + 1.0) / R, 0.85))
	for s in S:
		t.append_array([0, 1 + s, 1 + (s + 1) % S])
	for r in R - 1:
		var o := 1 + r * S
		for s in S:
			var s2 := (s + 1) % S
			t.append_array([o + s, o + S + s, o + S + s2, o + s, o + S + s2, o + s2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = t
	_net = ArrayMesh.new()
	_net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


func _init() -> void:
	name = "Batch"
	if _net == null:
		_lay_out()
	for a in [f, w, p, k, h, _ux, _uz, _leave]:
		a.resize(N * N)
	mesh = _net
	custom_aabb = AABB(Vector3(-0.17, 0, -0.17), Vector3(0.34, 0.2, 0.34))
	_img = Image.create_empty(N, N, false, Image.FORMAT_RGBAH)      # halves: not every phone can smooth between whole floats
	_tex = ImageTexture.create_from_image(_img)
	_img2 = Image.create_empty(N, N, false, Image.FORMAT_RGH)
	_tex2 = ImageTexture.create_from_image(_img2)
	_mat.shader = preload("res://dough/batch.gdshader")
	_mat.set_shader_parameter("paint", load("res://dough/dough.png"))
	_mat.set_shader_parameter("state", _tex)
	_mat.set_shader_parameter("slid", _tex2)
	_mat.set_shader_parameter("reach", REACH)
	_mat.set_shader_parameter("cells", float(N))
	var bed := PackedFloat32Array()
	for i in 17:
		bed.append(floor_at(REACH * i / 16.0) + 0.0004)
	_mat.set_shader_parameter("bed", bed)
	material_override = _mat
	visible = false


# ---------------------------------------------------------------- what is in here

func _sum(a: PackedFloat32Array) -> float:
	var s := 0.0
	for i in _spots:
		s += a[i]
	return s


func flour() -> float:
	return _sum(f)


func water() -> float:
	return _sum(w) + _sum(p)


func grams() -> float:
	return flour() + water()


func empty() -> bool:
	return flour() + water() < 2.0


func clear() -> void:
	for a: PackedFloat32Array in [f, w, p, k, h, _ux, _uz]:
		a.fill(0.0)
	more.clear()
	_touch()


## how high it stands here over the trough's own zero
func top_at(x: float, z: float) -> float:
	var i := _at(x, z)
	return _ground[i] + h[i] + p[i] * RISE


func _at(x: float, z: float) -> int:
	return clampi(roundi(x / CELL) + N / 2, 0, N - 1) + clampi(roundi(z / CELL) + N / 2, 0, N - 1) * N


func highest() -> float:
	var y := 0.0
	for i in _spots:
		y = maxf(y, _ground[i] + h[i])
	return y


func _touch(turns := 5) -> void:
	changes += 1
	_dirty = true
	_run = maxi(_run, _spots.size() * turns)


func _rise(i: int) -> void:
	var t := clampf(w[i] / (f[i] * 0.4 + 1e-6), 0.0, 1.0)
	h[i] = lerpf(f[i] * LOOSE, (f[i] + w[i]) * DENSE, t) * RISE


## something falls in there: {flour = grams, water = millilitres, "~salt" = grams ...}, spread this far
func put(what: Dictionary, x: float, z: float, wide := 0.03, worked := 0.0) -> void:
	var at := Vector2(x, z).limit_length(REACH - wide * 0.7)
	var close := PackedInt32Array()
	var each := PackedFloat32Array()
	var all := 0.0
	for i in _spots:
		var d := (place(i) - at).length_squared() / (wide * wide)
		if d < 1.0:
			close.append(i)
			each.append((1.0 - d) * (1.0 - d))
			all += each[-1]
	for kind: String in what:
		var much := float(what[kind])
		if kind == "flour" or kind == "water":
			var to := f if kind == "flour" else p
			for q in close.size():
				var i := close[q]
				if kind == "flour":                          # what is new is untouched
					k[i] = lerpf(worked, k[i], (f[i] + w[i]) / maxf(f[i] + w[i] + much * each[q] / all, 1e-6))
					f[i] += much * each[q] / all
				else:
					p[i] += much * each[q] / all
				_rise(i)
		else:
			more[kind] = float(more.get(kind, 0.0)) + much
	_touch()


# ---------------------------------------------------------------- by itself: it slides, water runs and is drunk

## how steep it can stand: flour like sand, crumbs steeper, worked dough holds its shape, a batter runs
func _slope(i: int) -> float:
	var wet := w[i] / maxf(f[i], 0.01)
	if wet < 0.12:
		return 0.84
	var s := lerpf(1.25, 2.6, k[i]) if wet < 0.68 else lerpf(lerpf(1.25, 2.6, k[i]), 0.10, smoothstep(0.68, 1.05, wet))
	return lerpf(0.84, s, smoothstep(0.12, 0.3, wet))


func _settle(many: int) -> void:
	var last := _spots.size()
	var moved := 0.0
	var step_ := CELL * (1.414 if _slant else 1.0)
	for q in many:
		var i := _spots[_next]
		_next += 1
		if _next >= last:
			_next = 0
			_slant = not _slant
			step_ = CELL * (1.414 if _slant else 1.0)
		if p[i] > 0.0:                                       # it drinks what stands on it: the first drops at once, then slower and slower
			var full := f[i] * DRINKS
			var d := minf(p[i], minf(maxf(0.0, full - w[i]) * 0.10, 0.06 + p[i] * 0.10))
			if p[i] < 0.02:
				d = p[i] if f[i] > 0.05 else 0.0
			if d > 0.0:
				p[i] -= d
				w[i] += d
				_rise(i)
				moved += d
		for turn in 2:
			var j := i + ((1 + N if turn == 0 else N - 1) if _slant else (1 if turn == 0 else N))
			if j >= N * N or not _in[j]:
				continue
			var si := _ground[i] + h[i]
			var sj := _ground[j] + h[j]
			var a := i
			var b := j
			var over := si - sj
			if over < 0.0:
				a = j
				b = i
				over = -over
			if over > 0.0006 and h[a] > 0.0002:
				if k[a] > 0.3 and w[a] > f[a] * 0.3:         # soft dough has no spikes
					_give(a, b, minf((over - 0.35 * step_) * 0.10 * k[a] / h[a], 0.2) if over > 0.35 * step_ else 0.0)
				over -= _slope(a) * step_
				if over > 0.0:
					_give(a, b, minf(over * 0.28 / h[a], 0.45))
					moved += over * 50.0
			if p[i] + p[j] > 0.001:                          # water runs level
				var d := (si + p[i] * RISE - sj - p[j] * RISE) / RISE * 0.22
				d = clampf(d, -p[j] * 0.45, p[i] * 0.45)
				p[i] -= d
				p[j] += d
				moved += absf(d)
			var fi := f[i]
			var fj := f[j]
			if w[i] + w[j] > 0.02 and fi > 0.02 and fj > 0.02:             # and creeps on into dry flour
				var d := w[i] / fi - w[j] / fj
				if d > 0.12 or d < -0.12:
					d = (d - signf(d) * 0.12) * minf(fi, fj) * 0.020
					w[i] -= d
					w[j] += d
					_rise(i)
					_rise(j)
					moved += absf(d) * 0.3
	_run -= many
	if moved > 0.02:
		_run = maxi(_run, last * 2)
	_dirty = true


## a share of what lies in one column goes into another
func _give(a: int, b: int, share: float) -> void:
	var df := f[a] * share
	var dw := w[a] * share
	var dm := df + dw
	var m := f[b] + w[b]
	if dm <= 0.0:
		return
	k[b] = (k[b] * m + k[a] * dm) / (m + dm)
	f[a] -= df
	w[a] -= dw
	f[b] += df
	w[b] += dw
	_rise(a)
	_rise(b)


# ---------------------------------------------------------------- a hand in it

## One bit of mixing: a hand is at x z, its fingertips this low, and has just moved by `m`. It pushes away what it stands in, takes the rest along,
## and rubs flour and water into each other
func stir(x: float, z: float, low: float, m: Vector2) -> void:
	var far := HAND * 1.9
	var way := m.length()
	var firm := smoothstep(0.35, 0.9, one)                   # a lump is pushed about, a hand no longer goes through it
	var much := clampf(way / 0.016, 0.0, 1.0)
	var ring := PackedInt32Array()
	var share := PackedFloat32Array()
	var sum := 0.0
	var gf := 0.0
	var gw := 0.0
	var gk := 0.0
	var close := PackedInt32Array()
	var near := PackedFloat32Array()
	var af := 0.0
	var aw := 0.0
	var gx := int((x - far) / CELL + N / 2)
	var gz := int((z - far) / CELL + N / 2)
	var span := int(far * 2.0 / CELL) + 2
	for zz in range(maxi(0, gz), mini(N, gz + span)):
		for xx in range(maxi(0, gx), mini(N, gx + span)):
			var i := xx + zz * N
			if not _in[i]:
				continue
			var dx := (xx - N / 2) * CELL - x
			var dz := (zz - N / 2) * CELL - z
			var d := sqrt(dx * dx + dz * dz)
			if d >= far:
				continue
			if d < HAND * 1.35:
				close.append(i)
				near.append(1.0 - d / (HAND * 1.35))
				if p[i] > 0.0:                               # the hand works the water in
					var in_ := minf(p[i], maxf(0.0, f[i] * 1.35 - w[i])) * 0.5 * much
					p[i] -= in_
					w[i] += in_
				af += f[i]
				aw += w[i]
			if d < HAND:
				var over := _ground[i] + h[i] - (low + (HAND - sqrt(HAND * HAND - d * d)) * 0.7)
				if over > 0.0 and h[i] > 0.0:
					var q := minf(over / h[i], 1.0) * 0.30 * (1.0 - 0.8 * firm)
					gk += k[i] * (f[i] + w[i]) * q
					gf += f[i] * q
					gw += w[i] * q
					f[i] *= 1.0 - q
					w[i] *= 1.0 - q
			else:
				var s := 1.0 - (d - HAND) / (far - HAND)
				if way > 0.001:
					s *= maxf(0.10, 1.0 + 1.4 * (dx * m.x + dz * m.y) / (d * way))
				s /= 1.0 + maxf(0.0, _ground[i] + h[i] - low) * 45.0
				ring.append(i)
				share.append(s)
				sum += s
	if gf + gw > 0.0:
		var kk := gk / (gf + gw)
		if sum <= 0.0:                                       # nowhere to go: it stays
			ring = close
			share.resize(close.size())
			share.fill(1.0)
			sum = close.size()
		for q in ring.size():
			var i := ring[q]
			var s := share[q] / sum
			var was := f[i] + w[i]
			f[i] += gf * s
			w[i] += gw * s
			k[i] = (k[i] * was + kk * (gf + gw) * s) / maxf(was + (gf + gw) * s, 1e-9)
			_rise(i)
	var wet := aw / maxf(af, 0.01)
	var good := smoothstep(0.10, 0.34, wet) * (1.0 - 0.55 * smoothstep(0.85, 1.2, wet))
	for q in close.size():
		var i := close[q]
		var s := near[q]
		var t := minf(1.0, s * 1.6) * much
		w[i] += (wet * f[i] - w[i]) * t * 0.16
		k[i] = minf(1.0, k[i] + 0.078 * t * good)
		_ux[i] -= m.x * t * 0.7
		_uz[i] -= m.y * t * 0.7
		_rise(i)
	if much > 0.05:
		_take_along(x, z, m, close, near, much)
		_slips_in(much)
		_catch(much)
	_slid = true
	_touch(2)


## what sticks together goes where the hand goes
func _take_along(_x: float, _z: float, m: Vector2, close: PackedInt32Array, near: PackedFloat32Array, much: float) -> void:
	var u := m.normalized()
	var j := roundi(u.x) + roundi(u.y) * N
	for q in close.size():
		var i := close[q]
		var to := i + j
		if to < 0 or to >= N * N or not _in[to]:
			continue
		_give(i, to, minf(0.5, near[q] * much * (0.10 + 0.25 * k[i]) * (1.0 - 0.7 * smoothstep(0.5, 0.95, one))))


## the other hand rocks the trough: what lies further out slips down to where the hand works, bit by bit, so that nobody has to hunt for the rest
func _slips_in(much: float) -> void:
	var c := middle()
	var wide := maxf(c.z, 0.030) * 0.92
	_half = 1 - _half
	for n in range(_half, _spots.size(), 2):
		var i := _spots[n]
		if f[i] + w[i] < 0.01:
			continue
		var dx := c.x - (i % N - N / 2) * CELL
		var dz := c.y - (i / N - N / 2) * CELL
		var d := sqrt(dx * dx + dz * dz)
		if d > wide:
			_give(i, i + roundi(dx / d) + roundi(dz / d) * N, 0.17 * much * smoothstep(wide, wide + 0.03, d))


var _half := 0


## Crumbs that were worked draw together into a dome, the more of them stick to each other the stronger. A little with every bit of mixing, so nobody
## sees it happen at once; `off` says how much still lies elsewhere
func _catch(much: float) -> void:
	var c := middle()
	var size := c.z
	if size <= 0.0:
		one = 0.0
		off = 1.0
		return
	c.x *= 0.93                                              # the trough is hollow: it slides back to the middle
	c.y *= 0.93
	var mine := PackedInt32Array()
	var is_ := PackedFloat32Array()
	var goal := PackedFloat32Array()
	var all := 0.0
	var in_ := 0.0
	var worked := 0.0
	var dome := 0.0
	for i in _spots:
		var g := f[i] + w[i]
		if g < 0.004 and h[i] <= 0.0 and k[i] <= 0.0:
			g = 0.0
		elif w[i] < f[i] * 0.26:
			continue
		else:
			k[i] = minf(1.0, k[i] + 0.007 * much)            # what is moist sticks to the rest sooner or later
		var dx := (i % N - N / 2) * CELL - c.x
		var dz := (i / N - N / 2) * CELL - c.y
		var q := sqrt(dx * dx + dz * dz) / size
		all += g
		if q < 1.28 and k[i] > 0.5:
			in_ += g
		if q >= 1.0 and g <= 0.0:
			continue
		var t := sqrt(1.0 - q * q * q) if q < 1.0 else 0.0
		g *= smoothstep(0.18, 0.60, k[i]) if g > 0.0 else 0.0
		mine.append(i)
		is_.append(g)
		goal.append(t)
		worked += g
		dome += t
	one = in_ / maxf(all, 1.0) if all > 40.0 else 0.0
	if worked < 5.0 or dome <= 0.0:
		return
	var rate := much * lerpf(0.020, 0.20, smoothstep(0.35, 0.95, one))
	var pf := 0.0
	var pw := 0.0
	var pk := 0.0
	var need := 0.0
	var far := 0.0
	for n in mine.size():
		var i := mine[n]
		var over := is_[n] - goal[n] * worked / dome
		goal[n] = maxf(0.0, -over)
		need += goal[n]
		if over > 0.0:
			far += over
			var s := over * rate / maxf(f[i] + w[i], 1e-6)
			pf += f[i] * s
			pw += w[i] * s
			pk += k[i] * over * rate
			f[i] *= 1.0 - s
			w[i] *= 1.0 - s
			_rise(i)
	off = far / worked
	if need <= 0.0:
		return
	var kk := pk / maxf(pf + pw, 1e-6)
	for n in mine.size():
		if goal[n] > 0.0:
			var i := mine[n]
			var s := goal[n] / need
			var was := f[i] + w[i]
			f[i] += pf * s
			w[i] += pw * s
			k[i] = (k[i] * was + kk * (pf + pw) * s) / maxf(was + (pf + pw) * s, 1e-9)
			_rise(i)


## it is a lump now, all of it in one place and round enough: it keeps the outline it has
func caught() -> bool:
	return one > 0.88 and off < lerpf(0.16, 0.30, smoothstep(0.88, 0.95, one))


## the middle of what has caught together, and how wide a lump of it would be: x, z, radius
func middle() -> Vector3:
	var c := Vector2.ZERO
	var m := 0.0
	for i in _spots:
		if k[i] > 0.2 and w[i] > f[i] * 0.26:
			var g := (f[i] + w[i]) * k[i]
			c += place(i) * g
			m += g
	return Vector3(c.x / m, c.y / m, size_of(m)) if m > 5.0 else Vector3.ZERO


## radius of a fresh lump of so many grams
static func size_of(grams: float) -> float:
	return Dough.ROUND * pow(grams / Dough.GRAMS, 0.3333)


## It is one lump now. Takes it out of here and gives back what it is: {at, rim (72 ways, metres), tall and
## how far its picture was pushed (for each column), parts}. What is left sinks out of sight under it, see _leave
func lump() -> Dictionary:
	var c := middle()
	var at := Vector2(c.x, c.y)
	var parts := {flour = 0.0, water = 0.0}
	var tall := h.duplicate()
	var mine := PackedByteArray()
	mine.resize(N * N)
	for i in _spots:
		mine[i] = int(w[i] > f[i] * 0.26 and k[i] > 0.3 and (place(i) - at).length() < c.z * 1.6 and h[i] > 0.003)
		if not mine[i]:
			tall[i] = 0.0
	var rim := PackedFloat32Array()
	for s in 72:
		var u := Vector2.from_angle(TAU * s / 72.0)
		var r := c.z * 0.45
		while r < c.z * 1.6 and _soft(tall, at + u * r) > 0.006:
			r += 0.003
		rim.append(r)
	var all := flour() + _sum(w)
	for i in _spots:
		if mine[i]:
			parts.flour += f[i]
			parts.water += w[i] + p[i]
			f[i] = 0.0
			w[i] = 0.0
			p[i] = 0.0
			k[i] = 0.0
			_rise(i)
	for kind: String in more.keys():
		parts[kind] = float(more[kind]) * (parts.flour + parts.water) / maxf(all, 1.0)
		more[kind] -= parts[kind]
	_touch()
	for i in _spots:
		_leave[i] = maxf(0.0, tall[i] - h[i])
	_leaving = 1.0
	one = 0.0
	off = 1.0
	return {at = at, rim = rim, tall = tall, ux = _ux, uz = _uz, parts = parts}


## between the columns
static func _soft(a: PackedFloat32Array, q: Vector2) -> float:
	var x := clampf(q.x / CELL + N / 2, 0.0, N - 1.001)
	var z := clampf(q.y / CELL + N / 2, 0.0, N - 1.001)
	var i := int(x) + int(z) * N
	x -= int(x)
	z -= int(z)
	return lerpf(lerpf(a[i], a[i + 1], x), lerpf(a[i + N], a[i + N + 1], x), z)


## A dough is kneaded in here: what lies under and around it sticks to it. Gives back {flour, water}
func sticks(x: float, z: float, r: float, share: float) -> Dictionary:
	var out := {flour = 0.0, water = 0.0}
	for i in _spots:
		if f[i] + w[i] + p[i] > 0.0:
			var d := place(i) - Vector2(x, z)
			if d.length_squared() < r * r:
				var s := share if f[i] + w[i] + p[i] > 0.02 else 1.0
				out.flour += f[i] * s
				out.water += (w[i] + p[i]) * s
				f[i] *= 1.0 - s
				w[i] *= 1.0 - s
				p[i] *= 1.0 - s
				_rise(i)
	if out.flour + out.water > 0.0:
		_touch(1)
	return out


# ---------------------------------------------------------------- the picture

## one drawn frame
func run(v: Item) -> void:
	transform = v.drawn()
	if _run > 0:
		_settle(mini(_run, 180))
	if _leaving > 0.0:
		_leaving = maxf(0.0, _leaving - get_process_delta_time() * 1.3)
		_dirty = true
		if _leaving == 0.0:
			_leave.fill(0.0)
	if _dirty and Engine.get_process_frames() % 2 == 0:
		_dirty = false
		_draw()


func _draw() -> void:
	var a := PackedFloat32Array()
	a.resize(N * N * 4)
	var any := false
	for i in _spots:
		var j := i * 4
		a[j] = h[i] + _leave[i] * smoothstep(0.0, 0.45, _leaving - 0.28 * (1.0 + sin(i % N * 0.55) * sin(i / N * 0.47 + 1.0)))
		a[j + 1] = w[i] / f[i] if f[i] > 0.01 else 0.6 * float(p[i] > 0.0 or _leave[i] > 0.0)
		a[j + 2] = p[i] * RISE
		a[j + 3] = maxf(k[i], _leaving * float(_leave[i] > 0.0))
		any = any or h[i] + a[j + 2] > 0.0004
	visible = any
	_img.set_data(N, N, false, Image.FORMAT_RGBAF, a.to_byte_array())
	_img.convert(Image.FORMAT_RGBAH)
	_tex.update(_img)
	if _slid:
		_slid = false
		var b := PackedFloat32Array()
		b.resize(N * N * 2)
		for i in _spots:                                     # crumbs are taken along for a bit and then left behind: they don't smear endlessly
			if i > N and i < N * N - N - 1:
				_ux[i] = lerpf(_ux[i], (_ux[i - 1] + _ux[i + 1] + _ux[i - N] + _ux[i + N]) * 0.25, 0.30) * 0.90
				_uz[i] = lerpf(_uz[i], (_uz[i - 1] + _uz[i + 1] + _uz[i - N] + _uz[i + N]) * 0.25, 0.30) * 0.90
			b[i * 2] = _ux[i]
			b[i * 2 + 1] = _uz[i]
		_img2.set_data(N, N, false, Image.FORMAT_RGF, b.to_byte_array())
		_img2.convert(Image.FORMAT_RGH)
		_tex2.update(_img2)


# ---------------------------------------------------------------- for friends

func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_var(more)
	for i in _spots:
		if f[i] + w[i] + p[i] < 0.01:
			b.put_u8(0)
			continue
		b.put_u8(1 + int(k[i] * 254.0))
		b.put_half(f[i])
		b.put_half(w[i])
		b.put_half(p[i])
	return b.data_array.compress(FileAccess.COMPRESSION_ZSTD)


func unpack(data: PackedByteArray) -> void:
	data = data.decompress(16000, FileAccess.COMPRESSION_ZSTD)
	if data.is_empty():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var m: Variant = b.get_var()
	more = m if m is Dictionary else {}
	for i in _spots:
		var on := b.get_u8()
		k[i] = maxf(0.0, (on - 1) / 254.0)
		f[i] = b.get_half() if on else 0.0
		w[i] = b.get_half() if on else 0.0
		p[i] = b.get_half() if on else 0.0
		_rise(i)
	_touch(1)
