class_name Mash
extends MeshInstance3D
## What lies crushed, pounded or spread out in one vessel. Two things at once:
## - single pieces (Crumbs.Crumb) that roll about, crack and get smaller,
## - and a soft mass of everything finer: a net of little columns over the vessel's floor. What is pressed away here has to go there,
##   so nothing ever gets lost. Dry it slides like sand, moist it keeps every mark, wet it runs level again.
## The colour lies in a small picture on top of it that is smeared along with every movement.
## Everything here is in the vessel's own space, metres. Amounts are grams, water and oil millilitres.

const DOTS := 48                                             # dots of the colour picture across
const CALM := 12                                             # so many frames without moving, and a piece sleeps
const TUFT := 17
const CLUSTER := 16                                          # see Crumbs.SHAPES
const MOST := 170                                            # single pieces in one vessel
const FOOT := 0.0305                                         # the pestle's foot, half as wide

var N := 27                                                  # columns across, more on a plate: there one sees every mark of the spoon
var vessel: Item
var crumbs: Crumbs
var grains: Array[Crumbs.Crumb] = []
var fine := {}                                               # kind -> grams in the soft mass
var raw := {}                                                # kind -> grams that lie whole in it: more than one can show piece by piece
var wets := {}                                               # what was poured in and worked in, liquid -> millilitres. The food brings its own on top of that
var over := {}                                               # and what still lies on top: a pool of oil, millilitres
var pool := PackedFloat32Array()                             # how thick it lies there
var split := 0.0                                             # 1: oil and garlic have parted, because the oil came too fast
var mill := 0.0                                              # how fine the soft mass is, 0 coarse .. 1 powder or cream
var worked := 0.0                                            # how long it has been worked, for herbs that turn bitter
var cooked := {}                                             # kind -> how done it was when it came in, if that isn't what Crush.DONE says
var crisp := 0.0                                             # the bread in here: 0 soft .. 1 it cracks
var tastes := {}                                             # what came in dissolved in a liquid or lay on a piece of food, see Flavour
var changes := 0
var warm := Morsel.AIR                                       # degrees when it was last looked at
var warm_at := 0.0                                           # and when that was, as Morsels counts
var tilt := 0.0

var reach := 0.1
var cell := 0.008
var h := PackedFloat32Array()                                # how high the soft mass stands over the floor
var ground := PackedFloat32Array()
var _in := PackedByteArray()
var _spots := PackedInt32Array()                             # columns inside the wall
var _climb := PackedInt32Array()                             # columns on the steep wall and right behind it, each with the one next to it towards the middle
var _outside := PackedInt32Array()
var _floor := PackedFloat32Array()                           # by distance from the middle
var _rise := PackedFloat32Array()
var _slip := PackedFloat32Array()                            # 1 on the floor .. 0.2 on the steep wall, where nothing heaps up
var _brim := 0.1
var _dye := PackedFloat32Array()
var _has_dye := false
var _dirty := true
var _dyed := true
var _run := 0                                                # columns still to be looked after
var _next := 0
var _slant := false                                          # by turns to the sides and across, or every heap gets corners
var _tall: ImageTexture
var _tint: ImageTexture
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _down := Vector3.DOWN
var _beat := 0

static var _nets := {}                                       # columns across -> the net


func _init(v: Item, c: Crumbs) -> void:
	vessel = v
	crumbs = c
	name = "Mash"
	var w := Hollow.of(v)
	reach = w.brim.x
	_brim = w.brim.y
	N = 39 if v.kind in Mortars.FLAT else 27
	cell = 2.0 * reach / (N - 1)
	for i in 34:
		_floor.append(w.floor_at(reach * minf(i, 32) / 32.0))
	for i in 34:
		_rise.append((_floor[mini(i + 1, 33)] - _floor[maxi(i - 1, 0)]) / (reach / 32.0 * (2.0 if i > 0 and i < 32 else 1.0)))
	h.resize(N * N)
	pool.resize(N * N)
	ground.resize(N * N)
	_in.resize(N * N)
	for i in N * N:
		var p := _at(i)
		_in[i] = 1 if p.length() <= reach * 1.001 else 0
		ground[i] = w.floor_at(minf(p.length(), reach))
		if _in[i]:
			_spots.append(i)
		else:
			_outside.append(i)
	_holds = 0.0
	for i in _spots:
		_holds += maxf(0.0, _brim - (0.030 if _brim > 0.05 else 0.004) - ground[i]) * cell * cell * 1e6
	_slip.resize(N * N)
	for i in N * N:
		_slip[i] = lerpf(1.0, 0.2, smoothstep(0.5, 1.1, _rise[int(minf(_at(i).length() / reach, 1.0) * 32.0)]))
	var steep := []
	for i in N * N:
		var q := _at(i)
		var far := q.length()
		if far < reach + cell * 1.6 and far > cell * 1.5 and (_in[i] == 0 or _rise[int(minf(far / reach, 1.0) * 32.0)] > 0.5):
			var to := q * (1.0 - cell * 1.1 / far)
			steep.append([far, i, clampi(roundi((to.x + reach) / cell), 0, N - 1) + clampi(roundi((to.y + reach) / cell), 0, N - 1) * N])
	steep.sort()
	for e: Array in steep:
		if e[1] != e[2]:
			_climb.append_array([e[1], e[2]])
	_dye.resize(DOTS * DOTS * 3)
	_dye.fill(0.7)
	_dress(w)


func _at(i: int) -> Vector2:
	return Vector2(i % N, i / N) * cell - Vector2(reach, reach)


# ---------------------------------------------------------------- what is in here

func empty() -> bool:
	return grains.is_empty() and fine.is_empty() and raw.is_empty() and _sum(wets) + _sum(over) < 0.5


func soft() -> float:
	return _sum(fine) + _sum(raw)


static func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k: String in d:
		s += float(d[k])
	return s


## millilitres of oil, and of everything else, that were worked in
func oil() -> float:
	return Brew.fat_in(wets)


func water() -> float:
	return _sum(wets) - oil()


## everything in here, kind -> grams, whether whole or crushed
func parts() -> Dictionary:
	var out := fine.duplicate()
	_more(out, raw)
	for g in grains:
		_more(out, g.mix if g.mix else {g.kind: g.grams})
	return out


func heat() -> float:
	var all := Morsels.at(vessel.kitchen)
	return Morsel.AIR + (warm - Morsel.AIR) * exp(-maxf(0.0, (all.now if all else warm_at) - warm_at) / Morsel.COOLS)


## so many grams as hot as this came in
func heats(grams: float, degrees: float) -> void:
	var has := soft() + _sum(wets) + _sum(over)
	for g in grains:
		has += g.grams
	warm = lerpf(heat(), degrees, clampf(grams / maxf(has + grams, 0.01), 0.0, 1.0))
	var all := Morsels.at(vessel.kitchen)
	warm_at = all.now if all else 0.0


static func _more(d: Dictionary, what: Dictionary, times := 1.0) -> void:
	for k: String in what:
		d[k] = float(d.get(k, 0.0)) + float(what[k]) * times
		if d[k] < 0.0005:
			d.erase(k)


## 0 everything is whole .. 1 powder or cream
func fineness() -> float:
	var all := _sum(fine)
	var s := all * lerpf(0.6, 1.0, mill)
	for k: String in raw:
		all += raw[k]
	for g in grains:
		all += g.grams
		s += g.grams * minf(0.45, 0.2 * g.step)
	return s / all if all > 0.0 else 0.0


## liquid in a gram of the soft mass: 0.1 is dust, 0.4 a stiff paste, 0.8 runs
func wetness() -> float:
	var all := _sum(fine)
	if all <= 0.0:
		return 1.0 if wets else 0.0
	var s := _sum(wets)
	for k: String in fine:
		s += float(fine[k]) * (float(Crush.KINDS[k].water) + float(Crush.KINDS[k].oil))
	return s / (all + _sum(wets))


## 1: tahini with only a little water or lemon juice in it. It turns stiff and crumbly, and with more of it smooth, loose and pale
func seized() -> float:
	var t := float(fine.get("tahini", 0.0))
	if t < 0.4 * _sum(fine) or t < 0.5:
		return 0.0
	var w := water() / t
	return smoothstep(0.02, 0.09, w) * (1.0 - smoothstep(0.24, 0.46, w))


## 1: garlic that has taken up its oil drop by drop: white, thick and light
func whipped() -> float:
	var g := float(fine.get("garlic", 0.0))
	if g < 0.35 * _sum(fine) or g < 0.5:
		return 0.0
	return (1.0 - split) * smoothstep(0.15, 1.2, oil() / g)


## how it moves: like wetness, but a seized or whipped sauce stands
func runs() -> float:
	var w := wetness()
	return w if w < 0.24 else maxf(0.25, w - 0.32 * seized() - 0.42 * whipped())


## 1: herbs that were pounded for too long, dark and bitter
func bruised() -> float:
	var g := _greens()
	return smoothstep(9.0, 30.0, worked) * clampf(g / maxf(_sum(fine), 0.01) * 2.0, 0.0, 1.0) if g > 0.2 else 0.0


func _greens() -> float:
	var g := 0.0
	for k: String in fine:
		if Crush.KINDS[k].has("green"):
			g += float(fine[k])
	return g


