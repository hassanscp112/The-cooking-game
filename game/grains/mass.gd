class_name Mass
extends RefCounted
## What lies loose in one vessel: rice, a filling, flour. Not grains but a heap: a net of little columns, each so and so high.
## Whatever stands steeper than it can slides down, seen from the ground, not from the vessel: so tipping the vessel is enough,
## and it runs to the low side and over the lip by itself. `ran` tells where and how much.
##
## Four things can be told apart in it by place: grains, meat, green, and the rest (onion, nuts). Colours on top of that:
## yellow (saffron, turmeric), red (tomato), wet, brown (from the hot floor). They travel with what slides and blend.

const N := 22                    # columns from side to side
const GROUND := 0.006            # so thick is the layer that turns golden on a hot floor
const LEAST := 0.0004            # metres: less than this is nothing
const FLOWS := 520.0              # millilitres a second that run over a lip, when there is not much more in it

var wall := []                   # inside of the vessel [radius, height] from its floor to its rim
var rim := Vector2.ONE
var cell := 0.01
var ml := 0.0                    # how much is in it, millilitres of loose heap
var steep := 0.62                # a slope steeper than this slides: dry rice 0.62, cooked and sticky 1.3
var h := PackedFloat32Array()    # height of each column over the vessel's zero
var low := PackedFloat32Array()  # the vessel's floor or wall there
var share := PackedColorArray()  # grains, meat, green, rest: together 1
var tint := PackedColorArray()   # yellow, red, wet, brown
var ran := {}                    # what went over the lip in the last run(): {ml, at (in the vessel), share, tint}
var awake := 0.0                 # seconds it still has to be looked at
var changed := true              # the picture is old
var plain := true                # the same everywhere: nothing to blend
var skin := false                # it was turned over: the brown is only on top, and a scoop takes it away with it
var shut := false                # nothing gets over the rim: a lid is on it, or somebody else decides
var _odd := false
var _turn := 0
var _inside := PackedByteArray()
var _px := PackedFloat32Array()


## `walls` as in a card: [radius, height] from the floor to the rim
func _init(walls: Array) -> void:
	wall = walls
	rim = Vector2(walls[-1][0], walls[-1][1])
	cell = rim.x * 2.0 / (N - 2)
	h.resize(N * N)
	low.resize(N * N)
	share.resize(N * N)
	tint.resize(N * N)
	_inside.resize(N * N)
	_px.resize(N)
	for i in N:
		_px[i] = (i - (N - 1) * 0.5) * cell
	for i in N * N:
		var r := Vector2(_px[i % N], _px[i / N]).length()
		_inside[i] = int(r < rim.x)
		low[i] = floor_at(minf(r, rim.x - cell * 0.40)) if r < rim.x else rim.y        # also where the vessel is wider lower down
		h[i] = low[i]
		share[i] = Color(1, 0, 0, 0)
		tint[i] = Color(0, 0, 0, 0)


## how high the floor or the wall is, this far from the middle
func floor_at(r: float) -> float:
	if r <= float(wall[0][0]):
		return wall[0][1]
	for i in wall.size() - 1:
		if r <= float(wall[i + 1][0]):
			return lerpf(wall[i][1], wall[i + 1][1], clampf(inverse_lerp(wall[i][0], wall[i + 1][0], r), 0.0, 1.0))
	return rim.y


## millilitres of one metre of column
func _per() -> float:
	return cell * cell * 1e6


func empty() -> bool:
	return ml < 0.5


## how high it stands here (a place in the vessel); the vessel's floor if there is none
func high_at(x: float, z: float) -> float:
	var u := clampf(x / cell + (N - 1) * 0.5, 0.0, N - 1.001)
	var v := clampf(z / cell + (N - 1) * 0.5, 0.0, N - 1.001)
	var i := int(v) * N + int(u)
	var fu := u - int(u)
	var fv := v - int(v)
	return lerpf(lerpf(h[i], h[i + 1], fu), lerpf(h[i + N], h[i + N + 1], fu), fv)


