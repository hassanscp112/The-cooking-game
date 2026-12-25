class_name Roll
extends MeshInstance3D
## The roll of marinated slices on a spit, the same for the one that lies over the coals and for the tower.
## Every slice counts and knows whether it is red meat, chicken or tail fat. The outside is a net of places, RINGS along the roll and SPOKES round it;
## each knows how far it is from the middle, how brown and wet it is, how much fat stands on it and how deep it is done.
## A knife takes away what lies outside its flat blade, so every cut stays where the hand made it.
## Its axis is Z, its middle is the middle of a full roll. Friends get only the cuts and the slices: the same cuts give the same roll for everybody.

const SLICES := 96                           # so many fit on it
const THICK := 0.0085                        # metres: one slice
const LONG := SLICES * THICK
const WIDE := 0.145                          # half as wide as a fresh roll
const RINGS := 68
const SPOKES := 64
const GAP := LONG / (RINGS - 1)
const SECTORS := 16                          # it cooks one after the other
const FEW := SPOKES / SECTORS
const PART := FEW * RINGS                    # places in a sector
const DEEP := 0.02                           # as deep as the fire cooks it, metres
const BAR := 0.017
const LEAST := 0.030                         # nobody cuts closer to the bar than this
const DENSE := 1.05e6                        # grams in a cubic metre
const COOKS := 0.0011                        # metres a second the heat goes in, right over good coals
const JUICY := 1.15                          # how fast it browns beside other food: thin edges, basted in fat

const BASTED := 0.55                         # crisp so far, then its fat runs over it and it takes its time

enum { RED, CHICKEN, FAT }

var kinds := PackedByteArray()               # of every slice that is on it
var brown: Array[PackedFloat32Array] = []    # one for every sector
var wet: Array[PackedFloat32Array] = []
var fat: Array[PackedFloat32Array] = []
var into: Array[PackedFloat32Array] = []     # how deep it is done, metres
var turned_ := 0.0                           # how far it is turned, radians
var hot := 0.0                               # the heat it got just now
var cuts := 0                                # friends compare this
var paint := ShaderMaterial.new()

var _shape := PackedFloat32Array()           # two for every place: how far from the middle, and 1 where a knife has made it smooth
var _skin := PackedByteArray()
var _shape_tex: ImageTexture
var _skin_tex: ImageTexture
var _kind_tex: ImageTexture
var _new_shape := true
var _new_skin := true
var _sector := 0
var _shown := 0.0                            # so many slices one sees: they are pressed on, not switched on
var _shoved := 0.0                           # how fast that goes, for the bulge
static var _net: ArrayMesh
static var _far: ArrayMesh


func _init() -> void:
	_shape.resize(RINGS * SPOKES * 2)
	_skin.resize(RINGS * SPOKES * 4)
	for list: Array in [brown, wet, fat, into]:
		for i in SECTORS:
			var a := PackedFloat32Array()
			a.resize(PART)
			list.append(a)
	_shape_tex = ImageTexture.create_from_image(Image.create_empty(RINGS, SPOKES, false, Image.FORMAT_RGF))
	_skin_tex = ImageTexture.create_from_image(Image.create_empty(RINGS, SPOKES, false, Image.FORMAT_RGBA8))
	_kind_tex = ImageTexture.create_from_image(Image.create_empty(SLICES, 1, false, Image.FORMAT_R8))
	if _net == null:
		_net = make_net(RINGS, SPOKES)
		_far = make_net(RINGS, SPOKES, 2)
	mesh = _net
	paint.shader = preload("res://shawarma/roll.gdshader")
	paint.set_shader_parameter("flesh", preload("res://shawarma/flesh.png"))
	paint.set_shader_parameter("shape", _shape_tex)
	paint.set_shader_parameter("skin", _skin_tex)
	paint.set_shader_parameter("kinds", _kind_tex)
	for u: Array in [["rings", RINGS], ["spokes", SPOKES], ["slices", float(SLICES)], ["thick", THICK], ["bar", BAR], ["deep", DEEP], ["wide", WIDE], ["full", 0.0]]:
		paint.set_shader_parameter(u[0], u[1])
	material_override = paint
	custom_aabb = AABB(Vector3(-0.18, -0.18, -LONG * 0.5 - 0.02), Vector3(0.36, 0.36, LONG + 0.04))
	visible = false


