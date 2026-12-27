class_name Carp
extends Food
## The big carp. Closed it is a food like any other: cut it across and you have chunks. Pull the knife along its back and it falls open
## like a book ("carp_open"), is pressed flat, seasoned, grilled and eaten.
## Open, it remembers what happened to every place of it: 24 along the fish, 16 across, once for the inside and once for the skin.
## Every player counts that out alike; the host's numbers win, see seafood.gd. How it looks is up to carp.gdshader.

const ALONG := 24
const ACROSS := 16                       # from one edge of the back over the belly to the other
const N := ALONG * ACROSS
const FRONT := -0.21                     # where the fish begins and how long it is without its tail
const LONG := 0.324
const MIDDLE := 0.0807                   # so high over its belly is the zero point of the closed one
const OPEN := 1.25                       # `slit` when it lies open
const HIGH: Array[float] = [0.1380, 0.1496, 0.1561, 0.1585, 0.1598, 0.1593, 0.1544, 0.1470, 0.1385, 0.1267, 0.1129, 0.0985, 0.0817, 0.0691, 0.0610, 0.0560]
const THICK: Array[float] = [0.0340, 0.0381, 0.0407, 0.0414, 0.0418, 0.0420, 0.0415, 0.0389, 0.0354, 0.0318, 0.0274, 0.0227, 0.0184, 0.0143, 0.0110, 0.0085]
const COOKS := 0.0180                    # how fast its thickest place gets done: a second, at full heat
const EVEN := 0.55                       # the iron and the hot fat carry the heat round: no place is much colder than the others
const SWEET := 0.55                      # tamarind is sour too: not as quick to burn as honey
const FILE := "res://seafood/art/fish.glb"

enum { INSIDE, SKIN }

var slit := 0.0                          # how far the knife is along its back
var pressed := 0.0                       # 0 as it fell .. 1 flat
var brown: Array[PackedFloat32Array] = []        # see cooking/browning.gd
var wet: Array[PackedFloat32Array] = []
var done := PackedFloat32Array()         # 0 raw .. 1 done .. 2 dry
var turmeric := PackedFloat32Array()
var tamarind := PackedFloat32Array()
var salt := PackedFloat32Array()         # 1: as much as belongs on it
var herbs := PackedFloat32Array()
var gone := PackedFloat32Array()         # 1: eaten, only bones are left there
var coat: Coat                           # the sauce on it, or null
var hot := 0.0                           # how much heat reaches it now, for the fat and the sizzling
var down := Vector2(0, 1)                # which way that fat runs, on the pictures
var changed := true                      # its pictures have to be painted again
var _open_paint: ShaderMaterial          # how it looks from the first cut along its back on
var _glow: ShaderMaterial
var _fire: ImageTexture
var _spice: ImageTexture
var _shown := Vector3(-1, -1, -1)
var _done_mean := 0.0
var black := 0.0                         # what part of its inside is burnt
static var _soon := PackedFloat32Array() # how much faster a place gets done than the thickest one


static func _all(v := 0.0) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(N)
	a.fill(v)
	return a


static func along(table: Array[float], t: float) -> float:
	var k := clampf(t, 0.0, 1.0) * 15.0
	var i := mini(int(k), 14)
	return lerpf(table[i], table[i + 1], k - i)


func _init() -> void:
	fresh()


func fresh() -> void:
	slit = 0.0
	pressed = 0.0
	brown = [_all(), _all()]
	wet = [_all(0.45), _all(0.20)]
	done = _all()
	turmeric = _all()
	tamarind = _all()
	salt = _all()
	herbs = _all()
	gone = _all()
	coat = null
	hot = 0.0
	changed = true
	if _soon.is_empty():
		for y in ACROSS:
			for x in ALONG:
				var v := absf((y + 0.5) / ACROSS - 0.5) * 2.0
				var meat := sin(acos(clampf(v * 2.0 - 1.0, -1.0, 1.0))) * along(THICK, (x + 0.5) / ALONG)
				_soon.append(1.0 / (0.35 + 0.65 * clampf(meat / 0.040, 0.0, 1.0)))


