class_name Waves
extends RefCounted
## The waves of the open water, worked out from the wind. One set for everything: the sheet of water, foam, spray, boats, birds. It knows nothing about any land.
##   var w := Waves.new()
##   w.wind = 18.0; w.from = 250.0          metres a second, and out of which direction (degrees, 0 north -z, 90 east +x). The sea takes its time to answer, w.settle() makes it answer at once
##   w.step(delta)                           once in a frame
##   w.feed(material)                        any material whose shader includes waves.gdshaderinc
##   w.height(Vector2(x, z))                 how high the water stands there. at(): the same and which way it faces
## Real numbers: how high waves of each length get after how much wind over how much water is the measured JONSWAP spectrum, how fast each runs is the law for deep water,
## and how much of the sea is white follows Monahan's count from photographs. Sources: README.md beside this file.

const MOST := 48                                             # as in waves.gdshaderinc
const G := 9.81
const LONGEST := 330.0
const SHORTEST := 2.4                                        # shorter ones are ripples: a picture in the sheet's shader
const SWELLS := 4                                            # the first few are old waves from a storm far away, that go on when the wind is gone
const FOAMY := 7.0                                           # only waves longer than this make foam one can see
const ANSWER := 25.0                                         # so many seconds until the sea has mostly answered to a new wind. Real seas take hours

var wind := 6.0
var from := 250.0
var fetch := 100000.0                                        # metres of open water the wind has come over: a lake 5 km. With more than 100 km the waves only grow longer and flatter to the eye
var swell := 0.7                                             # the old waves: how high from hollow to crest,
var swell_long := 130.0                                      # how long,
var swell_from := 285.0                                      # and where they come from
var clock := 100.0
var speed := 1.0
var gather := 1.0
var high := 0.0                                              # what comes of it: from hollow to crest the higher third of the waves, metres ("significant wave height")
var white := 0.0                                             # how much of the sea is covered with fresh foam, 0 to 1
var now := {wind = 6.0, from = 250.0}                         # the wind the sea has answered to so far
var _w := []                                                 # each: k, ω, turn, aside (radians off the wind), way (radians), a, wants, was (its phase at rest)
var _rows := PackedVector4Array()
var _fed: Array[WeakRef] = []
var _tense := 0.1
var _limit := 3.0


func _init(luck := 11) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = luck
	_rows.resize(MOST)
	for i in SWELLS:
		_w.append({long = [1.0, 0.86, 1.17, 0.71][i], aside = [0.0, 0.10, -0.08, 0.17][i], turn = g.randf() * TAU, a = 0.0, way = INF, old = true})
	var bands := MOST - SWELLS
	var last := 0.0
	for i in bands:
		var f := (i + g.randf_range(0.15, 0.85)) / bands
		var side := g.randf_range(-1.0, 1.0)
		if absf(side - last) < 0.45:                            # two that follow each other in length never run the same way, or one sees long straight rows
			side = -side if absf(side) > 0.3 else side + 0.7 * (1.0 if side < last else -1.0)
		last = side
		_w.append({long = LONGEST * pow(SHORTEST / LONGEST, f), side = side, turn = g.randf() * TAU, a = 0.0, way = INF, old = false})
	settle()


## a wave's share of the wind's strength: the height of water of this frequency, m² s. u: wind, f: metres of open water
static func strength(w: float, u: float, f: float) -> float:
	var peak := 22.0 * pow(G * G / (u * f), 1.0 / 3.0)
	peak = maxf(peak, 0.855 * G / u)                         # it never gets older than fully grown
	var a := 0.076 * pow(u * u / (f * G), 0.22)
	a = maxf(a, 0.0081)
	var s := 0.07 if w <= peak else 0.09
	var r := exp(-pow(w - peak, 2.0) / (2.0 * s * s * peak * peak))
	var young := clampf(peak * u / G, 0.855, 2.0)
	return a * G * G / pow(w, 5.0) * exp(-1.25 * pow(peak / w, 4.0)) * pow(lerpf(1.0, 3.3, smoothstep(0.85, 1.1, young)), r)


## what each wave would like to be with this wind
func _want() -> void:
	var u: float = maxf(now.wind, 0.3)
	var to := deg_to_rad(float(now.from) + 90.0)              # as an angle from +x to +z
	var peak := maxf(22.0 * pow(G * G / (u * fetch), 1.0 / 3.0), 0.855 * G / u)
	var tall := lerpf(1.15, 1.75, smoothstep(8.0, 22.0, u))    # steeper than measured, up to what real storm waves can stand before they fall over: a picture this small swallows a lot
	var step := log(LONGEST / SHORTEST) / (MOST - SWELLS)      # each stands for so much of the scale of lengths
	for w: Dictionary in _w:
		if w.old:
			w.k = TAU / (swell_long * w.long)
			w.to = deg_to_rad(swell_from + 90.0) + w.aside
			w.wants = swell * 0.5 * [0.62, 0.34, 0.27, 0.16][_w.find(w)]
		else:
			w.k = TAU / w.long
			var o: float = sqrt(G * w.k)
			# long waves run straight before the wind, short ones to all sides
			var wide := lerpf(0.42, 1.25, smoothstep(1.0, 3.2, o / peak))
			w.to = to + w.side * wide
			w.wants = tall * sqrt(2.0 * strength(o, u, fetch) * o * 0.5 * step)
			if TAU / w.k > 60.0:                               # nothing longer than the wind can make
				w.wants *= smoothstep(0.55, 0.8, o / peak)
		w.o = sqrt(G * w.k)