## The bare net that roll.gdshader bends into a roll, or into a stack of raw slices. `step` 2: only every second place, for far away
static func make_net(rings: int, spokes: int, step := 1) -> ArrayMesh:
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var at := range(0, rings - 1, step) + [rings - 1]
	var n := spokes / step
	for i: int in at:
		for k in n + 1:
			uv.append(Vector2(i, k * step))
			uv2.append(Vector2.ZERO)
	for i in at.size() - 1:
		for k in n:
			var o := i * (n + 1) + k
			ix.append_array([o, o + n + 1, o + 1, o + 1, o + n + 1, o + n + 2])
	for end in 2:                                             # its flat ends
		var o := uv.size()
		for c in 2:
			for k in n + 1:
				uv.append(Vector2(end * (rings - 1), k * step))
				uv2.append(Vector2(c + 1, 0))
		for k in n:
			var q := [o + k, o + k + 1, o + k + n + 1, o + k + 1, o + k + n + 2, o + k + n + 1]
			if end == 1:
				q.reverse()
			ix.append_array(q)
	var p := PackedVector3Array()
	p.resize(uv.size())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = p
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ------------------------------------------------------------ how it is

## how long the meat on it is, metres
func long() -> float:
	return kinds.size() * THICK


## how far this place is from the middle. `s`: along the roll from its first slice, metres; `a`: round it, radians
func radius(s: float, a: float) -> float:
	if s < 0.0 or s > long():
		return 0.0
	var i := clampi(roundi(s / GAP), 0, RINGS - 1)
	return _shape[(posmod(roundi(a / TAU * SPOKES), SPOKES) * RINGS + i) * 2]


## Where a flat blade lies that touches the roll at `a`: how far its plane is from the middle, metres; 0 beside the meat
func touch(s: float, a: float) -> float:
	if s < -GAP or s > long() + GAP:
		return 0.0
	var i := clampi(roundi(s / GAP), 0, RINGS - 1)
	var most := 0.0
	var at := a / TAU * SPOKES
	for k in range(ceili(at - 5.0), floori(at + 5.0) + 1):
		most = maxf(most, _shape[(posmod(k, SPOKES) * RINGS + i) * 2] * cos((k - at) * TAU / SPOKES))
	return most


func grams() -> float:
	var sum := 0.0
	var last := long()
	for k in SPOKES:
		for i in RINGS:
			if i * GAP <= last:
				var r := _shape[(k * RINGS + i) * 2]
				sum += r * r
	return sum * 0.5 * TAU / SPOKES * GAP * DENSE


## how brown, how wet, how deep done at a place
func look_at_place(s: float, a: float) -> Vector3:
	var i := clampi(roundi(s / GAP), 0, RINGS - 1)
	var k := posmod(roundi(a / TAU * SPOKES), SPOKES)
	var o := (k % FEW) * RINGS + i
	return Vector3(brown[k / FEW][o], wet[k / FEW][o], into[k / FEW][o])


# ------------------------------------------------------------ slices go on

## `n` slices of one kind are pressed on at its end. Gives back how many had room
func press(kind: int, n: int) -> int:
	n = mini(n, SLICES - kinds.size())
	var from := kinds.size()
	for i in n:
		kinds.append(kind)
	if n <= 0:
		return 0
	for i in RINGS:
		var s := i * GAP
		if s < from * THICK - GAP * 0.5 and from > 0 or s > long() + GAP:
			continue
		for k in SPOKES:
			_shape[(k * RINGS + i) * 2] = fresh(i, k)
			_shape[(k * RINGS + i) * 2 + 1] = 0.0
			var o := (k % FEW) * RINGS + i
			brown[k / FEW][o] = 0.0
			wet[k / FEW][o] = 1.0
			fat[k / FEW][o] = 0.0
			into[k / FEW][o] = 0.0
	_all_new()
	return n


