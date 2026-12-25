class_name Mound
extends MeshInstance3D
## A heap of chopped meat that gives way: how high it lies on a net of small squares, and what lies there. A knife leaves a furrow in it,
## a hand a hollow, and what is pushed away lies beside it and slides down again. So one sees fat and meat become one, chop by chop.
##
## How much there is of what is the business of Mix; this is only what it looks like. The same steps in the same order give the same heap
## for every player. Zero is the middle of the ground it lies on.

const N := 17                    # places in a row
const CELL := 0.0172
const HALF := (N - 1) * 0.5
const AREA := CELL * CELL
const STEEP := 0.95              # steeper than this it slides
const UNDER := 0.012             # where there is nothing, the net is under the ground: its edge goes down into the wood, which is a little hollow

var h := PackedFloat32Array()    # metres above the ground
var what := PackedColorArray()   # r: tail fat, g: onion and other pale things, b: green things, a: beef. The rest is lamb
var fine := PackedFloat32Array() # 0 as big as crumbs of bread .. 1 a paste
var wide := 0.138                # it stays inside this circle
var ball := Vector2.ZERO         # the ground is the inside of a ball: how high its middle is, and how big it is. Zero: it is flat
var wet := 0.0                   # it lies in its own juice
var worked := 0.0
var _floor := PackedFloat32Array()
var _far := PackedFloat32Array() # how far each place is from the middle
var _paint := ShaderMaterial.new()

static var _faces: Array[PackedInt32Array] = []     # of every square
static var _uv := PackedVector2Array()
static var _bumps := PackedFloat32Array()


func _init(round_ := 0.138, in_ball := Vector2.ZERO) -> void:
	wide = round_
	ball = in_ball
	h.resize(N * N)
	what.resize(N * N)
	fine.resize(N * N)
	_floor.resize(N * N)
	_far.resize(N * N)
	for i in N * N:
		var p := spot(i)
		_far[i] = p.length()
		_floor[i] = ball.x - sqrt(maxf(0.0, ball.y * ball.y - p.length_squared())) if ball != Vector2.ZERO else 0.0
	_paint.shader = preload("res://kebab/heap.gdshader")
	_paint.set_shader_parameter("grains", preload("res://kebab/grains.png"))
	material_override = _paint
	if _faces.is_empty():
		_net()


static func _net() -> void:
	for y in N - 1:
		for x in N - 1:
			var o := y * N + x
			_faces.append(PackedInt32Array([o, o + 1, o + N, o + 1, o + N + 1, o + N] if (x + y) % 2 else [o, o + 1, o + N + 1, o, o + N + 1, o + N]))
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in N * N:
		_uv.append(spot(i) / 0.140)
		_bumps.append(r.randf_range(-1.0, 1.0))


static func spot(i: int) -> Vector2:
	return (Vector2(i % N, i / N) - Vector2.ONE * HALF) * CELL


func volume() -> float:
	var v := 0.0
	for x in h:
		v += x
	return v * AREA


func empty() -> void:
	h.fill(0.0)
	what.fill(Color(0, 0, 0, 0))
	fine.fill(0.0)


## how high it lies here, above the ground's middle
func top(p: Vector2) -> float:
	var q := (p / CELL + Vector2.ONE * HALF).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
	var o := int(q.y) * N + int(q.x)
	var f := q - q.floor()
	var y := lerpf(lerpf(h[o] + _floor[o], h[o + 1] + _floor[o + 1], f.x), lerpf(h[o + N] + _floor[o + N], h[o + N + 1] + _floor[o + N + 1], f.x), f.y)
	return y


## how far out from the middle there is still something
func reach() -> float:
	var r := 0.0
	for i in N * N:
		if h[i] > 0.003:
			r = maxf(r, _far[i])
	return r


func peak() -> float:
	var y := 0.0
	for i in N * N:
		y = maxf(y, h[i])
	return y


# ------------------------------------------------------------ what happens to it