## how deep it is here
func deep_at(x: float, z: float) -> float:
	return maxf(0.0, high_at(x, z) - floor_at(Vector2(x, z).length()))


func highest() -> float:
	var top := wall[0][1] as float
	for i in N * N:
		if h[i] > low[i] + LEAST:
			top = maxf(top, h[i])
	return top


## so much more of it comes down here, spread over `wide` metres. Returns what found no place: all of it is outside
func add(more: float, at: Vector2, wide: float, what := Color(1, 0, 0, 0), colour := Color(0, 0, 0, 0)) -> void:
	if more <= 0.0:
		return
	var r := maxf(wide, cell * 0.8)
	var most := rim.x - cell * 0.6
	at = at.limit_length(maxf(0.0, most))
	var cu := at.x / cell + (N - 1) * 0.5
	var cv := at.y / cell + (N - 1) * 0.5
	var k := ceili(r / cell) + 1
	var some := []
	var all := 0.0
	for v in range(maxi(0, int(cv) - k), mini(N, int(cv) + k + 2)):
		for u in range(maxi(0, int(cu) - k), mini(N, int(cu) + k + 2)):
			var i := v * N + u
			if _inside[i] == 0:
				continue
			var d := Vector2(u - cu, v - cv).length() * cell / r
			if d < 1.0:
				var w := (1.0 - d * d) * (1.0 - d * d)
				some.append([i, w])
				all += w
	if all <= 0.0:
		return
	if ml > 0.5 and plain and not (what.is_equal_approx(share[0]) and colour.is_equal_approx(tint[0])):
		plain = false
	elif ml <= 0.5:
		_wipe(what, colour)
	var f := more / all / _per()
	for s: Array in some:
		var i: int = s[0]
		var q: float = s[1] * f
		if not plain:
			var t := q / maxf(h[i] - low[i] + q, 1e-7)
			share[i] = share[i].lerp(what, t)
			tint[i] = tint[i].lerp(colour, t)
		h[i] += q
	ml += more
	changed = true
	awake = maxf(awake, 1.2)


## something wet and colourful runs over it there
func stain(at: Vector2, wide: float, colour: Color) -> void:
	plain = false
	changed = true
	for v in N:
		for u in N:
			var i := v * N + u
			if _inside[i] == 0 or h[i] - low[i] < LEAST:
				continue
			var d := Vector2(_px[u], _px[v]).distance_to(at) / wide
			if d < 1.0:
				tint[i] = (tint[i] + colour * ((1.0 - d * d) * (1.0 - d * d))).clamp()


func _wipe(what: Color, colour: Color) -> void:
	plain = true
	share.fill(what)
	tint.fill(colour)


## so much of it is taken out here. Returns what came along: {ml, share, tint}
func dig(want: float, at: Vector2, wide: float) -> Dictionary:
	want = minf(want, ml)
	var out := {ml = 0.0, share = Color(0, 0, 0, 0), tint = Color(0, 0, 0, 0), ground = 0.0}
	if want <= 0.0:
		out.share = Color(1, 0, 0, 0)
		return out
	var r := maxf(wide, cell * 1.2)
	var per := _per()
	for turn in 4:                                           # the first try may meet a place that is nearly empty
		var some := []
		var all := 0.0
		for i in N * N:
			if h[i] - low[i] > LEAST * 0.5:
				var d := Vector2(_px[i % N] - at.x, _px[i / N] - at.y).length() / r
				if d < 1.0:
					var w := (1.0 - d * d) * (h[i] - low[i])
					some.append([i, w])
					all += w
		var due: float = want - out.ml
		if all > 0.0:
			for s: Array in some:
				var i: int = s[0]
				var q := minf(h[i] - low[i], s[1] / all * due / per)
				var had := h[i] - low[i]
				h[i] -= q
				out.ml += q * per
				out.share += share[i] * q * per
				var c := tint[i]
				if skin and c.a > 0.0:                               # a golden sheet comes off, white rice is under it
					var off := minf(1.0, q / 0.005)
					plain = false
					tint[i].a = c.a * (1.0 - off)
					c.a = c.a * off * minf(0.005 / maxf(q, 0.0005), 1.0)
				out.tint += c * q * per
				out.ground += (maxf(0.0, GROUND - had + q) - maxf(0.0, GROUND - had)) * per
		if out.ml > want * 0.98:
			break
		r *= 1.7
	out.ground /= maxf(out.ml, 0.001)
	if out.ml > 0.0:
		out.share /= out.ml
		out.tint /= out.ml
	else:
		out.share = share[0]
	ml = maxf(0.0, ml - out.ml)
	changed = true
	awake = maxf(awake, 1.2)
	return out