func opened() -> bool:
	return kind == "carp_open"


## a piece remembers all that happened to the fish
func sprout() -> Food:
	var c := Carp.new()
	c.slit = slit
	c.pressed = pressed
	c.brown = [brown[0].duplicate(), brown[1].duplicate()]
	c.wet = [wet[0].duplicate(), wet[1].duplicate()]
	for what: String in ["done", "turmeric", "tamarind", "salt", "herbs", "gone"]:
		c.set(what, (get(what) as PackedFloat32Array).duplicate())
	c.hot = hot
	c.coat = coat.copy() if coat else null
	return c


# ------------------------------------------------------------ its shape

## Closed it lies around its middle, open it lies on its belly: the place moves with that, on every table alike
func turn_into(k: String) -> void:
	var was := kind
	super.turn_into(k)
	if k == was:
		return
	if k == "carp_open":
		slit = OPEN
	else:
		fresh()
	var t := global_transform * Transform3D(Basis(), Vector3(0, -MIDDLE if k == "carp_open" else MIDDLE, 0))
	global_transform = t
	hear(t, Vector3.ZERO)
	reset_physics_interpolation()


func reshape(l: Lump, at: Vector3, mesh: Mesh = null) -> void:
	if opened():
		slit = OPEN
		_paint = _own_paint()
	super.reshape(l, at, mesh)
	skin.position = Vector3.ZERO
	if opened() and l == Foods.whole(kind):                  # still in one piece: it can move
		_folding()
	_shown.x = -1.0
	changed = true


func _own_paint() -> ShaderMaterial:
	if _open_paint == null:
		_open_paint = ShaderMaterial.new()
		_open_paint.shader = preload("res://seafood/carp.gdshader")
		_open_paint.set_shader_parameter("skin", preload("res://seafood/art/fish_big.png"))
		_open_paint.set_shader_parameter("inner", preload("res://seafood/art/carp_inside.png"))
		_open_paint.set_shader_parameter("map", preload("res://seafood/art/carp_map.png"))
		_open_paint.set_shader_parameter("high", preload("res://seafood/art/carp_high.png"))
		_open_paint.set_shader_parameter("pulp", preload("res://seafood/art/pulp.png"))
	return _open_paint


static var _fold: Mesh


## it shows the mesh that unfolds
func _folding() -> void:
	if _fold == null:
		var m := Paint.part(FILE, "Carp_Fold")
		_fold = m.mesh
		m.free()
	skin.mesh = _fold
	skin.custom_aabb = AABB(Vector3(-0.20, -0.02, -0.23), Vector3(0.40, 0.24, 0.46))
	skin.material_override = _own_paint()
	if not opened():
		skin.position.y = -MIDDLE
	_shown.x = -1.0


## the knife has come this far along its back
func open_to(much: float) -> void:
	if slit <= 0.0 and much > 0.0 and not opened():
		_folding()
	slit = maxf(slit, much)


func _process(_dt: float) -> void:
	if not opened() and slit <= 0.0:
		return
	if skin.material_overlay and skin.material_overlay != _glow and skin.mesh == _fold:      # the light on what you aim at has to fold open too
		if _glow == null:
			_glow = ShaderMaterial.new()
			_glow.shader = preload("res://seafood/carp_aimed.gdshader")
			_glow.set_shader_parameter("inner", preload("res://seafood/art/carp_inside.png"))
			_glow.set_shader_parameter("high", preload("res://seafood/art/carp_high.png"))
			_glow.set_shader_parameter("fire", _fire)
		skin.material_overlay = _glow
		_shown.x = -1.0
	if changed:
		paint()
	var now := Vector3(slit, pressed, curl())
	if now != _shown:
		_shown = now
		for m: ShaderMaterial in [_open_paint, _glow]:
			if m:
				m.set_shader_parameter("slit", now.x)
				m.set_shader_parameter("flat_", now.y)
				m.set_shader_parameter("curl", now.z)
	_open_paint.set_shader_parameter("runs", hot * smoothstep(0.1, 0.5, _done_mean))
	_open_paint.set_shader_parameter("down", down)


