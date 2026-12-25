class_name RoastCrust
extends RefCounted
## What a fire has done to one part of an animal: a net of places round it and along it, and for each how brown it is, how wet, and how deep the
## heat has gone in. Whatever is cut off keeps it, so a slice of a roast is brown at its rim, grey below that and pink in the middle.
## The same numbers paint it, see crust.gdshaderinc. Browning itself has one rule for all food, cooking/browning.gd.

const AROUND := 16
const ALONG := 8
const PLACES := AROUND * ALONG
const DEEPEST := 0.12                        # metres, the most that is told and painted
const SLOW := 0.27                           # so much slower than a slice of meat its skin browns: there is a whole animal behind it that keeps it cool
const IN := 0.0008                           # metres a second the heat goes in, at full heat
const TIRES := 14.0                          # and slower the deeper it is
const BASTED := 0.55                         # golden so far, then its own fat runs over it and it takes its time
const SPREADS := 0.85                        # so much of the heat of a place its neighbours get as well
const AIR := 0.10                            # the hot air round it: of the heat below, so much reaches every side

static var haste := 1.0                      # for tests: the fire works so many times faster


## where all these places are, and what the part is like inside. One for each kind, made by tools/art/animals.py
class Spots:
	var lies := true                         # it runs along Z, not up
	var wide := Vector2.ONE
	var ends := Vector2(0, 1)
	var spine := PackedVector3Array()        # its middle and how thick it is, sixteen from one end to the other
	var spot := PackedVector3Array()
	var face := PackedVector3Array()
	var cover := PackedInt32Array()          # the number of the neighbour that hides this place, or -1
	var row := PackedVector3Array()          # the middle of each row
	var thick := PackedFloat32Array()        # and how far the nearest skin is from there
	var thin := 1.0

	func _init(p: Dictionary) -> void:
		lies = int(p.axis) == 2
		wide = Vector2(p.wide[0], p.wide[1])
		ends = Vector2(p.ends[0], p.ends[1])
		thin = minf(wide.x, wide.y)
		for s: Array in p.spine:
			spine.append(Vector3(s[0], s[1], s[2]))
		for s: Array in p.spot:
			spot.append(Vector3(s[0], s[1], s[2]))
		for s: Array in p.face:
			face.append(Vector3(s[0], s[1], s[2]))
		for c: float in p.cover:
			cover.append(int(c))
		for j in ALONG:
			var t := (j + 0.5) / ALONG
			var s := at_spine(t)
			var along := lerpf(ends.x, ends.y, t)
			row.append(Vector3(s.x, s.y, along) if lies else Vector3(s.x, along, s.y))
			thick.append(s.z * thin)

	func at_spine(t: float) -> Vector3:
		var f := clampf(t, 0.0, 1.0) * 15.0
		var i := mini(int(f), 14)
		return spine[i].lerp(spine[i + 1], f - i)

	## where the skin is, seen from the middle of row j in this direction
	func edge(j: int, way: Vector3) -> Vector3:
		var w := Vector2(way.x, way.y if lies else way.z)
		if w.length() < 0.2:
			return row[j]
		w = w.normalized() * thick[j] / thin
		w /= sqrt(maxf(1e-6, (w.x * w.x / (wide.x * wide.x) + w.y * w.y / (wide.y * wide.y)) / maxf(1e-9, w.length_squared())))
		return row[j] + (Vector3(w.x, w.y, 0) if lies else Vector3(w.x, 0, w.y))

	## [round, along, metres under the skin] of a place in the part; the first two from 0 to 1
	func inside(p: Vector3) -> Vector3:
		var t := clampf(((p.z if lies else p.y) - ends.x) / (ends.y - ends.x), 0.0, 1.0)
		var s := at_spine(t)
		var r := (Vector2(p.x, p.y if lies else p.z) - Vector2(s.x, s.y)) / (wide * s.z)
		return Vector3(fposmod(r.angle() / TAU, 1.0), t, maxf(0.0, 1.0 - r.length()) * s.z * thin)


static var _nets := {}                       # kind -> Spots


static func of(kind: String) -> Spots:
	if not _nets.has(kind):
		_nets[kind] = Spots.new(Foods.ALL[kind].net)
	return _nets[kind]


var brown := PackedFloat32Array()
var wet := PackedFloat32Array()
var deep := PackedFloat32Array()
var touched := false                         # has it ever been over a fire?
var hot := 0.0                               # the most heat any place of it got just now
var _heat := PackedFloat32Array()
var _spreads := PackedFloat32Array()
var _image: Image
var _picture: ImageTexture


func _init() -> void:
	brown.resize(PLACES)
	wet.resize(PLACES)
	deep.resize(PLACES)
	_heat.resize(PLACES)
	_spreads.resize(PLACES)
	wet.fill(0.55)


func copy() -> RoastCrust:
	var c := RoastCrust.new()
	c.brown = brown.duplicate()
	c.wet = wet.duplicate()
	c.deep = deep.duplicate()
	c.touched = touched
	return c