## what somebody eats of it, one entry for every kind, see cooking/dish.gd
func bites() -> Array:
	var out := []
	var all := {}                                            # kind -> [grams, crushed ones, biggest piece]
	for w: Array in [[fine, 0.55 + 0.45 * mill], [raw, 0.1]]:
		for k: String in w[0]:
			var e: Array = all.get_or_add(k, [0.0, 0.0, 0.0])
			e[0] += float(w[0][k])
			e[1] += float(w[0][k]) * float(w[1])
	for g in grains:
		var mix: Dictionary = g.mix if g.mix else {g.kind: g.grams}
		for k: String in mix:
			var e: Array = all.get_or_add(k, [0.0, 0.0, 0.0])
			e[0] += float(mix[k])
			e[1] += float(mix[k]) * minf(0.5, 0.2 * g.step)
			e[2] = maxf(e[2], g.size.x * 2.0)
	for k: String in all:
		if all[k][0] > 0.01:
			out.append({kind = Crush.larder(k), grams = all[k][0], size = all[k][2], done = float(cooked.get(k, Crush.DONE.get(k, 0.0))), brown = 0.0, black = 0.0, dry = 0.0, gave = 0.0,
				fine = clampf(all[k][1] / all[k][0], 0.0, 1.0), how = "", tastes = {}, soaked = {}, mix = {}, heat = heat()})
	if out:
		out[0].tastes = tastes.duplicate()
		var b := bruised()
		if b > 0.0:
			out[0].tastes.bitter = float(out[0].tastes.get("bitter", 0.0)) + b * _greens() * 0.30
		out[0].soaked = wets.duplicate()
		_more(out[0].soaked, over)
	return out


## the whole of it takes on a bit of this colour
func _tone(c: Color, much: float) -> void:
	much = clampf(much, 0.0, 1.0)
	for i in range(0, _dye.size(), 3):
		_dye[i] += (c.r - _dye[i]) * much
		_dye[i + 1] += (c.g - _dye[i + 1]) * much
		_dye[i + 2] += (c.b - _dye[i + 2]) * much
	_dyed = true


## Herbs and saffron colour all of it, whatever fell on top of them later. The more it is ground, the more even it gets
func _dye_through(far: float) -> void:
	var c := Vector3.ZERO
	var all := 0.0
	var dyes := false
	for k: String in fine:
		var kind: Dictionary = Crush.KINDS[k]
		var w := float(fine[k]) * (1.0 + float(kind.get("dyes", 0.0)))
		var one: Color = (kind.colour as Color).lerp(kind.inside, 0.5)
		c += Vector3(one.r, one.g, one.b) * w
		all += w
		dyes = dyes or kind.has("dyes")
	if dyes and all > 0.0:
		c /= all
		_tone(Color(c.x, c.y, c.z), far * 1.1)


## millilitres of the soft mass
func volume() -> float:
	var s := 0.0
	for i in _spots:
		s += h[i]
	return s * cell * cell * 1e6


func colour() -> Color:
	var c := Vector3.ZERO
	var w := 0.0
	for i in _spots:
		if h[i] > 0.0002:
			var p := _at(i)
			c += _dye_at(p.x, p.y) * h[i]
			w += h[i]
	c /= maxf(w, 1e-9)
	return Color(c.x, c.y, c.z) if w > 0.0 else Color.WHITE


# ---------------------------------------------------------------- the soft mass

func floor_at(x: float, z: float) -> float:
	var t := minf(sqrt(x * x + z * z) / reach, 1.0) * 32.0
	var i := int(t)
	return lerpf(_floor[i], _floor[i + 1], t - i)


## how high it stands here, floor and all
func top_at(x: float, z: float) -> float:
	var u := clampf((x + reach) / cell, 0.0, N - 1.001)
	var w := clampf((z + reach) / cell, 0.0, N - 1.001)
	var i := int(u) + int(w) * N
	u -= int(u)
	w -= int(w)
	return floor_at(x, z) + lerpf(lerpf(h[i], h[i + 1], u), lerpf(h[i + N], h[i + N + 1], u), w)


## something soft falls in here: millilitres, and its colour
func lay(x: float, z: float, ml: float, c: Color, wide := 0.0) -> void:
	if ml <= 0.0:
		return
	if not _has_dye:                                         # nothing here yet: one colour everywhere, so that no other can seep in
		_has_dye = true
		for i in range(0, _dye.size(), 3):
			_dye[i] = c.r
			_dye[i + 1] = c.g
			_dye[i + 2] = c.b
	var r := maxf(maxf(cell * 1.45, wide), pow(ml * 1e-6, 1.0 / 3.0) * 1.15)
	var far := Vector2(x, z).length()
	if far > reach - r * 0.6 and far > 0.0:                  # not into the wall
		var k := maxf(0.0, reach - r * 0.6) / far
		x *= k
		z *= k
	var spots := _round(x, z, r)
	var sum := 0.0
	var was := 0.0
	for q in range(0, spots.size(), 2):
		spots[q + 1] = sqrt(spots[q + 1])                    # a round mound, not a spike
		sum += spots[q + 1]
		was += h[int(spots[q])] * spots[q + 1]
	if sum <= 0.0:
		return
	var more := ml * 1e-6 / (sum * cell * cell)
	for q in range(0, spots.size(), 2):
		h[int(spots[q])] += more * spots[q + 1]
	_paint(x, z, r * 1.15, c, clampf(more * 1.2 / (more * 1.2 + was / sum + 1e-7), 0.02, 1.0))
	_dirty = true
	_run = maxi(_run, _spots.size() * 3)


