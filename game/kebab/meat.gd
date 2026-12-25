class_name Meat
extends MeshInstance3D
## Soft minced meat round an iron. It is a row of rings along the iron; every ring knows how much meat is in it, and squeezing only moves
## meat from one ring to the next, so none is ever lost. A hand that closes makes the ring under it thin and flat; what was there goes
## to both sides, and a hand that slides takes it along. The fingers leave dents, and they stay.
## In co-op only the squeezes are sent: the same squeezes give the same meat for everybody.

const RINGS := 66
const SPOKES := 12
const START := 0.050             # the first ring, metres from the grip
const GAP := 0.0053
const STEP := 1.0 / 30.0         # a squeeze is worked out in steps of this length, for everybody alike
const DENSE := 1.05e6            # grams in a cubic metre
const GOOD := 11.6e-4            # the cross-section a closed hand leaves, square metres
const FLAT := 2.30               # and how much wider than high
const HAND := 0.040              # half as wide as the hand that squeezes
const LONG := GAP * (RINGS - 1)
const HAND_LEAVES := GOOD * DENSE    # grams in a metre of it
const CR := 22                   # for cooking it has fewer rings, three of the fine ones each,
const CK := 8                    # and eight sides: 2 is the upper face, 6 the lower one

var a := PackedFloat32Array()    # meat in every ring: its cross-section, square metres
var flat := PackedFloat32Array() # how much wider than high, 1 is round
var firm := PackedFloat32Array() # 0 only stuck on .. 1 pressed on to the iron
var dent := PackedFloat32Array() # how deep a finger went in, metres, for every place
var hang := PackedFloat32Array() # how far the ring hangs down
var brown := PackedFloat32Array()# for every place of the cooking grid, see cooking/browning.gd
var wet := PackedFloat32Array()
var fat := PackedFloat32Array()  # molten fat on the outside
var done := PackedFloat32Array() # for every cooking ring: 0 raw, 1 done, 2 dry
var still := 0.0                 # seconds on the fire since it was last turned
var sagged := Vector3.DOWN       # which way the meat hangs, in the skewer's own space
var hot := 0.0                   # how much heat it got just now: it hisses and smokes
var black := 0.0                 # how much of it burns black
var warm := Morsel.AIR           # degrees when it was last over a fire
var warm_at := 0.0               # and when that was, see Morsels.now
var mix := Mix.new()
var least := 0.0012              # where there is no meat the net hides in the iron. Off its iron: 0, or it shows as a thin wire
var squeezes := 0                # friends compare this

var paint := ShaderMaterial.new()
var _shape: Image
var _shape_tex: ImageTexture
var _skin: Image
var _skin_tex: ImageTexture
var _shaped := 0.0               # done and hanging when its shape was drawn last
var _new_shape := true
var _new_skin := true
var _end := 9.0                  # the tip is bitten off from here
static var _net: ArrayMesh


func _init() -> void:
	for x in [a, flat, firm, hang]:
		x.resize(RINGS)
	dent.resize(RINGS * SPOKES)
	for x in [brown, wet, fat]:
		x.resize(CR * CK)
	done.resize(CR)
	flat.fill(1.0)
	wet.fill(1.0)
	_shape = Image.create_empty(RINGS, SPOKES, false, Image.FORMAT_RGF)
	_shape_tex = ImageTexture.create_from_image(_shape)
	_skin = Image.create_empty(CR, CK, false, Image.FORMAT_RGBA8)
	_skin_tex = ImageTexture.create_from_image(_skin)
	if _net == null:
		_net = _make_net()
	mesh = _net
	paint.shader = preload("res://kebab/meat.gdshader")
	paint.set_shader_parameter("grains", preload("res://kebab/grains.png"))
	paint.set_shader_parameter("relief", preload("res://kebab/relief.png"))
	paint.set_shader_parameter("shape", _shape_tex)
	paint.set_shader_parameter("skin", _skin_tex)
	paint.set_shader_parameter("start", START)
	paint.set_shader_parameter("gap", GAP)
	material_override = paint
	custom_aabb = AABB(Vector3(-0.05, -0.07, -START - LONG - 0.02), Vector3(0.10, 0.12, LONG + 0.04))
	visible = false


