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
var pic := PackedVector2Array() # which bit of its picture lies there, in metres: it goes along when the meat is pushed
var carried := false             # in two hands: round underneath too
var _paint := ShaderMaterial.new()

static var _bumps := PackedFloat32Array()
static var _ways := PackedVector2Array()
static var _q := PackedFloat32Array()
static var _index := PackedInt32Array()


func _init(round_ := 0.138, in_ball := Vector2.ZERO) -> void:
	wide = round_
	ball = in_ball
	h.resize(N * N)
	what.resize(N * N)
	fine.resize(N * N)
	_floor.resize(N * N)
	_far.resize(N * N)
	pic.resize(N * N)
	for i in N * N:
		var p := spot(i)
		pic[i] = p
		_far[i] = p.length()
		_floor[i] = ball.x - sqrt(maxf(0.0, ball.y * ball.y - p.length_squared())) if ball != Vector2.ZERO else 0.0
	_paint.shader = preload("res://kebab/heap.gdshader")
	_paint.set_shader_parameter("grains", preload("res://kebab/grains.png"))
	_paint.set_shader_parameter("relief", preload("res://kebab/relief.png"))
	_paint.set_shader_parameter("ball", ball)
	material_override = _paint
	if _index.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 12
		for i in N * N:
			_bumps.append(r.randf_range(-1.0, 1.0))
		for s in SPOKES:
			_ways.append(Vector2.from_angle(TAU * s / SPOKES))
		for k in RINGS + 1:
			_q.append(1.0 - pow(1.0 - float(k) / RINGS, 1.5))      # closer together where it goes down
		_make_index()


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
	_drag(p, way * 0.022 * hard)
	slide(2)


## its picture is pulled along here by `by`, and what is round about follows
func _drag(p: Vector2, by: Vector2) -> void:
	var was := pic.duplicate()
	for i in N * N:
		var q := spot(i)
		var d := q.distance_squared_to(p)
		if d < 0.0121:
			pic[i] = _skin_of(was, q - by * exp(d * -310.0))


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
	var most := lerpf(STEEP, 1.25, worked) * CELL              # what sticks to itself can stand up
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

## The skin that is drawn: rings round the middle of the heap, out to where it ends, then down its round side and back underneath.
## So it has a smooth outline of its own, whatever squares it is reckoned in.
const RINGS := 10
const SPOKES := 36
const BELOW := 3                 # rings of the underside, its middle is one more point
const TOP := 1 + RINGS * SPOKES
const ALL := TOP + (2 + BELOW) * SPOKES + 1
const REPEAT := 0.16             # metres of meat for one repeat of its picture
const TURNED := Vector2(0.37, 0.61)      # the underside shows another part of it
const SOLES := [[Vector3(0.0, -0.0165, 0.012), 0.040], [Vector3(-0.004, -0.0150, -0.040), 0.034]]      # where an open hand presses: the heel, the fingers
const KNUCKLES := [[Vector3(0.020, -0.042, -0.030), 0.034], [Vector3(-0.020, -0.042, -0.030), 0.034]]  # and a fist

var _mesh := ArrayMesh.new()
var _now := PackedVector3Array()         # where every point of the skin was drawn last
var _grow := 1.0                         # 0..1 on its way from the old shape to the new one
var _long := 0.16                        # seconds that takes
var _swap := 1.0                         # 0..1 its picture is laid on anew, without the stretching
var _touch := PackedVector4Array()
var _deep := PackedFloat32Array()
var _stuck := {}                         # hand and spot -> how far the meat comes up with it, metres
var _bend := {}                          # an edge on its way over: way, far, to (where the fold ends), line (where it is now), high


static func _make_index() -> void:
	for s in SPOKES:
		_index.append_array([0, 1 + s, 1 + (s + 1) % SPOKES])
	for r in RINGS + 1 + BELOW:
		var o := 1 + r * SPOKES
		for s in SPOKES:
			var s2 := (s + 1) % SPOKES
			_index.append_array([o + s, o + SPOKES + s, o + SPOKES + s2, o + s, o + SPOKES + s2, o + s2])
	for s in SPOKES:
		_index.append_array([ALL - 1, ALL - 1 - SPOKES + (s + 1) % SPOKES, ALL - 1 - SPOKES + s])