func settle() -> void:
	now.wind = wind
	now.from = from
	_want()
	for w: Dictionary in _w:
		w.way = w.to
		w.a = w.wants
	_told(0.0)


## time goes on by so many seconds
func step(dt: float) -> void:
	dt *= speed
	clock += dt
	var f := 1.0 - exp(-dt / ANSWER)
	now.wind = lerpf(now.wind, wind, f)
	now.from = rad_to_deg(lerp_angle(deg_to_rad(now.from), deg_to_rad(from), f))
	_want()
	for w: Dictionary in _w:
		# a wave cannot turn round, or all of it far out would slide sideways: it dies down and gets up again on its new way
		var off := absf(angle_difference(w.way, w.to))
		var wants: float = w.wants if off < 0.22 else 0.0
		w.a = lerpf(w.a, wants, 1.0 - exp(-dt / (ANSWER * 0.3)))
		if off >= 0.22 and w.a < 0.02 * maxf(w.wants, 0.02):
			w.way = w.to
			w.a = 0.0
	_told(dt)


func _told(dt: float) -> void:
	var m0 := 0.0
	var squeeze := 0.0
	for i in _w.size():
		var w: Dictionary = _w[i]
		w.turn = fposmod(w.turn - w.o * dt, TAU)
		_rows[i] = Vector4(cos(w.way) * w.k, sin(w.way) * w.k, w.a, w.turn)
		m0 += w.a * w.a * 0.5
		if TAU / w.k > FOAMY:
			squeeze += pow(w.a * w.k, 2.0) * 0.5
	var order := range(_w.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _w[a].k < _w[b].k)
	var rows := PackedVector4Array()
	for i: int in order:
		rows.append(_rows[i])
	_rows = rows
	high = 4.0 * sqrt(m0)
	_tense = maxf(sqrt(squeeze), 0.02)
	white = clampf(3.84e-6 * pow(maxf(now.wind, 0.1), 3.41), 0.0, 0.35)
	_limit = _over(white * 0.36)                             # a spot stays white for a while, so fewer are breaking at any moment
	for i in range(_fed.size() - 1, -1, -1):
		var m: ShaderMaterial = _fed[i].get_ref()
		if m:
			_tell(m)
		else:
			_fed.remove_at(i)


## how many times the usual a thing must be so that only this share of all is more (the normal curve, turned round)
static func _over(share: float) -> float:
	var t := sqrt(-2.0 * log(clampf(share, 1e-7, 0.5)))
	return t - (2.515517 + 0.802853 * t + 0.010328 * t * t) / (1.0 + 1.432788 * t + 0.189269 * t * t + 0.001308 * t * t * t)


func feed(m: ShaderMaterial) -> void:
	_fed.append(weakref(m))
	_tell(m)


func _tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("waves", _rows)
	m.set_shader_parameter("many", _rows.size())
	m.set_shader_parameter("gather", gather)
	m.set_shader_parameter("tense", _tense)
	m.set_shader_parameter("breaks_at", _limit)
	m.set_shader_parameter("wind", now.wind)
	m.set_shader_parameter("wind_to", wind_to())
	m.set_shader_parameter("clock", clock)


## which way the wind blows (x, z)
func wind_to() -> Vector2:
	return Vector2.from_angle(deg_to_rad(float(now.from) + 90.0))


## where the bit of water that lies at `p` in still water is, seen from there. later: seconds from now. least: waves shorter than this don't count (a ship does not feel them)
func carried(p: Vector2, later := 0.0, least := 0.0) -> Vector3:
	var o := Vector3.ZERO
	for w in _rows:
		var k := sqrt(w.x * w.x + w.y * w.y)
		if least > 0.0 and TAU / k < least:
			break
		var f := w.x * p.x + w.y * p.y + w.w - sqrt(G * k) * later
		var s := -w.z * gather * sin(f) / k
		o += Vector3(w.x * s, w.z * cos(f), w.y * s)
	return o


## which bit of water is at this place of the world now
func under(at: Vector2, later := 0.0, least := 0.0) -> Vector2:
	var p := at
	for i in 4:
		var c := carried(p, later, least)
		p = at - Vector2(c.x, c.z)
	return p


## how high the water stands over the still water, at a place of the world
func height(at: Vector2, later := 0.0, least := 0.0) -> float:
	return carried(under(at, later, least), later, least).y


## how much the water there is squeezed: over 1 a crest is breaking
func breaking(at: Vector2) -> float:
	var p := under(at)
	var o := 0.0
	for w in _rows:
		var k := sqrt(w.x * w.x + w.y * w.y)
		if TAU / k < FOAMY:
			break
		o += w.z * k * cos(w.x * p.x + w.y * p.y + w.w)
	return o / _tense / _limit
