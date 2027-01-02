class_name ForestAir
extends Node3D
## The air of the great wood: sun, moon, sky, clouds, mist, rain and wind, and the light that all of it lets through. README in tools/art/great/air/.
## It stands by itself. Who owns a land calls `over(...)` once with its ground, then sets `hour` (and `day`) and calls `show_hour()`, and `see(camera)` every picture.
## The weather of every hour comes out of year.json, one ordinary year at the camp of world 8. What stands in `hold` is taken from there instead: hold.rain = 1.0
## `shower()` lets one come now, with all that belongs to it.

const AT := "res://assets/great/air/"
const NORTH := 46.7                                          # degrees: where the land lies in world 8
const MONTHS := [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334]      # first day of each, counted from 0
const SKY_TILE := 9000.0                                     # as in light.gdshaderinc
const LEAVES_HOLD := 2.0                                     # mm of rain stay up in the crowns before it comes through
## The light by how high the sun stands, in degrees: what the sky gives from above and the ground from below, the sun, the air between the trunks, what it glows with
## towards the sun, the mist, the sky overhead, at its rim, and its rim under the sun, clouds from their bright and their dark side; and how blind the eye is for colour.
## So one table does for all the year. Under -8 the moon shines instead of the sun.
const LIGHT := [
	{at = -18., up = [.92, 1.30, 1.98], down = [.55, .72, 1.00], sun = [.36, .54, 1.04], air = [.034, .058, .102], glow = [.012, .018, .026], white = [.085, .125, .190], top = [.014, .028, .068], rim = [.042, .070, .124], west = [.042, .070, .124], lit = [.105, .140, .210], dim = [.028, .044, .076], blind = .62},
	{at = -12., up = [1.02, 1.48, 2.34], down = [.60, .80, 1.10], sun = [.0, .0, .0], air = [0.065, 0.091, 0.146], glow = [.090, .048, .034], white = [.115, .145, .205], top = [.062, .112, .235], rim = [.200, .260, .385], west = [.420, .290, .300], lit = [.130, .135, .195], dim = [.046, .062, .106], blind = .50},
	{at = -6., up = [1.730, 1.803, 2.022], down = [0.999, 0.950, 0.926], sun = [.0, .0, .0], air = [0.122, 0.135, 0.177], glow = [.560, .245, .115], white = [.210, .208, .250], top = [0.110, 0.180, 0.350], rim = [0.340, 0.330, 0.400], west = [0.950, 0.480, 0.270], lit = [0.660, 0.370, 0.330], dim = [0.150, 0.160, 0.235], blind = .36},
	{at = -2.5, up = [1.993, 1.942, 1.942], down = [1.202, 1.035, 0.882], sun = [.0, .0, .0], air = [0.180, 0.175, 0.194], glow = [0.989, 0.425, 0.161], white = [.282, .276, .300], top = [0.180, 0.270, 0.460], rim = [0.460, 0.420, 0.460], west = [1.02, .520, .230], lit = [1.000, 0.550, 0.390], dim = [.215, .200, .260], blind = .18},
	{at = 1., up = [1.983, 1.903, 1.822], down = [1.233, 1.045, 0.831], sun = [3.4, 1.38, .46], air = [0.218, 0.207, 0.207], glow = [1.120, .480, .150], white = [.378, .362, .362], top = [.214, .310, .480], rim = [.470, .440, .435], west = [1.08, .640, .300], lit = [1.00, .640, .390], dim = [.325, .295, .332], blind = .06},
	{at = 5., up = [1.741, 1.714, 1.632], down = [1.034, 0.884, 0.666], sun = [5.0, 2.62, 1.06], air = [0.241, 0.248, 0.235], glow = [1.020, .500, .165], white = [.432, .426, .412], top = [.258, .378, .574], rim = [.565, .565, .545], west = [1.05, .780, .460], lit = [1.00, .800, .580], dim = [.405, .395, .425], blind = .0},
	{at = 14., up = [1.800, 1.860, 1.755], down = [0.945, 0.840, 0.630], sun = [4.7, 3.20, 1.72], air = [0.262, 0.299, 0.287], glow = [.440, .285, .120], white = [.460, .470, .450], top = [.290, .435, .665], rim = [.640, .700, .730], west = [.980, .880, .700], lit = [1.00, .930, .820], dim = [.470, .490, .540], blind = .0},
	{at = 32., up = [2.016, 2.158, 2.045], down = [1.029, 0.943, 0.696], sun = [4.4, 3.55, 2.42], air = [0.288, 0.356, 0.350], glow = [.110, .095, .050], white = [.480, .500, .490], top = [.300, .460, .700], rim = [.680, .780, .840], west = [.920, .920, .870], lit = [1.00, .980, .940], dim = [.510, .550, .610], blind = .0},
	{at = 62., up = [2.153, 2.318, 2.180], down = [1.093, 1.022, 0.738], sun = [4.2, 3.66, 2.74], air = [0.294, 0.375, 0.375], glow = [.060, .060, .035], white = [.500, .530, .520], top = [.290, .455, .710], rim = [.690, .800, .870], west = [.900, .930, .920], lit = [1.00, .990, .960], dim = [.530, .570, .630], blind = .0},
]
var hour := 11.0                                              # by the sun: at 12 it stands highest
var day := 232                                                # counted from 0 on 1 January: 21 August
var clock := false                                            # does time go on by itself
var pace := 1.2 / 60.0                                       # hours a second: a day in 20 minutes
var hold := {}
var now := {}                                                 # the weather of this moment, see reckon()
var high := 0.0                                              # how high the sun stands, degrees
var roof := 0.5                                              # how open the roof is, .5: a closed wood in summer
var near_air := 260.0                                        # metres, inside the wood
var far_air := 14000.0                                       # and over its crowns
var wall := 1.0                                               # 1: behind the last tree that is drawn there is still more wood, not sky
var sun := DirectionalLight3D.new()
var to_light := Vector3.UP                                    # towards what throws the shade
var sheets := {}                                              # name: its paint
var leaf := 0.0                                              # mm of water up in the crowns
var wet := 0.0                                               # the ground and the bark, 0 to 1
var steam := 0.0
var _dawn := 0.0
var flash := 0.0                                             # of a far lightning
var clear_eye := 0.0                                         # how much the eye stands in the open, 0 in the wood, 1 on a bare hill
var _year := {}
var _sky: Image
var _time := 0.0
var _gone := Vector2.ZERO                                    # how far the clouds have come
var _gusts := 0.0
var _at := Vector3.ZERO
var _told := {}                                               # the pictures every paint gets
var _floor := PackedFloat32Array()                            # the mist's map, to ask it here too
var _floor_n := 0
var _floor_at := Vector3(0, 0, 1)
var _open: Callable
signal thunder(away: float)                                 # it is heard now; the lightning was so many kilometres away
var _strikes := 6.0
var _shower := -1.0                                          # hours since somebody let one come


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_year = JSON.parse_string(FileAccess.get_file_as_string(AT + "year.json"))
	var t: Texture2D = load(AT + "sky.png")
	_sky = t.get_image()
	if _sky.is_compressed():
		_sky.decompress()