## the outline of a fresh roll: a belly, and no slice as big as the next
static func fresh(i: int, k: int) -> float:
	var x := i * 2.0 / (RINGS - 1.0) - 1.0
	var a := TAU * k / SPOKES
	var lumps := 0.0042 * sin(a * 3.0 + i * 0.21) + 0.0030 * sin(a * 5.0 - i * 0.47 + 1.0) + 0.0024 * sin(a * 2.0 + i * 0.9) + 0.0036 * sin(i * 1.7 + 0.6 * sin(a + i)) + 0.0030 * sin(a * 9.0 + i * 2.3)
	return WIDE * (1.0 - 0.13 * x * x) + lumps * 0.62


## all of it at once, without anybody pressing
func at_once() -> void:
	_shown = kinds.size()
	_shoved = 0.0001


func clear() -> void:
	kinds.clear()
	_shape.fill(0.0)
	for list: Array in [brown, fat, into, wet]:
		for a: PackedFloat32Array in list:
			a.fill(0.0)
	_all_new()


func _all_new() -> void:
	if kinds.size() < _shown:
		_shown = kinds.size()
	visible = not kinds.is_empty()
	var b := PackedByteArray()
	b.resize(SLICES)
	for i in kinds.size():
		b[i] = [0, 128, 255][kinds[i]]
	_kind_tex.update(Image.create_from_data(SLICES, 1, false, Image.FORMAT_R8, b))
	for i in SECTORS:
		_bytes(i)
	_new_shape = true


# ------------------------------------------------------------ over the fire

## Cooks the next sector. `dt`: seconds since it was cooked last. `rises`: the heat that comes to every ring, 0..1. `to_fire`: the way to the fire in
## the roll's own space, across it. Gives back [grams of fat that drip off, ring where, spoke where], or nothing
func cook(dt: float, rises: PackedFloat32Array, to_fire: Vector2) -> Array:
	_sector = (_sector + 1) % SECTORS
	var c := _sector
	var last := mini(RINGS, int(long() / GAP) + 2)
	if kinds.is_empty():
		hot = 0.0
		return []
	var heats := PackedFloat32Array()
	heats.resize(PART)
	var most := 0.0
	for k in FEW:
		var a := TAU * (c * FEW + k) / SPOKES
		var seen := clampf((cos(a) * to_fire.x + sin(a) * to_fire.y) * 0.80 + 0.25, 0.04, 1.0)      # as in Heat.seen()
		for i in last:
			var h := rises[i] * seen
			heats[k * RINGS + i] = h
			most = maxf(most, h)
	hot = lerpf(hot, most, 0.1)
	if most < 0.03:
		return []
	var was := brown[c].duplicate()
	var b: PackedFloat32Array = brown[c]
	Browning.step(b, wet[c], heats, dt * JUICY)
	var in_: PackedFloat32Array = into[c]
	var f: PackedFloat32Array = fat[c]
	var drops := 0.0
	var best := -1
	var much := 0.0
	for k in FEW:
		var o := k * RINGS
		for i in last:
			var h := heats[o]
			if h > 0.05:
				if b[o] > BASTED:
					b[o] = lerpf(was[o], b[o], 0.35)
				var d := in_[o]
				d = minf(DEEP, d + COOKS * h * dt / (1.0 + d * 90.0))
				in_[o] = d
				var melts := h * smoothstep(0.001, 0.005, d) * (1.8 if kinds[mini(int(i * GAP / THICK), kinds.size() - 1)] == FAT else 0.7)
				f[o] = clampf(f[o] + dt * (melts * 0.35 - f[o] * 0.12), 0.0, 1.0)
				drops += melts
				if melts > much:
					much = melts
					best = o
			o += 1
	brown[c] = b
	_bytes(c)
	return [drops * dt * 0.020, best % RINGS, c * FEW + best / RINGS] if best >= 0 else []


