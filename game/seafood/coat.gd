class_name Coat
extends RefCounted
## The sauce on an open carp: a map that knows for every place how many millimetres lie there and in what colour. A brush puts on a thin coat with
## the lines of its hairs, a spoon a thick one that is pushed along and leaves a low ridge at its side, and what is poured runs apart.
## Tamarind is no coat but a film: it lies on the meat like dark varnish, and what is under it shows through.
## Places are metres in the open fish: x across from its middle, y along it from the front. Drawn by carp.gdshader.

const W := 64                            # dots along the fish
const H := 64                            # and across
const LONG := 0.324                      # what the map covers, metres
const WIDE := 0.330
const BYTES := W * H * 7                 # what pack() makes
const DX := WIDE / H
const DY := LONG / W
const FILM := 0.30                       # so many millimetres of tamarind are a full stroke
const MOST := 8.0                        # millimetres for a full dot, as in fold.gdshaderinc

var mm := PackedFloat32Array()
var hue := PackedByteArray()             # r, g, b
var pulp := PackedFloat32Array()         # 0 smooth .. 1 full of onion and tomato
var dried := PackedFloat32Array()        # 0 just put on .. 1 dried on .. 2 burnt
var film := PackedFloat32Array()         # tamarind, 0 none .. 1 as dark as it gets
var changed := true
var _tex: ImageTexture


func _init() -> void:
	for a: PackedFloat32Array in [mm, pulp, dried, film]:
		a.resize(W * H)
	hue.resize(W * H * 3)


static func on(p: Vector2, inside := 0.0) -> bool:
	return p.y > inside and p.y < LONG - inside and absf(p.x) < Carp.along(Carp.HIGH, p.y / LONG) - inside


static func dot(p: Vector2) -> int:
	return clampi(int(p.y / DY), 0, W - 1) + W * clampi(int((p.x / WIDE + 0.5) * H), 0, H - 1)


static func middle(i: int) -> Vector2:
	return Vector2(((i / W + 0.5) / H - 0.5) * WIDE, (i % W + 0.5) * DY)


func high(p: Vector2) -> float:
	return mm[dot(p)] * 0.001


func colour(p: Vector2) -> Color:
	var i := dot(p) * 3
	return Color8(hue[i], hue[i + 1], hue[i + 2])


## it goes with the bite
func scrape(p: Vector2, r: float) -> void:
	_blot(p, r, func(i: int, k: float) -> void:
		mm[i] *= 1.0 - minf(1.0, k * 2.4)
		film[i] *= 1.0 - minf(1.0, k * 2.4))
	changed = true


## millilitres
func much() -> float:
	var s := 0.0
	for x in mm:
		s += x
	return s * DX * DY * 1000.0


## every dot within r of a place: what(its number, 1 in the middle to 0 at the rim)
func _blot(p: Vector2, r: float, what: Callable) -> void:
	for y in range(maxi(0, int(((p.x - r) / WIDE + 0.5) * H)), mini(H, int(((p.x + r) / WIDE + 0.5) * H) + 1)):
		for x in range(maxi(0, int((p.y - r) / DY)), mini(W, int((p.y + r) / DY) + 1)):
			var i := x + W * y
			var q := middle(i)
			var k := 1.0 - (q - p).length_squared() / (r * r)
			if k > 0.0 and on(q):
				what.call(i, k)


func _mix(i: int, add: float, c: Color, how_pulpy: float) -> void:
	if add <= 0.0:
		return
	var t := add / (add + mm[i] * 0.55)                      # what is on top is what one sees
	for q in 3:
		hue[i * 3 + q] = int(lerpf(hue[i * 3 + q], [c.r8, c.g8, c.b8][q], t))
	pulp[i] = lerpf(pulp[i], how_pulpy, t)
	dried[i] = lerpf(dried[i], 0.0, t)
	mm[i] = minf(mm[i] + add, 14.0)


## so its colour reaches a little further than the sauce, and there is no dark rim between two dots
func _bleed(p: Vector2, r: float, c: Color) -> void:
	_blot(p, r, func(i: int, _k: float) -> void:
		if mm[i] < 0.03:
			hue[i * 3] = c.r8
			hue[i * 3 + 1] = c.g8
			hue[i * 3 + 2] = c.b8)