func _ready() -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 46.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.light_energy = 1.0
	add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_energy = 0.0
	e.fog_enabled = true                                     # the shaders work it out themselves (FOG)
	e.fog_density = 0.0
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


## the land it lies over. overview: the pictures for every paint (gaps, spot, high_map); ground(Vector2): its height; open(Vector2): how open the sky is there, 0 to 1;
## area: where the land begins (x, z) and how wide it is. hollows: the mist's floor if it is made already (see _hollows), n x n numbers in metres over the same area
func over(overview: Dictionary, area: Vector3, ground: Callable, open: Callable, hollows := PackedFloat32Array()) -> void:
	_told = overview
	_told.mist_map = _hollows(area, ground) if hollows.is_empty() else _lies(area, hollows)
	_open = open
	_sheet("sky", 60)                                          # after all that hides it: then only what shows between the leaves is worked out
	_sheet("beams", 120)
	_crowd("rain", 2400, 105)
	_crowd("fall", 260, 0)
	_crowd("steam", 420, 110)
	settle()
	show_hour()


## for every 8 m the floor of the hollow it belongs to: the lowest ground within 45 m, without steps
func _hollows(area: Vector3, ground: Callable) -> Texture2D:
	var n := int(area.z / 8.0)
	var low := PackedFloat32Array()
	low.resize(n * n)
	for j in n:
		for i in n:
			low[j * n + i] = ground.call(Vector2(area.x + (i + 0.5) * 8.0, area.y + (j + 0.5) * 8.0))
	for turn in 6:                                            # one way and the other, three times 15 m: first the lowest, then the middle
		var a := low.duplicate()
		for j in n:
			for i in n:
				var v := 1e9 if turn < 2 else 0.0
				for k in range(-5, 6) if turn < 2 else range(-3, 4):
					var q := a[clampi(j + (k if turn % 2 else 0), 0, n - 1) * n + clampi(i + (0 if turn % 2 else k), 0, n - 1)]
					v = minf(v, q) if turn < 2 else v + q / 7.0
				low[j * n + i] = v
	return _lies(area, low)


