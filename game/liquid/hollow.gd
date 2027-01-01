class_name Hollow
extends RefCounted
## The inside of a round vessel: how high so many millilitres stand in it, also when it is tipped, and when they run over the lip.
## Worked out once for each kind of vessel, by filling it with a few hundred points and counting them from the bottom up.

const TIPS := 13                 # tables for 0 to 120 degrees
const FILLS := 16
const MORE := {cauldron = 0.35}  # holds this much of what it looks: a jug of cream must still be seen in a pot that big

const FIT := {pot = 0.86}        # filled to here when it is dipped in: a pot needs room for what goes in, and for stirring

static var _kept := {}

var wall := []                   # [radius, height] from the bottom to the rim
var bottom := 0.0
var brim := Vector2.ZERO         # radius and height of the rim
var room := 0.0                  # millilitres up to the rim
var more := 1.0
var fit := 0.97
var neck := 0.0                  # a jug: only what stands in its neck can be seen
var spout := Vector3.INF         # a teapot: the tip of its spout, where it runs out
var lidded := false              # and its lid is on: it runs out nowhere else
var _high: Array[PackedFloat32Array] = []
var _upright := -1.0


static func of(it: Item) -> Hollow:
	if not _kept.has(it.kind):
		var h: Hollow = null
		var first: Dictionary = it.card.solid[0]
		if it.card.has("bare"):                        # spices: nobody pours soup into those
			pass
		elif it.card.has("holds") or first.has("wall") and not it.card.sound in ["wood", "wicker"] or it.card.has("dips"):
			h = Hollow.new()
			h.more = MORE.get(it.kind, it.card.get("more", 1.0))
			h.spout = it.card.get("spout", Vector3.INF)
			h.lidded = it.card.get("lidded", false)
			h.fit = FIT.get(it.kind, 0.97)
			h._build(it.card.holds if it.card.has("holds") else [[float(first.wall[0][0]), float(first.floor)]] + first.wall.slice(1))
		_kept[it.kind] = h
	return _kept[it.kind]


func _build(w: Array) -> void:
	wall = w
	bottom = w[0][1]
	brim = Vector2(w[-1][0], w[-1][1])
	neck = bottom
	for i in range(1, w.size()):
		if float(w[i][0]) < float(w[i - 1][0]) * 0.7:
			neck = w[i][1]
	var ys := 14
	var rs := 5
	var turns := 9
	var pts: Array[Vector2] = []                             # x: towards the low side, y: up in the vessel
	var vol := PackedFloat32Array()
	var tall := brim.y - bottom
	for i in ys:
		var y := bottom + tall * (i + 0.5) / ys
		var r := at(y)
		for j in rs:
			var a := r * j / rs
			var b := r * (j + 1.0) / rs
			var ml := PI * (b * b - a * a) * tall / ys / turns * 1e6
			var mid := sqrt((a * a + b * b) * 0.5)
			for k in turns:
				pts.append(Vector2(cos(PI * (k + 0.5) / turns) * mid, y))
				vol.append(ml)
				room += ml
	for t in TIPS:
		var tip := deg_to_rad(t * 10.0)
		var up := Vector2(-sin(tip), cos(tip))
		var order := []
		for i in pts.size():
			order.append(Vector2(pts[i].dot(up), vol[i]))
		order.sort()
		var line := PackedFloat32Array()
		line.resize(FILLS + 1)
		var had := 0.0
		var n := 0
		for v: Vector2 in order:
			while n <= FILLS and had + v.y * 0.5 >= room * n / FILLS:
				line[n] = v.x
				n += 1
			had += v.y
		while n <= FILLS:
			line[n] = order[-1].x
			n += 1
		_high.append(line)
	room *= more


## inside radius at this height
func at(y: float) -> float:
	for i in wall.size() - 1:
		if y <= float(wall[i + 1][1]):
			return lerpf(wall[i][0], wall[i + 1][0], clampf(inverse_lerp(wall[i][1], wall[i + 1][1], y), 0.0, 1.0))
	return brim.x


## how high the bottom or the wall is, this far from the middle
func floor_at(r: float) -> float:
	if r <= float(wall[0][0]):
		return bottom
	for i in wall.size() - 1:
		if r <= float(wall[i + 1][0]):
			return lerpf(wall[i][1], wall[i + 1][1], clampf(inverse_lerp(wall[i][0], wall[i + 1][0], r), 0.0, 1.0))
	return brim.y