## how high it lies here, without the corners of the squares
func _round_top(p: Vector2) -> float:
	var q := p / CELL + Vector2.ONE * HALF
	var x := clampi(roundi(q.x), 1, N - 2)
	var y := clampi(roundi(q.y), 1, N - 2)
	var u := clampf(q.x - x, -0.5, 0.5)
	var v := clampf(q.y - y, -0.5, 0.5)
	var o := y * N + x
	var a := 0.5 * (0.5 - u) * (0.5 - u)
	var b := 0.75 - u * u
	var c := 0.5 * (0.5 + u) * (0.5 + u)
	return (h[o - N - 1] * a + h[o - N] * b + h[o - N + 1] * c) * 0.5 * (0.5 - v) * (0.5 - v) + (h[o - 1] * a + h[o] * b + h[o + 1] * c) * (0.75 - v * v) \
			+ (h[o + N - 1] * a + h[o + N] * b + h[o + N + 1] * c) * 0.5 * (0.5 + v) * (0.5 + v)


func _ground(p: Vector2) -> float:
	return ball.x - sqrt(maxf(0.0, ball.y * ball.y - p.length_squared())) if ball != Vector2.ZERO else 0.0


func _skin_at(p: Vector2) -> Vector2:
	var q := (p / CELL + Vector2.ONE * HALF).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
	var o := int(q.y) * N + int(q.x)
	var f := q - q.floor()
	return pic[o].lerp(pic[o + 1], f.x).lerp(pic[o + N].lerp(pic[o + N + 1], f.x), f.y)