## cooked, its edges come up
func curl() -> float:
	return smoothstep(0.35, 1.25, _done_mean) * (1.0 - 0.6 * pressed)


static func mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for x in a:
		s += x
	return s / a.size()


func how_done() -> float:
	return _done_mean


## one summary of it, for Morsels.tell(). Its own tastes are told when they are strewn, see seafood.gd
func told() -> Dictionary:
	var over := 0.0
	for x in done:
		over += maxf(0.0, x - 1.15)
	return {done = mean(done), brown = mean(brown[INSIDE]) * 0.7 + mean(brown[SKIN]) * 0.3, black = black * 0.75 + Browning.share(brown[SKIN], Browning.BURNT) * 0.25,
			dry = clampf(over / N * 1.4, 0.0, 1.0), how = cooked_by, heat = 25.0 + 60.0 * clampf(hot * 2.0, 0.0, 1.0)}


var cooked_by := "fireside"              # or "coals", after the skin has crackled on the embers


## the two little pictures the shader reads
func paint() -> void:
	changed = false
	_done_mean = mean(done)
	black = Browning.share(brown[INSIDE], Browning.BURNT)
	_own_paint()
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
			a[k + 3] = 0 if side else clampi(int(gone[i] * 255.0), 0, 255)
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
		_open_paint.set_shader_parameter("fire", _fire)
		_open_paint.set_shader_parameter("spice", _spice)
	else:
		_fire.update(ia)
		_spice.update(ib)
	if coat and coat.changed:
		_open_paint.set_shader_parameter("coat", coat.picture())
		_open_paint.set_shader_parameter("coated", 1.0)


## the sauce on it. Asked for the first time, it is a clean one
func coated() -> Coat:
	if coat == null:
		coat = Coat.new()
	return coat


## water, lemon juice: this place gets wet
func moisten(p: Vector2, r: float) -> void:
	for y in ACROSS:
		for x in ALONG:
			var q := spot((x + 0.5) / ALONG, (y + 0.5) / ACROSS)
			var d := Vector2(q.x, q.z - FRONT).distance_to(p) / r
			if d < 1.0:
				var i := y * ALONG + x
				wet[INSIDE][i] = maxf(wet[INSIDE][i], 1.0 - d * d)
	changed = true


## in soup or on a skewer: all of it is this far
func set_cooked(much: float) -> void:
	if not opened():
		super.set_cooked(much)
		return
	for i in N:
		done[i] = maxf(done[i], much)
	changed = true


func set_wet(yes: bool) -> void:
	if not opened():
		super.set_wet(yes)
		return
	if yes:
		wet[INSIDE].fill(1.0)
		wet[SKIN].fill(1.0)
		changed = true


# ------------------------------------------------------------ places

## where a place of the open fish is, in the whole fish. u: 0 front .. 1 tail, v: 0 and 1 the edges, 0.5 the belly
static func spot(u: float, v: float) -> Vector3:
	return Vector3((v - 0.5) * 2.0 * along(HIGH, u), along(THICK, u) * 0.9, FRONT + u * LONG)


## the same in the world
func at(u: float, v: float) -> Vector3:
	return global_transform * (spot(u, v) - mid)


## A place of the open fish as metres on it, x across from the middle, y along it from the front, and back: in its own space, as high as its meat is there
func flat_place(w: Vector3) -> Vector2:
	var p := into_whole(w)
	return Vector2(p.x, p.z - FRONT)


func flat_spot(p: Vector2) -> Vector3:
	var u := clampf(p.y / LONG, 0.0, 1.0)
	var v := clampf(0.5 + 0.5 * p.x / along(HIGH, u), 0.0, 1.0)
	if _high == null:
		_high = preload("res://seafood/art/carp_high.png").get_image()
		if _high.is_compressed():
			_high.decompress()
	var h := _high.get_pixel(clampi(int(u * _high.get_width()), 0, _high.get_width() - 1), clampi(int(v * _high.get_height()), 0, _high.get_height() - 1))
	var cooked := smoothstep(0.12, 0.50, done[clampi(int(v * ACROSS), 0, ACROSS - 1) * ALONG + clampi(int(u * ALONG), 0, ALONG - 1)] * 0.5)
	return Vector3(p.x, along(THICK, u) * 0.9 + h.r * 0.042 * (0.30 + 0.70 * cooked) + (coat.high(p) if coat else 0.0), FRONT + p.y) - mid