func _put(i: int, much: float, c: Color, f: float) -> void:
	if much <= 0.0:
		return
	var t := much / (h[i] + much)
	what[i] = what[i].lerp(c, t)
	fine[i] = lerpf(fine[i], f, t)
	h[i] += much


## what is over the edge of the circle goes to the next place further in
func _in(i: int) -> int:
	while _far[i] > wide:
		var x := i % N
		var y := i / N
		if absf(x - HALF) >= absf(y - HALF):
			x -= int(signf(x - HALF))
		else:
			y -= int(signf(y - HALF))
		i = y * N + x
	return i


func _near(p: Vector2, r: float) -> Rect2i:
	var a := ((p - Vector2.ONE * r) / CELL + Vector2.ONE * HALF).ceil()
	var b := ((p + Vector2.ONE * r) / CELL + Vector2.ONE * HALF).floor()
	return Rect2i(Vector2i(a), Vector2i(b - a) + Vector2i.ONE).intersection(Rect2i(0, 0, N, N))


## something falls on to it: so many cubic metres of colour `c`
func drop(p: Vector2, vol: float, c: Color, f := 0.0) -> void:
	p = p.limit_length(wide - 0.02)
	var r := clampf(pow(vol, 1.0 / 3.0) * 0.95, 0.021, 0.075)
	var all := 0.0
	var at := []
	var box := _near(p, r)
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var w := 1.0 - spot(i).distance_squared_to(p) / (r * r)
			if w > 0.0:
				w = sqrt(w)
				at.append([_in(i), w])
				all += w
	for a: Array in at:
		_put(a[0], vol / AREA * a[1] / all, c, f)
	slide(3)


## The blade comes down here, along `way`: a furrow, and what was in it lies left and right of it, a little finer than before
func chop(p: Vector2, way: Vector2, long := 0.115, sharp := 0.16) -> void:
	var side := way.orthogonal()
	var box := _near(p, long + CELL)
	var out := []
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			if h[i] <= 0.0004:
				continue
			var q := spot(i) - p
			var a := absf(q.dot(way))
			var s := q.dot(side)
			if a > long or absf(s) > CELL * 2.6:
				continue
			var close := 1.0 - absf(s) / (CELL * 2.6)
			fine[i] = minf(1.0, fine[i] + sharp * close)
			if absf(s) < CELL * 0.72:
				var to := q + p + side * (signf(s) if s != 0.0 else 1.0) * CELL * 1.35
				var k := Vector2i((to / CELL + Vector2.ONE * HALF).round()).clampi(0, N - 1)
				out.append([i, _in(k.y * N + k.x), h[i] * 0.52])
	for o: Array in out:
		h[o[0]] -= o[2]
		_put(o[1], o[2], what[o[0]], fine[o[0]])
	_blend(p, long * 0.9, 0.10)
	slide(1)


## pushes everything together again, so that it doesn't end up all over the table
func gather(much := 0.3) -> void:
	var goal := clampf(pow(volume() / 1.05, 1.0 / 3.0) * 1.04, 0.030, wide)
	for i in N * N:
		if h[i] > 0.0 and _far[i] > goal:
			var q := spot(i)
			var k := Vector2i(((q - q.normalized() * CELL * 1.4) / CELL + Vector2.ONE * HALF).round())
			var g := h[i] * much if h[i] > 0.0015 else h[i]
			h[i] -= g
			_put(k.y * N + k.x, g, what[i], fine[i])
	slide(1)