## it grows (it drinks, it is fluffed up) or shrinks to so many millilitres, everywhere alike
func swell(to: float) -> void:
	if ml < 0.5 or absf(to - ml) < 0.01:
		return
	var f := to / ml
	for i in N * N:
		h[i] = low[i] + (h[i] - low[i]) * f
	ml = to
	changed = true
	awake = maxf(awake, 0.3)


## Lets it slide for one step. `up`: the way up, seen from the vessel; `dt` seconds. True while something still moves
func run(up: Vector3, dt: float) -> bool:
	ran = {}
	if ml < 0.5 or awake <= 0.0:
		return false
	awake -= dt
	up.y = maxf(up.y, 0.12)
	var per := _per()
	var lim := steep * cell * up.y                           # so much higher may a neighbour be, seen from the ground
	var most := lerpf(2.2, 0.75, smoothstep(0.15, 0.6, up.y)) * dt                                    # metres of column that can leave one place in this step
	var sx := up.x * cell                                    # a step to the side goes up by this much already
	var sz := up.z * cell
	var lets := maxf(FLOWS, ml * 1.3) * dt / per             # metres of column that may go over the lip in this step: a stream, not one lump
	var sill := lets / 14.0                                  # and over one place of it
	var gone := 0.0
	var gone_at := Vector2.ZERO
	var gone_share := Color(0, 0, 0, 0)
	var gone_tint := Color(0, 0, 0, 0)
	var moved := 0.0
	_turn = (_turn + 1) % 4
	_odd = _turn % 2 == 0
	var cross := _turn >= 2
	if cross:
		lim *= 1.414
	var uy := up.y
	for k in N * N:
		var i := N * N - 1 - k if _odd else k
		var x := i % N
		for way in 2:                                        # to its neighbours, and every other time across: a heap is round, not square
			var j: int
			var side: float
			if cross:
				if i >= N * (N - 1) or (x == N - 1 if way == 0 else x == 0):
					continue
				j = i + N + (1 if way == 0 else -1)
				side = sz + (sx if way == 0 else -sx)
			elif way == 0:
				if x == N - 1:
					continue
				j = i + 1
				side = sx
			else:
				if i >= N * (N - 1):
					continue
				j = i + N
				side = sz
			var a_in := _inside[i] == 1
			var b_in := _inside[j] == 1
			if not a_in and not b_in:
				continue
			var d := (h[i] - h[j]) * uy - side
			var from := i
			var to := j
			if d < 0.0:
				d = -d
				from = j
				to = i
			var has := h[from] - low[from]
			var stop := lim if has > 0.004 else lim * (0.40 + 150.0 * has)      # a few grains on the smooth wall roll down
			if d <= stop:
				continue
			if has <= 0.0 or _inside[from] == 0:
				continue
			var q := minf(minf(has, (d - stop) * 0.32 / uy), most)
			if q < 0.00002:
				continue
			moved += q
			h[from] -= q
			if _inside[to] == 0:                                 # over the lip
				if shut:
					h[from] += q
					moved -= q
					continue
				if q > sill:
					h[from] += q - sill
					q = sill
				gone += q
				gone_at += Vector2(_px[to % N], _px[to / N]) * q
				if not plain:
					gone_share += share[from] * q
					gone_tint += tint[from] * q
				continue
			if not plain:
				var t := q / maxf(h[to] - low[to] + q, 1e-7)
				share[to] = share[to].lerp(share[from], t)
				tint[to] = tint[to].lerp(tint[from], t)
			h[to] += q
	if uy < 0.6 and not shut:                                # tipped so far, whatever stands out of it doesn't hang there like a sack: it falls
		var side_ := Vector2(-up.x, -up.z).normalized() * rim.x
		var part := 1.0 - exp(-dt * lerpf(26.0, 6.0, smoothstep(0.15, 0.6, uy)))
		var out_of := 0.0
		for i in N * N:
			if _inside[i] == 1 and h[i] > rim.y:
				out_of += minf(h[i] - rim.y, h[i] - low[i]) * part
		part *= clampf((lets - gone) / maxf(out_of, 1e-6), 0.0, 1.0)
		for i in N * N:
			if _inside[i] == 1 and h[i] > rim.y:
				var q := minf(h[i] - rim.y, h[i] - low[i]) * part
				h[i] -= q
				moved += q
				gone += q
				gone_at += side_ * q
				if not plain:
					gone_share += share[i] * q
					gone_tint += tint[i] * q
	if gone > 0.0:
		var out := minf(gone * per, ml)
		ran = {ml = out, at = (gone_at / gone).normalized() * rim.x, share = share[0] if plain else gone_share / gone, tint = tint[0] if plain else gone_tint / gone}
		ml -= out
		if ml < 0.5:
			clear()
	if moved > 0.0:
		changed = true
	if moved * per > 0.4:
		awake = maxf(awake, 0.25)
	return moved > 0.0