## poured on, or a drop
func pour(p: Vector2, ml: float, c: Color, how_pulpy: float, r := 0.016) -> void:
	var all := [0.0]
	_blot(p, r, func(_i: int, k: float) -> void: all[0] += k)
	if all[0] <= 0.0:
		return
	_bleed(p, r + 0.045, c)
	_blot(p, r, func(i: int, k: float) -> void: _mix(i, ml * k / (all[0] * DX * DY * 1000.0), c, how_pulpy))
	_run(p, 0.055)
	changed = true


## Thick sauce runs to where it is thinner. What reaches the edge stays on it
func _run(p: Vector2, r: float) -> void:
	for turn in 3:
		_blot(p, r, func(i: int, _k: float) -> void:
			if mm[i] > 1.3 and i % W > 0 and i % W < W - 1 and i > W and i < W * (H - 1):
				for j: int in [i - 1, i + 1, i - W, i + W]:
					var d := mm[i] - mm[j]
					if d > 0.5 and on(middle(j), 0.004):
						_carry(i, j, (d - 0.5) * 0.20))


func _carry(from: int, to: int, some: float) -> void:
	var c := Color8(hue[from * 3], hue[from * 3 + 1], hue[from * 3 + 2])
	mm[from] -= some
	_mix(to, some, c, pulp[from])


## Put on by hand, from here to there. `streaks`: 1 a brush, whose hairs leave lines, 0 the back of a spoon
func stroke(from: Vector2, to: Vector2, ml: float, c: Color, how_pulpy: float, r: float, streaks: float) -> void:
	var way := to - from
	var far := way.length()
	way = way / far if far > 0.0001 else Vector2(1, 0)
	var side := way.orthogonal()
	var steps := maxi(1, ceili(far / 0.006))
	for s in steps:
		var p := from.lerp(to, (s + 1.0) / steps)
		_bleed(p, r + 0.012, c)
		var all := [0.0]
		var share := {}
		_blot(p, r, func(i: int, k: float) -> void:
			var q := middle(i)
			var line := (q.dot(side) + 0.5) * 210.0
			var hair := 0.5 + 0.5 * sin(line * 2.1 + 3.0 * sin(line * 0.63 + q.dot(way) * 9.0))
			var w := minf(1.0, k * 2.2) * lerpf(1.0, 0.25 + 1.1 * hair, streaks)
			share[i] = w
			all[0] += w)
		if all[0] <= 0.0:
			continue
		for i: int in share:
			_mix(i, ml / steps * share[i] / (all[0] * DX * DY * 1000.0), c, how_pulpy)
		if streaks < 0.5:
			_push(p, way, side, r)
	changed = true


## Tamarind, put on with the brush or a spoon. The first stroke is dark already, with the lines of the hairs in it, and a second one fills them
func varnish(from: Vector2, to: Vector2, ml: float, r: float, streaks: float) -> void:
	var way := to - from
	var far := way.length()
	way = way / far if far > 0.0001 else Vector2(1, 0)
	var side := way.orthogonal()
	var steps := maxi(1, ceili(far / 0.006))
	var some := minf(1.0, ml / (2.0 * r * maxf(far, 0.004) * 1000.0) / FILM) * minf(1.0, maxf(far, 0.004) / steps / r * 2.2)
	for s in steps:
		_blot(from.lerp(to, (s + 1.0) / steps), r * 1.08, func(i: int, k: float) -> void:
			var line := (middle(i).dot(side) + 0.5) * 210.0
			var hair := 0.5 + 0.5 * sin(line * 2.1 + 3.0 * sin(line * 0.63 + middle(i).dot(way) * 9.0))
			film[i] += (1.0 - film[i]) * some * minf(1.0, k * 3.0) * lerpf(1.0, 0.22 + 1.0 * hair, streaks))
	changed = true


## and where it runs down in a stream
func soak(p: Vector2, ml: float, r := 0.022) -> void:
	_blot(p, r, func(i: int, k: float) -> void: film[i] += (1.0 - film[i]) * minf(1.0, ml * k * 0.9))
	changed = true