static var _high: Image


## the other way round: which place is nearest to a point in the world
func place_of(w: Vector3) -> Vector2:
	var p := into_whole(w)
	var u := clampf((p.z - FRONT) / LONG, 0.0, 1.0)
	return Vector2(u, clampf(0.5 + 0.5 * p.x / along(HIGH, u), 0.0, 1.0))


## Something lands on it: tamarind from the brush, salt from the fingers. `r`: how far around, metres. Most of it in the middle
func strew(what: String, w: Vector3, much: float, r: float) -> void:
	var on := place_of(w)
	var a: PackedFloat32Array = get(what)
	var c := spot(on.x, on.y)
	for y in ACROSS:
		for x in ALONG:
			var d := spot((x + 0.5) / ALONG, (y + 0.5) / ACROSS).distance_to(c) / r
			if d < 1.0:
				var i := y * ALONG + x
				a[i] = minf(2.0 if what == "salt" else 1.0, a[i] + much * (1.0 - d * d))
				if what == "tamarind":
					wet[INSIDE][i] = maxf(wet[INSIDE][i], minf(1.0, much * 3.0) * (1.0 - d * d) * 0.9)
	set(what, a)
	changed = true


# ------------------------------------------------------------ the fire

const GRID := Vector2i(5, 4)


## what the fire does to it in `dt` seconds. `heat`: how hot it is at a place, seen from a side: func(place, facing) -> 0..1
func cook(dt: float, heat: Callable) -> void:
	var up := global_basis.y.normalized()
	var mean_place := at(0.42, 0.5)
	var most := 0.0
	var sum := 0.0
	var got: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for side in 2:
		var way := up if side == INSIDE else -up
		var few := PackedFloat32Array()
		for j in GRID.y:
			for i in GRID.x:
				var p := at(float(i) / (GRID.x - 1), float(j) / (GRID.y - 1)) + way * 0.01
				var h: float = heat.call(p.lerp(mean_place, EVEN), way)
				few.append(h)
				most = maxf(most, h)
				sum += h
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
	hot = lerpf(hot, clampf(sum / (GRID.x * GRID.y), 0.0, 1.0), minf(1.0, dt * 1.5))
	if most <= 0.02:
		return
	changed = true
	var sugar := PackedFloat32Array()
	for x in tamarind:
		sugar.append(x * SWEET)
	if coat:
		coat.bake(got[INSIDE], dt)
	Browning.step(brown[INSIDE], wet[INSIDE], got[INSIDE], dt, sugar)
	Browning.step(brown[SKIN], wet[SKIN], got[SKIN], dt)
	var a := got[INSIDE]
	var b := got[SKIN]
	for i in N:
		done[i] = minf(2.0, done[i] + (a[i] + 0.7 * b[i]) * COOKS * _soon[i] * dt)


# ------------------------------------------------------------ eating it

static var _meat := PackedFloat32Array()     # how much meat lies at each place, all of them together are 1


static func meat() -> PackedFloat32Array:
	if _meat.is_empty():
		var sum := 0.0
		for y in ACROSS:
			for x in ALONG:
				var u := (x + 0.5) / ALONG
				var v := absf((y + 0.5) / ACROSS - 0.5) * 2.0
				var m := (0.18 + 0.82 * sin(acos(clampf(v * 2.0 - 1.0, -1.0, 1.0)))) * along(THICK, u) * along(HIGH, u)
				_meat.append(m)
				sum += m
		for i in N:
			_meat[i] /= sum
	return _meat


## 1: nobody has eaten of it, 0: only its bones are left
func left() -> float:
	var s := 0.0
	var m := meat()
	for i in N:
		s += m[i] * (1.0 - gone[i])
	return s


