class_name Pack
extends RefCounted
## What is packed in a pot, or has been turned over onto a tray: every roll has its place and lies on what is under it.
## Places are in the space of the vessel, a roll's own zero is its middle and it lies along x.

const N := 34                    # cells of the height map across

var r := 0.157                   # how wide the inside is
var low := 0.012                 # and where its floor is
var what: Array[Wrap] = []
var at: Array[Transform3D] = []
var pressed := 0.0               # 0 as laid .. 1 pressed down hard
var rested := 0.0                # seconds off the fire, once it is cooked
var stuck := 0.0                 # how much sticks to the pot
var crust := 0.0                 # how brown the bottom layer is: that is the top later
var heat := 16.0
var dry := 0.0                   # seconds without any sauce over the fire
var boil := 0.0                  # how hard it boils right now: the lid rattles
var sauce := 0.0                 # how high it stands between them, over the vessel's zero
var dye := Color(0.6, 0.2, 0.08)      # and its colour
var plate := false               # the clay plate lies on it: everything under it is flat, and the sauce comes up only along the wall
var _grown := 0.0                # how thick a piece was on average when they were last laid
var changed := true
var cake := false                # turned over: it stands by itself
var walls := []                  # a plate, a bowl: its inside from the floor up, [radius, height]. A pot's walls are straight, there `r` is enough
var _h := PackedFloat32Array()


func _init(radius := 0.157, floor_ := 0.012, inside := []) -> void:
	r = radius
	low = floor_
	walls = inside
	_h.resize(N * N)
	_ground()


## the vessel alone
func _ground() -> void:
	_h.fill(low)
	if walls.is_empty():
		return
	for i in _h.size():
		var d := Vector2((i % N + 0.5) / N * 2.0 - 1.0, (i / N + 0.5) / N * 2.0 - 1.0).length() * r
		for k in range(1, walls.size()):
			if d > float(walls[k - 1][0]):
				_h[i] = lerpf(walls[k - 1][1], walls[k][1], clampf((d - float(walls[k - 1][0])) / maxf(float(walls[k][0]) - float(walls[k - 1][0]), 0.001), 0.0, 1.0))


func empty() -> bool:
	return what.is_empty()


## how long and how thick a piece is: [half its length, half its thickness]
static func size(w: Wrap) -> Vector2:
	return w.size()


# ---------------------------------------------------------------- where the next one goes

func _cell(x: float, z: float) -> int:
	return clampi(int((z / r * 0.5 + 0.5) * N), 0, N - 1) * N + clampi(int((x / r * 0.5 + 0.5) * N), 0, N - 1)


## how high it would lie there: on what it touches, not on every tip
## `soft`: it is squeezed in where it doesn't quite fit
func rest(p: Vector2, yaw: float, s: Vector2, wide := 0.0, soft := 2) -> float:
	wide = maxf(wide, s.y)
	var along := Vector2(cos(yaw), -sin(yaw))
	var side := Vector2(-along.y, along.x)
	var all := PackedFloat32Array()
	for i in 5:
		for k in 3:
			var q := p + along * s.x * (i - 2) * 0.42 + side * wide * (k - 1) * 0.62
			all.append(_h[_cell(q.x, q.y)])
	all.sort()
	return all[14 - soft]


