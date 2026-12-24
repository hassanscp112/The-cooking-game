class_name OpenCarp
extends Item
## The big carp from the moment the knife goes into its back: it falls open like a book, is pressed flat, seasoned, grilled and eaten.
## What it looks like is up to seafood/carp.gdshader. This keeps what happened to every place of it: 24 along the fish, 16 across,
## once for the inside and once for the skin. Every player counts it out alike; the host's numbers win, see seafood.gd.

const ALONG := 24
const ACROSS := 16                       # from one edge of the back over the belly to the other
const N := ALONG * ACROSS
const FRONT := -0.21                     # where the fish begins and how long it is without its tail
const LONG := 0.324
const OPEN := 1.25                       # `slit` when it lies open
const HIGH: Array[float] = [0.1380, 0.1496, 0.1561, 0.1585, 0.1598, 0.1593, 0.1544, 0.1470, 0.1385, 0.1267, 0.1129, 0.0985, 0.0817, 0.0691, 0.0610, 0.0560]
const THICK: Array[float] = [0.0340, 0.0381, 0.0407, 0.0414, 0.0418, 0.0420, 0.0415, 0.0389, 0.0354, 0.0318, 0.0274, 0.0227, 0.0184, 0.0143, 0.0110, 0.0085]
const COOKS := 0.0215                    # how fast its thickest place gets done: a second, at full heat

enum { INSIDE, SKIN }

var slit := OPEN                         # how far the knife is along its back
var pressed := 0.0                       # 0 as it fell .. 1 flat
var brown: Array[PackedFloat32Array] = [_zeros(), _zeros()]      # see cooking/browning.gd
var wet: Array[PackedFloat32Array] = [_zeros(0.45), _zeros(0.20)]
var done := _zeros()                     # 0 raw .. 1 done .. 2 dry
var turmeric := _zeros()
var tamarind := _zeros()
var salt := _zeros()                     # 1: as much as belongs on it
var herbs := _zeros()
var hot := 0.0                           # how much heat reaches it now, for the fat and the sizzling
var down := Vector2(0, 1)                # which way that fat runs, on the pictures
var changed := true                      # its pictures have to be painted again
var _paint_: ShaderMaterial
var _glow: ShaderMaterial
var _fire: ImageTexture
var _spice: ImageTexture
var _shown := Vector3(-1, -1, -1)
static var _thin := PackedFloat32Array()


static func _zeros(v := 0.0) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(N)
	a.fill(v)
	return a


static func along(table: Array[float], t: float) -> float:
	var k := clampf(t, 0.0, 1.0) * 15.0
	var i := mini(int(k), 14)
	return lerpf(table[i], table[i + 1], k - i)


func _dress() -> void:
	card = Cards.all[kind]
	ShapeMath.add_bodies(card.solid, self)
	skin = Paint.part(card.file, card.model)
	_paint_ = ShaderMaterial.new()
	_paint_.shader = preload("res://seafood/carp.gdshader")
	_paint_.set_shader_parameter("skin", preload("res://seafood/art/fish_big.png"))
	_paint_.set_shader_parameter("inner", preload("res://seafood/art/carp_inside.png"))
	_paint_.set_shader_parameter("map", preload("res://seafood/art/carp_map.png"))
	skin.material_override = _paint_
	skin.custom_aabb = AABB(Vector3(-0.18, -0.02, -0.23), Vector3(0.36, 0.24, 0.46))
	add_child(skin)
	_wide = 0.20
	if _thin.is_empty():
		for y in ACROSS:
			for x in ALONG:
				var v := absf((y + 0.5) / ACROSS - 0.5) * 2.0
				var meat := sin(acos(clampf(v * 2.0 - 1.0, -1.0, 1.0))) * along(THICK, (x + 0.5) / ALONG)
				_thin.append(1.0 / (0.35 + 0.65 * clampf(meat / 0.040, 0.0, 1.0)))
	paint()


func _process(_dt: float) -> void:
	if skin == null:
		return
	if skin.material_overlay and skin.material_overlay != _glow:         # the light on what you aim at has to fold open too
		if _glow == null:
			_glow = ShaderMaterial.new()
			_glow.shader = preload("res://seafood/carp_aimed.gdshader")
			_glow.set_shader_parameter("inner", preload("res://seafood/art/carp_inside.png"))
		skin.material_overlay = _glow
		_shown.x = -1.0
	if changed:
		paint()
	var now := Vector3(slit, pressed, curl())
	if now != _shown:
		_shown = now
		for m: ShaderMaterial in [_paint_, _glow]:
			if m:
				m.set_shader_parameter("slit", now.x)
				m.set_shader_parameter("flat_", now.y)
				m.set_shader_parameter("curl", now.z)
	_paint_.set_shader_parameter("runs", hot * smoothstep(0.1, 0.5, mean(done)))
	_paint_.set_shader_parameter("down", down)


## cooked, its edges come up
func curl() -> float:
	return smoothstep(0.35, 1.25, _done_mean) * (0.35 + 0.65 * (1.0 - pressed * 0.6))


var _done_mean := 0.0


static func mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