## Fingers, bread or a spoon take the meat off here, `p` as in flat_place(). Gives back what share of the whole fish that was
func bite(p: Vector2, r := 0.030) -> float:
	var m := meat()
	var took := 0.0
	for y in ACROSS:
		for x in ALONG:
			var i := y * ALONG + x
			var q := spot((x + 0.5) / ALONG, (y + 0.5) / ACROSS)
			var k := clampf((1.0 - Vector2(q.x, q.z - FRONT).distance_to(p) / r) * 2.4, 0.0, 1.0)
			if k > gone[i]:
				took += m[i] * (k - gone[i])
				gone[i] = k
	if coat:
		coat.scrape(p, r)
	changed = true
	return took


## where somebody who sits there takes the next bit: the nearest place with meat on it, a thick one rather than a thin one. (-1, -1): there is none
func next_bite(from: Vector3) -> Vector2:
	var best := Vector2(-1, -1)
	var least := INF
	var m := meat()
	for i in N:
		if gone[i] < 0.5:
			var q := spot((i % ALONG + 0.5) / ALONG, (i / ALONG + 0.5) / ACROSS)
			var d := (global_transform * (q - mid)).distance_to(from) - m[i] * 30.0
			if d < least:
				least = d
				best = Vector2(q.x, q.z - FRONT)
	return best


## So much of it is gone, 0 to 1, see travelers/ware.gd. The same bites in the same order on every device
func eaten_to(share: float) -> void:
	for n in 160:
		if 1.0 - left() >= share or left() < 0.02:
			return
		var u := 0.06 + 0.88 * fposmod(n * 0.618, 1.0)
		var side := -1.0 if n % 2 else 1.0
		bite(Vector2(side * along(HIGH, u) * lerpf(0.86, 0.08, fposmod(n / 26.0, 1.0)), u * LONG), 0.026)


## how a flake from there looks: white meat, its brown side, and the sauce on it
func flake_colour(p: Vector2) -> Color:
	var u := clampi(int(p.y / LONG * ALONG), 0, ALONG - 1)
	var v := clampi(int((0.5 + 0.5 * p.x / along(HIGH, p.y / LONG)) * ACROSS), 0, ACROSS - 1)
	var b := brown[INSIDE][v * ALONG + u]
	var c := Color(1.0, 0.92, 0.76).lerp(Color(0.72, 0.42, 0.16), clampf(b * 0.6, 0.0, 1.0)).lerp(Color(0.08, 0.05, 0.03), smoothstep(0.85, 1.1, b))
	if coat:
		c = c.lerp(coat.colour(p), 0.42 * smoothstep(0.2, 1.2, coat.high(p) * 1000.0))
		c = c.lerp(Color(0.30, 0.12, 0.05), 0.45 * coat.film[Coat.dot(p)])
	return c


# ------------------------------------------------------------ for friends

func pack() -> PackedByteArray:
	var out := PackedByteArray()
	if not opened() and slit <= 0.0:
		return out
	out.append(int(clampf(slit / OPEN, 0, 1) * 255))
	out.append(int(clampf(pressed, 0, 1) * 255))
	for a: PackedFloat32Array in [brown[0], brown[1], wet[0], wet[1], done, turmeric, tamarind, salt, herbs, gone]:
		for x in a:
			out.append(clampi(int(x * 127.5 + 0.5), 0, 255))
	if coat and with_sauce:
		out.append_array(coat.pack())
	return out.compress(FileAccess.COMPRESSION_DEFLATE)


## what the host tells every few seconds: without the sauce, for everybody paints that alike
func state() -> PackedByteArray:
	with_sauce = false
	var out := pack()
	with_sauce = true
	return out


var with_sauce := true


func unpack(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var d := data.decompress_dynamic(2 + N * 10 + Coat.BYTES, FileAccess.COMPRESSION_DEFLATE)
	if d.size() == 2 + N * 10 + Coat.BYTES:
		coated().unpack(d.slice(2 + N * 10))
	elif d.size() != 2 + N * 10:
		return
	open_to(d[0] / 255.0 * OPEN)
	pressed = d[1] / 255.0
	var all: Array[PackedFloat32Array] = []
	for k in 10:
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
	gone = all[9]
	changed = true