## `over`: an edge has just been laid over: [way, line, where its picture was, how high it lay]
func redraw(secs := 0.16, over := []) -> void:
	visible = volume() > 1e-7
	if not visible:
		_now.clear()
		return
	var high := peak()
	var firm := smoothstep(0.0, 0.7, worked)
	var least := maxf(0.0028, high * lerpf(0.10, 0.26, firm))        # the side is so high: loose crumbs run out flat, a sticky lump stands round
	var mid := Vector2.ZERO
	var all := 0.0
	for i in N * N:
		if h[i] > 0.0:
			mid += spot(i) * h[i]
			all += h[i]
	mid /= all
	var start := 0.0
	for i in N * N:
		if h[i] > 0.0008:
			start = maxf(start, spot(i).distance_to(mid))
	start += CELL * 1.5
	var far := PackedFloat32Array()
	far.resize(SPOKES)
	for s in SPOKES:
		var u := _ways[s]
		var r := start
		var was := 0.0
		var y := 0.0
		while r > 0.008:
			y = _round_top(mid + u * r)
			if y > least:
				r += 0.006 * (y - least) / maxf(y - was, 1e-6)
				break
			was = y
			r -= 0.006
		far[s] = maxf(r, 0.008)
	var soft := far.duplicate()
	var shaggy := lerpf(0.0042, 0.0006, firm)
	for go in 1 + roundi(firm * 5.0):                          # a sticky lump has no corners
		for s in SPOKES:
			soft[s] = far[s] * 0.5 + (far[(s + 1) % SPOKES] + far[(s + SPOKES - 1) % SPOKES]) * 0.25
		far = soft.duplicate()
	for s in SPOKES:
		soft[s] += _bumps[s * 5 % 289] * shaggy
	var small := lerpf(0.64, 1.0, smoothstep(0.0, 0.7, float(mean()[1]))) / REPEAT      # the finer it is chopped, the smaller its strands
	var at := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var more := PackedFloat32Array()
	var old := PackedFloat32Array()
	for a in [at, n, c, uv, uv2]:
		a.resize(ALL)
	more.resize(ALL * 2)
	old.resize(ALL * 3)
	var laid: bool = not over.is_empty()
	var rough := lerpf(0.0034, 0.0008, firm)
	var under := UNDER if ball == Vector2.ZERO else 0.003
	var belly := high * 0.42 if carried else 0.0               # in two hands it is round underneath too
	for i in TOP:
		var s := (i - 1) % SPOKES if i else 0
		var q := _q[(i - 1) / SPOKES + 1] if i else 0.0
		var p := mid + _ways[s] * soft[s] * q
		var y := _round_top(p)
		var up := y - under * (1.0 - smoothstep(0.0, least, y)) + _bumps[i % 289] * rough * smoothstep(least, least + 0.012, y)
		if carried:
			at[i] = Vector3(p.x, belly + up * 0.58, p.y)
		else:
			at[i] = Vector3(p.x, _ground(p) + up, p.y)
		var o := (p / CELL + Vector2.ONE * HALF).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
		var k := int(o.y) * N + int(o.x)
		var f := o - o.floor()
		var w0 := (1.0 - f.x) * (1.0 - f.y) * h[k] + 1e-9
		var w1 := f.x * (1.0 - f.y) * h[k + 1]
		var w2 := (1.0 - f.x) * f.y * h[k + N]
		var w3 := f.x * f.y * h[k + N + 1]
		var w := w0 + w1 + w2 + w3
		c[i] = (what[k] * w0 + what[k + 1] * w1 + what[k + N] * w2 + what[k + N + 1] * w3) / w
		more[i * 2] = (fine[k] * w0 + fine[k + 1] * w1 + fine[k + N] * w2 + fine[k + N + 1] * w3) / w
		uv2[i] = _skin_at(p) * small
		uv[i] = uv2[i]
		if laid:
			var away: float = p.dot(over[0]) - float(over[1])
			var from := p - (over[0] as Vector2) * 2.0 * away
			var lay := _skin_of(over[2], from)
			if away < 0.0 and _old_top(over[3], from) > least * 0.6:
				uv[i] = lay * small + TURNED
				more[i * 2 + 1] = 1.0
				old[i * 3 + 1] = 2.0 * float(over[4]) - at[i].y + _ground(p)      # it still lies up there, and sinks down
			else:
				uv[i] = _skin_of(over[2], p) * small
	for s in SPOKES:
		var i := TOP - SPOKES + s
		var u := _ways[s]
		var fat := least if not carried else belly * 0.9
		for k in 2 + BELOW:
			var j := TOP + k * SPOKES + s
			var r := soft[s]
			var y := 0.0
			if k == 0:
				r += minf(fat * 0.42, 0.007)
				y = 0.45
			elif k == 1:
				r += minf(fat * 0.10, 0.002)
			else:
				r *= 1.0 - (k - 1) / (BELOW + 1.0)
			var p := mid + u * r
			if carried:
				var d := minf(r / (soft[s] + 0.004), 1.0)
				at[j] = Vector3(p.x, belly * (1.0 - sqrt(maxf(0.0, 1.0 - d * d)) * 0.95) if k else belly + least * 0.2, p.y)
			else:
				at[j] = Vector3(p.x, _ground(p) + (least * y if k == 0 else -0.002), p.y)
			c[j] = c[i]
			more[j * 2] = more[i * 2]
			more[j * 2 + 1] = more[i * 2 + 1]
			var on := (uv[i] - uv[i - SPOKES]).limit_length(0.05) / maxf(0.003, soft[s] * (1.0 - _q[RINGS - 1]))
			uv[j] = uv[i] + on * least * (0.8 if k == 0 else 1.3) if k < 2 else uv[i] + u * (soft[s] - r) * small + TURNED
			uv2[j] = uv2[i] + (uv[j] - uv[i])
	at[ALL - 1] = Vector3(mid.x, 0.03 * belly if carried else _ground(mid) - 0.002, mid.y)
	c[ALL - 1] = c[0]
	uv[ALL - 1] = uv[0] + TURNED
	uv2[ALL - 1] = uv2[0] + TURNED
	n[0] = Vector3.UP
	n[ALL - 1] = Vector3.DOWN
	for r in range(1, RINGS + 3 + BELOW):
		var o := 1 + (r - 1) * SPOKES
		for s in SPOKES:
			var i := o + s
			var inner := at[0] if r == 1 else at[i - SPOKES]
			var outer := at[i + SPOKES] if r < RINGS + 2 + BELOW else at[ALL - 1]
			n[i] = (at[o + (s + 1) % SPOKES] - at[o + (s + SPOKES - 1) % SPOKES]).cross(outer - inner).normalized()
	if _now.size() != ALL or secs <= 0.0:                     # from where it was drawn last to where it is now
		_now = at.duplicate()
		_grow = 1.0
	else:
		_grow = 0.0
		_long = secs
	for i in ALL:
		var y := old[i * 3 + 1]
		var p := _now[i] if not laid else at[i]
		if laid and y > 0.0:
			p.y = y
		old[i * 3] = p.x
		old[i * 3 + 1] = p.y
		old[i * 3 + 2] = p.z
	_now = at
	if laid:
		_swap = 0.0
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_CUSTOM0] = old
	a[Mesh.ARRAY_CUSTOM1] = more
	a[Mesh.ARRAY_INDEX] = _index
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	mesh = _mesh
	_paint.set_shader_parameter("worked", worked)
	_paint.set_shader_parameter("wet", wet)
	_paint.set_shader_parameter("grow", _grow)
	_paint.set_shader_parameter("swap", _swap)