## the two little pictures the shader reads
func paint() -> void:
	changed = false
	_done_mean = mean(done)
	var a := PackedByteArray()
	a.resize(N * 2 * 4)
	var b := PackedByteArray()
	b.resize(N * 2 * 4)
	for side in 2:
		var br := brown[side]
		var we := wet[side]
		var o := side * N
		for i in N:
			var k := (o + i) * 4
			a[k] = clampi(int(br[i] * 204.0), 0, 255)
			a[k + 1] = clampi(int(we[i] * 255.0), 0, 255)
			a[k + 2] = clampi(int(done[i] * 127.5), 0, 255)
			a[k + 3] = 255
	for i in N:
		var k := i * 4
		b[k] = clampi(int(turmeric[i] * 255.0), 0, 255)
		b[k + 1] = clampi(int(tamarind[i] * 255.0), 0, 255)
		b[k + 2] = clampi(int(salt[i] * 127.5), 0, 255)
		b[k + 3] = clampi(int(herbs[i] * 255.0), 0, 255)
	var ia := Image.create_from_data(ALONG, ACROSS * 2, false, Image.FORMAT_RGBA8, a)
	var ib := Image.create_from_data(ALONG, ACROSS * 2, false, Image.FORMAT_RGBA8, b)
	if _fire == null:
		_fire = ImageTexture.create_from_image(ia)
		_spice = ImageTexture.create_from_image(ib)
		_paint_.set_shader_parameter("fire", _fire)
		_paint_.set_shader_parameter("spice", _spice)
	else:
		_fire.update(ia)
		_spice.update(ib)


# ------------------------------------------------------------ places

## where a place of the open fish is, in its own space. u: 0 front .. 1 tail, v: 0 and 1 the edges, 0.5 the belly
func spot(u: float, v: float) -> Vector3:
	return Vector3((v - 0.5) * 2.0 * along(HIGH, u), along(THICK, u) * 0.9, FRONT + u * LONG)


## the other way round: which place is nearest to a point in the world
func place_of(w: Vector3) -> Vector2:
	var p := global_transform.affine_inverse() * w
	var u := clampf((p.z - FRONT) / LONG, 0.0, 1.0)
	return Vector2(u, clampf(0.5 + 0.5 * p.x / along(HIGH, u), 0.0, 1.0))


## Something lands on it: oil and tamarind from the brush, salt from the fingers. `r`: how far around, metres. Most in the middle
func strew(what: String, w: Vector3, much: float, r: float) -> void:
	var on := place_of(w)
	var a: PackedFloat32Array = get(what)
	var c := spot(on.x, on.y)
	for y in ACROSS:
		for x in ALONG:
			var d := spot((x + 0.5) / ALONG, (y + 0.5) / ACROSS).distance_to(c) / r
			if d < 1.0:
				a[y * ALONG + x] = minf(2.0 if what == "salt" else 1.0, a[y * ALONG + x] + much * (1.0 - d * d))
				if what == "tamarind":
					wet[INSIDE][y * ALONG + x] = maxf(wet[INSIDE][y * ALONG + x], minf(1.0, much * 3.0) * (1.0 - d * d) * 0.9)
	set(what, a)
	changed = true


# ------------------------------------------------------------ the fire

const GRID := Vector2i(5, 4)


## what the fire does to it in `dt` seconds. `heat`: how hot it is at a place, seen from a side: func(place, facing) -> 0..1
func cook(dt: float, heat: Callable) -> void:
	var up := global_basis.y.normalized()
	var most := 0.0
	var sum := 0.0
	var got: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for side in 2:
		var way := up if side == INSIDE else -up
		var few := PackedFloat32Array()
		for j in GRID.y:
			for i in GRID.x:
				var h: float = heat.call(global_transform * spot(float(i) / (GRID.x - 1), float(j) / (GRID.y - 1)) + way * 0.01, way)
				few.append(h)
				most = maxf(most, h)
				sum += h
		if most > 0.02:
			var all := PackedFloat32Array()
			for y in ACROSS:
				var q := (y + 0.5) / ACROSS * (GRID.y - 1)
				var j := mini(int(q), GRID.y - 2)
				for x in ALONG:
					var p := (x + 0.5) / ALONG * (GRID.x - 1)
					var i := mini(int(p), GRID.x - 2)
					var k := j * GRID.x + i
					all.append(lerpf(lerpf(few[k], few[k + 1], p - i), lerpf(few[k + GRID.x], few[k + GRID.x + 1], p - i), q - j))
			got[side] = all
	hot = lerpf(hot, clampf(sum / (GRID.x * GRID.y), 0.0, 1.0), 0.3)
	if most <= 0.02 or got[SKIN].is_empty():
		return
	changed = true
	Browning.step(brown[INSIDE], wet[INSIDE], got[INSIDE], dt, tamarind)
	Browning.step(brown[SKIN], wet[SKIN], got[SKIN], dt)
	var a := got[INSIDE]
	var b := got[SKIN]
	for i in N:
		done[i] = minf(2.0, done[i] + (a[i] + 0.7 * b[i]) * COOKS * _thin[i] * dt)


# ------------------------------------------------------------ for friends

func pack() -> PackedByteArray:
	var out := PackedByteArray()
	out.append(int(clampf(slit / OPEN, 0, 1) * 255))
	out.append(int(clampf(pressed, 0, 1) * 255))
	for a: PackedFloat32Array in [brown[0], brown[1], wet[0], wet[1], done, turmeric, tamarind, salt, herbs]:
		for x in a:
			out.append(clampi(int(x * 127.5 + 0.5), 0, 255))
	return out.compress(FileAccess.COMPRESSION_DEFLATE)


func unpack(data: PackedByteArray) -> void:
	var d := data.decompress(2 + N * 9, FileAccess.COMPRESSION_DEFLATE)
	if d.size() != 2 + N * 9:
		return
	slit = d[0] / 255.0 * OPEN
	pressed = d[1] / 255.0
	var all: Array[PackedFloat32Array] = []
	for k in 9:
		var a := PackedFloat32Array()
		a.resize(N)
		for i in N:
			a[i] = d[2 + k * N + i] / 127.5
		all.append(a)
	brown = [all[0], all[1]]
	wet = [all[2], all[3]]
	done = all[4]
	turmeric = all[5]
	tamarind = all[6]
	salt = all[7]
	herbs = all[8]
	changed = true