## how high the liquid stands above the vessel's zero point, straight up, when it is tipped by this much
func level(ml: float, tip: float) -> float:
	var t := clampf(rad_to_deg(tip) / 10.0, 0.0, TIPS - 1.001)
	var f := clampf(ml / room, 0.0, 1.0) * FILLS
	var i := int(t)
	var k := mini(int(f), FILLS - 1)
	return lerpf(lerpf(_high[i][k], _high[i][k + 1], f - k), lerpf(_high[i + 1][k], _high[i + 1][k + 1], f - k), t - i)


## a pot with a spout: how much it is tipped that way, 1 right over the spout, -1 away from it
func way(v: Item) -> float:
	if spout == Vector3.INF:
		return 1.0
	var low := v.global_basis.inverse() * Vector3.DOWN
	var a := Vector2(low.x, low.z)
	return a.normalized().dot(Vector2(spout.x, spout.z).normalized()) if a.length() > 0.01 else 1.0


## does it run out of the spout when it is tipped like this, and not over the rim?
func by_spout(tip: float, to: float) -> bool:
	return spout != Vector3.INF and (lidded or _tap(tip, to) <= _rim(tip))


## how much stays in it when it is tipped by this much. `to`: see way()
func keeps(tip: float, to := 1.0) -> float:
	if tip < 0.02:                                           # most of them just stand there
		if _upright < 0.0:
			_upright = _keeps(0.0, 1.0)
		return _upright
	return _keeps(tip, to)


func _keeps(tip: float, to: float) -> float:
	var l := lip(tip, to)
	if level(room, tip) <= l + 0.0004:
		return room
	var a := 0.0
	var b := room
	for i in 9:
		var m := (a + b) * 0.5
		if level(m, tip) > l:
			b = m
		else:
			a = m
	return a


## the lowest point where it can run out, measured the same way
func lip(tip: float, to := 1.0) -> float:
	if spout == Vector3.INF:
		return _rim(tip)
	return _tap(tip, to) if lidded else minf(_rim(tip), _tap(tip, to))


func _rim(tip: float) -> float:
	return brim.y * cos(tip) - brim.x * sin(tip)


func _tap(tip: float, to: float) -> float:
	return spout.y * cos(tip) - Vector2(spout.x, spout.z).length() * sin(tip) * to


## where exactly the wall is on this line, between a place inside of it and one a step further on
func _wall(foot: Vector2, along: Vector2, d: float, step: float) -> float:
	for i in 4:
		step *= 0.5
		var p := foot + along * (d + step)
		if p.y >= neck and p.y <= brim.y + 0.001 and absf(p.x) <= at(p.y):
			d += step
	return d


## the flat top of the liquid, cut off by the wall. In the plane in which it is tipped:
## x: middle towards the low side, y: middle up in the vessel, z: half length, w: half width
func top(high: float, tip: float) -> Vector4:
	var c := cos(tip)
	var s := sin(tip)
	if s < 0.01:
		var r := at(high) if high > neck or neck == bottom else 0.0
		return Vector4(0, high, r, r)
	var along := Vector2(c, s)                               # level, towards the low side (and there up the vessel's wall)
	var foot := Vector2(-s, c) * high
	var from := INF
	var to := -INF
	for i in 41:
		var d := lerpf(-1.6, 1.6, i / 40.0) * maxf(brim.x, brim.y)
		var p := foot + along * d
		if p.y >= neck and p.y <= brim.y + 0.001 and absf(p.x) <= at(p.y):
			from = minf(from, d)
			to = maxf(to, d)
	if to < from:
		return Vector4(foot.x, clampf(foot.y, bottom, brim.y), 0.0, 0.0)
	var step := 1.6 * maxf(brim.x, brim.y) / 40.0
	from = _wall(foot, along, from, -step) - 0.0006
	to = _wall(foot, along, to, step) + 0.0006
	var mid := foot + along * (from + to) * 0.5
	var r := at(clampf(mid.y, bottom, brim.y))
	return Vector4(mid.x, mid.y, (to - from) * 0.5, sqrt(maxf(r * r - mid.x * mid.x, 0.0)))