static func _skin_of(all: PackedVector2Array, p: Vector2) -> Vector2:
	var q := (p / CELL + Vector2.ONE * HALF).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
	var o := int(q.y) * N + int(q.x)
	var f := q - q.floor()
	return all[o].lerp(all[o + 1], f.x).lerp(all[o + N].lerp(all[o + N + 1], f.x), f.y)


static func _old_top(all: PackedFloat32Array, p: Vector2) -> float:
	var q := p / CELL + Vector2.ONE * HALF
	if q.x < 0.0 or q.y < 0.0 or q.x > N - 1.001 or q.y > N - 1.001:
		return 0.0
	var o := int(q.y) * N + int(q.x)
	var f := q - q.floor()
	return lerpf(lerpf(all[o], all[o + 1], f.x), lerpf(all[o + N], all[o + N + 1], f.x), f.y)


# ------------------------------------------------------------ between two steps: what moves without being reckoned

func _process(dt: float) -> void:
	if not visible:
		return
	if _grow < 1.0:
		_grow = minf(1.0, _grow + dt / _long)
		_paint.set_shader_parameter("grow", smoothstep(0.0, 1.0, _grow))
	if _swap < 1.0:
		_swap = minf(1.0, _swap + dt / 0.55)
		_paint.set_shader_parameter("swap", _swap)
	if absf(_spin) > 0.0005:
		var by := _spin * (1.0 - exp(-13.0 * dt))
		_spin -= by
		rotation.y = wrapf(rotation.y + by, -PI, PI)


var _spin := 0.0


## it is turned a little on the spot, radians
func turn(by: float) -> void:
	_spin += by


## the way it lies once it has stopped turning: what is sent to friends is measured in this
func settled() -> Basis:
	return Basis(Vector3.UP, rotation.y + _spin)


## a place seen from above, in the space of the thing it lies in: where that is in the heap
func own(p: Vector2) -> Vector2:
	var q := settled().inverse() * Vector3(p.x, 0, p.y)
	return Vector2(q.x, q.z)


## it is already where it is going to be: for one who has just come in
func still() -> void:
	rotation.y += _spin
	_spin = 0.0
	_bend = {}
	_paint.set_shader_parameter("bend", Vector4.ZERO)
	redraw(0.0)


## Hands that lean into it, anybody's: it gives way under them and comes up beside them. When it is sticky it comes up with them for a moment
func feel(kitchen: Kitchen) -> void:
	_touch.clear()
	_deep.clear()
	var inv := global_transform.affine_inverse()
	for c: Cook in kitchen.cooks.values():
		for hand: Hand in c.hands:
			if hand.held or hand.mood != "press" and hand.mood != "squeeze" and hand.mood != "fist" or hand.shown.origin.distance_squared_to(global_position) > 0.05:
				continue
			for k in 2:
				var sole: Array = (KNUCKLES if hand.mood == "fist" else SOLES)[k]
				var spot_: Vector3 = sole[0]
				spot_.x *= hand.side
				var p := inv * (hand.shown * spot_)
				var in_ := top(Vector2(p.x, p.z)) - p.y
				var key := hand.get_instance_id() * 2 + k
				if in_ > 0.004:
					_stuck[key] = 0.004 + 0.020 * smoothstep(0.25, 0.9, worked)
				elif in_ < 0.0:
					if not _stuck.has(key) or -in_ > _stuck[key]:
						_stuck.erase(key)
						continue
				if _touch.size() < 4:
					_touch.append(Vector4(p.x, p.y, p.z, sole[1]))
					_deep.append(in_)
	var n := _touch.size()
	if n == 0 and _felt == 0:
		return
	_felt = n
	while _touch.size() < 4:
		_touch.append(Vector4.ZERO)
		_deep.append(0.0)
	_paint.set_shader_parameter("touch", _touch)
	_paint.set_shader_parameter("deep", _deep)


var _felt := 0


# ------------------------------------------------------------ laying its edge over

## how far out it goes this way
func far_out(way: Vector2) -> float:
	var out := 0.0
	for i in N * N:
		if h[i] > 0.005:
			out = maxf(out, spot(i).dot(way))
	return out + CELL * 0.5