## columns inside this circle: index, weight, index, weight ...
func _round(x: float, z: float, r: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var a := maxi(0, int((x - r + reach) / cell))
	var b := mini(N - 1, int((x + r + reach) / cell) + 1)
	for zz in range(maxi(0, int((z - r + reach) / cell)), mini(N - 1, int((z + r + reach) / cell) + 1) + 1):
		for xx in range(a, b + 1):
			var i := xx + zz * N
			if _in[i]:
				var dx := xx * cell - reach - x
				var dz := zz * cell - reach - z
				var d := (dx * dx + dz * dz) / (r * r)
				if d < 1.0:
					out.append(i)
					out.append((1.0 - d) * (1.0 - d))
	return out


## Something round is pressed in, its lowest point at this height: what was there goes up around it, more of it ahead
func press(x: float, z: float, low: float, r: float, ahead := Vector2.ZERO) -> float:
	var gone := 0.0
	var film := 0.0011 if wetness() > 0.24 else 0.0002        # paste sticks to the stone
	var ring := PackedFloat32Array()
	var sum := 0.0
	var far := r * 1.9
	var a := maxi(0, int((x - far + reach) / cell))
	var b := mini(N - 1, int((x + far + reach) / cell) + 1)
	for zz in range(maxi(0, int((z - far + reach) / cell)), mini(N - 1, int((z + far + reach) / cell) + 1) + 1):
		for xx in range(a, b + 1):
			var i := xx + zz * N
			if not _in[i]:
				continue
			var dx := xx * cell - reach - x
			var dz := zz * cell - reach - z
			var d := sqrt(dx * dx + dz * dz)
			if d < r:
				var over := ground[i] + h[i] - (low + r - sqrt(r * r - d * d))
				if over > 0.0:
					over = minf(over, maxf(0.0, h[i] - film))
					h[i] -= over
					gone += over
			elif d < far:
				var w := 1.0 - (d - r) / (far - r)
				if ahead != Vector2.ZERO:
					w *= maxf(0.08, 1.0 + 1.5 * (dx * ahead.x + dz * ahead.y) / d)
				w /= 1.0 + maxf(0.0, ground[i] + h[i] - low) * 260.0          # rather to the side than up the wall
				ring.append(i)
				ring.append(w)
				sum += w
	if gone > 0.0 and sum > 0.0:
		for q in range(0, ring.size(), 2):
			h[int(ring[q])] += gone * ring[q + 1] / sum
	if gone > 0.0:
		_comb()
	_dirty = _dirty or gone > 0.0
	_run = maxi(_run, _spots.size() * 2)
	return gone * cell * cell * 1e6


var _edge := PackedInt32Array()                              # neighbours along the wall: this one, that one, this one ...

## what was pushed up the wall stands in an even line there, not in teeth
func _comb() -> void:
	if _edge.is_empty():
		var rim := {}
		for i in _spots:
			if _at(i).length() > reach - cell * 1.7:
				rim[i] = true
		for i: int in rim:
			for j: int in [i + 1, i + N - 1, i + N, i + N + 1]:
				if rim.has(j):
					_edge.append_array([i, j])
	for n in 2:
		for q in range(0, _edge.size(), 2):
			var i := _edge[q]
			var j := _edge[q + 1]
			var d := clampf((ground[i] + h[i] - ground[j] - h[j]) * 0.22, -h[j] * 0.5, h[i] * 0.5)
			h[i] -= d
			h[j] += d


## how steep it can stand, and how fast it gives way
func _slope() -> Vector2:
	var w := runs()
	if _fresh > 0.0 and w > 0.2:                             # just poured: it still runs
		var s := smoothstep(0.0, 0.6, _fresh)
		return Vector2(lerpf(lerpf(0.90, 0.03, smoothstep(0.36, 0.86, w)), 0.20, s), lerpf(0.08, 0.24, s))
	if w < 0.24:
		return Vector2(lerpf(0.42, 1.2, smoothstep(0.12, 0.24, w)), 0.22)
	return Vector2(lerpf(0.90, 0.03, smoothstep(0.36, 0.86, w)), lerpf(0.10, 0.22, smoothstep(0.5, 0.9, w)))


## a few columns in every frame, so that it never costs much
func _settle() -> void:
	if _run <= 0:
		return
	var s := _slope()
	var steep_ := s.x * cell * (1.41 if _slant else 1.0)
	var k := s.y
	var lean := Vector2(_down.x, _down.z) / maxf(0.25, -_down.y) * cell
	var many := mini((270 if _fresh <= 0.0 else 420) if N < 30 else 420, _run)
	_run -= many
	var moved := 0.0
	var last := _spots.size()
	for q in many:
		var i := _spots[_next]
		_next += 1
		if _next >= last:
			_next = 0
			_slant = not _slant
		var hi := h[i]
		var si := ground[i] + hi
		var limit := steep_ * _slip[i]
		var j := i + (1 + N if _slant else 1)
		if j < N * N and _in[j]:
			var d := si - ground[j] - h[j] + (lean.x + lean.y if _slant else lean.x)
			if d > limit:
				d = minf((d - limit) * k, hi * 0.5)
				h[i] = hi - d
				h[j] += d
				hi -= d
				si -= d
				moved += d
			elif d < -limit:
				d = minf((-d - limit) * k, h[j] * 0.5)
				h[j] -= d
				hi += d
				h[i] = hi
				si += d
				moved += d
		j = i + (N - 1 if _slant else N)
		if j < N * N and _in[j]:
			var d := si - ground[j] - h[j] + (lean.y - lean.x if _slant else lean.y)
			if d > limit:
				d = minf((d - limit) * k, hi * 0.5)
				h[i] = hi - d
				h[j] += d
				moved += d
			elif d < -limit:
				d = minf((-d - limit) * k, h[j] * 0.5)
				h[j] -= d
				h[i] = hi + d
				moved += d
	if moved > 0.0:
		_dirty = true
	if moved > 0.00004:
		_run = maxi(_run, last)


# ---------------------------------------------------------------- its colour

func _dye_at(x: float, z: float) -> Vector3:
	var u := clampi(int((x / reach * 0.5 + 0.5) * DOTS), 0, DOTS - 1)
	var w := clampi(int((z / reach * 0.5 + 0.5) * DOTS), 0, DOTS - 1)
	var i := (u + w * DOTS) * 3
	return Vector3(_dye[i], _dye[i + 1], _dye[i + 2])


func _paint(x: float, z: float, r: float, c: Color, much: float) -> void:
	var k := DOTS / (2.0 * reach)
	var cx := (x + reach) * k
	var cz := (z + reach) * k
	var rr := maxf(r * k, 1.2)
	for zz in range(maxi(0, int(cz - rr)), mini(DOTS, int(cz + rr) + 1)):
		for xx in range(maxi(0, int(cx - rr)), mini(DOTS, int(cx + rr) + 1)):
			var d := ((xx + 0.5 - cx) * (xx + 0.5 - cx) + (zz + 0.5 - cz) * (zz + 0.5 - cz)) / (rr * rr)
			if d < 1.0:
				var t := much * (1.0 - d * d)
				var i := (xx + zz * DOTS) * 3
				_dye[i] += (c.r - _dye[i]) * t
				_dye[i + 1] += (c.g - _dye[i + 1]) * t
				_dye[i + 2] += (c.b - _dye[i + 2]) * t
	_dyed = true


## The colour goes along with what moves over it, and slowly becomes one. Only what lies there counts, not the bare stone around it
func smear(from: Vector2, to: Vector2, r: float, much := 0.55, blend := 0.05) -> void:
	if _under_dot.is_empty():
		_under_dot.resize(DOTS * DOTS)
		for i in DOTS * DOTS:
			var x := roundi((i % DOTS + 0.5) / DOTS * (N - 1))
			_under_dot[i] = x + roundi((i / DOTS + 0.5) / DOTS * (N - 1)) * N
	var k := DOTS / (2.0 * reach)
	var cx := (to.x + reach) * k
	var cz := (to.y + reach) * k
	var by := ((to - from) * k).limit_length(r * k * 0.8)
	var rr := r * k
	var drag := much > 0.0 and by.length_squared() > 0.01
	var mr := 0.0
	var mg := 0.0
	var mb := 0.0
	var n := 0.0
	var list := PackedInt32Array()
	var bare := PackedInt32Array()
	for zz in range(maxi(0, int(cz - rr)), mini(DOTS, int(cz + rr) + 1)):
		for xx in range(maxi(0, int(cx - rr)), mini(DOTS, int(cx + rr) + 1)):
			if (xx + 0.5 - cx) * (xx + 0.5 - cx) + (zz + 0.5 - cz) * (zz + 0.5 - cz) < rr * rr:
				var o := xx + zz * DOTS
				var tall := h[_under_dot[o]]
				if tall < 0.0002:
					bare.append(o * 3)
					continue
				var i := o * 3
				list.append(i)
				if drag:
					var j := clampi(roundi(xx - by.x), 0, DOTS - 1) + clampi(roundi(zz - by.y), 0, DOTS - 1) * DOTS
					if h[_under_dot[j]] >= 0.0002:
						j *= 3
						_dye[i] += (_dye[j] - _dye[i]) * much
						_dye[i + 1] += (_dye[j + 1] - _dye[i + 1]) * much
						_dye[i + 2] += (_dye[j + 2] - _dye[i + 2]) * much
				mr += _dye[i] * tall
				mg += _dye[i + 1] * tall
				mb += _dye[i + 2] * tall
				n += tall
	if n <= 0.0:
		return
	mr /= n
	mg /= n
	mb /= n
	for i in list:
		_dye[i] += (mr - _dye[i]) * blend
		_dye[i + 1] += (mg - _dye[i + 1]) * blend
		_dye[i + 2] += (mb - _dye[i + 2]) * blend
	for i in bare:                                           # what gets there next comes from here
		_dye[i] = mr
		_dye[i + 1] = mg
		_dye[i + 2] = mb
	_dyed = true


var _under_dot := PackedInt32Array()                         # dot of the colour picture -> the column below it


# ---------------------------------------------------------------- single pieces

## a piece comes in, at this place
func take_in(g: Crumbs.Crumb, p: Vector3, v: Vector3) -> void:
	changes += 1
	if g.mix:                                                # soft already: it becomes part of the mass
		_more(fine, g.mix)
		_more(raw, g.lumps)
		_more(wets, g.wets)
		var ml := _sum(g.wets) * 0.85 + _sum(g.lumps)
		for k: String in g.mix:
			ml += float(g.mix[k]) * Crush.room(k)
		var was := _sum(fine)
		mill = lerpf(mill, g.mill, clampf(g.grams / maxf(was, 0.01), 0.0, 1.0))
		split = lerpf(split, g.split, clampf(g.grams / maxf(was, 0.01), 0.0, 1.0))
		lay(p.x, p.z, ml, g.colour, g.r() * 1.2)
		crumbs.drop(g)
		return
	if grains.size() >= MOST:
		_more(raw, {g.kind: g.grams})
		lay(p.x, p.z, g.grams * Crush.room(g.kind), g.colour)
		crumbs.drop(g)
		return
	g.home = self
	g.p = p
	g.v = v
	g.low = 0.0
	g.still = 0
	g.tired = 0.0
	g.looked = 0
	grains.append(g)


## a piece of food burst under the pestle: so many grams of it, in lumps
func burst(kind: String, grams: float, at: Vector3, done: float, seed_: int, shape := "lump", many := 0) -> void:
	changes += 1
	_rng.seed = seed_
	var c: Dictionary = Crush.KINDS[kind]
	var had := float(parts().get(kind, 0.0))
	cooked[kind] = lerpf(float(cooked.get(kind, done)), done, grams / maxf(had + grams, 0.01))
	if c.has("pulp"):                                         # so soft that most of it is a mass at once, all strings
		_pulp(kind, grams * float(c.pulp), at)
		grams *= 1.0 - float(c.pulp)
		if grams < 0.01:
			return
	var n := many if many else clampi(ceili(grams / float(c.one)), 1, 14)
	var each := grams / n
	var big := clampf(pow(each / float(c.one), 1.0 / 3.0), 0.5, 1.5)
	for k in n:
		var g := crumbs.make(kind, shape, (c.size as Vector2) * big * _rng.randf_range(0.85, 1.12), each)
		var a := k * 2.39996
		var d := 0.020 * sqrt((k + 0.3) / n)
		g.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
		g.flat = 0.8
		take_in(g, at + Vector3(cos(a) * d, 0.004 * (k % 3), sin(a) * d), Vector3(cos(a) * 0.25, _rng.randf_range(0.1, 0.4), sin(a) * 0.25))
	crumbs_wet(kind)


func _pulp(kind: String, grams: float, at: Vector3) -> void:
	var c: Dictionary = Crush.KINDS[kind]
	var was := _sum(fine)
	_more(fine, {kind: grams})
	mill = lerpf(mill, 0.05, clampf(grams / maxf(was + grams, 0.001), 0.0, 1.0))
	var ml := grams * Crush.room(kind)
	for k in 9:
		var q := Vector2(at.x, at.z).limit_length(reach * 0.4) + Vector2.from_angle(k * 2.39996) * 0.030 * sqrt((k + 0.2) / 9.0)
		lay(q.x, q.y, ml / 9.0, (c.colour as Color).lerp(c.inside, _rng.randf()), 0.018)
	for k in 16:                                             # light and dark strings lie in it
		var q := Vector2(at.x, at.z).limit_length(reach * 0.4) + Vector2.from_angle(_rng.randf() * TAU) * 0.034 * sqrt(_rng.randf())
		var a := _rng.randf() * TAU
		var tone: Color = (c.inside as Color).lightened(0.30) if k % 3 else (c.colour as Color).darkened(0.35)
		for i in 9:
			_paint(q.x, q.y, 0.0032, tone, 0.55 * sin(PI * (i + 0.6) / 9.6))
			q += Vector2.from_angle(a) * 0.0036
			a += _rng.randfn() * 0.22 + 0.06


## A cut piece of onion that the spoon turned over: it falls into the coats it is made of
func unfold(kind: String, grams: float, at: Vector3, done: float, n: int, seed_: int) -> void:
	changes += 1
	_rng.seed = seed_
	var c: Dictionary = Crush.KINDS[kind].coats
	var had := float(parts().get(kind, 0.0))
	cooked[kind] = lerpf(float(cooked.get(kind, done)), done, grams / maxf(had + grams, 0.01))
	n = clampi(n, 1, maxi(MOST - 6 - grains.size(), 3))
	var each := grams / n
	var tone := Color.WHITE.lerp(Color(0.84, 0.66, 0.40), clampf(done, 0.0, 1.0))
	for k in n:
		var big := clampf(pow(each / float(c.one), 1.0 / 3.0), 0.6, 1.25)
		var g := crumbs.make(kind, "petal", Vector2(c.size.x * _rng.randf_range(0.65, 1.15), c.size.y * _rng.randf_range(0.85, 1.25)) * big, each)
		var a := k * 2.39996 + _rng.randf()
		var d := 0.010 + 0.016 * sqrt((k + _rng.randf()) / n)
		g.b = Basis.from_euler(Vector3(_rng.randfn() * 0.35, _rng.randf() * TAU, 0.0)) * Basis(Vector3.BACK, PI * 0.5 * _rng.randi_range(-1, 2) + _rng.randfn() * 0.3)      # on their sides, on their backs, as bridges
		g.colour = ((c.colour as Color).lerp(c.pale, _rng.randf() * 0.3) if k % 5 < 2 else (c.pale as Color).lerp(Color(0.76, 0.70, 0.60), _rng.randf())) * tone
		g.inside = (c.inside as Color).darkened(_rng.randf() * 0.08) * tone
		g.step = 1
		g.wet = 0.7
		crumbs.paint(g)
		take_in(g, at + Vector3(cos(a) * d, 0.004 * (k % 3), sin(a) * d), Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(0.08, 0.26) + Vector3.UP * _rng.randf_range(0.25, 0.6))


## A heap of chopped herbs or of seeds came to rest here: `n` single ones lie all about, wherever it is their place to lie
func scatter(kind: String, grams: float, at: Vector3, done: float, n: int, seed_: int) -> void:
	changes += 1
	_rng.seed = seed_
	var c: Dictionary = Crush.KINDS[kind]
	var had := float(parts().get(kind, 0.0))
	cooked[kind] = lerpf(float(cooked.get(kind, done)), done, grams / maxf(had + grams, 0.01))
	var there := 0
	for g in grains:
		there += int(g.kind == kind)
	n = clampi(n, 1, clampi(MOST - 12 - grains.size(), 1, maxi(8, 72 - there)))      # a whole meadow in one bowl: fewer, larger ones
	var each := grams / n
	var one := float(c.one)
	var single := n                                          # a whole bunch of herbs, finely chopped: some leaves, and the rest in fives
	if c.has("green") and each > one * 1.2 and n > 6:
		@warning_ignore("integer_division")
		single = mini(12, n / 4)
	var wide := minf(reach * 0.62, 0.012 * sqrt(n) + 0.01)
	for k in n:
		@warning_ignore("integer_division")
		var alone := (k + 1) * single / n > k * single / n    # spread evenly among them
		if single < n:
			each = one if alone else (grams - one * single) / (n - single)
		var big := clampf(pow(each / (one if alone else one * 5.0), 1.0 / 3.0), 0.75, 1.3)
		var size := c.size as Vector2 if alone else Vector2(1.95, 1.80) * float(c.size.x)
		var g := crumbs.make(kind, c.shape if alone else "tuft", size * big * _rng.randf_range(0.75, 1.15), each)
		var a := k * 2.39996 + _rng.randf()
		var d := wide * sqrt((k + _rng.randf()) / n)
		var q := Vector2(at.x, at.z).limit_length(maxf(0.0, reach * 0.9 - wide)) + Vector2.from_angle(a) * d
		g.b = Basis.from_euler(Vector3(_rng.randfn() * 0.5, _rng.randf() * TAU, _rng.randfn() * 0.5))
		g.colour = (c.colour as Color).lerp(c.inside, _rng.randf() * 0.8)
		g.step = 1 if c.has("green") else 0
		if float(c.water) > 0.77:
			g.wet = 1.0 if c.has("loose") else 0.5
		crumbs.paint(g)
		take_in(g, Vector3(q.x, maxf(at.y, top_at(q.x, q.y)) + 0.004 + 0.010 * _rng.randf(), q.y), Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(0.0, 0.12) + Vector3.UP * _rng.randf_range(0.05, 0.3))
	if single < n:
		heap_up()
		for g in grains:
			if g.shape == TUFT or g.kind == kind:
				g.low = heap(Vector2(g.p.x, g.p.z)) * sqrt(_rng.randf())
				g.still = 0
				g.tired = 0.0


func crumbs_wet(kind: String) -> void:
	for g in grains:
		if g.kind == kind and float(Crush.KINDS[kind].water) > 0.4:
			g.wet = maxf(g.wet, 0.5)
			crumbs.paint(g)


func wake(x: float, z: float, r: float) -> void:
	for g in grains:
		if (g.p.x - x) * (g.p.x - x) + (g.p.z - z) * (g.p.z - z) < r * r:
			g.still = 0
			g.tired = 0.0


var _seen_ := 0
var _lively := 0.0
var _fat := PackedFloat32Array()                             # how big each of them is


## so high the middle of a piece is at least, here
func _stone(p: Vector3) -> float:
	var t := minf(sqrt(p.x * p.x + p.z * p.z) / reach, 1.0) * 32.0
	return lerpf(_floor[int(t)], _floor[int(t) + 1], t - int(t)) + 0.001


func _roll(dt: float) -> void:
	_beat += 1
	var leaning := _down.y > -0.97
	var at := vessel.drawn()
	var gone: Array[Crumbs.Crumb] = []
	if changes != _seen_:
		_seen_ = changes
		_lively = 1.5
	_lively -= dt
	var many := grains.size()
	_fat.resize(many)
	for n in many:
		_fat[n] = grains[n].r()
	for n in many:
		var g := grains[n]
		if g.still >= CALM:
			if _lively < 0.0 or (n + _beat) % 27:            # while somebody works in there: now and then it looks whether it still lies on something
				continue
			g.still = CALM - 5
			g.tired = 0.92
		var r := _fat[n]
		g.v += _down * 9.8 * dt
		g.v *= 1.0 - minf(1.0, 1.6 * dt)
		var p := g.p + g.v * dt
		var d := sqrt(p.x * p.x + p.z * p.z)
		var touch := false
		var by := false                                      # leans on another one
		var up := Vector3.UP
		if d > reach * 0.985 and p.y > _brim - r:
			if leaning and Vector2(p.x, p.z).dot(Vector2(_down.x, _down.z)) > 0.0:
				if d > reach + 0.004:
					g.p = p
					gone.append(g)
					continue
			else:                                            # it stays in
				p.x *= reach * 0.97 / d
				p.z *= reach * 0.97 / d
				g.v.x *= -0.35
				g.v.z *= -0.35
		var t := minf(d / reach, 1.0) * 32.0
		var i := int(t)
		var m := _rise[i] if g.low == 0.0 else 0.0           # on top of the salad it stays where it is, it doesn't roll to the middle
		var ny := 1.0 / sqrt(1.0 + m * m)
		var c := clampi(roundi((p.x + reach) / cell), 0, N - 1) + clampi(roundi((p.z + reach) / cell), 0, N - 1) * N
		var bed := h[c]
		var in_ := (lerpf(_floor[i], _floor[i + 1], t - i) + bed - minf(bed, r * 0.35) + g.low - p.y) * ny + r * 0.86
		if in_ > 0.0:
			touch = true
			up = Vector3(-p.x / maxf(d, 0.0001) * m, 1.0, -p.z / maxf(d, 0.0001) * m) * ny
			p += up * minf(in_, 0.008 + g.v.length() * dt)        # never less than it fell: at 30 pictures a second it would sink through
			var into := g.v.dot(up)
			if into < 0.0:
				g.v -= up * into * (1.12 if into < -0.25 else 1.0)
			g.v *= 1.0 - minf(1.0, (4.0 if leaning else 9.0) * dt)
		if g.looked <= 0:
			g.looked = 7 + n % 3
			g.close.clear()
			g.rooms.clear()
			var far := r + 0.005
			for k in many:
				var o := grains[k]
				if o != g and absf(o.p.x - p.x) < 0.03:
					var q := _fat[k]
					if o.p.distance_squared_to(p) < (far + q) * (far + q):
						g.close.append(o)
						g.rooms.append((r + q) * 0.88)
		g.looked -= 1
		for k in g.close.size():
			var o := g.close[k]
			if o.home != self:
				continue
			var apart := p - o.p
			var room := g.rooms[k]
			var l := apart.length_squared()
			if l < room * room and l > 1e-12:
				l = sqrt(l)
				var push := apart / l * (room - l)
				p += push * (0.5 - 0.03 * g.still)
				g.v += push * 9.0
				by = true
				if apart.y > absf(apart.x) + absf(apart.z):
					touch = true
				if room - l > room * 0.12 and g.still < CALM - 5 and (o.still < CALM or g.v.length_squared() > 0.02):
					o.p -= push * 0.4
					o.p.y = maxf(o.p.y, _stone(o.p))
					if o.still >= CALM:
						o.still = CALM - 5
						o.tired = 0.6
		if touch:
			var flat_ := (g.b.z - up * g.b.z.dot(up))
			if flat_.length_squared() > 0.01 and absf(g.size.x - g.size.y) > g.size.y * 0.3:       # long ones lie down
				var z := g.b.z.lerp(flat_.normalized(), minf(1.0, 14.0 * dt)).normalized()
				var x := g.b.y.cross(z).normalized()
				g.b = Basis(x, z.cross(x), z)
			var axis := up.cross(g.v)
			if axis.length_squared() > 0.0004:
				g.b = (Basis(axis.normalized(), minf(g.v.length() * dt / r, 0.6)) * g.b).orthonormalized()
		elif g.spin != Vector3.ZERO:
			g.b = (Basis.from_euler(g.spin * dt) * g.b).orthonormalized()
		if in_ > 0.0035 + r * 0.2:                           # pushed into the stone: out again at once
			g.tired = minf(g.tired, 0.3)
		p = g.p.lerp(p, 1.0 - 0.85 * smoothstep(0.3, 1.0, g.tired))        # a heap comes to rest, it doesn't tremble for ever
		p.y = maxf(p.y, _stone(p))                           # whatever pushed it: never into the stone
		if leaning or p.distance_squared_to(g.rest) > 0.0016 * 0.0016:      # in a heap they always tremble a little: it counts whether it gets away from its place
			g.rest = p
			g.still = 0
		else:
			g.still += 1
		if leaning:
			g.tired = 0.0
		elif touch or by:
			g.tired += dt
			if g.tired > 1.0:
				g.still = CALM
		else:
			g.tired = maxf(0.0, g.tired - 4.0 * dt)
		g.p = p
		if g.still >= CALM:
			g.v = Vector3.ZERO
			g.spin = Vector3.ZERO
		crumbs.place(g, at)
	for g in gone:
		spill.call(self, g)


## (mash, grain): one rolls over the lip, see mortars.gd
var spill: Callable


# ---------------------------------------------------------------- the pestle

## how low the foot gets here before it stands on something
func foot_at(x: float, z: float, give := 0.0) -> float:
	var y := -1.0
	for k in 9:
		var a := TAU * k / 8.0
		var r := FOOT * 0.62 if k < 8 else 0.0
		var px := x + cos(a) * r
		var pz := z + sin(a) * r
		if px * px + pz * pz > reach * reach:
			px *= 0.95
			pz *= 0.95
		var f := floor_at(px, pz)
		y = maxf(y, f + (top_at(px, pz) - f) * (1.0 - give) - (FOOT - sqrt(FOOT * FOOT - r * r)))
	return y + 0.0006


## Where the next hit does the most good: a piece that is still big and not far away. Nothing left: once around over the soft mass
func whole_one(from: Vector2) -> Vector2:
	var best := Vector2.INF
	var most := 0.0
	for g in grains:
		var q := Vector2(g.p.x, g.p.z)
		var good := g.r() / (0.035 + q.distance_to(from))
		if good > most:
			most = good
			best = q
	if best != Vector2.INF:
		return from.move_toward(best, 0.045)
	return Vector2.from_angle(from.angle() + 0.9) * clampf(from.length() + 0.004, 0.012, reach * 0.42)


## One hit. Gives back what one hears: how much cracked, how much was soft, and whether it was only stone
func strike(x: float, z: float, force: float, seed_: int) -> Dictionary:
	changes += 1
	_rng.seed = seed_
	var heard := {crack = 0.0, soft = 0.0, dust = 0.0, stone = 1.0}
	var w := wetness()
	var had := soft()
	if had > 0.0:
		_take_pool(x, z, FOOT * 1.2, 0.35 * force)
		var pushed := press(x, z, foot_at(x, z, 0.75 * force), FOOT)
		if w > 0.24:
			heard.soft += clampf(pushed * 0.25, 0.0, 1.0)
		else:
			heard.dust += clampf(pushed * 0.3, 0.0, 1.0)
		smear(Vector2(x, z), Vector2(x, z), FOOT * 1.3, 0.0, 0.10)
		_finer(force * 0.9)
		heard.crack += _crush_raw(x, z, force)
	for g: Crumbs.Crumb in grains.duplicate():
		var dx := g.p.x - x
		var dz := g.p.z - z
		var d := sqrt(dx * dx + dz * dz)
		var room := FOOT * 0.92 + g.r() * 0.6
		if d > room * 1.7:
			continue
		g.still = 0
		g.tired = 0.0 if d < room * 1.2 else minf(g.tired, 0.6)
		g.looked = mini(g.looked, 2)
		var c: Dictionary = Crush.KINDS[g.kind]
		var near := 1.0 - d / (room * 1.7)
		var out := Vector3(dx, 0, dz) / maxf(d, 0.001)
		g.v += (out * _rng.randf_range(0.10, 0.34) + Vector3.UP * _rng.randf_range(0.25, 0.75) * float(c.hop)) * force * (0.35 + near)
		g.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 9.0 * float(c.hop)
		if d < room:
			heard.stone = 0.35
			_hurt(g, force * (1.25 - 0.75 * d / room), heard)
	return heard


func _hurt(g: Crumbs.Crumb, much: float, heard: Dictionary) -> void:
	var c: Dictionary = Crush.KINDS[g.kind]
	g.hurt += much / float(c.hard) * (0.62 if g.step else 0.85)
	if c.has("flat"):
		g.flat = lerpf(g.flat, c.flat, clampf(much * 0.55, 0.0, 1.0))
	if float(c.water) > 0.4:
		g.wet = maxf(g.wet, minf(0.9, g.hurt))
		crumbs.paint(g)
	if g.hurt >= 1.0:
		if float(c.water) > 0.4:
			heard.soft += 0.4
		else:
			heard.crack += clampf(g.r() * 90.0, 0.15, 1.0) * float(c.hard)
		_break(g)


func _break(g: Crumbs.Crumb) -> void:
	var c: Dictionary = Crush.KINDS[g.kind]
	var into: Array = c.into
	if g.step >= into.size() or crumbs.full(into[g.step][0]) or grains.size() > MOST - 4:
		_to_fine(g)
		return
	var way: Array = into[g.step]
	if g.step == 0 and c.has("spills"):                       # most of its weight is what was in it
		var seeds := g.grams * 0.65
		g.grams -= seeds
		for k in int(c.spills[1]):
			var s: Dictionary = Crush.KINDS[c.spills[0]]
			var o := crumbs.make(c.spills[0], s.shape, s.size, seeds / int(c.spills[1]))
			_beside_it(o, g)
	var n: int = way[1]
	for k in n:
		var o := crumbs.make(g.kind, way[0], g.size * float(way[2]) * _rng.randf_range(0.86, 1.14), g.grams / n)
		if way[0] in ["shard", "lump", "half"]:              # not a splinter of its length
			o.size = Vector2(minf(o.size.x, o.size.y * 1.25), o.size.y)
		o.step = g.step + 1
		o.wet = g.wet
		o.flat = lerpf(1.0, g.flat, 0.5)
		if o.step >= into.size():                            # little of its skin is left
			o.colour = g.colour.lerp(g.inside, 0.35)
		crumbs.paint(o)
		_beside_it(o, g)
	_gone(g)


func _beside_it(o: Crumbs.Crumb, g: Crumbs.Crumb) -> void:
	var a := _rng.randf() * TAU
	var c: Dictionary = Crush.KINDS[o.kind]
	o.b = Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU) if o.shape != 5 else Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, _rng.randf_range(-0.7, 0.7))
	o.home = self
	o.p = g.p + Vector3(cos(a), 0.4, sin(a)) * g.r() * 0.6
	o.v = g.v * 0.4 + Vector3(cos(a) * 0.22, _rng.randf_range(0.2, 0.6) * float(c.hop), sin(a) * 0.22)
	o.spin = Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * 10.0
	grains.append(o)