func _lies(area: Vector3, low: PackedFloat32Array) -> Texture2D:
	_floor = low
	_floor_n = roundi(sqrt(low.size()))
	_floor_at = area
	RenderingServer.global_shader_parameter_set("wood_mist_area", Vector4(area.x, area.y, area.z, 0))
	return ImageTexture.create_from_image(Image.create_from_data(_floor_n, _floor_n, false, Image.FORMAT_RF, low.to_byte_array()))


func _hollow(p: Vector2) -> float:
	if _floor.is_empty():
		return 0.0
	var q := (p - Vector2(_floor_at.x, _floor_at.y)) / _floor_at.z * _floor_n - Vector2(0.5, 0.5)
	var i := clampi(floori(q.x), 0, _floor_n - 2)
	var j := clampi(floori(q.y), 0, _floor_n - 2)
	var u := clampf(q.x - i, 0.0, 1.0)
	var w := clampf(q.y - j, 0.0, 1.0)
	return lerpf(lerpf(_floor[j * _floor_n + i], _floor[j * _floor_n + i + 1], u), lerpf(_floor[(j + 1) * _floor_n + i], _floor[(j + 1) * _floor_n + i + 1], u), w)


## the same pictures for a paint of somebody else
func tell(m: ShaderMaterial) -> void:
	for k: String in _told:
		m.set_shader_parameter(k, _told[k])


# ---------------------------------------------------------------- the weather

## a number of the year at hours since its beginning, between two hours evenly
func _ask(what: String, t: float) -> float:
	var a: Array = _year.hours[what]
	var q := t - 0.5
	var i := floori(q)
	return lerpf(a[posmod(i, 8760)], a[posmod(i + 1, 8760)], q - i)


## even noise from 0 to 1 along the time, the same for everybody
static func _by_time(t: float, seed_: float) -> float:
	var i := floorf(t)
	var f := t - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(fposmod(sin((i + seed_) * 127.1) * 43758.5453, 1.0), fposmod(sin((i + 1.0 + seed_) * 127.1) * 43758.5453, 1.0), f)


## how much rain falls, mm an hour. The year knows only whole hours; a shower is ten to thirty minutes long, and even long rain breathes
func _falls(t: float) -> float:
	var mm := _ask("rain", t)
	if mm < 0.05:
		return 0.0
	var short := _sort_is(t, [3, 6])
	return mm * lerpf(0.6 + 0.8 * _by_time(t * 2.3, 3.0), 2.3 * smoothstep(0.38, 0.72, _by_time(t * 1.7, 9.0)), short)


## how much this is a day of one of these sorts; from one day to the next it changes in the two hours round midnight
func _sort_is(t: float, which: Array) -> float:
	var q := t / 24.0
	var d := floori(q + 0.5)
	var a := float(int(_year.days.sort[posmod(d - 1, 365)]) in which)
	var b := float(int(_year.days.sort[posmod(d, 365)]) in which)
	return lerpf(a, b, smoothstep(-1.0, 1.0, (q - d) * 24.0))


