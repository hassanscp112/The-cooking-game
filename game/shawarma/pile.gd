class_name StripPile
extends RefCounted
## How strips lie on each other. Each new one lands on the highest thing under it, so a heap grows where they fall.
## The same strips in the same order give the same heap on every device.

const CELL := 0.012

var strips: Array[PackedFloat32Array] = []
var places: Array[Transform3D] = []
var half := Vector2(0.10, 0.10)              # half of the room it has, x and z
var round_ := false
var grams := 0.0
var _high := PackedFloat32Array()
var _nx := 0
var _nz := 0


func _init(room: Vector2, is_round := false) -> void:
	half = room
	round_ = is_round
	_nx = ceili(half.x * 2.0 / CELL)
	_nz = ceili(half.y * 2.0 / CELL)
	_high.resize(_nx * _nz)


func _cell(x: float, z: float) -> int:
	return clampi(int((x + half.x) / CELL), 0, _nx - 1) + _nx * clampi(int((z + half.y) / CELL), 0, _nz - 1)


## one more comes down at this place. Gives back how it lies, its zero is the floor
func add(s: PackedFloat32Array, x: float, z: float) -> Transform3D:
	var seed := s[Strips.SEED]
	var long: float = s[Strips.LONG]
	var yaw := (seed * 13.7 - floorf(seed * 13.7)) * PI
	if not round_ and half.x > half.y * 2.0:                              # in a long pan they lie more or less along it
		yaw = (yaw - PI * 0.5) * 0.55
	var way := Vector2(cos(yaw), -sin(yaw))
	var reach := long * 0.42
	var ex := maxf(0.0, half.x - absf(way.x) * reach - 0.012)
	var ez := maxf(0.0, half.y - absf(way.y) * reach - 0.012)
	x = clampf(x, -ex, ex)
	z = clampf(z, -ez, ez)
	if round_:
		var far := Vector2(x, z).length()
		var most := maxf(0.0, half.x - reach)
		if far > most:
			x *= most / far
			z *= most / far
	var a := _high[_cell(x - way.x * reach, z - way.y * reach)]
	var m := _high[_cell(x, z)]
	var b := _high[_cell(x + way.x * reach, z + way.y * reach)]
	var tilt := atan2(clampf(b - a, -0.05, 0.05), reach * 2.0)
	var y := maxf(m, (a + b) * 0.5) + 0.004
	var over := fmod(seed * 5.3, 1.0) > 0.62                                 # some show their juicy side
	var lie := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, tilt) * Basis(Vector3.RIGHT, (PI if over else 0.0) + (fmod(seed * 29.0, 1.0) - 0.5) * 0.7)
	s[Strips.BENT] = lerpf(0.35, 1.25, fmod(seed * 3.1, 1.0)) * (-1.0 if fmod(seed * 11.0, 1.0) < 0.45 else 1.0)
	var t := Transform3D(lie, Vector3(x, y + 0.004, z))
	var n := 4
	for k in range(-n, n + 1):
		for w: float in [-0.3, 0.0, 0.3]:
			var p := Vector2(x, z) + way * reach * k / n + Vector2(way.y, -way.x) * s[Strips.WIDE] * w
			if absf(p.x) < half.x and absf(p.y) < half.y:
				var c := _cell(p.x, p.y)
				_high[c] = maxf(_high[c], y + lerpf(0.0, tan(tilt) * reach, float(k) / n) + 0.0065)
	strips.append(s)
	places.append(t)
	grams += Strips.grams(s)
	return t


## how high it is there
func top(x: float, z: float) -> float:
	return _high[_cell(x, z)]


## something small comes down there, so wide and so thick, and stays on top. Gives back how high its underside lies
func lay_on(x: float, z: float, r: float, thick: float) -> float:
	var y := 0.0
	var cells := [_cell(x, z), _cell(x - r, z), _cell(x + r, z), _cell(x, z - r), _cell(x, z + r)]
	for c: int in cells:
		y = maxf(y, _high[c])
	y = lerpf(_high[cells[0]], y, 0.6)
	if thick <= 0.0:                                         # it only asks
		return y
	for c: int in cells:
		_high[c] = maxf(_high[c], y + thick * (1.0 if c == cells[0] else 0.6))
	return y


func heights() -> PackedFloat32Array:
	return _high.duplicate()


func set_heights(h: PackedFloat32Array) -> void:
	_high = h.duplicate()


func highest() -> float:
	var h := 0.0
	for v in _high:
		h = maxf(h, v)
	return h


## The strips on top are taken off, about so many grams. They come back as they are
func take(much: float) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var got := 0.0
	while not strips.is_empty() and got < much:
		var s: PackedFloat32Array = strips.pop_back()
		places.pop_back()
		got += Strips.grams(s)
		out.append(s)
	grams = maxf(0.0, grams - got)
	_lower()
	return out


## the same, but round this place
func take_near(much: float, at: Vector2) -> Array[PackedFloat32Array]:
	var order := range(strips.size())
	var far := func(i: int) -> float: return Vector2(places[i].origin.x - at.x, places[i].origin.z - at.y).length() - places[i].origin.y * 1.5
	order.sort_custom(func(a: int, b: int) -> bool: return far.call(a) < far.call(b))
	var gone := {}
	var out: Array[PackedFloat32Array] = []
	var got := 0.0
	for i: int in order:
		if got >= much:
			break
		gone[i] = true
		got += Strips.grams(strips[i])
		out.append(strips[i])
	var left: Array[PackedFloat32Array] = []
	var where: Array[Transform3D] = []
	for i in strips.size():
		if not gone.has(i):
			left.append(strips[i])
			where.append(places[i])
	strips = left
	places = where
	grams = maxf(0.0, grams - got)
	_lower()
	return out


func clear() -> void:
	strips.clear()
	places.clear()
	grams = 0.0
	_high.fill(0.0)


func _lower() -> void:
	_high.fill(0.0)
	for i in strips.size():
		var t := places[i]
		var way := Vector2(t.basis.x.x, t.basis.x.z)
		for k in range(-4, 5):
			var p := Vector2(t.origin.x, t.origin.z) + way * strips[i][Strips.LONG] * 0.42 * k / 4.0
			if absf(p.x) < half.x and absf(p.y) < half.y:
				var c := _cell(p.x, p.y)
				_high[c] = maxf(_high[c], t.origin.y + 0.0065)


func pack() -> PackedByteArray:
	var s := StreamPeerBuffer.new()
	s.put_u16(strips.size())
	for i in strips.size():
		for k in 8:
			s.put_half(strips[i][k])
		var t := places[i]
		s.put_half(t.origin.x)
		s.put_half(t.origin.z)
	return s.data_array.compress(FileAccess.COMPRESSION_DEFLATE)


## fills an empty one
func unpack(b: PackedByteArray) -> void:
	clear()
	b = b.decompress_dynamic(1 << 16, FileAccess.COMPRESSION_DEFLATE)
	if b.size() < 2:
		return
	var s := StreamPeerBuffer.new()
	s.data_array = b
	for i in mini(s.get_u16(), 400):
		var one := PackedFloat32Array()
		for k in 8:
			one.append(s.get_half())
		var x := s.get_half()
		var z := s.get_half()
		add(one, x, z)