## Turned over out of another vessel: what lay there stands here now, upside down, as one block. `brown`: how its floor was, the top now
func mold(from: Mass, turn: Basis, much: float, brown: float) -> void:
	clear()
	var deep := 0.0
	var n := 0
	for i in N * N:
		if from.h[i] - from.low[i] > LEAST:
			deep += from.h[i] - from.low[i]
			n += 1
	deep /= maxi(n, 1)
	var all := 0.0
	for i in N * N:
		if _inside[i] == 0:
			continue
		var q := turn.inverse() * Vector3(_px[i % N], 0, _px[i / N])
		var r := Vector2(q.x, q.z).length()
		if r > from.rim.x + cell * 0.35:
			continue
		var edge := clampf((from.rim.x + cell * 0.35 - r) / cell, 0.0, 1.0)
		var k := q * minf(1.0, (from.rim.x - from.cell) / maxf(r, 0.001))
		var d := lerpf(from.deep_at(k.x, k.z), deep, 0.75) * edge
		h[i] = low[i] + d
		var j := clampi(roundi(k.z / from.cell + (N - 1) * 0.5), 0, N - 1) * N + clampi(roundi(k.x / from.cell + (N - 1) * 0.5), 0, N - 1)
		share[i] = from.share[j]
		tint[i] = from.tint[j]
		tint[i].a = maxf(tint[i].a, brown)
		all += d
	plain = false
	skin = true
	ml = all * _per()
	if ml > 0.5:
		swell(much)
	awake = 0.0
	changed = true


func clear() -> void:
	ml = 0.0
	skin = false
	for i in N * N:
		h[i] = low[i]
	changed = true


## a spoon goes round, or a hand kneads here: colours and kinds blend, and hollows close. `much` 0..1 for this step
func blend(at: Vector2, wide: float, much: float, pushes := Vector2.ZERO) -> void:
	if ml < 0.5:
		return
	var mid := Color(0, 0, 0, 0)
	var hue := Color(0, 0, 0, 0)
	var all := 0.0
	var some := PackedInt32Array()
	for i in N * N:
		var a := h[i] - low[i]
		if a > LEAST and Vector2(_px[i % N] - at.x, _px[i / N] - at.y).length() < wide:
			some.append(i)
			mid += share[i] * a
			hue += tint[i] * a
			all += a
	if all <= 0.0:
		return
	mid /= all
	hue /= all
	for i in some:
		share[i] = share[i].lerp(mid, much)
		tint[i] = tint[i].lerp(hue, much)
	if pushes != Vector2.ZERO:                               # it is shoved along
		var p := pushes / cell
		for i in some:
			var x := i % N
			var y := i / N
			var j := clampi(y + int(signf(p.y)), 0, N - 1) * N + clampi(x + int(signf(p.x)), 0, N - 1)
			if j != i and _inside[j] == 1:
				var q := (h[i] - low[i]) * minf(0.22, p.length() * 0.10)
				var t := q / maxf(h[j] - low[j] + q, 1e-7)
				share[j] = share[j].lerp(share[i], t)
				tint[j] = tint[j].lerp(tint[i], t)
				h[i] -= q
				h[j] += q
	changed = true
	awake = maxf(awake, 0.5)