## the best free place for it near there, as close to its neighbours as it goes: a transform in the vessel
func place(w: Wrap, near: Vector2, salt := 0.0) -> Transform3D:
	if w.kind == "rib":
		return _place_rib(w, near, salt)
	var s := size(w)
	var out := sqrt(maxf(r * r - s.x * s.x, 0.0001)) - s.y - 0.001        # it lies along the wall
	var best := Vector3(0, 0, 0)
	var least := INF
	var tries: Array[Vector3] = []                           # x, z, yaw
	var a0 := atan2(near.y, near.x) if near.length() > 0.01 else salt * TAU
	var ring := 0
	var ro := out
	while ro > s.y * 0.9:
		tries.append(Vector3(cos(a0) * ro, sin(a0) * ro, -a0 - PI / 2.0))
		ro -= s.y * 2.02
		ring += 1
	for k: float in [0.0, -s.y, s.y]:                        # and the hole that every ring leaves in the middle
		tries.append(Vector3(cos(salt * PI) * k, sin(salt * PI) * k, PI / 2.0 - salt * PI))
	for i in range(maxi(0, what.size() - 34), what.size()):
		var t := at[i].origin
		var pr := Vector2(t.x, t.z).length()
		if Vector2(t.x, t.z).distance_to(near) > r * 1.15 or pr < 0.02:
			continue
		var o := size(what[i])
		var a := atan2(t.z, t.x)
		var mine := clampf(roundf((out - pr) / (s.y * 2.02)), 0.0, 9.0)      # the same ring, in my own thickness
		var pm := maxf(out - mine * s.y * 2.02, 0.012)
		var step := (o.x + s.x + 0.002) / pm
		for to: float in [a - step, a + step]:
			tries.append(Vector3(cos(to) * pm, sin(to) * pm, -to - PI / 2.0))
		var inner := pr - o.y - s.y
		if inner > s.y * 0.8:
			tries.append(Vector3(cos(a) * inner, sin(a) * inner, -a - PI / 2.0))
	for t in tries:
		var h := rest(Vector2(t.x, t.y), t.z, s, 0.0, 2 if Vector2(t.x, t.y).length() > s.y * 2.5 else 6)
		var cost := (h - low) * 9.0 + Vector2(t.x, t.y).distance_to(near) + (out - Vector2(t.x, t.y).length()) * 0.45      # from the outside in, layer by layer
		if cost < least:
			least = cost
			best = Vector3(t.x, h, t.y)
			_yaw = t.z
	var along := Vector2(cos(_yaw), -sin(_yaw)) * s.x * 0.8
	var h1 := _h[_cell(best.x + along.x, best.z + along.y)]
	var h2 := _h[_cell(best.x - along.x, best.z - along.y)]
	var lean := clampf(atan2(h1 - h2, s.x * 1.6), -0.16, 0.16) * 0.7
	return Transform3D(Basis(Vector3.UP, _yaw + (salt - 0.5) * 0.10) * Basis(Vector3.BACK, lean) * Basis(Vector3.RIGHT, salt * 0.5), Vector3(best.x, best.y + s.y * 0.94, best.z))


var _yaw := 0.0


## Chops go on the floor like the petals of a flower: the meat in the middle, the bones outwards, each a little over the last one. Turned
## over they are the heart of the dish. Seven to a ring, so that four of them never stand square to each other
func _place_rib(w: Wrap, near: Vector2, salt: float) -> Transform3D:
	var s := size(w)
	var ro := maxf(minf(RIB_OUT, r - s.x * 1.25), 0.02)
	var a0 := atan2(near.y, near.x) if near.length() > 0.01 else salt * TAU
	for i in what.size():
		if what[i].kind == "rib":
			var a := atan2(at[i].origin.z, at[i].origin.x)
			a0 = a + roundf(angle_difference(a, a0) / (TAU / 7.0)) * TAU / 7.0
			break
	var best := Vector2(0, low)
	var least := INF
	for i in 7:
		var a := a0 + TAU / 7.0 * i
		var h := rest(Vector2(cos(a), sin(a)) * ro, RIB_TURN - a, s, w.wide())
		var cost := (h - low) * 6.0 + (Vector2(cos(a), sin(a)) * ro).distance_to(near)
		if cost < least:
			least = cost
			best = Vector2(a, h)
	_yaw = RIB_TURN - best.x
	return Transform3D(Basis(Vector3.UP, _yaw + (salt - 0.5) * 0.10) * Basis(Vector3.RIGHT, 0.16), Vector3(cos(best.x) * ro, best.y + s.y * 0.96, sin(best.x) * ro))


