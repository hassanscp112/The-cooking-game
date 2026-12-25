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
const GOOD := 8.4e-4             # the cross-section a closed hand leaves, square metres
const FLAT := 1.75               # and how much wider than high
const HAND := 0.040              # half as wide as the hand that squeezes
const LONG := GAP * (RINGS - 1)

var a := PackedFloat32Array()    # meat in every ring: its cross-section, square metres
var flat := PackedFloat32Array() # how much wider than high, 1 is round
var firm := PackedFloat32Array() # 0 only stuck on .. 1 pressed on to the iron
var dent := PackedFloat32Array() # how deep a finger went in, metres, for every place
var hang := PackedFloat32Array() # how far the ring hangs down
var brown := PackedFloat32Array()# for every place, see cooking/browning.gd
var wet := PackedFloat32Array()
var fat := PackedFloat32Array()  # molten fat on the outside
var mix := Mix.new()
var squeezes := 0                # friends compare this

var paint := ShaderMaterial.new()
var _shape: Image
var _shape_tex: ImageTexture
var _skin: Image
var _skin_tex: ImageTexture
var _new_shape := true
var _new_skin := true
static var _net: ArrayMesh


func _init() -> void:
	for x in [a, flat, firm, hang]:
		x.resize(RINGS)
	for x in [dent, brown, wet, fat]:
		x.resize(RINGS * SPOKES)
	flat.fill(1.0)
	wet.fill(1.0)
	_shape = Image.create_empty(RINGS, SPOKES, false, Image.FORMAT_RGF)
	_shape_tex = ImageTexture.create_from_image(_shape)
	_skin = Image.create_empty(RINGS, SPOKES, false, Image.FORMAT_RGBA8)
	_skin_tex = ImageTexture.create_from_image(_skin)
	if _net == null:
		_net = _make_net()
	mesh = _net
	paint.shader = preload("res://kebab/meat.gdshader")
	paint.set_shader_parameter("grains", preload("res://kebab/grains.png"))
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
			brown[o] *= 1.0 - part
			wet[o] = lerpf(wet[o], 1.0, part)
	visible = had + g > 1.0
	_new_shape = true
	_new_skin = true


static func _lumpy(i: int, k: int) -> float:
	return sin(i * 1.13 + k * TAU / 6.0) * 0.6 + sin(i * 0.6 - k * TAU / 4.0 + 2.0) * 0.6


func clear() -> void:
	for x in [a, firm, hang, dent, brown, fat]:
		x.fill(0.0)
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
		for k in SPOKES:
			brown[to * SPOKES + k] = lerpf(brown[to * SPOKES + k], brown[from * SPOKES + k], part)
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
		var wave := cos(d / 0.0205 * TAU)                                              # ridge, finger, ridge ...
		var thumb := exp(-pow((d - 0.004) / 0.014, 2.0))
		for k in SPOKES:
			var up := sin(TAU * k / SPOKES) * side
			var f := smoothstep(-0.55, 0.35, up)
			var want := lerpf(-0.0040 * thumb + 0.0010, 0.0034 * wave, f)
			var o := i * SPOKES + k
			dent[o] = lerpf(dent[o], want, 0.75)
	_new_shape = true


# ------------------------------------------------------------ as it is seen

func _process(_dt: float) -> void:
	show_now()


func show_now() -> void:
	if _new_shape:
		_new_shape = false
		_draw_shape()
	if _new_skin:
		_new_skin = false
		_draw_skin()


static var _cos := PackedFloat32Array()
static var _sin := PackedFloat32Array()


func _draw_shape() -> void:
	if _cos.is_empty():
		for k in SPOKES:
			_cos.append(cos(TAU * k / SPOKES))
			_sin.append(sin(TAU * k / SPOKES))
	var data := PackedFloat32Array()
	data.resize(RINGS * SPOKES * 2)
	for i in RINGS:
		var area := a[i]
		if area < GOOD * 0.03:
			for k in SPOKES:
				data[(k * RINGS + i) * 2] = 0.0012
			continue
		var w := sqrt(area * flat[i] / PI)
		var h := sqrt(area / (PI * flat[i]))
		var soft := minf(1.0, h / 0.009)
		for k in SPOKES:
			var x := h * _cos[k]
			var y := w * _sin[k]
			var o := (k * RINGS + i) * 2
			data[o] = maxf(0.0012, w * h / sqrt(x * x + y * y) + dent[i * SPOKES + k] * soft)
			data[o + 1] = hang[i]
	_shape.set_data(RINGS, SPOKES, false, Image.FORMAT_RGF, data.to_byte_array())
	_shape_tex.update(_shape)


func _draw_skin() -> void:
	var data := PackedByteArray()
	data.resize(RINGS * SPOKES * 4)
	for i in RINGS:
		for k in SPOKES:
			var o := (k * RINGS + i) * 4
			var p := i * SPOKES + k
			data[o] = int(clampf(brown[p] / 1.25, 0.0, 1.0) * 255.0)
			data[o + 1] = int(clampf(wet[p], 0.0, 1.0) * 255.0)
			data[o + 2] = int(clampf(fat[p], 0.0, 1.0) * 255.0)
			data[o + 3] = 255
	_skin.set_data(RINGS, SPOKES, false, Image.FORMAT_RGBA8, data)
	_skin_tex.update(_skin)


# ------------------------------------------------------------ for friends

func pack() -> Dictionary:
	return {} if bare() else {a = a, flat = flat, firm = firm, dent = _small(dent, 0.009), hang = hang, brown = _small(brown, 1.25), wet = _small(wet, 1.0), fat = _small(fat, 1.0), mix = mix.pack(), n = squeezes}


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
	mix = Mix.from(w.mix)
	mix.paint(paint)
	squeezes = w.n
	visible = true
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