## the round back of a spoon takes along what is too much, and what gives way makes a ridge beside it
func _push(p: Vector2, way: Vector2, side: Vector2, r: float) -> void:
	var take := {}
	_blot(p, r, func(i: int, k: float) -> void:
		var more := mm[i] - 1.5
		if more > 0.0:
			take[i] = more * minf(0.7, k * 1.4))
	for i: int in take:
		var q := middle(i)
		var go := q + way * 0.0085 + side * (q - p).dot(side) * 0.16
		if on(go, 0.004):
			_carry(i, dot(go), take[i])
	var was := mm.duplicate()
	_blot(p, r + 0.010, func(i: int, _k: float) -> void:
		if i > W and i < W * (H - 1) and i % W > 0 and i % W < W - 1 and was[i] > 0.05:
			mm[i] = lerpf(was[i], (was[i - 1] + was[i + 1] + was[i - W] + was[i + W]) * 0.25, 0.20))


## the fire dries it. `heat`: 0..1 for each of the fish's own places, see Carp.cook
func bake(heat: PackedFloat32Array, dt: float) -> void:
	for y in H:
		for x in W:
			var i := y * W + x
			if mm[i] > 0.05:
				var q := middle(i)
				var u := clampi(int(q.y / LONG * Carp.ALONG), 0, Carp.ALONG - 1)
				var v := clampi(int((0.5 + 0.5 * q.x / Carp.along(Carp.HIGH, q.y / LONG)) * Carp.ACROSS), 0, Carp.ACROSS - 1)
				dried[i] = minf(2.0, dried[i] + dt * heat[v * Carp.ALONG + u] * 0.050 / (0.6 + 0.22 * mm[i]))
	changed = true


## for the shader: two pictures over each other. Above r, g, b and how thick, below how dry, how pulpy and the film of tamarind
func picture() -> ImageTexture:
	if changed or _tex == null:
		changed = false
		var a := PackedByteArray()
		a.resize(W * H * 8)
		for i in W * H:
			var k := i * 4
			a[k] = hue[i * 3]
			a[k + 1] = hue[i * 3 + 1]
			a[k + 2] = hue[i * 3 + 2]
			a[k + 3] = clampi(int(mm[i] / MOST * 255.0), 0, 255)
			k += W * H * 4
			a[k] = clampi(int(dried[i] * 127.5), 0, 255)
			a[k + 1] = clampi(int(pulp[i] * 255.0), 0, 255)
			a[k + 2] = clampi(int(film[i] * 255.0), 0, 255)
			a[k + 3] = 255
		var im := Image.create_from_data(W, H * 2, false, Image.FORMAT_RGBA8, a)
		if _tex == null:
			_tex = ImageTexture.create_from_image(im)
		else:
			_tex.update(im)
	return _tex


func pack() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	for i in W * H:
		out[i] = clampi(int(mm[i] * 18.0 + 0.5), 0, 255)
		out[W * H + i] = clampi(int(pulp[i] * 255.0), 0, 255)
		out[W * H * 2 + i] = clampi(int(dried[i] * 127.5), 0, 255)
		for q in 3:
			out[W * H * (3 + q) + i] = hue[i * 3 + q]
		out[W * H * 6 + i] = clampi(int(film[i] * 255.0), 0, 255)
	return out


func unpack(d: PackedByteArray) -> void:
	if d.size() != BYTES:
		return
	for i in W * H:
		mm[i] = d[i] / 18.0
		pulp[i] = d[W * H + i] / 255.0
		dried[i] = d[W * H * 2 + i] / 127.5
		for q in 3:
			hue[i * 3 + q] = d[W * H * (3 + q) + i]
		film[i] = d[W * H * 6 + i] / 255.0
	changed = true


func copy() -> Coat:
	var c := Coat.new()
	c.mm = mm.duplicate()
	c.hue = hue.duplicate()
	c.pulp = pulp.duplicate()
	c.dried = dried.duplicate()
	c.film = film.duplicate()
	return c
