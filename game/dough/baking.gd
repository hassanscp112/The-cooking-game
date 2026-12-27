class_name Baking
extends RefCounted
## How far a flat bread is baked, place by place: a coarse net of cells, and on both sides of each how brown it is where a blister touches
## the iron and how brown between the blisters. The blisters themselves are a picture (Flatbread.blisters) that never changes, so only the
## few numbers here have to be worked out, sent and shown.

const G := 12                    # cells across and along
const WIDE := 0.40               # metres they cover
const CELLS := G * G
const SETS := 0.165              # a second at full heat: its dough stops being dough, on the side that lies on the iron
const THROUGH := 0.30            # and so much of that on the other side
const BETWEEN := 0.42            # so much of the heat gets between the blisters: that stays pale, until the blisters are burnt and it spreads from them
const DARKEST := 1.28            # brown as a byte

var spot := [PackedFloat32Array(), PackedFloat32Array()]     # inside (it looks up), outside (it lies on the iron): brown on the blisters
var ground := [PackedFloat32Array(), PackedFloat32Array()]   # brown between them
var wet := [PackedFloat32Array(), PackedFloat32Array()]
var done := [PackedFloat32Array(), PackedFloat32Array()]     # 0 raw, 1 baked
var inside := PackedByteArray()                              # which cells are bread at all


func _init(ready := false) -> void:
	for s in 2:
		for a: Array in [spot, ground, wet, done]:
			a[s].resize(CELLS)
		wet[s].fill(0.0 if ready else 1.0)
		done[s].fill(1.0 if ready else 0.0)
		spot[s].fill(0.78 if ready else 0.0)
		ground[s].fill(0.03 if ready else 0.0)
	inside.resize(CELLS)
	inside.fill(1)


## the middle of a cell on the flat bread
static func middle(i: int) -> Vector2:
	return (Vector2(i % G + 0.5, i / G + 0.5) / G - Vector2(0.5, 0.5)) * WIDE


## `heats`: what reaches each cell of that side, 0 to 1. Gives back the largest change of brown
func step(side: int, heats: PackedFloat32Array, dt: float) -> float:
	var d: PackedFloat32Array = done[side]
	var o: PackedFloat32Array = done[1 - side]
	var less := PackedFloat32Array()
	less.resize(CELLS)
	var w2: PackedFloat32Array = wet[1 - side]
	var b: PackedFloat32Array = spot[side]
	for i in CELLS:
		var h := heats[i]
		if h <= 0.02:
			continue
		if not inside[i]:
			heats[i] = 0.0
			continue
		var set_ := SETS * maxf(h - 0.15, 0.0) * dt
		d[i] = minf(1.0, d[i] + set_)
		o[i] = minf(1.0, o[i] + set_ * THROUGH)
		less[i] = h * (BETWEEN + 0.46 * smoothstep(0.75, 1.15, b[i]))
		w2[i] = maxf(0.0, w2[i] - Browning.DRIES * h * THROUGH * dt)
		heats[i] = Crusting.kinder(minf(h * 1.32, 1.0), b[i])
	done[side] = d
	done[1 - side] = o
	wet[1 - side] = w2
	var w: PackedFloat32Array = wet[side].duplicate()
	var most := Browning.step(ground[side], w, less, dt)
	return maxf(most, Browning.step(spot[side], wet[side], heats, dt))


## it lies on its other side: what was right is left now
func turn() -> void:
	for a: Array in [spot, ground, wet, done]:
		var was: PackedFloat32Array = a[0]
		a[0] = _mirrored(a[1])
		a[1] = _mirrored(was)
	var m := PackedByteArray()
	m.resize(CELLS)
	for i in CELLS:
		m[i] = inside[i / G * G + G - 1 - i % G]
	inside = m


func _mirrored(a: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(CELLS)
	for i in CELLS:
		out[i] = a[i / G * G + G - 1 - i % G]
	return out


## the mean of something over the bread. what: spot, ground, wet, done
func mean(what: Array, side: int) -> float:
	var s := 0.0
	var n := 0
	for i in CELLS:
		if inside[i]:
			s += what[side][i]
			n += 1
	return s / maxf(n, 1.0)


## what whoever eats it wants to know: how done, how brown its outside is on average, and what part of it is burnt
func sum_up() -> Vector3:
	var brown := 0.0
	var black := 0.0
	var n := 0
	for s in 2:
		for i in CELLS:
			if inside[i]:
				var a: float = spot[s][i]
				var b: float = ground[s][i]
				brown += a * 0.4 + b * 0.6
				black += 0.35 * smoothstep(Browning.DARK, Browning.COAL, a) + 0.65 * smoothstep(Browning.DARK, Browning.COAL, b)
				n += 1
	return Vector3((mean(done, 0) + mean(done, 1)) * 0.5, brown / maxf(n, 1.0), black / maxf(n, 1.0))


## for its shader: G x G dots, brown on and between the blisters inside, the same outside
func browns() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(CELLS * 4)
	for i in CELLS:
		out[i * 4] = int(minf(ground[0][i] / DARKEST, 1.0) * 255.0)
		out[i * 4 + 1] = int(minf(spot[0][i] / DARKEST, 1.0) * 255.0)
		out[i * 4 + 2] = int(minf(ground[1][i] / DARKEST, 1.0) * 255.0)
		out[i * 4 + 3] = int(minf(spot[1][i] / DARKEST, 1.0) * 255.0)
	return out


## and how far it is baked inside and outside
func dones() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(CELLS * 2)
	for i in CELLS:
		out[i * 2] = int(done[0][i] * 255.0)
		out[i * 2 + 1] = int(done[1][i] * 255.0)
	return out


func pack() -> PackedByteArray:
	var w := PackedByteArray()
	w.resize(CELLS * 2)
	for i in CELLS:
		w[i * 2] = int(wet[0][i] * 255.0)
		w[i * 2 + 1] = int(wet[1][i] * 255.0)
	return browns() + dones() + w


func unpack(b: PackedByteArray) -> void:
	if b.size() != CELLS * 8:
		return
	for i in CELLS:
		ground[0][i] = b[i * 4] / 255.0 * DARKEST
		spot[0][i] = b[i * 4 + 1] / 255.0 * DARKEST
		ground[1][i] = b[i * 4 + 2] / 255.0 * DARKEST
		spot[1][i] = b[i * 4 + 3] / 255.0 * DARKEST
		for s in 2:
			done[s][i] = b[CELLS * 4 + i * 2 + s] / 255.0
			wet[s][i] = b[CELLS * 6 + i * 2 + s] / 255.0