static func _make_net() -> ArrayMesh:
	var p := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in RINGS:
		for k in SPOKES + 1:
			var t := TAU * k / SPOKES
			p.append(Vector3(cos(t) * 0.02, sin(t) * 0.02, -START - GAP * i))
			uv.append(Vector2(i, k))
	for i in RINGS - 1:
		for k in SPOKES:
			var o := i * (SPOKES + 1) + k
			ix.append_array([o, o + 1, o + SPOKES + 1, o + 1, o + SPOKES + 2, o + SPOKES + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ------------------------------------------------------------ how much there is, and where

func grams() -> float:
	var s := 0.0
	for x in a:
		s += x
	return s * GAP * DENSE


func bare() -> bool:
	return grams() < 4.0


## the ring at this place along the iron, as a broken number
static func ring(s: float) -> float:
	return clampf((s - START) / GAP, 0.0, RINGS - 1.0)


## how thick it is there: half its width and half its height, metres
func thick(s: float) -> Vector2:
	var r := ring(s)
	var i := int(r)
	var j := mini(i + 1, RINGS - 1)
	var area := lerpf(a[i], a[j], r - i)
	var k := lerpf(flat[i], flat[j], r - i)
	return Vector2(sqrt(area * k / PI), sqrt(area / (PI * k)))


## from where to where there is meat, along the iron
func span() -> Vector2:
	var lo := -1
	var hi := -1
	for i in RINGS:
		if a[i] > GOOD * 0.12:
			lo = i if lo < 0 else lo
			hi = i
	return Vector2(START + GAP * lo, START + GAP * hi) if lo >= 0 else Vector2.ZERO


## how even it is: 0 all in lumps .. 1 the same all along. The very ends don't count
func even() -> float:
	var s := span()
	var lo := roundi(ring(s.x)) + 2
	var hi := roundi(ring(s.y)) - 2
	if hi - lo < 3:
		return 0.0
	var mean := 0.0
	for i in range(lo, hi + 1):
		mean += a[i]
	mean /= hi - lo + 1
	var off := 0.0
	for i in range(lo, hi + 1):
		off += absf(a[i] - mean)
	return clampf(1.0 - off / (hi - lo + 1) / mean * 2.2, 0.0, 1.0)


## how firmly it sits, all of it together
func hold() -> float:
	var f := 0.0
	var w := 0.0
	for i in RINGS:
		f += firm[i] * a[i]
		w += a[i]
	return f / maxf(w, 1e-9)


# ------------------------------------------------------------ meat comes and goes

## a handful is pressed on at this place
func put(m: Mix, s: float) -> void:
	var g := m.grams()
	if g <= 0.0:
		return
	var had := grams()
	mix.add(m)
	mix.paint(paint)
	var vol := g / DENSE
	var r := pow(vol * 0.75 / PI, 1.0 / 3.0)                  # a ball, a little long along the iron
	var long := r * 1.25
	s = clampf(s, START + long, START + LONG - long)
	var sum := 0.0
	var more := PackedFloat32Array()
	more.resize(RINGS)
	for i in RINGS:
		var x := (START + GAP * i - s) / long
		more[i] = maxf(0.0, 1.0 - x * x)
		sum += more[i]
	for i in RINGS:
		var plus := more[i] / sum * vol / GAP
		if plus <= 0.0:
			continue
		var part := plus / (a[i] + plus)
		flat[i] = lerpf(flat[i], 1.06, part)
		firm[i] *= 1.0 - part
		a[i] += plus
		for k in SPOKES:
			var o := i * SPOKES + k
			dent[o] = lerpf(dent[o], _lumpy(i, k) * 0.0022, part)
		done[i / 3] *= 1.0 - part * 0.33
		for k in CK:                                          # raw meat over it
			var o := i / 3 * CK + k
			brown[o] *= 1.0 - part * 0.33
			wet[o] = lerpf(wet[o], 1.0, part * 0.33)
	visible = had + g > 1.0
	_new_shape = true
	_new_skin = true


static func _lumpy(i: int, k: int) -> float:
	return sin(i * 1.13 + k * TAU / 6.0) * 0.6 + sin(i * 0.6 - k * TAU / 4.0 + 2.0) * 0.6


func clear() -> void:
	for x in [a, firm, hang, dent, brown, fat, done]:
		x.fill(0.0)
	still = 0.0
	hot = 0.0
	warm = Morsel.AIR
	flat.fill(1.0)
	wet.fill(1.0)
	mix = Mix.new()
	visible = false
	_new_shape = true
	_new_skin = true


# ------------------------------------------------------------ the hand

## One step of a squeeze: the hand is at `s`, closes with `hard` (0..1), and moved on by `went` metres since the last step
func squeeze(s: float, hard: float, went: float) -> void:
	squeezes += 1
	var r0 := maxi(0, int((s - START - HAND * 2.2) / GAP))
	var r1 := mini(RINGS - 1, int((s - START + HAND * 2.2) / GAP) + 1)
	var press := PackedFloat32Array()
	var give := PackedFloat32Array()
	press.resize(RINGS)
	give.resize(RINGS)
	for i in range(r0, r1 + 1):
		var d := absf(START + GAP * i - s)
		var on := smoothstep(HAND * 1.15, HAND * 0.55, d) * hard
		var full := a[i] / GOOD
		press[i] = minf(full, 4.0) * 0.35 + on * 1.5 * smoothstep(0.72, 1.5, full)      # nobody squeezes it thinner than a finger
		give[i] = smoothstep(HAND * 1.9, HAND * 0.9, d) * hard
		flat[i] = lerpf(flat[i], FLAT, on * 0.16)
		firm[i] = minf(1.0, firm[i] + on * STEP * 1.5)
	_spread(s, hard, went, r0, r1)
	var over := clampf(went / GAP, -0.45, 0.45)
	for i in range(maxi(r0 - 1, 0), mini(r1 + 1, RINGS - 1)):
		var m := maxf(give[i], give[i + 1])
		if m <= 0.001:
			continue
		var flow := (press[i] - press[i + 1]) * 0.16 * GOOD * m                          # what is pressed gives way
		var up := a[i] if over > 0.0 else a[i + 1]
		flow += over * maxf(0.0, up - GOOD * 0.95) * 0.40 * m                            # and what is too much goes along with the hand
		var from := i if flow > 0.0 else i + 1
		var to := i + 1 if flow > 0.0 else i
		if a[to] < GOOD * 0.05 and a[from] < GOOD * 0.55:                                # its end stays blunt
			continue
		flow = minf(absf(flow), a[from] * 0.30)
		var part := flow / maxf(a[to] + flow, 1e-9)
		a[from] -= flow
		a[to] += flow
		firm[to] = lerpf(firm[to], firm[from], part)
		flat[to] = lerpf(flat[to], flat[from], part)
	var rub := hard * (0.05 + minf(absf(went) * 14.0, 0.25))                             # sliding wipes old dents away
	for i in range(r0, r1 + 1):
		var on := smoothstep(HAND * 1.3, HAND * 0.8, absf(START + GAP * i - s))
		for k in SPOKES:
			dent[i * SPOKES + k] *= 1.0 - rub * on
	_new_shape = true


## What is too thick under the hand comes out of it at both sides, most of it where the hand is going, and fills what is too thin there
func _spread(s: float, hard: float, went: float, r0: int, r1: int) -> void:
	var out := 0.0
	var took := PackedFloat32Array()
	var room := PackedFloat32Array()
	took.resize(RINGS)
	room.resize(RINGS)
	var sum := 0.0
	var lean := clampf(went / 0.006, -0.8, 0.8)
	for i in range(r0, r1 + 1):
		var d := START + GAP * i - s
		took[i] = maxf(0.0, a[i] - GOOD * 1.02) * smoothstep(HAND * 1.15, HAND * 0.6, absf(d)) * hard * 0.19
		out += took[i]
		var beside := maxf(a[maxi(i - 1, 0)], a[mini(i + 1, RINGS - 1)])                 # it only grows on from meat, so its end stays blunt
		room[i] = maxf(0.0, GOOD - a[i]) * smoothstep(GOOD * 0.35, GOOD * 0.75, maxf(beside, a[i])) * (1.0 + lean * signf(d)) * exp(-absf(d) / 0.035) * smoothstep(HAND * 2.1, HAND * 1.5, absf(d))
		sum += room[i]
	if out < GOOD * 1e-4 or sum < GOOD * 0.01:
		return
	out = minf(out, sum * 0.6)
	var all := 0.0
	for i in range(r0, r1 + 1):
		all += took[i]
	for i in range(r0, r1 + 1):
		a[i] -= took[i] / all * out
	for i in range(r0, r1 + 1):
		var plus := room[i] / sum * out
		if plus > 0.0:
			var part := plus / (a[i] + plus)
			a[i] += plus
			firm[i] = lerpf(firm[i], hard * 0.5, part)
			flat[i] = lerpf(flat[i], 1.4, part)


## The hand has closed all the way: four fingers leave their marks, and the thumb on the other side. `side`: 1 the fingers are above, -1 below
func mark(s: float, side: float) -> void:
	squeezes += 1
	for i in range(maxi(0, int((s - START - HAND * 1.6) / GAP)), mini(RINGS, int((s - START + HAND * 1.6) / GAP) + 2)):
		var d := START + GAP * i - s
		if a[i] < GOOD * 0.1 or absf(d) > HAND * 1.35:
			continue
		var wave := cos(d / 0.0225 * TAU)                                              # ridge, finger, ridge ...
		var thumb := exp(-pow((d - 0.004) / 0.014, 2.0))
		for k in SPOKES:
			var up := sin(TAU * k / SPOKES) * side
			var f := smoothstep(-0.55, 0.35, up)
			var want := lerpf(-0.0032 * thumb + 0.0008, 0.0019 * wave, f)
			var o := i * SPOKES + k
			dent[o] = lerpf(dent[o], want, 0.75)
	_new_shape = true


# ------------------------------------------------------------ over the fire

const COOKS := 0.066             # how fast the inside gets done
const JUICY := 0.62              # juice and fat keep the outside cooler than dry food
const FALLS := 0.024             # metres it may hang down before it lets go

static var _face := PackedVector2Array()      # which way the eight sides look


## `below`: the heat that reaches each cooking ring, 0..1. `fire`: the way to the fire in the skewer's own space.
## Gives back how much fat drips off, in grams for each ring, or nothing
func cook(dt: float, below: PackedFloat32Array, fire: Vector3) -> PackedFloat32Array:
	if _face.is_empty():
		for k in CK:
			var t := TAU * k / CK
			_face.append(Vector2(cos(t) / FLAT, sin(t)).normalized())
	var seen := PackedFloat32Array()
	var mean := 0.0
	for k in CK:
		seen.append(clampf((_face[k].x * fire.x + _face[k].y * fire.y) * 0.70 + 0.40, 0.04, 1.0))
		mean += seen[k] / CK
	var heats := PackedFloat32Array()
	heats.resize(CR * CK)
	var drops := PackedFloat32Array()
	var most := 0.0
	var rich := mix.fat()
	var areas := PackedFloat32Array()
	for r in CR:
		areas.append((a[r * 3] + a[r * 3 + 1] + a[r * 3 + 2]) / 3.0 / GOOD)
	for r in CR:
		var area := areas[r]
		if area < 0.08 or below[r] <= 0.02:
			continue
		area = maxf(area, 0.85 * maxf(areas[maxi(r - 1, 0)], areas[mini(r + 1, CR - 1)]))      # the round ends of a thick piece are no thin meat: it is all one, and juicy
		var h := below[r]
		most = maxf(most, h)
		done[r] = minf(2.0, done[r] + dt * COOKS * h * mean / pow(maxf(area, 0.3), 1.15) * (1.0 if done[r] < 1.0 else 0.42 * lerpf(1.7, 0.7, smoothstep(0.08, 0.28, rich))))
		h *= clampf(1.28 - 0.28 * area, 0.80, 1.22)                    # thin meat burns sooner
		for k in CK:
			heats[r * CK + k] = h * seen[k]
		# fat melts, runs down and drips
		var melts := smoothstep(0.12, 0.45, done[r]) * (1.0 - smoothstep(1.1, 2.0, done[r])) * rich * areas[r] * h
		for k in CK:
			var o := r * CK + k
			fat[o] = clampf(fat[o] + dt * (melts * 1.1 - fat[o] * 0.10), 0.0, 1.0)
		if melts > 0.03:
			if drops.is_empty():
				drops.resize(CR)
			drops[r] = melts * dt * 0.28
	hot = most
	if most > 0.05:
		still += dt
		Browning.step(brown, wet, heats, dt * JUICY)
		_new_skin = true
	_sag(dt, most, fire)
	var now := 0.0                                                          # it shrinks and sags too slowly for a new shape every time
	for i in CR:
		now += done[i] + hang[i * 3 + 1] * 300.0
	if absf(now - _shaped) > 0.015 * CR:
		_shaped = now
		_new_shape = true
	return drops


## Raw meat that is never turned lets go of the iron: only what is firm on both faces holds by itself
func _sag(dt: float, heat: float, down: Vector3) -> void:
	var worst := 0.0
	for h in hang:
		worst = maxf(worst, h)
	if sagged.dot(down) < 0.5:                                             # turned over: it settles back, and may start again
		for i in RINGS:
			hang[i] *= exp(-dt * 6.0)
		_new_shape = _new_shape or worst > 0.0001
		if worst < 0.0012:
			sagged = down
		return
	if heat <= 0.05:
		return
	var up := 2 if down.y < 0.0 else 6
	var grip := mix.sticky() * 1.5                                         # asked once: it counts everything that is in the meat
	for i in RINGS:
		if a[i] < GOOD * 0.05:
			continue
		var r := i / 3
		var crust := minf(1.0 - wet[r * CK + up], 1.0 - wet[r * CK + (up + 4) % CK])
		var pull := a[i] / GOOD * (0.35 + still / 12.0) - firm[i] * grip - crust * 3.0 - maxf(0.0, done[r] - 0.55) * 3.0
		if pull > 0.0:
			hang[i] += minf(pull, 1.2) * 0.015 * dt
	for i in range(1, RINGS - 1):                                          # it hangs together
		hang[i] = lerpf(hang[i], (hang[i - 1] + hang[i + 1]) * 0.5, 0.25) if a[i] > GOOD * 0.05 else 0.0


## the piece that lets go now, as its first and last ring, or (-1, -1)
func loose() -> Vector2i:
	var at := -1
	for i in RINGS:
		if hang[i] > FALLS and (at < 0 or hang[i] > hang[at]):
			at = i
	if at < 0:
		return Vector2i(-1, -1)
	var lo := at
	var hi := at
	while lo > 0 and a[lo - 1] > GOOD * 0.05 and hang[lo - 1] > FALLS * 0.45:
		lo -= 1
	while hi < RINGS - 1 and a[hi + 1] > GOOD * 0.05 and hang[hi + 1] > FALLS * 0.45:
		hi += 1
	return Vector2i(lo, hi)


## these rings are gone; gives back a meat of its own with what was in them
func break_off(lo: int, hi: int) -> Meat:
	var o := Meat.new()
	var g := 0.0
	for i in range(maxi(lo, 0), mini(hi, RINGS - 1) + 1):
		g += a[i] * GAP * DENSE
		o.a[i] = a[i]
		o.flat[i] = flat[i]
		o.hang[i] = hang[i]
		for k in SPOKES:
			o.dent[i * SPOKES + k] = dent[i * SPOKES + k]
		a[i] = 0.0
		hang[i] = 0.0
		firm[i] = 0.0
	o.sagged = sagged
	o.brown = brown.duplicate()
	o.wet = wet.duplicate()
	o.fat = fat.duplicate()
	o.done = done.duplicate()
	o.mix = mix.copy()
	mix.take(g)
	o.mix.paint(o.paint)
	o.visible = true
	visible = not bare()
	_new_shape = true
	_new_skin = true
	return o


## the whole of it in a few numbers: done and brown on average, how much is raw, dry, burnt
func judge() -> Dictionary:
	var w := 0.0
	var out := {done = 0.0, raw = 0.0, dry = 0.0, brown = 0.0, burnt = 0.0, golden = 0.0}
	for r in CR:
		var area := a[r * 3] + a[r * 3 + 1] + a[r * 3 + 2]
		if area < GOOD * 0.2:
			continue
		w += area
		out.done += area * done[r]
		out.raw += area * float(done[r] < 0.65)
		out.dry += area * smoothstep(1.25, 1.8, done[r])
		for k in CK:
			var b := brown[r * CK + k]
			out.brown += area * b / CK
			out.golden += area / CK * float(b >= Browning.GOLDEN and b < Browning.DARK + 0.07)
			out.burnt += area / CK * float(b >= Browning.DARK + 0.07)
	for k: String in out:
		out[k] /= maxf(w, 1e-9)
	return out


## `share` of it is gone, eaten from the tip or from the other end
func bitten(share: float, from_tip := true) -> void:
	var s := span()
	_end = lerpf(s.y, s.x, share) if from_tip else s.y
	var cut := lerpf(s.y, s.x, share) if from_tip else lerpf(s.x, s.y, share)
	paint.set_shader_parameter("bitten", Vector2(-9.0, 9.0) if share <= 0.0 else Vector2(-9.0, cut) if from_tip else Vector2(cut, 9.0))
	visible = share < 0.999 and not bare()


## how far it still reaches towards its tip
func end() -> float:
	return minf(_end, span().y)


## all of it but this stretch is gone: a bit between somebody's fingers
func only(from: float, to: float) -> void:
	paint.set_shader_parameter("bitten", Vector2(from, to))


func heat(now: float) -> float:
	return Morsel.AIR + (warm - Morsel.AIR) * exp(-maxf(0.0, now - warm_at) / Morsel.COOLS)


## `dt` seconds in this heat, 0 to 1
func warm_up(strong: float, dt: float, now: float) -> void:
	warm = lerpf(heat(now), 20.0 + 75.0 * minf(strong * 1.3, 1.0), 1.0 - exp(-dt / 12.0))
	warm_at = now


## what it is to whoever eats it, in four parts along the iron, see cooking/dish.gd
func bites(now: float) -> Array:
	var out := []
	var what := {}
	var more := {}
	for k: String in mix.parts:
		if k.begins_with("~"):
			more[k.substr(1)] = mix.parts[k]
		else:
			what[k] = mix.parts[k]
	var all := maxf(grams(), 0.001)
	var s := span()
	for q in 4:
		var g := 0.0
		var m := Morsel.new()
		for r in range(int(q * CR / 4.0), int((q + 1) * CR / 4.0)):
			var w := (a[r * 3] + a[r * 3 + 1] + a[r * 3 + 2]) * GAP * DENSE
			g += w
			m.done += w * done[r]
			for k in CK:
				m.brown += w * brown[r * CK + k] / CK
				m.black += w * float(brown[r * CK + k] >= Browning.DARK + 0.07) / CK
		if g < 2.0:
			continue
		m.done /= g
		m.brown /= g
		m.black /= g
		m.dry = smoothstep(1.25, 1.8, m.done)
		m.fine = 0.7
		m.how = "coals" if m.done > 0.05 else ""
		m.mix = what
		for k: String in more:
			m.tastes[k] = float(more[k]) * g / all
		m.set_heat(heat(now), now)
		out.append(m.bite("lamb", g, minf(s.y - s.x, 0.06), now))
	return out


## a kebab as a good hand leaves it, `g` grams, for tests and pictures
func made(m: Mix, g := 360.0) -> void:
	clear()
	put(m, 0.09)
	var n := int(g / HAND_LEAVES / GAP) + 3                                             # its two ends are thinner
	for i in RINGS:
		var e := smoothstep(0.0, 3.0, float(i)) * smoothstep(0.0, 3.0, float(n - i)) if i < n else 0.0
		a[i] = GOOD * e
		flat[i] = FLAT
		firm[i] = 1.0
		for k in SPOKES:
			dent[i * SPOKES + k] = 0.0016 * sin(i * GAP * TAU / 0.0250 + sin(i * 0.31) * 0.7 + (0.9 if k > 5 else 0.0)) * e * (0.75 + 0.25 * sin(i * 0.9 + k))
	_new_shape = true


# ------------------------------------------------------------ as it is seen

func _process(_dt: float) -> void:
	show_now()


func show_now() -> void:
	if _new_shape:
		paint.set_shader_parameter("down", sagged)
	if _new_shape:
		_new_shape = false
		_draw_shape()
	if _new_skin:
		_new_skin = false
		_draw_skin()


static var _cos := PackedFloat32Array()
static var _sin := PackedFloat32Array()
static var _rough := PackedFloat32Array()
const WIDE := 1.8                # the directions of the spokes lie on an ellipse this much wider than high
const BOXY := 0.55               # 0: an ellipse, 1: almost a box
const ROUGH := 0.0016


func _draw_shape() -> void:
	if _cos.is_empty():
		for k in SPOKES:                                                  # more of them where a flat kebab has its shoulders, as in meat.gdshader
			var way := Vector2(cos(TAU * k / SPOKES) * WIDE, sin(TAU * k / SPOKES)).normalized()
			_cos.append(way.x)
			_sin.append(way.y)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for n in RINGS * SPOKES:                                          # coarse meat never gets a smooth outline
			_rough.append(rng.randf_range(-ROUGH, ROUGH))
	var data := PackedFloat32Array()
	data.resize(RINGS * SPOKES * 2)
	for i in RINGS:
		var d := done[i / 3]
		var area := a[i] * (1.0 - 0.20 * smoothstep(0.1, 1.0, d) - 0.16 * smoothstep(1.0, 2.0, d))     # it shrinks
		if area < GOOD * 0.03:
			for k in SPOKES:
				data[(k * RINGS + i) * 2] = least
			continue
		var boxy := clampf(flat[i] - 1.1, 0.0, 1.0) * BOXY                # squeezed flat it has shoulders; a handful is round
		var w := sqrt(area * flat[i] / PI) * (1.0 - 0.09 * boxy)
		var h := sqrt(area / (PI * flat[i])) * (1.0 - 0.09 * boxy)
		var soft := minf(1.0, h / 0.009)
		for k in SPOKES:
			var x := _cos[k] / w
			var y := _sin[k] / h
			var x2 := x * x
			var y2 := y * y
			var o := (k * RINGS + i) * 2
			data[o] = maxf(least, lerpf(1.0 / sqrt(x2 + y2), 1.0 / sqrt(sqrt(x2 * x2 + y2 * y2)), boxy) + (dent[i * SPOKES + k] + _rough[i * SPOKES + k]) * soft)
			data[o + 1] = hang[i]
	_shape.set_data(RINGS, SPOKES, false, Image.FORMAT_RGF, data.to_byte_array())
	_shape_tex.update(_shape)


func _draw_skin() -> void:
	var data := PackedByteArray()
	data.resize(CR * CK * 4)
	black = 0.0
	for i in CR:
		var through := smoothstep(0.30, 0.85, done[i])                # done from below, its upper side changes colour too
		for k in CK:
			var o := (k * CR + i) * 4
			var p := i * CK + k
			data[o] = int(clampf(brown[p] / 1.25, 0.0, 1.0) * 255.0)
			black += float(brown[p] > 0.92) / (CR * CK)
			data[o + 1] = int(clampf(minf(wet[p], 1.0 - through), 0.0, 1.0) * 255.0)
			data[o + 2] = int(clampf(fat[p], 0.0, 1.0) * 255.0)
			data[o + 3] = int(clampf(done[i] * 0.5, 0.0, 1.0) * 255.0)
	_skin.set_data(CR, CK, false, Image.FORMAT_RGBA8, data)
	_skin_tex.update(_skin)


# ------------------------------------------------------------ for friends

func pack() -> Dictionary:
	return {} if bare() else {a = a.duplicate(), flat = flat.duplicate(), firm = firm.duplicate(), dent = _small(dent, 0.009), hang = hang.duplicate(), brown = _small(brown, 1.25), wet = _small(wet, 1.0), fat = _small(fat, 1.0), done = _small(done, 2.0), still = still, sagged = sagged, mix = mix.copy().pack(), n = squeezes, warm = warm, warm_at = warm_at}


func unpack(w: Dictionary) -> void:
	if w.is_empty():
		clear()
		return
	a = w.a
	flat = w.flat
	firm = w.firm
	hang = w.hang
	_big(w.dent, dent, 0.009)
	_big(w.brown, brown, 1.25)
	_big(w.wet, wet, 1.0)
	_big(w.fat, fat, 1.0)
	_big(w.done, done, 2.0)
	still = w.still
	sagged = w.sagged
	mix = Mix.from(w.mix)
	mix.paint(paint)
	squeezes = w.n
	warm = w.get("warm", 0.0)
	warm_at = w.get("warm_at", 0.0)
	visible = true
	_new_shape = true
	_new_skin = true


## only what the fire did to it: the host tells this now and then
func pack_fire() -> Array:
	return [_small(brown, 1.25), _small(wet, 1.0), _small(done, 2.0), _small(hang, 0.05), still, sagged, warm, warm_at]


func unpack_fire(w: Array) -> void:
	if w.size() != 8 or w[0].size() != CR * CK or w[1].size() != CR * CK or w[2].size() != CR or w[3].size() != RINGS:
		return
	_big(w[0], brown, 1.25)
	_big(w[1], wet, 1.0)
	_big(w[2], done, 2.0)
	_big(w[3], hang, 0.05)
	still = w[4]
	sagged = w[5]
	warm = w[6]
	warm_at = w[7]
	_new_shape = true
	_new_skin = true


static func _small(x: PackedFloat32Array, most: float) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(x.size())
	for i in x.size():
		out[i] = clampi(roundi((x[i] / most * 0.5 + 0.5) * 254.0), 0, 254)
	return out


static func _big(x: PackedByteArray, out: PackedFloat32Array, most: float) -> void:
	for i in out.size():
		out[i] = (x[i] / 254.0 - 0.5) * 2.0 * most