const RIB_TURN := 0.30           # so far from pointing right out of the middle
const RIB_OUT := 0.062


## it lies there now
func add(w: Wrap, t: Transform3D) -> void:
	what.append(w)
	at.append(t)
	_raise(w, t)
	_grown = _thick()
	pressed *= 1.0 - 1.0 / what.size()
	changed = true


func _raise(w: Wrap, t: Transform3D) -> void:
	var s := size(w)
	var x := t.basis.x
	var along := Vector2(x.x, x.z).normalized()
	var side := Vector2(-along.y, along.x)
	for i in 13:
		for k in 5:
			var off := (k - 2) * 0.42
			var q := Vector2(t.origin.x, t.origin.z) + along * s.x * (i - 6) / 6.3 + side * w.wide() * off
			if q.length() < r:
				var c := _cell(q.x, q.y)
				_h[c] = maxf(_h[c], t.origin.y + s.y * sqrt(maxf(0.0, 1.0 - off * off)) * 0.94)


## some were taken away: where the others come to lie now. Nothing goes up, and what still lies on something stays
func settled() -> Array[Transform3D]:
	var to := at.duplicate()
	var order := range(what.size())
	order.sort_custom(func(a: int, b: int) -> bool: return at[a].origin.y - size(what[a]).y < at[b].origin.y - size(what[b]).y)
	_ground()
	for i: int in order:
		var s := size(what[i])
		var x := at[i].basis.x
		var y := rest(Vector2(at[i].origin.x, at[i].origin.z), atan2(-x.z, x.x), s, what[i].wide(), 0) + s.y * 0.94
		if y < at[i].origin.y - 0.004:
			to[i].origin.y = y
		_raise(what[i], to[i])
	return to


func heights() -> void:
	_ground()
	for i in what.size():
		_raise(what[i], at[i])


## nothing lies on it, so it can be lifted out
func loose(i: int) -> bool:
	var s := size(what[i])
	var x := at[i].basis.x
	var along := Vector2(x.x, x.z).normalized()
	var on := 0
	for k in 3:
		var q := Vector2(at[i].origin.x, at[i].origin.z) + along * s.x * (k - 1) * 0.6
		if q.length() < r * 0.97 and _h[_cell(q.x, q.y)] > at[i].origin.y + s.y * 1.6:
			on += 1
	return on < 2


## which one is taken next there: near that place, and with nothing on top of it. -1: there is none so near
func next(near: Vector2, reach: float) -> int:
	var best := -1
	var least := INF
	var high := top()
	for i in what.size():
		var p := at[i].origin
		var far := Vector2(p.x, p.z).distance_to(near)
		var cost := far + (high - p.y) * 0.6
		if far < reach and cost < least and loose(i):
			least = cost
			best = i
	return best


## which one it is on every device: they all know its number of its own
func find(seed_: float) -> int:
	for i in what.size():
		if absf(what[i].seed - seed_) < 0.00002:
			return i
	return -1


## how far it is on the whole: the rice that is least done counts most
func done() -> float:
	if what.is_empty():
		return 0.0
	var all := 0.0
	var least := 9.0
	for w in what:
		var d := minf(minf(w.done, w.meat), w.skin)
		all += d
		least = minf(least, d)
	return lerpf(all / what.size(), least, 0.4)


func _thick() -> float:
	var g := 0.0
	for w in what:
		g += size(w).y
	return g / maxi(what.size(), 1)


## They have swollen: everything moves up, but not over the rim. There they are squeezed, and the fullest open
func grow(rim: float) -> void:
	var now := _thick()
	if _grown <= 0.0:
		_grown = now
	if absf(now / maxf(_grown, 0.0001) - 1.0) < 0.012:
		return
	var k := now / _grown
	var high := top()
	if low + (high - low) * k > rim:
		var over := (low + (high - low) * k - rim) / 0.02
		k = maxf(1.0, (rim - low) / maxf(high - low, 0.001))
		pressed = minf(1.0, pressed + 0.05)
		for w in what:
			if w.ml() > w.most() * 0.58:
				w.burst = minf(1.0, w.burst + 0.06 * over)
	_grown = now
	for i in at.size():
		at[i].origin.y = low + (at[i].origin.y - low) * k
	heights()
	changed = true