## the weather at so many hours since New Year, without what it leaves behind (wet, drops, steam)
func reckon(t: float) -> Dictionary:
	var h := fposmod(t, 24.0)
	var cloud := _ask("cloud", t) / 100.0
	var mm := _falls(t)
	var near := 0.0                                           # the darkest of the next half hour: a shower throws its dark ahead
	for k in 4:
		near = maxf(near, _falls(t + k * 0.16) * (1.0 - k * 0.12))
	var grey := maxf(_sort_is(t, [4, 5, 7, 10, 11]), 0.0) * smoothstep(0.55, 0.85, cloud)
	var heaps := cloud * (1.0 - grey)
	var by_day := smoothstep(7.0, 12.5, h) * (1.0 - smoothstep(16.5, 21.0, h))      # heaps grow towards the afternoon and melt in the evening
	var flat := _sort_is(t, [3, 6])
	var o := {                                                # the table has nights of rain below zero; under such clouds it stays milder
		temp = lerpf(_ask("temp", t), maxf(_ask("temp", t), 2.5), smoothstep(0.0, 0.3, _ask("rain", t))), dew = _ask("dew", t), wind = _ask("wind", t), high = clampf(_ask("base", t), 700.0, 1900.0),
		mm = mm, rain = clampf(sqrt(mm / 9.0), 0.0, 1.0), thunder = _ask("thunder", t) / 100.0,
		heaps = heaps * lerpf(lerpf(0.35, 0.95, by_day), 1.0, flat), veil = clampf(cloud * lerpf(0.75, 0.35, by_day), 0.0, 1.0) * (1.0 - grey),
		grey = grey, dark = clampf(near / 3.5, 0.0, 1.0), fog = _ask("fog", t) / 100.0,
	}
	o.mist = _mist(t, h)
	o.dawn = _dawn                                            # dew, and a thin light between the trunks until about eight, on every clear calm morning
	return o


## Rule 12 of the green forest: little cloud, hardly any wind, damp ground. It begins round midnight, is thickest at sunrise and gone two hours later
func _mist(t: float, h: float) -> float:
	var d := floorf((t + 3.0) / 24.0) * 24.0                 # the morning it belongs to
	var cloud := 0.0
	var wind := 0.0
	var damp := 0.0
	for k in 6:
		cloud += _ask("cloud", d + k + 0.5) / 600.0
		wind += _ask("wind", d + k + 0.5) / 6.0
		damp += (_ask("temp", d + k + 0.5) - _ask("dew", d + k + 0.5)) / 6.0
	var much := smoothstep(0.62, 0.38, cloud) * smoothstep(2.3, 1.7, wind) * smoothstep(6.0, 2.5, damp)
	var rise := 12.0 - _half_day(fposmod(d / 24.0, 365.0))
	_dawn = smoothstep(0.75, 0.50, cloud) * smoothstep(3.2, 2.2, wind) * smoothstep(rise - 0.5, rise + 0.4, h) * smoothstep(rise + 3.4, rise + 2.5, h)
	return much * (smoothstep(rise - 5.5, rise - 0.3, h if h < 21.0 else h - 24.0) * smoothstep(rise + 2.1, rise + 0.5, h if h < 21.0 else h - 24.0))


## hours since New Year
func time() -> float:
	return day * 24.0 + hour


## what the hours before have left behind: counted once more from half a day ago, so an hour always looks the same whoever leaps to it
func settle() -> void:
	leaf = 0.0; wet = 0.0; steam = 0.0
	var t := time()
	for i in 90:
		_soak(reckon(t - (90 - i) * 0.16), 0.16, t - (90 - i) * 0.16)


func _soak(w: Dictionary, dt: float, t: float) -> void:
	var mm: float = hold.get("mm", w.mm) if not hold.has("rain") else 9.0 * hold.rain * hold.rain
	var high := to_sun(fposmod(t, 24.0), leans(floori(t / 24.0))).y
	var shines: float = clampf(high * 1.6, 0.0, 1.0) * (1.0 - w.grey) * (1.0 - 0.7 * w.heaps) * (1.0 - clampf(mm, 0.0, 1.0))
	leaf = clampf(leaf + mm * dt, 0.0, LEAVES_HOLD) * exp(-dt / (0.9 - 0.25 * shines) * float(mm < 0.1))
	var through := mm * smoothstep(0.3, LEAVES_HOLD * 0.8, leaf)
	wet = clampf(wet + (through * 1.4 + mm * 0.25) * dt - dt * (0.05 + 0.16 * shines + 0.015 * float(w.wind)) * float(mm < 0.1), 0.0, 1.0)
	steam = lerpf(steam, wet * shines * smoothstep(8.0, 16.0, w.temp) * float(mm < 0.1), 1.0 - exp(-dt / 0.15))