## The heels of two hands go in here and push it on along `way`; what was there comes up round them
func press(p: Vector2, way: Vector2, hard := 1.0) -> void:
	var r := 0.052
	var box := _near(p, r)
	var out := []
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var q := spot(i) - p
			var d := q.length()
			if d > r or h[i] < 0.002:
				continue
			var g := h[i] * 0.62 * hard * (1.0 - d * d / (r * r))
			var to := q + p + (way * 0.9 + q / r * 0.8) * 0.050
			if to.length() > wide - 0.012:                   # there it meets the bowl and comes back over the top
				to = p - way * 0.030 + q * 0.4
			var k := Vector2i((to / CELL + Vector2.ONE * HALF).round()).clampi(0, N - 1)
			out.append([i, _in(k.y * N + k.x), g])
	for o: Array in out:
		h[o[0]] -= o[2]
		_put(o[1], o[2], what[o[0]], fine[o[0]])
	_blend(p, 0.075, 0.38 * hard)
	slide(2)


## a hand takes this much out, where most of it lies
func scoop(vol: float) -> void:
	var all := volume()
	if vol >= all * 0.985:
		empty()
		return
	var best := 0
	for i in N * N:
		if h[i] + _floor[i] - _far[i] * 0.12 > h[best] + _floor[best] - _far[best] * 0.12:
			best = i
	var p := spot(best)
	var left := vol / AREA
	var r := pow(vol, 1.0 / 3.0) * 0.72
	for go in 5:
		var box := _near(p, r)
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var i := y * N + x
				var d := spot(i).distance_to(p) / r
				if d < 1.0 and left > 0.0:
					var g := minf(left, h[i] * 0.75 * (1.0 - d * d))
					h[i] -= g
					left -= g
		if left < 0.0005:
			break
		r *= 1.35
	slide(1)
	fit(all - vol)


## the whole of it, made to be exactly so much
func fit(vol: float) -> void:
	var v := volume()
	if v < 1e-9:
		return
	var k := vol / v
	for i in N * N:
		h[i] *= k


## taken up in two hands: a ball, everything a little closer together
func ball_up() -> void:
	var v := volume()
	var c := mean()
	var r := clampf(pow(v / 1.7, 1.0 / 3.0), 0.024, 0.080)
	var was := what.duplicate()
	var fi := fine.duplicate()
	for i in N * N:
		var d := _far[i] / r
		h[i] = sqrt(maxf(0.0, 1.0 - d * d)) if d < 1.0 else 0.0
		var k := Vector2i((spot(i) * 1.35 / CELL + Vector2.ONE * HALF).round()).clampi(0, N - 1)
		var o := _in(k.y * N + k.x)
		what[i] = was[o].lerp(c[0], 0.35)
		fine[i] = lerpf(fi[o], c[1], 0.5)
	fit(v)


## [what it is made of on the whole, how fine]
func mean() -> Array:
	var c := Color(0, 0, 0, 0)
	var f := 0.0
	var all := 0.0
	for i in N * N:
		if h[i] > 0.0:
			c += what[i] * h[i]
			f += fine[i] * h[i]
			all += h[i]
	return [c / maxf(all, 1e-9), f / maxf(all, 1e-9)]


## 0 everything lies beside each other .. 1 it is the same everywhere
func mixed() -> float:
	var c: Color = mean()[0]
	var off := 0.0
	var all := 0.0
	for i in N * N:
		if h[i] > 0.0:
			var d := what[i] - c
			off += (d.r * d.r + d.g * d.g + d.b * d.b + d.a * d.a) * h[i]
			all += h[i]
	var most := c.r * (1.0 - c.r) + c.g * (1.0 - c.g) + c.b * (1.0 - c.b) + c.a * (1.0 - c.a)      # so uneven it can be at most
	return 1.0 if most < 0.01 or all <= 0.0 else clampf(1.12 - 1.35 * sqrt(off / all / most), 0.0, 1.0)


## neighbours become more alike round here
func _blend(p: Vector2, r: float, much: float) -> void:
	var box := _near(p, r)
	var c := Color(0, 0, 0, 0)
	var f := 0.0
	var all := 0.0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			c += what[i] * h[i]
			f += fine[i] * h[i]
			all += h[i]
	if all <= 0.0:
		return
	c /= all
	f /= all
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var i := y * N + x
			var t := much * maxf(0.0, 1.0 - spot(i).distance_squared_to(p) / (r * r))
			what[i] = what[i].lerp(c, t)
			fine[i] = lerpf(fine[i], f, t)