## `dt` seconds over a fire. `heats`: how hot it is under each row, 0 to 1. `down`: which way the fire is, in the part's own space.
## `bare`: is the neighbour with this number gone?
func cook(net: Spots, dt: float, heats: PackedFloat32Array, down: Vector3, bare: Callable) -> void:
	dt *= haste
	hot = 0.0
	var open := {}
	for j in ALONG:
		var h := heats[j]
		var i := j * AROUND
		for k in AROUND:
			var c := net.cover[i]
			var seen := clampf(net.face[i].dot(down) * 0.8 + 0.25, 0.0, 1.0) + AIR      # the same as Heat.seen
			if c >= 0:
				if not open.has(c):
					open[c] = bare.call(c)
				if not open[c]:
					seen = AIR * 0.5
			var x := h * seen
			hot = maxf(hot, x)
			_heat[i] = x
			i += 1
	if hot <= 0.02:
		return
	touched = true
	_spread(dt)
	Browning.step(brown, wet, _spreads, dt * SLOW)


## skin beside a place that browns doesn't stay white: a sharp border would be a pale line across its back
func _spread(dt: float) -> void:
	for i in PLACES:
		var j := i / AROUND * AROUND
		var x := maxf(_heat[j + (i + 1) % AROUND], _heat[j + (i + AROUND - 1) % AROUND])
		if i >= AROUND:
			x = maxf(x, _heat[i - AROUND])
		if i < PLACES - AROUND:
			x = maxf(x, _heat[i + AROUND])
		x = maxf(_heat[i], x * SPREADS)
		var d := deep[i]
		deep[i] = minf(DEEPEST, d + IN * maxf(0.0, x - 0.03) * dt / (1.0 + d * TIRES))
		_spreads[i] = x if brown[i] < BASTED else x * 0.86


## how done the meat is at this place: 0 raw, 1 just right, more when it got too much
func done_at(net: Spots, p: Vector3) -> float:
	var q := net.inside(p)
	return _done(_mix(deep, q.x, q.y), q.z)


## the heat has gone in so far, and this place lies so deep
static func _done(far: float, under: float) -> float:
	return pow(far / under, 1.5) if far < under else minf(1.0, far / 0.004) + clampf((far - under - 0.050) / 0.06, 0.0, 0.7)


## the whole part: three places under every second one of the skin
func done_all(net: Spots) -> float:
	var sum := 0.0
	var all := 0.0
	for i in range(0, PLACES, 2):
		var thick := net.thick[i / AROUND]
		for r: float in [0.35, 0.65, 0.92]:
			sum += r * _done(deep[i], (1.0 - r) * thick)
			all += r
	return sum / all


func brown_at(net: Spots, p: Vector3) -> float:
	var q := net.inside(p)
	return _mix(brown, q.x, q.y) * (1.0 - smoothstep(0.0, 0.006, q.z))


func brown_all() -> float:
	var sum := 0.0
	for b in brown:
		sum += b
	return sum / PLACES


func black_all() -> float:
	return Browning.share(brown, Browning.DARK + 0.06)


func _mix(l: PackedFloat32Array, u: float, v: float) -> float:
	var x := fposmod(u * AROUND - 0.5, AROUND)
	var y := clampf(v * ALONG - 0.5, 0.0, ALONG - 1.001)
	var i := int(x)
	var j := int(y) * AROUND
	var n := (i + 1) % AROUND
	return lerpf(lerpf(l[j + i], l[j + n], x - i), lerpf(l[j + AROUND + i], l[j + AROUND + n], x - i), y - int(y))


# ------------------------------------------------------------ its picture

func picture() -> ImageTexture:
	if _picture == null:
		_image = Image.create_empty(AROUND, ALONG, false, Image.FORMAT_RGB8)
		_picture = ImageTexture.create_from_image(_image)
		show()
	return _picture


func show() -> void:
	if _picture == null:
		return
	_image.set_data(AROUND, ALONG, false, Image.FORMAT_RGB8, pack())
	_picture.update(_image)


# ------------------------------------------------------------ for friends

func pack() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(PLACES * 3)
	for i in PLACES:
		b[i * 3] = roundi(clampf(brown[i] / Browning.COAL, 0.0, 1.0) * 255.0)
		b[i * 3 + 1] = roundi(clampf(wet[i], 0.0, 1.0) * 255.0)
		b[i * 3 + 2] = roundi(clampf(deep[i] / DEEPEST, 0.0, 1.0) * 255.0)
	return b


func unpack(b: PackedByteArray) -> void:
	if b.size() != PLACES * 3:
		return
	for i in PLACES:
		brown[i] = b[i * 3] / 255.0 * Browning.COAL
		wet[i] = b[i * 3 + 1] / 255.0
		deep[i] = b[i * 3 + 2] / 255.0 * DEEPEST
		touched = touched or b[i * 3 + 2] > 0
	show()