## lets a shower come now: dark first, then drops on the leaves overhead, then below, and the sun on steaming ground after it
func shower() -> void:
	_shower = 0.0


func _hold_shower(w: Dictionary) -> void:
	var s := _shower
	w.mm = 11.0 * smoothstep(0.10, 0.20, s) * (1.0 - smoothstep(0.50, 0.62, s))
	w.rain = clampf(sqrt(w.mm / 9.0), 0.0, 1.0)
	w.dark = smoothstep(0.0, 0.10, s) * (1.0 - smoothstep(0.52, 0.72, s))
	w.heaps = lerpf(w.heaps, 0.97, smoothstep(0.0, 0.08, s) * (1.0 - smoothstep(0.6, 0.9, s)))
	w.wind = w.wind + 3.5 * smoothstep(0.02, 0.10, s) * (1.0 - smoothstep(0.15, 0.5, s))
	w.mist = 0.0
	w.dawn = 0.0
	w.thunder = maxf(w.thunder, 0.6 * smoothstep(0.05, 0.12, s) * (1.0 - smoothstep(0.5, 0.7, s)))


# ---------------------------------------------------------------- the light

## how far the sun stands over the equator, degrees
static func leans(d: int) -> float:
	return -23.44 * cos(TAU * (d + 10.5) / 365.0)


## half of the bright day, hours
static func _half_day(d: float) -> float:
	return rad_to_deg(acos(clampf(-tan(deg_to_rad(NORTH)) * tan(deg_to_rad(leans(int(d)))), -1.0, 1.0))) / 15.0


## towards the sun at an hour of a day, sun time: at 12 it stands highest, in the south (+z). leans: the moon has its own
static func to_sun(h: float, leans_: float) -> Vector3:
	var a := (h - 12.0) * PI / 12.0
	var n := deg_to_rad(NORTH)
	var s := deg_to_rad(leans_)
	return Vector3(-cos(s) * sin(a), sin(n) * sin(s) + cos(n) * cos(s) * cos(a), sin(n) * cos(s) * cos(a) - cos(n) * sin(s)).normalized()


## the moon is always round, some days before or after it is full: nights here are never black
func to_moon() -> Vector3:
	var late := 1.5 * sin(TAU * (day + 7) / 29.5)            # hours after midnight when it stands highest
	return to_sun(hour + 12.0 - late, 8.0 - leans(day) * 0.5)


const NAMES := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]


func date() -> String:
	var m := 11
	while MONTHS[m] > day:
		m -= 1
	return "%d %s" % [day - MONTHS[m] + 1, NAMES[m]]


## the weather of now in a few words
func words() -> String:
	var w := now
	var o := "%d degrees, " % roundi(w.temp)
	if w.fog > 0.4:
		return o + "fog"
	if w.rain > 0.5:
		return o + "heavy rain"
	if w.rain > 0.04:
		return o + "rain"
	o += "grey" if w.grey > 0.5 else "hardly a cloud" if w.heaps < 0.15 and w.veil < 0.3 else "thin veils" if w.veil > w.heaps else "sun and clouds" if w.heaps < 0.7 else "many clouds"
	return o + (", mist in the hollows" if w.mist > 0.25 else ", after rain" if wet > 0.4 else ", wind" if w.wind > 5.0 else "")


func _light(height: float) -> Dictionary:
	var i := 0
	while i < LIGHT.size() - 2 and LIGHT[i + 1].at <= height:
		i += 1
	var a: Dictionary = LIGHT[i]
	var b: Dictionary = LIGHT[i + 1]
	var t := clampf(inverse_lerp(a.at, b.at, height), 0.0, 1.0)
	var o := {}
	for k: String in a:
		if k == "blind":
			o[k] = lerpf(a[k], b[k], t)
		elif k != "at":
			o[k] = Vector3(a[k][0], a[k][1], a[k][2]).lerp(Vector3(b[k][0], b[k][1], b[k][2]), t)
	return o