var _flat := 0.0


## Grains under water sink down flat, as if somebody shook the bowl. `part` 0..1: how far, this time
func level(part: float) -> void:
	if ml < 0.5:
		return
	var all := 0.0
	for i in N * N:
		if _inside[i] == 1:
			all += h[i] - low[i]
	for step in 4:                                           # the height where all of it has room, a little nearer every time
		var has := 0.0
		var n := 0
		for i in N * N:
			if _inside[i] == 1 and low[i] < _flat:
				has += _flat - low[i]
				n += 1
		if n < 4:
			_flat = low[N * N / 2 + N / 2] + cell
		else:
			_flat += (all - has) / n
			if absf(all - has) < 0.0005 * n:
				break
	var off := 0.0
	for i in N * N:
		if _inside[i] == 1:
			off = maxf(off, absf(maxf(_flat, low[i]) - h[i]))
	if off < 0.0008:
		return
	for i in N * N:
		if _inside[i] == 1:
			h[i] = lerpf(h[i], maxf(_flat, low[i]), part)
	changed = true


## all of it mixed: 1 the same everywhere, 0 layers
func evenness() -> float:
	if plain or ml < 0.5:
		return 1.0
	var mid := Color(0, 0, 0, 0)
	var all := 0.0
	for i in N * N:
		var a := maxf(0.0, h[i] - low[i])
		mid += share[i] * a + tint[i] * a
		all += a
	mid /= maxf(all, 1e-7)
	var off := 0.0
	for i in N * N:
		var a := maxf(0.0, h[i] - low[i])
		if a > 0.0:
			var c := share[i] + tint[i] - mid
			off += (absf(c.r) + absf(c.g) + absf(c.b) + absf(c.a)) * a
	return clampf(1.0 - off / maxf(all, 1e-7), 0.0, 1.0)


# ---------------------------------------------------------------- for a friend: the coarse shape and what is in it

func pack() -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_float(ml)
	b.put_u8(int(plain))
	var top := maxf(highest() - float(wall[0][1]), 0.001)
	b.put_half(top)
	if plain:
		b.put_u32(share[0].to_rgba32())
		b.put_u32(tint[0].to_rgba32())
	for i in N * N:
		if _inside[i] == 0:
			continue
		b.put_u8(clampi(roundi((h[i] - low[i]) / top * 255.0), 0, 255))
		if not plain:
			b.put_u32(share[i].to_rgba32())
			b.put_u32(tint[i].to_rgba32())
	return b.data_array.compress(FileAccess.COMPRESSION_DEFLATE)


func unpack(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data.decompress(N * N * 9 + 64, FileAccess.COMPRESSION_DEFLATE)
	if b.data_array.size() < 7:
		return
	var due := b.get_float()
	plain = b.get_u8() == 1
	var top := b.get_half()
	if plain:
		share.fill(Color.hex(b.get_u32()))
		tint.fill(Color.hex(b.get_u32()))
	var has := 0.0
	for i in N * N:
		h[i] = low[i]
		if _inside[i] == 0:
			continue
		var a := b.get_u8() / 255.0 * top
		h[i] += a
		has += a
		if not plain:
			share[i] = Color.hex(b.get_u32())
			tint[i] = Color.hex(b.get_u32())
	ml = has * _per()
	if ml > 0.5:
		swell(due)
	ml = due
	changed = true
	awake = 0.3