## how high it is on the whole, and at its highest
func top() -> float:
	var t := low
	for h in _h:
		t = maxf(t, h)
	return t


## the highest one's back, to the millimetre
func tips() -> float:
	var t := low
	for i in at.size():
		t = maxf(t, at[i].origin.y + size(what[i]).y * (1.0 + 0.16 * what[i].burst))
	return t


func high_at(x: float, z: float) -> float:
	return _h[_cell(x, z)]


## how high the middle of the heap is on average, for something flat that lies on it
func level() -> float:
	var all := 0.0
	var n := 0
	for z in range(4, N - 4, 3):
		for x in range(4, N - 4, 3):
			var q := Vector2((x + 0.5) / N * 2.0 - 1.0, (z + 0.5) / N * 2.0 - 1.0)
			if q.length() < 0.8:
				all += _h[z * N + x]
				n += 1
	return all / maxi(n, 1)


func ml() -> float:
	var v := 0.0
	for w in what:
		var s := size(w)
		v += PI * s.y * w.wide() * s.x * 1.8e6
	return v


## 0 loose with gaps .. 1 packed tight: how much of its room is really filled
func firm() -> float:
	if what.is_empty():
		return 0.0
	var room := PI * r * r * maxf(level() - low, 0.02) * 1e6
	return clampf(ml() / room / 0.78, 0.0, 1.0) * 0.75 + pressed * 0.25


## both hands lean on it: everything moves closer
func press(much: float) -> void:
	var was := pressed
	pressed = clampf(pressed + much, 0.0, 1.0)
	var k := (1.0 - 0.13 * pressed) / (1.0 - 0.13 * was)
	for i in at.size():
		at[i].origin.y = low + (at[i].origin.y - low) * k
	for i in _h.size():
		_h[i] = low + (_h[i] - low) * k
	changed = true


## something flat and heavy lies on it: whatever stands out goes down as far as the others
func flatten() -> void:
	var flat := low + maxf(ml() * 1e-6 / (PI * r * r) / 0.70, 0.016)      # by how much there is, so it comes to rest
	var some := false
	for i in at.size():
		var over := at[i].origin.y + size(what[i]).y - flat
		if over > 0.0004:
			at[i].origin.y = maxf(at[i].origin.y - over, low + size(what[i]).y)
			some = true
	if some:
		heights()
		changed = true


# ---------------------------------------------------------------- turned over

## All of it lies upside down on a tray now: what was at the bottom is the top. `axis`: it was turned about that, in the pot's space.
## `rim`: how high the pot is
func turn_over(axis: Vector3, rim: float, floor_: float) -> void:
	var b := Basis(axis, PI)
	var gap := rim - top()                                   # so far it falls inside the pot
	for i in at.size():
		var p := at[i].origin
		var q := b * Vector3(p.x, 0, p.z)
		at[i] = Transform3D(b * at[i].basis, Vector3(q.x, maxf(rim - p.y - gap, size(what[i]).y * 0.9) + floor_, q.z))
	low = floor_
	cake = true
	_grown = 0.0
	pressed = clampf(pressed - gap * 2.0, 0.0, 1.0)
	heights()
	changed = true