## the same sum as heap_at() in light.gdshaderinc
func cloud_at(q: Vector2, cover: float) -> float:
	var g := (q + _gone) / SKY_TILE
	return _pick(g, 0) * 0.80 + _pick(g / 4.0 + Vector2(0.31, 0.31), 3) * 0.20 - (0.5 + (0.5 - cover) * 0.90)


func _pick(uv: Vector2, which: int) -> float:
	var n := _sky.get_width()
	var q := uv * n - Vector2(0.5, 0.5)
	var i := floori(q.x)
	var j := floori(q.y)
	return lerpf(lerpf(_sky.get_pixel(posmod(i, n), posmod(j, n))[which], _sky.get_pixel(posmod(i + 1, n), posmod(j, n))[which], q.x - i),
			lerpf(_sky.get_pixel(posmod(i, n), posmod(j + 1, n))[which], _sky.get_pixel(posmod(i + 1, n), posmod(j + 1, n))[which], q.x - i), q.y - j)


## how much of the sun comes through the clouds where the eye is, 0 to 1
var shines := 1.0


## puts sun, sky and air as they are at `hour` of `day`
func show_hour() -> void:
	now = reckon(time())
	if _shower >= 0.0:
		_hold_shower(now)
	for k: String in hold:
		now[k] = hold[k]
	var w := now
	var sun_to := to_sun(hour, leans(day))
	var height := rad_to_deg(asin(sun_to.y))
	high = height
	var c := _light(height)
	var night := height < -8.0
	var to := to_moon() if night else sun_to
	to_light = to
	var closed: float = maxf(w.grey, w.fog)
	var dark: float = w.dark
	var fog: float = w.fog
	if hour < 12.0 and height > -8.0:                         # the morning is cooler than the evening
		var m := smoothstep(-8.0, 0.0, height) * (1.0 - smoothstep(8.0, 30.0, height))
		for k: String in ["sun", "glow", "west", "lit"]:
			c[k] *= Vector3.ONE.lerp(Vector3(0.94, 1.08, 1.26), m)
	# a closed sky: no sun, and everything takes the grey of the cloud
	var direct := (1.0 - 0.985 * closed) * (1.0 - 0.30 * float(w.veil)) * (1.0 - 0.9 * fog)
	var pale := func(v: Vector3, much: float, k: float) -> Vector3: return v.lerp(Vector3(0.93, 1.0, 1.04) * v.dot(Vector3(.3, .59, .11)) * k, much)
	var shut := maxf(closed, dark * 0.9)
	var bright := smoothstep(-4.0, 12.0, height)               # by day clouds give more light than the blue does, and it comes from everywhere
	c.up = pale.call(c.up, shut * 0.7, 1.10 + 0.40 * closed) * (1.0 - 0.08 * dark) * (1.0 + bright * (0.02 * closed + 0.10 * float(w.heaps) * (1.0 - closed)))
	c.down = pale.call(c.down, shut * 0.5, 1.05) * (1.0 - 0.08 * dark) * (1.0 + bright * (0.12 * closed + 0.12 * float(w.heaps) * (1.0 - closed)))
	c.air = pale.call(c.air, shut * 0.8, 1.05) * (1.0 - 0.16 * dark)
	c.white = pale.call(c.white, shut * 0.6, 1.0) * (1.0 - 0.25 * dark)
	c.air = c.air.lerp(c.white * 0.92, fog * 0.85)             # fog is pale, not dark
	c.glow *= (1.0 - closed * 0.9) * (1.0 - dark * 0.9)
	c.glow *= 1.0 + 0.9 * float(w.dawn)
	c.sun *= direct * smoothstep(0.0, 0.07, to.y)
	shines = direct * (1.0 - smoothstep(-0.02, 0.10, cloud_at(Vector2(_at.x, _at.z) + Vector2(to.x, to.z) / maxf(to.y, 0.08) * float(w.high), w.heaps)))
	if flash > 0.0:
		c.up += Vector3(0.9, 1.0, 1.3) * flash
	var g := RenderingServer
	for k: String in {"up": 0, "down": 0, "air": 0, "glow": 0, "white": 0, "sun": 0}:
		g.global_shader_parameter_set("wood_" + k, c[k])
	g.global_shader_parameter_set("wood_sun_to", to)
	# the air: clear by day; damp, rain and real fog take the far trunks away
	var near := near_air * lerpf(1.0, 0.62, clampf(float(w.rain) * 1.3, 0.0, 1.0)) * lerpf(1.0, 0.80, closed) * lerpf(1.0, 0.13, fog) * lerpf(1.0, 0.62, w.dawn)
	var thin := lerpf(1.0 / near, 1.0 / (far_air * lerpf(1.0, 0.3, maxf(closed, dark)) * lerpf(1.0, 0.02, fog)), clear_eye)
	g.global_shader_parameter_set("wood_haze", Vector4(1.0 / thin, c.blind, clear_eye, roof))
	# and over the crowns. The land is small and round, from a hill of 100 m it ends after 4 to 5 km: there two thirds are haze on a clear day,
	# more in the damp of the morning and under cloud, nearly all in rain
	var hang := maxf(closed, dark)
	var end: Vector3 = c.dim.lerp(c.rim, 0.6) * lerpf(1.0, 0.5, dark)
	var edge: Vector3 = c.rim.lerp(end, hang)
	var warm: Vector3 = c.rim.lerp(c.west, smoothstep(0.62, 0.05, sun_to.y)).lerp(end, hang)
	var early := smoothstep(-6.0, 2.0, height) * smoothstep(30.0, 8.0, height)
	var more := 1.0 + 1.2 * closed + 2.0 * float(w.rain) + 60.0 * fog
	g.global_shader_parameter_set("wood_rim", Vector4(edge.x, edge.y, edge.z, more / 6500.0))
	g.global_shader_parameter_set("wood_west", Vector4(warm.x, warm.y, warm.z, more * lerpf(1.0, 2.2, early) / 4600.0))
	var mist: float = w.mist
	var tall := lerpf(1.2, 4.2, mist)
	g.global_shader_parameter_set("wood_mist", Vector4(0.060 * mist, tall, _hollow(Vector2(_at.x, _at.z)) + tall, 0.35 + 0.45 * tall * 0.5))
	g.global_shader_parameter_set("wood_cloud", Vector4(_gone.x, _gone.y, w.heaps, 0.93 * float(w.heaps > 0.02) * smoothstep(0.0, 0.05, c.sun.x)))
	var left := smoothstep(0.12, 0.9, leaf)
	g.global_shader_parameter_set("wood_drops", Vector4(float(w.rain) * smoothstep(0.3, LEAVES_HOLD * 0.8, leaf), left, steam, w.high))
	g.global_shader_parameter_set("wood_year", Vector4(smoothstep(253.0, 300.0, day), smoothstep(276.0, 326.0, day) * float(day < 340), 0, 0))
	_say(w)
	for k: String in sheets:
		var m: ShaderMaterial = sheets[k]
		if k == "sky":
			for q: String in ["top", "rim", "west", "lit", "dim"]:
				m.set_shader_parameter(q, c[q])
			m.set_shader_parameter("real_sun", sun_to)
			m.set_shader_parameter("moon", to_moon())
			m.set_shader_parameter("state", Vector4(w.heaps * (1.0 - fog), closed, w.veil, maxf(w.dark, w.grey * 0.25)))
			m.set_shader_parameter("night", smoothstep(-5.0, -13.0, height))
			m.set_shader_parameter("turn", (day + hour / 24.0) * TAU)
			m.set_shader_parameter("wall", wall * (1.0 - clear_eye))
			m.set_shader_parameter("flash", flash)
	var beamy: float = w.dawn * (1.0 - clear_eye)              # where no roof is, nothing cuts the light into beams
	var strong := maxf(clampf(mist, 0.0, 1.0) * (1.0 - clear_eye), beamy) * smoothstep(0.01, 0.08, c.sun.x * 0.25)
	if sheets.has("beams"):
		sheets.beams.set_shader_parameter("strong", strong)
		sheets.beams.set_shader_parameter("thin", 0.011 * beamy * (1.0 - 0.7 * mist))
		sheets.beams.get_meta("node").visible = strong > 0.01      # no mist, no beams, and nothing to pay for
	sun.visible = to.y > 0.02 and c.sun.x > 0.01
	if to.y > 0.02:
		sun.look_at_from_position(Vector3.ZERO, -to, Vector3.FORWARD if absf(to.y) > 0.95 else Vector3.UP)