## its picture for the graphics chip
func _bytes(c: int) -> void:
	var o := c * PART * 4
	var b: PackedFloat32Array = brown[c]
	var w: PackedFloat32Array = wet[c]
	var f: PackedFloat32Array = fat[c]
	var d: PackedFloat32Array = into[c]
	for i in PART:
		_skin[o] = int(minf(b[i] * 0.8, 1.0) * 255.0)
		_skin[o + 1] = int(w[i] * 255.0)
		_skin[o + 2] = int(f[i] * 255.0)
		_skin[o + 3] = int(d[i] / DEEP * 255.0)
		o += 4
	_new_skin = true


## at most once for every drawn picture
## from over there nobody sees half of it
static func is_far(it: Node3D) -> bool:
	var eye := it.get_viewport().get_camera_3d()
	return eye != null and eye.global_position.distance_squared_to(it.global_position) > 16.0


func _process(dt: float) -> void:
	if Engine.get_process_frames() % 16 == 0:
		mesh = _far if is_far(self) else _net
	if _shown != kinds.size() or _shoved != 0.0:
		var e := Glide.ease_to(_shown, _shoved, kinds.size(), 0.16, dt)
		_shown = e.x
		_shoved = e.y
		if absf(_shown - kinds.size()) < 0.02 and absf(_shoved) < 0.1:
			_shown = kinds.size()
			_shoved = 0.0
		paint.set_shader_parameter("full", _shown)
		paint.set_shader_parameter("bulge", clampf(_shoved / 40.0, 0.0, 1.0))
	if _new_shape:
		_new_shape = false
		_shape_tex.update(Image.create_from_data(RINGS, SPOKES, false, Image.FORMAT_RGF, _shape.to_byte_array()))
	if _new_skin:
		_new_skin = false
		_skin_tex.update(Image.create_from_data(RINGS, SPOKES, false, Image.FORMAT_RGBA8, _skin))


# ------------------------------------------------------------ the knife

## What a stroke took off
class Shaved:
	var volume := 0.0                        # cubic metres
	var brown := 0.0                         # all these are shares of the volume, or its mean
	var raw := 0.0
	var chicken := 0.0
	var fat := 0.0
	var wide := 0.0                          # metres, the widest ring
	var thick := 0.0                         # metres, its middle

	func grams() -> float:
		return volume * DENSE

	func add(o: Shaved) -> void:
		var v := volume + o.volume
		if v <= 0.0:
			return
		var t := o.volume / v
		brown = lerpf(brown, o.brown, t)
		raw = lerpf(raw, o.raw, t)
		chicken = lerpf(chicken, o.chicken, t)
		fat = lerpf(fat, o.fat, t)
		wide = lerpf(wide, o.wide, t)
		thick = lerpf(thick, o.thick, t)
		volume = v