## The pot comes off: how well does it stand? 1 like a cake .. 0 everything rolls over the tray. `wet`: millilitres of sauce that came along
func stands(fast: float, wet: float) -> float:
	if what.is_empty():
		return 0.0
	var soft := 0.0
	var loose := 0.0
	for w in what:
		soft += smoothstep(0.35, 0.9, w.skin)
		loose += (0.5 if w.tight < 0.06 and w.kind == "leaf" else 0.0) + w.burst * 0.5
	soft /= what.size()
	loose /= what.size()
	var q := 0.10 + 0.55 * smoothstep(0.42, 0.74, firm()) + 0.22 * smoothstep(2.0, 16.0, rested) + 0.15 * soft
	q -= 0.30 * smoothstep(60.0, 420.0, wet) + 0.28 * smoothstep(0.35, 1.1, fast) + 0.45 * loose + 0.35 * (1.0 - soft)
	return clampf(q, 0.0, 1.0)


## They have slid or tumbled out of another vessel onto this one, just as it happens. The same number gives the same heap everywhere
func heap_up(them: Array[Wrap], seed_: int, wide: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	cake = true
	for w in them:
		var a := rng.randf() * TAU
		var s := size(w)
		var d := maxf(wide - s.y - 0.004, 0.0) * sqrt(rng.randf()) * 0.85
		var yaw := rng.randf() * TAU
		var y := rest(Vector2(cos(a), sin(a)) * d, yaw, s, w.wide())
		what.append(w)
		at.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, _spin(w, rng.randf())), Vector3(cos(a) * d, y + s.y * 0.94, sin(a) * d)))
		_raise(w, at[-1])
	changed = true


## A portion on a plate: side by side, all the same way, and the next ones on top between them
func serve_up(them: Array[Wrap], yaw: float) -> void:
	cake = true
	if what:
		var x := at[0].basis.x
		yaw = atan2(-x.z, x.x)
	var wide := r
	for w in them:
		var s := size(w)
		var side := Vector2(sin(yaw), cos(yaw))
		var tries: Array[float] = [0.0]
		for i in what.size():
			var d := Vector2(at[i].origin.x, at[i].origin.z).dot(side)
			var o := what[i].wide()
			tries.append_array([d - o - w.wide(), d + o + w.wide(), d - o, d + o, d])
		var best := 0.0
		var least := INF
		var y := low
		for d in tries:
			if absf(d) > maxf(wide * 0.93 - w.wide() * 0.8, 0.001):
				continue
			var h := rest(side * d, yaw, s, w.wide())
			if h + absf(d) * 0.12 < least:
				least = h + absf(d) * 0.12
				best = d
				y = h
		var own := fposmod(w.seed * 7.31, 1.0) - 0.5
		what.append(w)
		at.append(Transform3D(Basis(Vector3.UP, yaw + own * 0.22) * Basis(Vector3.RIGHT, own * (0.2 if w.kind == "rib" else 0.8)), Vector3(side.x * best, y + s.y * 0.94, side.y * best)))
		_raise(w, at[-1])
	changed = true


## how it has rolled: a round thing any way, a chop falls on one of its two sides
static func _spin(w: Wrap, x: float) -> float:
	return x * TAU if w.kind != "rib" else (PI if x > 0.5 else 0.0) + (x - 0.5) * 0.3


const SETTLES := 0.20


## Where every piece ends up: [new places, how it gets there]. The same number gives the same mess everywhere. `wide`: how far the tray goes
func fall(q: float, seed_: int, wide: float) -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out: Array[Transform3D] = []
	var bad := pow(1.0 - q, 1.4)
	var high := maxf(top() - low, 0.01)
	var dir := rng.randf() * TAU
	var lean := Vector3(cos(dir), 0, sin(dir)) * bad * 0.55
	for i in at.size():
		var t := at[i]
		var s := size(what[i])
		var y := (t.origin.y - low) / high                   # 0 at the tray .. 1 on top
		var side := Vector2(t.origin.x, t.origin.z).length() / r
		var risk := bad * (0.35 + 0.9 * y) * (0.45 + 0.9 * side) + (rng.randf() - 0.5) * 0.5 * bad
		var a := atan2(t.origin.z, t.origin.x) + rng.randf_range(-0.25, 0.25)
		if risk > 0.34 and y > 0.12:                         # this one tumbles down the side
			var d := rng.randf_range(r + s.y, maxf(wide - s.y, r + s.y + 0.01))
			if bad > 0.75 and rng.randf() < 0.12:
				d = wide + 0.04
			out.append(Transform3D(Basis(Vector3.UP, -a - PI / 2.0 + rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, _spin(what[i], rng.randf())), Vector3(cos(a) * d, low + s.y * 0.95 + rng.randf() * s.y * 1.2 * bad, sin(a) * d)))
			continue
		var sink := 1.0 - 0.30 * bad * y                      # the rest leans and sags
		var p := Vector3(t.origin.x, low + (t.origin.y - low) * sink, t.origin.z) + lean * (t.origin.y - low)
		p += Vector3(t.origin.x, 0, t.origin.z) * (bad * 0.22 + SETTLES * (0.6 + 0.8 * rng.randf())) * (1.0 - y)      # even a good one settles into a mound
		var tip := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.5) * bad)
		out.append(Transform3D(tip * t.basis, p))
	return out