func _say(w: Dictionary) -> void:
	var way := Vector2.from_angle(deg_to_rad(float(_year.days.wind_from[posmod(day, 365)]) + 90.0))      # from 0, the north, it blows to the south (+z)
	var strong := clampf(float(w.wind) / 7.0, 0.06, 1.3)
	RenderingServer.global_shader_parameter_set("wood_wet", Vector4(wet, w.rain, strong, _time))
	RenderingServer.global_shader_parameter_set("wood_gust", Vector4(way.x, way.y, _gusts, strong))


## how strongly the wind blows there just now: the same sum as gust_at() in light.gdshaderinc, for the ears
func gust_at(p: Vector2) -> float:
	var way := Vector2.from_angle(deg_to_rad(float(_year.days.wind_from[posmod(day, 365)]) + 90.0))
	var n := _pick(Vector2((p.dot(way) - _gusts) / 420.0, p.dot(Vector2(-way.y, way.x)) / 900.0), 0)
	return clampf(float(now.wind) / 7.0, 0.06, 1.3) * (0.25 + 0.75 * smoothstep(0.35, 0.95, n))


## the eye is here now
func see(cam: Camera3D) -> void:
	_at = cam.global_position
	if _open.is_valid():                                       # out of the wood the air is clear for miles, and it opens slowly as one comes out
		var p := Vector2(_at.x, _at.z)
		var s := 0.0
		for k in 8:
			s += _open.call(p + Vector2.from_angle(k * TAU / 8.0) * 22.0) / 8.0
		clear_eye = move_toward(clear_eye, smoothstep(0.80, 0.99, s), 0.02)