## everything becomes this much more like the rest
func even(much: float) -> void:
	var c := mean()
	for i in N * N:
		what[i] = what[i].lerp(c[0], much)
		fine[i] = lerpf(fine[i], c[1], much)


## what lies too steep slides down
func slide(rounds: int) -> void:
	var most := STEEP * CELL
	for n in rounds:
		for i in N * N:
			if h[i] <= 0.0:
				continue
			for step: int in [1, N, -1, -N]:
				var j := i + step
				if j < 0 or j >= N * N or absi(step) == 1 and j / N != i / N or _far[j] > wide:
					continue
				var over := h[i] + _floor[i] - h[j] - _floor[j] - most
				if over > 0.0:
					var g := minf(h[i], over * 0.32)
					h[i] -= g
					_put(j, g, what[i], fine[i])


# ------------------------------------------------------------ what it looks like

func redraw() -> void:
	visible = volume() > 1e-7
	if not visible:
		return
	var at := PackedVector3Array()
	var n := PackedVector3Array()
	var fi := PackedVector2Array()
	at.resize(N * N)
	n.resize(N * N)
	fi.resize(N * N)
	var rough := lerpf(0.0030, 0.0012, worked)
	var under := UNDER if ball == Vector2.ZERO else 0.003
	for i in N * N:
		var y := _floor[i] + h[i] + _bumps[i] * rough * minf(1.0, h[i] / 0.012) - under * (1.0 - smoothstep(0.0, 0.007, h[i]))
		at[i] = Vector3((i % N - HALF) * CELL, y, (i / N - HALF) * CELL)
		fi[i] = Vector2(fine[i], 0.0)
	for i in N * N:
		var x := i % N
		var z := i / N
		var l := at[i - 1].y if x > 0 else at[i].y
		var r := at[i + 1].y if x < N - 1 else at[i].y
		var u := at[i - N].y if z > 0 else at[i].y
		var d := at[i + N].y if z < N - 1 else at[i].y
		n[i] = Vector3(l - r, CELL * 2.0, u - d).normalized()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = what
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = fi
	var f := PackedInt32Array()                              # only squares with something in them
	for y in N - 1:
		for x in N - 1:
			var o := y * N + x
			if h[o] > 0.0008 or h[o + 1] > 0.0008 or h[o + N] > 0.0008 or h[o + N + 1] > 0.0008:
				f.append_array(_faces[y * (N - 1) + x])
	if f.is_empty():
		visible = false
		return
	a[Mesh.ARRAY_INDEX] = f
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = m
	_paint.set_shader_parameter("worked", worked)
	_paint.set_shader_parameter("wet", wet)


func pack() -> Array:
	var a := PackedByteArray()
	a.resize(N * N * 6)
	for i in N * N:
		a[i * 6] = clampi(roundi(h[i] / 0.10 * 255.0), 0, 255)
		a[i * 6 + 1] = roundi(clampf(fine[i], 0.0, 1.0) * 255.0)
		for k in 4:
			a[i * 6 + 2 + k] = roundi(clampf(what[i][k], 0.0, 1.0) * 255.0)
	return [volume(), a.compress(FileAccess.COMPRESSION_ZSTD), wet, worked]


func unpack(w: Array) -> void:
	var a: PackedByteArray = (w[1] as PackedByteArray).decompress(N * N * 6, FileAccess.COMPRESSION_ZSTD)
	if a.size() != N * N * 6:
		return
	for i in N * N:
		h[i] = a[i * 6] / 255.0 * 0.10
		fine[i] = a[i * 6 + 1] / 255.0
		what[i] = Color(a[i * 6 + 2] / 255.0, a[i * 6 + 3] / 255.0, a[i * 6 + 4] / 255.0, a[i * 6 + 5] / 255.0)
	fit(w[0])
	wet = w[2]
	worked = w[3]