func _gone(g: Crumbs.Crumb) -> void:
	grains.erase(g)
	g.leave()
	crumbs.drop(g)


func _to_fine(g: Crumbs.Crumb) -> void:
	var was := _sum(fine)
	_more(fine, {g.kind: g.grams})
	mill = lerpf(mill, 0.12, clampf(g.grams / maxf(was + g.grams, 0.001), 0.0, 1.0))
	var c := g.colour.lerp(g.inside, 0.5)
	var ml := g.grams * Crush.room(g.kind)
	if (Crush.KINDS[g.kind] as Dictionary).has("dyes"):
		_tone(g.colour, g.grams / maxf(was + g.grams, 0.01) * float(Crush.KINDS[g.kind].dyes))
	lay(g.p.x, g.p.z, ml * 0.5, c)
	for k in 2:                                              # it sprays apart, it doesn't lie there as a dot
		var a := _rng.randf() * TAU
		lay(g.p.x + cos(a) * 0.011, g.p.z + sin(a) * 0.011, ml * 0.25, c.lerp(g.inside if k else g.colour, 0.6))
	_gone(g)


## little of it and it gets fine soon, a lot takes its time
func _finer(work: float) -> void:
	var all := _sum(fine)
	if all > 0.0:
		mill = minf(1.0, mill + work * 0.030 / (0.5 + all / 60.0) * (1.15 - mill))
		var was := bruised()
		worked += work / (1.0 + all / 40.0)
		var dark := bruised()
		if dark > was:
			_tone(Color("3a4a1e"), (dark - was) * 0.8)