func pack() -> Array:
	var t := PackedFloat32Array()
	for a in at:
		var q := a.basis.get_rotation_quaternion()
		t.append_array([a.origin.x, a.origin.y, a.origin.z, q.x, q.y, q.z, q.w])
	return [r, low, PackedFloat32Array([pressed, rested, stuck, crust, 1.0 if cake else 0.0, heat]), what.map(func(w: Wrap) -> Array: return w.pack()), t]


static func from(w: Array) -> Pack:
	if w.size() != 5 or not w[2] is PackedFloat32Array or w[2].size() != 6 or not w[3] is Array or not w[4] is PackedFloat32Array or w[4].size() != w[3].size() * 7:
		return null
	var o := Pack.new(clampf(w[0], 0.02, 0.5), clampf(w[1], 0.0, 0.2))
	o.pressed = w[2][0]
	o.rested = w[2][1]
	o.stuck = w[2][2]
	o.crust = w[2][3]
	o.cake = w[2][4] > 0.5
	o.heat = w[2][5]
	for i in (w[3] as Array).size():
		var x := Wrap.from(w[3][i])
		if x:
			o.what.append(x)
			o.at.append(place_of(w[4], i * 7))
	o.heights()
	return o


## What the pot has done to every piece, small enough to send while it cooks
const COOKED := ["skin", "done", "meat", "sauce", "black", "burst"]


func cooked() -> Array:
	var b := PackedByteArray()
	var g := PackedFloat32Array([heat, rested, stuck, crust, pressed])
	for i in what.size():
		for k: String in COOKED:
			b.append(clampi(roundi(float(what[i].get(k)) * 100.0), 0, 255))
		g.append_array([what[i].drunk, at[i].origin.y])
	return [b, g]


func cook_as(b: PackedByteArray, g: PackedFloat32Array) -> void:
	if b.size() != what.size() * COOKED.size() or g.size() != 5 + what.size() * 2:
		return
	for x in g:
		if not is_finite(x):
			return
	heat = g[0]
	rested = g[1]
	stuck = g[2]
	crust = g[3]
	pressed = g[4]
	for i in what.size():
		for k in COOKED.size():
			what[i].set(COOKED[k], b[i * COOKED.size() + k] / 100.0)
		var more := g[5 + i * 2] / maxf(what[i].drunk, 0.01)
		for k: String in what[i].soaked:
			what[i].soaked[k] *= more
		what[i].drunk = g[5 + i * 2]
		at[i].origin.y = clampf(g[6 + i * 2], 0.0, 0.5)
	_grown = _thick()
	heights()
	changed = true


static func place_of(t: PackedFloat32Array, i: int) -> Transform3D:
	var q := Quaternion(t[i + 3], t[i + 4], t[i + 5], t[i + 6])
	return Transform3D(Basis(q.normalized()) if q.length_squared() > 0.1 else Basis(), Vector3(t[i], t[i + 1], t[i + 2]).limit_length(1.0))