func _process(d: float) -> void:
	_time += d
	var t0 := time()
	if clock:
		hour += d * pace
		if hour >= 24.0:
			hour -= 24.0
			day = posmod(day + 1, 365)
	if now.is_empty():
		return
	var wind: float = now.wind
	_gusts += d * (7.0 + 1.1 * wind)
	_gone -= Vector2.from_angle(deg_to_rad(float(_year.days.wind_from[posmod(day, 365)]) + 105.0)) * d * (16.0 + 3.0 * wind)      # up there it blows more, and a little to the right
	var on := d * (pace if _shower < 0.0 else 0.02)          # weather goes on also while the sun is held still; a shower that was called takes two minutes
	if _shower >= 0.0:
		_shower += on * 0.75
		if _shower > 1.6:
			_shower = -1.0
	if sheets.has("rain"):
		sheets.rain.get_meta("node").visible = float(now.rain) > 0.01 or leaf > 0.1
		sheets.steam.get_meta("node").visible = steam > 0.03
	if clock or _shower >= 0.0 or not hold.is_empty() or leaf > 0.01 or wet > 0.0:
		_soak(now, on, t0)
	flash = maxf(flash - d * 4.0, 0.0)
	if float(now.thunder) > 0.2 and float(now.dark) > 0.5:     # far lightning, only a glow in the clouds, and the thunder as much later as it is far
		_strikes -= d * float(now.thunder)
		if _strikes < 0.0:
			_strikes = randf_range(9.0, 26.0)
			var away := randf_range(1.2, 6.0)
			flash = lerpf(0.55, 0.15, (away - 1.2) / 4.8)
			get_tree().create_timer(away * 2.9).timeout.connect(func() -> void: thunder.emit(away))
	show_hour()


# ---------------------------------------------------------------- what is drawn over everything

func _sheet(shader: String, when: int) -> void:
	var n := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	n.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://great/air/%s.gdshader" % shader)
	tell(m)
	m.render_priority = when
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("node", n)
	add_child(n)
	sheets[shader] = m


## Small things in a box that goes along with the eye, all of them moved by their shader alone. rain: streaks where the roof is open, heavy single drops under it, little
## crowns where they strike, and long after it the drops that the leaves let go. fall: leaves coming down
func _crowd(shader: String, many: int, when: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = many
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), float(i) / mm.instance_count))
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://great/air/%s.gdshader" % shader)
	m.render_priority = when
	tell(m)
	n.material_override = m
	n.extra_cull_margin = 16384.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.set_meta("node", n)
	add_child(n)
	sheets[shader] = m