## what lies whole in the mass cracks as well
func _crush_raw(_x: float, _z: float, force: float) -> float:
	var all := _sum(raw)
	if all <= 0.0:
		return 0.0
	var did := minf(all, 1.2 * force + all * 0.05)
	for k: String in raw.keys():
		var g := float(raw[k]) * did / all
		_more(raw, {k: -g})
		_more(fine, {k: g})
	return clampf(did * 0.4, 0.1, 1.0)


## the foot goes from here to there without being lifted
func rub(from: Vector2, to: Vector2, force: float, seed_: int) -> Dictionary:
	changes += 1
	_rng.seed = seed_
	var heard := {crack = 0.0, soft = 0.0, dust = 0.0, stone = 0.5}
	var way := to - from
	var far := way.length()
	if far < 0.0005:
		return heard
	var w := wetness()
	if soft() > 0.0:
		_take_pool(to.x, to.y, FOOT * 1.2, minf(0.8, far * 18.0))
		_calm_down(far * 1.6)
		var pushed := press(to.x, to.y, foot_at(to.x, to.y, 0.72), FOOT * 0.94, way / far)
		smear(from, to, FOOT * 1.25, 0.6, 0.035 + minf(far, 0.03))
		_finer(far * 14.0 * force)
		_dye_through(far)
		heard["soft" if w > 0.24 else "dust"] += clampf(pushed * 0.5 + 0.1, 0.0, 1.0)
		heard.crack += _crush_raw(to.x, to.y, far * 10.0 * force) * 0.5
		heard.stone = 0.15 if w > 0.24 else 0.3
	for g: Crumbs.Crumb in grains.duplicate():
		var q := Vector2(g.p.x, g.p.z)
		var on := Geometry2D.get_closest_point_to_segment(q, from, to)
		var d := q.distance_to(on)
		var room := FOOT * 0.85 + g.r() * 0.6
		if d > room:
			continue
		g.still = 0
		g.tired = 0.0
		g.looked = 0
		var side := (q - on) / maxf(d, 0.001)
		g.v += Vector3(side.x * 0.10 + way.x / far * 0.16, 0.05, side.y * 0.10 + way.y / far * 0.16) * minf(1.0, far * 60.0)
		if d < room * 0.8:
			_hurt(g, far * 22.0 * force * float(Crush.KINDS[g.kind].get("grind", 1.0)), heard)
	return heard