## One bit of a stroke: the blade went from `s0` to `s1` along the roll. It lies flat across the direction `a` (radians, in the roll's own space),
## `d0` and `d1` from the middle of the roll at the two places
func cut(s0: float, s1: float, a: float, d0: float, d1: float) -> Shaved:
	cuts += 1
	var out := Shaved.new()
	if kinds.is_empty() or s0 == s1:
		return out
	var lo := minf(s0, s1)
	var hi := maxf(s0, s1)
	var at := a / TAU * SPOKES
	var step := TAU / SPOKES
	var touched := {}
	for i in range(maxi(0, ceili(lo / GAP)), mini(RINGS - 1, floori(minf(hi, long() + GAP * 0.5) / GAP)) + 1):
		var s := i * GAP
		if s == s0:                                                    # that one was cut by the bit before
			continue
		var plane := maxf(LEAST, lerpf(d0, d1, (s - s0) / (s1 - s0)))
		var kind: int = kinds[mini(int(s / THICK), kinds.size() - 1)]
		var ring := 0.0
		var wide := 0.0
		var thick := 0.0
		for k0 in range(ceili(at - 11.0), floori(at + 11.0) + 1):
			var k := posmod(k0, SPOKES)
			var limit := plane / cos((k0 - at) * step)
			var p := (k * RINGS + i) * 2
			var r := _shape[p]
			if r <= limit:
				continue
			var deep := r - limit
			var v := 0.5 * (r * r - limit * limit) * step * GAP
			var c := k / FEW
			var o := (k % FEW) * RINGS + i
			var done := into[c][o]
			ring += v
			out.brown += v * brown[c][o]
			out.raw += v * clampf((deep - done) / maxf(deep, 0.0005), 0.0, 1.0)
			wide += step * limit
			thick = maxf(thick, deep)
			_shape[p] = limit
			var share := smoothstep(0.0002, 0.0030, deep)                # a deep cut shows what is inside
			_shape[p + 1] = maxf(_shape[p + 1], share)
			brown[c][o] = lerpf(brown[c][o], 0.04 + 0.10 * smoothstep(0.004, 0.012, done - deep), share)
			wet[c][o] = lerpf(wet[c][o], 0.55, share)
			fat[c][o] = maxf(fat[c][o], 0.35 * share)
			into[c][o] = maxf(0.0, done - deep)
			touched[c] = true
		if ring > 0.0:
			out.volume += ring
			out.chicken += ring * float(kind == CHICKEN)
			out.fat += ring * float(kind == FAT)
			out.wide = maxf(out.wide, wide)
			out.thick = maxf(out.thick, thick)
	if out.volume > 0.0:
		out.brown /= out.volume
		out.raw /= out.volume
		out.chicken /= out.volume
		out.fat /= out.volume
		_new_shape = true
		for c: int in touched:
			_bytes(c)
	return out


# ------------------------------------------------------------ for friends

func pack() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u8(kinds.size())
	s.put_data(kinds)
	s.put_float(turned_)
	s.put_u32(cuts)
	var last := mini(RINGS, int(long() / GAP) + 2)
	for k in SPOKES:
		for i in last:
			var p := (k * RINGS + i) * 2
			s.put_u8(clampi(roundi(_shape[p] * 1500.0), 0, 255))
			s.put_u8(int(_shape[p + 1] * 15.0) * 17)
	for part in 4:                                             # like beside like, and no finer than one sees: that packs to a third
		var i := part
		while i < _skin.size():
			s.put_u8(_skin[i] & (0xfc if part == 0 else 0xf0))
			i += 4
	return s.data_array.compress(FileAccess.COMPRESSION_DEFLATE)


func unpack(b: PackedByteArray) -> void:
	b = b.decompress_dynamic(1 << 20, FileAccess.COMPRESSION_DEFLATE)
	if b.is_empty():
		return
	clear()
	var s := StreamPeerBuffer.new()
	s.data_array = b
	kinds = s.get_data(s.get_u8())[1]
	turned_ = s.get_float()
	cuts = s.get_u32()
	var last := mini(RINGS, int(long() / GAP) + 2)
	for k in SPOKES:
		for i in last:
			var p := (k * RINGS + i) * 2
			_shape[p] = s.get_u8() / 1500.0
			_shape[p + 1] = s.get_u8() / 255.0
	var rest: PackedByteArray = s.get_data(SECTORS * PART * 4)[1]
	if rest.size() == SECTORS * PART * 4:
		var skin := PackedByteArray()
		skin.resize(rest.size())
		for i in SECTORS * PART:
			for part in 4:
				skin[i * 4 + part] = rest[part * SECTORS * PART + i]
		for c in SECTORS:
			unpack_sector(c, skin.slice(c * PART * 4, (c + 1) * PART * 4))
	_all_new()
	at_once()


## how one sector is getting on: the host tells them one after the other
func pack_sector(c: int) -> PackedByteArray:
	return _skin.slice(c * PART * 4, (c + 1) * PART * 4)


func unpack_sector(c: int, b: PackedByteArray) -> void:
	if b.size() != PART * 4:
		return
	for i in PART:
		brown[c][i] = b[i * 4] / 204.0
		wet[c][i] = b[i * 4 + 1] / 255.0
		fat[c][i] = b[i * 4 + 2] / 255.0
		into[c][i] = b[i * 4 + 3] / 255.0 * DEEP
	_bytes(c)