## fingers under the edge that lies furthest this way; `part` of the whole length goes over
func take_edge(way: Vector2, part := 0.42) -> void:
	way = way.normalized()
	var far := far_out(way)
	var to := far - (far + far_out(-way)) * part
	var high := 0.0
	var some := 0
	for k in range(-2, 3):
		var y := _round_top(way * to + way.orthogonal() * k * 0.018)
		if y > 0.004:
			high += y
			some += 1
	_bend = {way = way, far = far, to = to, line = far, high = maxf(0.010, high / maxi(some, 1))}


## 0 it lies as before .. 1 the edge is all the way over
func fold_to(share: float) -> void:
	if _bend.is_empty():
		return
	_bend.line = lerpf(_bend.far, _bend.to, clampf(share, 0.0, 1.0))
	_paint.set_shader_parameter("bend", Vector4(_bend.way.x, _bend.way.y, _bend.line, 1.0))
	_paint.set_shader_parameter("bend_high", _bend.high)


func folding() -> bool:
	return not _bend.is_empty()


## where that edge is now, in its own space
func held_edge() -> Vector3:
	var w: Vector2 = _bend.way
	var a: float = _bend.far - _bend.line
	var high: float = _bend.high
	var turn_ := PI * 0.5 * high
	var y := high * 0.35
	if a < turn_:
		var t := PI * a / turn_
		var q := w * (float(_bend.line) + sin(t) * (high - y))
		return Vector3(q.x, _ground(q) + high - cos(t) * (high - y), q.y)
	var q := w * (float(_bend.line) - (a - turn_))
	return Vector3(q.x, _ground(q) + 2.0 * high - y, q.y)


## the edge lies on the rest now, and both become one
func lay(way: Vector2, line: float) -> void:
	way = way.normalized()
	var high: float = _bend.high if _bend else 0.03
	_bend = {}
	_paint.set_shader_parameter("bend", Vector4.ZERO)
	var was := h.duplicate()
	var lay_ := pic.duplicate()
	var out := []
	for i in N * N:
		var p := spot(i)
		var s := p.dot(way) - line
		if s > 0.0 and h[i] > 0.0:
			out.append([p - way * 2.0 * s, h[i], what[i], fine[i]])
			h[i] = 0.0
	for o: Array in out:
		var q := ((o[0] as Vector2) / CELL + Vector2.ONE * HALF).clamp(Vector2.ZERO, Vector2.ONE * (N - 1.001))
		var k := int(q.y) * N + int(q.x)
		var f := q - q.floor()
		_put(_in(k), o[1] * (1.0 - f.x) * (1.0 - f.y), o[2], o[3])
		_put(_in(k + 1), o[1] * f.x * (1.0 - f.y), o[2], o[3])
		_put(_in(k + N), o[1] * (1.0 - f.x) * f.y, o[2], o[3])
		_put(_in(k + N + 1), o[1] * f.x * f.y, o[2], o[3])
	slide(4)
	dome(0.22)
	for i in N * N:                                          # a new picture, not stretched
		pic[i] = spot(i) + TURNED * (0.03 + absf(line)) + way * 0.05
	redraw(0.20, [way, line, lay_, was, high])


## It draws itself together into a round lump, by this much
func dome(much: float) -> void:
	var v := volume()
	var r := minf(pow(v / 1.108, 1.0 / 3.0), wide)
	var top_ := v / (2.094 * r * r)
	var c := mean()
	for i in N * N:
		var d := _far[i] / r
		var want := top_ * sqrt(1.0 - d * d) if d < 1.0 else 0.0
		if want > h[i]:
			_put(i, (want - h[i]) * much, c[0], c[1])
		else:
			h[i] += (want - h[i]) * much
	fit(v)


func pack() -> Array:
	var a := PackedByteArray()
	a.resize(N * N * 6)
	for i in N * N:
		a[i * 6] = clampi(roundi(h[i] / 0.10 * 255.0), 0, 255)
		a[i * 6 + 1] = roundi(clampf(fine[i], 0.0, 1.0) * 255.0)
		for k in 4:
			a[i * 6 + 2 + k] = roundi(clampf(what[i][k], 0.0, 1.0) * 255.0)
	return [volume(), a.compress(FileAccess.COMPRESSION_ZSTD), wet, worked, rotation.y + _spin]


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
	rotation.y = w[4]
	_spin = 0.0