# ---------------------------------------------------------------- something poured in

## What was poured on it. Thin things lie on top and find the lowest place, until somebody works them in;
## tahini and yogurt are pastes themselves
func pour_on(x: float, z: float, what: String, ml: float) -> void:
	if ml <= 0.0:
		return
	changes += 1
	if what in Crush.PASTES:
		var g := ml * float(Crush.KINDS[what].dense)
		mill = lerpf(mill, 1.0, clampf(g / maxf(_sum(fine) + g, 0.01), 0.0, 1.0))
		_more(fine, {what: g})
		lay(x, z, ml, Crush.KINDS[what].colour, 0.017)
		_fresh = 1.0
		return
	_more(over, {what: ml})
	_wet_more(x, z, ml, 0.012)


## Flour and other powders fall in: it lies there pale and dry, and is part of the soft mass
func powder(x: float, z: float, kind: String, grams: float) -> void:
	if grams <= 0.0:
		return
	changes += 1
	var was := _sum(fine)
	_more(fine, {kind: grams})
	mill = lerpf(mill, 1.0, clampf(grams / maxf(was + grams, 0.001), 0.0, 1.0))
	lay(x, z, grams * Crush.room(kind), Crush.KINDS[kind].colour, 0.030)


## what was dissolved in a liquid or lay on a piece of food: {salt = 0.3, sour = 1 ...}. Salt is salt again
func season(what: Dictionary) -> void:
	for k: String in what:
		_more(fine if k == "salt" else tastes, {k: float(what[k])})


func _wet_more(x: float, z: float, ml: float, r: float) -> void:
	var p := Vector2(x, z).limit_length(reach - cell * 1.6)
	var spots := _round(p.x, p.y, maxf(r, cell * 1.45))
	var sum := 0.0
	for q in range(1, spots.size(), 2):
		sum += spots[q]
	for q in range(0, spots.size(), 2):
		pool[int(spots[q])] += ml * 1e-6 / (sum * cell * cell) * spots[q + 1]
	_dirty = true
	_flow = 260


var _flow := 0                                               # rounds the pool still has to find its level


## The pool finds its level: what stands higher than beside it goes there
func _level() -> void:
	if _flow <= 0:
		return
	_flow -= 1
	var lean := Vector2(_down.x, _down.z) / maxf(0.25, -_down.y) * cell
	var moved := 0.0
	for i in _spots:
		var p := pool[i]
		var s := ground[i] + h[i] + p
		var j := i + 1
		if j < N * N and _in[j]:
			var q := pool[j]
			if p + q > 0.00004:
				var d := clampf((s - ground[j] - h[j] - q + lean.x) * 0.30, -q * 0.45, p * 0.45)
				p -= d
				s -= d
				pool[j] = q + d
				moved += absf(d)
		j = i + N
		if j < N * N and _in[j]:
			var q := pool[j]
			if p + q > 0.00004:
				var d := clampf((s - ground[j] - h[j] - q + lean.y) * 0.30, -q * 0.45, p * 0.45)
				p -= d
				pool[j] = q + d
				moved += absf(d)
		pool[i] = p
	_dirty = true
	if moved > 0.0002:
		_flow = maxi(_flow, 30)


## Somebody works in it here: what lies on top goes into the mass. Too much oil at once, and a garlic sauce comes apart
func _take_pool(x: float, z: float, r: float, much: float) -> void:
	var there := _sum(over)
	if there <= 0.0:
		return
	var spots := _round(x, z, r)
	var gone := 0.0
	for q in range(0, spots.size(), 2):
		var i := int(spots[q])
		var d := pool[i] * minf(1.0, much * (0.4 + spots[q + 1]))
		pool[i] -= d
		gone += d
	if _sum(fine) <= 0.0:                                    # nothing there to take it up: it only sloshes
		for q in range(0, spots.size(), 2):
			pool[int(spots[q])] += gone * spots[q + 1] * 2.0 / maxf(1.0, spots.size())
		_flow = maxi(_flow, 40)
		return
	var ml := minf(gone * cell * cell * 1e6, there)
	if ml < 0.001:
		return
	var had := _sum(fine) + _sum(wets)
	for k: String in over.keys():
		var part := float(over[k]) * ml / there
		_more(over, {k: -part})
		_more(wets, {k: part})
		if k in Brew.FATS and float(fine.get("garlic", 0.0)) > 0.35 * _sum(fine):
			split = minf(1.0, split + part / had * 2.4 * smoothstep(0.13, 0.42, Brew.fat_in(over) / had))      # how much stands on it at once is what counts
			_tone(Color("cdbd82") if split > 0.35 else Color("f1ecdc"), part / had * 1.6)
		elif k not in Brew.FATS:
			split = maxf(0.0, split - part / had * 1.5)      # a little lemon juice brings a parted sauce together again
			if float(fine.get("tahini", 0.0)) > 0.4 * _sum(fine):
				_tone(Color("ece3cf"), part / had * 1.1)
	lay(x, z, ml * 0.85, _mean_at(x, z, r), r)
	if _sum(over) < 0.2:
		over.clear()
		pool.fill(0.0)
	_flow = maxi(_flow, 60)


func _mean_at(x: float, z: float, r: float) -> Color:
	var c := Vector3.ZERO
	for p: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		c += _dye_at(clampf(x + p.x * 0.6, -reach, reach), clampf(z + p.y * 0.6, -reach, reach))
	return Color(c.x, c.y, c.z) / 5.0


## a pinch of powder falls here: it lies on top as a dusting that one sees until it is worked in
func dust(x: float, z: float, mix: Dictionary, c: Color, fine_: float, seed_: int) -> void:
	changes += 1
	var g := _sum(mix)
	var was := _sum(fine)
	_more(fine, mix)
	mill = lerpf(mill, fine_, clampf(g / maxf(was + g, 0.001), 0.0, 1.0))
	if was < 0.5:
		var ml := 0.0
		for k: String in mix:
			ml += float(mix[k]) * Crush.room(k)
		lay(x, z, ml, c, 0.027)                              # so thin that one sees single grains
		return
	_rng.seed = seed_
	for i in clampi(int(g * 90.0), 5, 44):
		var a := _rng.randf() * TAU
		var d := 0.030 * sqrt(_rng.randf())
		_dot(x + cos(a) * d, z + sin(a) * d, c, _rng.randf_range(0.55, 1.0))
	_dyed = true


func _dot(x: float, z: float, c: Color, much: float) -> void:
	if x * x + z * z > reach * reach:
		return
	var i := (clampi(int((x / reach * 0.5 + 0.5) * DOTS), 0, DOTS - 1) + clampi(int((z / reach * 0.5 + 0.5) * DOTS), 0, DOTS - 1) * DOTS) * 3
	_dye[i] += (c.r - _dye[i]) * much
	_dye[i + 1] += (c.g - _dye[i + 1]) * much
	_dye[i + 2] += (c.b - _dye[i + 2]) * much


# ---------------------------------------------------------------- the spoon

const SPOON := 0.026                                         # half as wide as its bowl


## the back of the spoon goes over it: a valley, and a ridge where it pushes. `low`: how deep, 0 only smooths it .. 1 down to the plate
func spread(from: Vector2, to: Vector2, low: float) -> void:
	changes += 1
	var way := to - from
	var far := way.length()
	if far < 0.0005 or soft() <= 0.0:
		return
	var bed_ := floor_at(to.x, to.y) + 0.0022
	press(to.x, to.y, lerpf(maxf(bed_, top_at(to.x, to.y) - 0.0015), bed_, low), SPOON, way / far * 0.35)
	smear(from, to, SPOON * 0.92, 0.42, 0.012)
	_run = maxi(_run, _spots.size())
	_flow = maxi(_flow, 60)


## stirring and folding: everything the spoon goes through is mixed, what lies on top goes under
func fold(from: Vector2, to: Vector2, seed_: int) -> Dictionary:
	changes += 1
	_rng.seed = seed_
	var heard := {crack = 0.0, soft = 0.0, dust = 0.0, stone = 0.0}
	var way := to - from
	var far := way.length()
	if far < 0.0005:
		return heard
	_take_pool(to.x, to.y, SPOON * 1.3, minf(0.9, far * 26.0))
	if soft() > 0.0:
		var here := top_at(to.x, to.y) - floor_at(to.x, to.y)
		press(to.x, to.y, floor_at(to.x, to.y) + here * 0.45, SPOON * 0.95, way / far)
		smear(from, to, SPOON * 1.5, 0.75, 0.05 + minf(far * 2.5, 0.10))
		_calm_down(far)
		heard["soft" if wetness() > 0.24 else "dust"] += 0.3
	var breads: Array[Crumbs.Crumb] = []
	for g in grains:
		var q := Vector2(g.p.x, g.p.z)
		var on := Geometry2D.get_closest_point_to_segment(q, from, to)
		var d := q.distance_to(on)
		if d < SPOON + g.r():
			g.still = 0
			g.tired = 0.0
			g.looked = 0
			if (Crush.KINDS[g.kind] as Dictionary).has("cracks"):
				breads.append(g)
			g.v += Vector3(way.x / far * 0.30, 0.10 + 0.15 * _rng.randf(), way.y / far * 0.30) * minf(1.0, far * 60.0)
	if breads:
		_crunch(breads, far, heard)
	return heard


## So much bread came in here, and this crisp it is: 0 soft .. 1 it cracks
func bread(kind: String, grams: float, done: float, crisp_: float) -> void:
	changes += 1
	var had := float(parts().get(kind, 0.0))
	cooked[kind] = lerpf(float(cooked.get(kind, done)), done, grams / maxf(had + grams, 0.01))
	crisp = lerpf(crisp, crisp_, grams / maxf(float(parts().get("flatbread", 0.0)) + float(parts().get("bread", 0.0)) + grams, 0.01))


## Tossed bread: it drinks the dressing it is pulled through, and as long as it is crisp it cracks, once
func _crunch(breads: Array[Crumbs.Crumb], far: float, heard: Dictionary) -> void:
	var liquid := _sum(wets) + _sum(over)
	for g in breads:
		if liquid > 1.0 and g.wet < 1.0:
			g.wet = minf(1.0, g.wet + far * 1.6 * smoothstep(1.0, 14.0, liquid))
			crumbs.paint(g)
		var hard := crisp * (1.0 - smoothstep(0.25, 0.8, g.wet))
		if hard < 0.1 or g.step > 0:
			continue
		g.hurt += far * 12.0 * hard * _rng.randf()
		heard.crack += 0.15 * hard
		if g.hurt >= 1.0:
			g.hurt = 0.0
			heard.crack += 1.0
			_break(g)


## work mends a sauce that has parted, slowly
func _calm_down(work: float) -> void:
	split = maxf(0.0, split - work * 0.10)
	worked += work * 0.2


## so many millilitres out of the soft mass, right here if there is enough. What was in them, as one lump
func scoop(ml: float, at := Vector2.INF) -> Dictionary:
	var all := volume()
	var there := _sum(over)
	if all + there <= 0.05 or ml <= 0.0:
		return {}
	var part := minf(1.0, ml / maxf(all + there, 0.01))
	if part > 0.985 or all + there - ml < 1.0:
		part = 1.0
	var out := {mix = {}, raw = {}, wets = {}, colour = colour() if at == Vector2.INF or all <= 0.0 else _mean_at(at.x, at.y, SPOON), mill = mill, split = split, wet = wetness(), ml = (all + there) * part}
	for w: Array in [[fine, out.mix], [raw, out.raw], [wets, out.wets], [over, out.wets]]:
		for k: String in w[0].keys():
			_more(w[1], {k: float(w[0][k]) * part})
			w[0][k] = float(w[0][k]) * (1.0 - part)
			if part >= 1.0 or w[0][k] < 0.0005:
				w[0].erase(k)
	var rest := all * part
	if part < 1.0 and at != Vector2.INF:                     # a hole where the spoon went in
		var spots := _round(at.x, at.y, SPOON * 1.1)
		for n in 2:
			for q in range(0, spots.size(), 2):
				var i := int(spots[q])
				var d := minf(h[i] * 0.8 * spots[q + 1], rest / (cell * cell * 1e6))
				h[i] -= d
				rest -= d * cell * cell * 1e6
	var keep := 1.0 - rest / maxf(all, 0.01) if part < 1.0 else 0.0
	for i in _spots:
		h[i] *= keep
		pool[i] *= 1.0 - part
	if part >= 1.0:
		_has_dye = false
		split = 0.0
		mill = 0.0
		worked = 0.0
		tastes.clear()
	changes += 1
	_dirty = true
	_run = _spots.size() * 2
	_flow = maxi(_flow, 60)
	return out


func wipe() -> void:
	for g: Crumbs.Crumb in grains.duplicate():
		_gone(g)
	fine.clear()
	raw.clear()
	wets.clear()
	over.clear()
	pool.fill(0.0)
	split = 0.0
	mill = 0.0
	worked = 0.0
	cooked.clear()
	crisp = 0.0
	tastes.clear()
	h.fill(0.0)
	_has_dye = false
	_dirty = true
	changes += 1


# ---------------------------------------------------------------- every frame

func _process(dt: float) -> void:
	dt = minf(dt, 0.034)
	var b := vessel.drawn().basis
	var down := b.inverse() * Vector3.DOWN
	if down.distance_squared_to(_down) > 0.0009:
		_down = down
		if down.y > -0.97:
			for g in grains:
				g.still = 0
				g.tired = 0.0
			_run = maxi(_run, _spots.size())
	var held := not vessel.holders.is_empty() or vessel.carrier != null or vessel.inside != null
	if held or _was_held:                                    # everything in it goes along
		var at := vessel.drawn()
		for g in grains:
			if g.still >= CALM:
				crumbs.place(g, at)
	_was_held = held or not vessel.quiet > 0.2
	if _fresh > 0.0:
		_fresh = maxf(0.0, _fresh - dt * 0.35)
		_run = maxi(_run, _spots.size())
	_roll(dt)
	_settle()
	_level()
	_show()


var _was_held := false
var _fresh := 0.0                                            # 1: a paste was just poured in, it runs for a few seconds yet


func _exit_tree() -> void:
	for g in grains:
		g.close.clear()
		crumbs.drop(g)
	grains.clear()


# ---------------------------------------------------------------- how it looks

## Leaves and seeds lie among the food in a salad, not all below it. `pile`: (place) -> how high the food stands there over the floor
func among(at: Vector2, r: float, pile: Callable, again := true) -> void:
	heap_up()
	for g in grains:
		var q := Vector2(g.p.x, g.p.z)
		if q.distance_to(at) < r and (again or g.low == 0.0):
			var high := float(pile.call(q)) + heap(q)
			if g.shape == CLUSTER:                           # wet grains stick to everything
				g.low = high * _rng.randf_range(0.8, 1.04) + 0.003 if high > 0.0 else 0.0
			else:
				g.low = high * _rng.randf_range(0.6 if g.size.x > 0.015 or g.shape == TUFT else 0.25, 1.05)      # nothing below it: 0, and it slides down the wall. Big pieces don't get lost below
			if again:                                        # tossed: it goes everywhere
				var far := 0.2 if g.shape == CLUSTER or g.shape == TUFT else 0.5
				g.v += Vector3(_rng.randf_range(-far, far), 0.25, _rng.randf_range(-far, far))
			g.still = 0
			g.tired = 0.0


var _heap := 0.0                                             # so high is the heap of chopped herbs in the middle
var _heap_r := 0.05


## Chopped herbs are mostly air: a bunch or two are a green hill, not a thin layer. Reckons how big it is now
func heap_up() -> void:
	var grams := 0.0
	var n := 0
	for g in grains:
		if g.shape == TUFT:
			grams += g.grams
			n += 1
	_heap_r = minf(reach * 0.74, 0.012 * sqrt(n) + 0.012)
	_heap = 0.0 if vessel.kind == "stone_mortar" else grams * 3.4e-6 * 2.0 / (PI * _heap_r * _heap_r)


## how high it is here
func heap(q: Vector2) -> float:
	return _heap * maxf(0.0, 1.0 - q.length_squared() / (_heap_r * _heap_r))


## more than it can hold: this much stands over its rim, millilitres
func too_much() -> float:
	return maxf(0.0, volume() - _holds)


var _holds := 1000.0


func _dress(w: Hollow) -> void:
	if not _nets.has(N):
		var p := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for i in N * N:
			p.append(Vector3(i % N, 0, i / N) * 2.0 / (N - 1) - Vector3(1, 0, 1))
			uv.append(Vector2(i % N, i / N))
		for z in N - 1:
			for x in N - 1:
				var m := Vector2(x + 0.5 - (N - 1) * 0.5, z + 0.5 - (N - 1) * 0.5).length() / ((N - 1) * 0.5)
				if m < 1.10:
					var i := x + z * N
					ix.append_array([i, i + 1, i + N + 1, i, i + N + 1, i + N] if (x + z) % 2 == 0 else [i, i + 1, i + N, i + 1, i + N + 1, i + N])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = ix
		_nets[N] = ArrayMesh.new()
		_nets[N].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh = _nets[N]
	custom_aabb = AABB(Vector3(-reach, 0, -reach), Vector3(reach * 2, _brim + 0.05, reach * 2))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tall = ImageTexture.create_from_image(Image.create(N, N, false, Image.FORMAT_RGBH))
	_tint = ImageTexture.create_from_image(Image.create(DOTS, DOTS, false, Image.FORMAT_RGB8))
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://mortar/mash.gdshader")
	_mat.set_shader_parameter("tall", _tall)
	_mat.set_shader_parameter("tint", _tint)
	_mat.set_shader_parameter("skins", preload("res://mortar/art/skins.png"))
	_mat.set_shader_parameter("reach", reach)
	_mat.set_shader_parameter("across", float(N))
	var wall := PackedFloat32Array()                         # how wide the vessel is at sixteen heights
	for k in 16:
		wall.append(w.at(lerpf(w.bottom, _brim, k / 15.0)))
	_mat.set_shader_parameter("wall", wall)
	_mat.set_shader_parameter("heights", Vector2(w.bottom, _brim))
	material_override = _mat
	visible = false


func _show() -> void:
	if _dirty:
		_dirty = false
		var any := false
		var s := PackedFloat32Array()                        # how high, how thick, how thick the pool. In millimetres: the picture keeps only half numbers
		s.resize(N * N * 3)
		for i in _spots:
			var t := h[i]
			var o := pool[i]
			any = any or t + o > 0.0002
			s[i * 3] = (ground[i] + t + o - 0.0006 + minf(t + o, 0.0012) * 1.2) * 1000.0      # a thin film still covers the stone, whose own faces are flat
			s[i * 3 + 1] = t * 1000.0
			s[i * 3 + 2] = o * 1000.0
		for i in _outside:
			s[i * 3] = ground[i] * 1000.0
		for q in range(0, _climb.size(), 2):                 # it goes on level for one more step or two, into the wall: no teeth where the net crosses it
			var i := _climb[q] * 3
			var j := _climb[q + 1] * 3
			var k := 1.0 if _in[_climb[q]] == 0 else 0.0
			var there := s[j + 1] + s[j + 2]
			if k == 0.0 and s[j] < s[i] and there > 2.3:
				k = 1.0 - smoothstep(0.8, 2.2, s[i + 1] + s[i + 2])
			elif k == 0.0 and s[i + 1] + s[i + 2] < 2.6:     # a thin film high on the wall only looks torn
				s[i + 1] *= 0.2
				s[i + 2] *= 0.2
			if k > 0.0:                                      # two steps at a corner, no further
				var less := minf(1.0, (2.4 if there > 2.41 else 1.8) / maxf(there, 0.01))
				s[i] = lerpf(s[i], s[j], k)
				s[i + 1] = lerpf(s[i + 1], s[j + 1] * less, k)
				s[i + 2] = lerpf(s[i + 2], s[j + 2] * less, k)
		visible = any
		if any:
			var img := Image.create_from_data(N, N, false, Image.FORMAT_RGBF, s.to_byte_array())
			img.convert(Image.FORMAT_RGBH)
			_tall.update(img)
			var w := wetness()
			if _brim > 0.05:                                 # in a deep bowl a sauce is as wet as it looks, whatever little lies under it
				var share := smoothstep(0.4, 0.7, _sum(over) / maxf(_sum(over) + soft() + _sum(wets), 0.001))
				w = lerpf(w, 1.0, share)
				var level := 0.0
				for i in _spots:
					level = maxf(level, ground[i] + h[i] + pool[i]) if pool[i] > 0.002 else level
				_mat.set_shader_parameter("top_of_it", level + 0.003 if share > 0.9 else 9.0)
			var stiff := seized()
			_mat.set_shader_parameter("wet", smoothstep(0.16, 0.42, w))
			_mat.set_shader_parameter("runny", smoothstep(0.5, 0.85, runs()))
			_mat.set_shader_parameter("speck", _speck())
			_mat.set_shader_parameter("strings", _strings())
			if over:
				var b := Brew.new(over)
				var oily := Brew.fat_in(over) / maxf(_sum(over), 0.001)       # green gold, and one sees the food through it
				_mat.set_shader_parameter("film", b.colour().lerp(Color(0.80, 0.60, 0.11), oily))
				_mat.set_shader_parameter("veil", lerpf(0.35 + 0.65 * b.cloud(), 0.34, oily))
				_mat.set_shader_parameter("clear_", smoothstep(0.6, 0.95, oily) if _brim <= 0.05 else 0.0)
			_mat.set_shader_parameter("coarse", clampf(1.0 - mill + (0.5 if raw else 0.0) + 0.75 * stiff + 0.6 * split, 0.0, 1.0))
			_mat.set_shader_parameter("greasy", clampf((oil() + _oil_of()) / maxf(_sum(fine), 1.0) * 2.0 * (1.0 - stiff) * (1.0 - 0.7 * whipped()), 0.0, 1.0))
	if _dyed and visible:
		_dyed = false
		var img := Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_RGBF, _dye.to_byte_array())
		img.convert(Image.FORMAT_RGB8)
		_tint.update(img)


## bits of dark skin in it, however fine it is: pepper, sumac
func _speck() -> float:
	var s := 0.0
	for k: String in fine:
		s += float(fine[k]) * float(Crush.KINDS[k].get("speck", 0.0))
	return s / maxf(_sum(fine), 0.001)


## how much of it is still long soft strings: they are pounded and rubbed away in the end
func _strings() -> float:
	var s := 0.0
	for k: String in fine:
		if (Crush.KINDS[k] as Dictionary).has("pulp"):
			s += float(fine[k])
	return smoothstep(0.1, 0.6, s / maxf(_sum(fine), 0.001)) * (1.0 - smoothstep(0.30, 0.95, mill))


func _oil_of() -> float:
	var s := 0.0
	for k: String in fine:
		s += float(fine[k]) * float(Crush.KINDS[k].oil)
	return s


# ---------------------------------------------------------------- for friends: all of it, as small as it gets

func pack() -> Dictionary:
	var b := PackedByteArray()
	b.resize(_spots.size() * 2)
	for q in _spots.size():
		b.encode_u16(q * 2, clampi(int(h[_spots[q]] * 400000.0), 0, 65535))
	var o_ := PackedByteArray()
	if over:
		o_.resize(_spots.size() * 2)
		for q in _spots.size():
			o_.encode_u16(q * 2, clampi(int(pool[_spots[q]] * 400000.0), 0, 65535))
	var img := Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_RGBF, _dye.to_byte_array())
	img.convert(Image.FORMAT_RGB8)
	var g := StreamPeerBuffer.new()
	var kinds := []
	for o in grains:
		if not o.kind in kinds:
			kinds.append(o.kind)
		g.put_u8(kinds.find(o.kind))
		g.put_u8(o.shape)
		g.put_u8(o.step)
		g.put_u8(int(clampf(o.flat, 0, 1) * 255))
		g.put_u8(int(clampf(o.wet, 0, 1) * 255))
		for f in [o.p.x, o.p.y, o.p.z, o.size.x * 10.0, o.size.y * 10.0, o.grams, o.hurt]:
			g.put_half(f)
		var q := o.b.get_rotation_quaternion()
		for f in [q.x, q.y, q.z, q.w]:
			g.put_half(f)
	return {fine = fine.duplicate(), raw = raw.duplicate(), wets = wets.duplicate(), over = over.duplicate(), split = split, mill = mill, worked = worked, cooked = cooked.duplicate(), crisp = crisp, tastes = tastes.duplicate(), warm = heat(), h = b.compress(FileAccess.COMPRESSION_ZSTD), pool = o_.compress(FileAccess.COMPRESSION_ZSTD) if over else o_,
		dye = img.get_data().compress(FileAccess.COMPRESSION_ZSTD), kinds = kinds, grains = g.data_array}


func unpack(w: Dictionary) -> void:
	for k in ["fine", "raw"]:
		for n in w[k]:
			if not Crush.has(n):
				return
	fine = w.fine
	raw = w.raw
	wets = w.wets
	over = w.over
	split = w.split
	mill = w.mill
	worked = w.worked
	cooked = w.cooked
	crisp = w.get("crisp", 0.0)
	tastes = w.tastes
	warm = w.get("warm", Morsel.AIR)
	warm_at = Morsels.at(vessel.kitchen).now if Morsels.at(vessel.kitchen) else 0.0
	var b := (w.h as PackedByteArray).decompress(_spots.size() * 2, FileAccess.COMPRESSION_ZSTD)
	if b.size() == _spots.size() * 2:
		for q in _spots.size():
			h[_spots[q]] = b.decode_u16(q * 2) / 400000.0
	pool.fill(0.0)
	if over:
		var o_ := (w.pool as PackedByteArray).decompress(_spots.size() * 2, FileAccess.COMPRESSION_ZSTD)
		if o_.size() == _spots.size() * 2:
			for q in _spots.size():
				pool[_spots[q]] = o_.decode_u16(q * 2) / 400000.0
	var d := (w.dye as PackedByteArray).decompress(DOTS * DOTS * 3, FileAccess.COMPRESSION_ZSTD)
	if d.size() == DOTS * DOTS * 3:
		var img := Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_RGB8, d)
		img.convert(Image.FORMAT_RGBF)
		_dye = img.get_data().to_float32_array()
		_has_dye = true
	for g: Crumbs.Crumb in grains.duplicate():
		_gone(g)
	var g := StreamPeerBuffer.new()
	g.data_array = w.grains
	var at := vessel.drawn()
	while g.get_position() + 27 <= g.get_size():
		var kind: String = w.kinds[g.get_u8()]
		var shape := g.get_u8()
		if not Crush.has(kind) or shape >= Crumbs.SHAPES.size():
			return
		var o := crumbs.make(kind, Crumbs.SHAPES[shape], Vector2.ONE, 0.0)
		o.step = g.get_u8()
		o.flat = g.get_u8() / 255.0
		o.wet = g.get_u8() / 255.0
		o.p = Vector3(g.get_half(), g.get_half(), g.get_half())
		o.size = Vector2(g.get_half(), g.get_half()) * 0.1
		o.grams = g.get_half()
		o.hurt = g.get_half()
		o.b = Basis(Quaternion(g.get_half(), g.get_half(), g.get_half(), g.get_half()).normalized())
		if o.step > 0 and o.step >= (Crush.KINDS[kind].into as Array).size():
			o.colour = o.colour.lerp(o.inside, 0.35)
		o.home = self
		o.still = CALM - 2
		grains.append(o)
		crumbs.paint(o)
		crumbs.place(o, at)
	_dirty = true
	_dyed = true
	_run = _spots.size()
	changes += 1
