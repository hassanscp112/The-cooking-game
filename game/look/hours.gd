class_name Hours
## What the light is like at every hour of the day. look/night.gd asks for the hour it is and gets the colours in between.
## Change a number here and the whole forest follows. Look at them with `hour H` in tests/play.tscn.

const SUN_UP := 6.1                                          # over the edge of the world; the trees let it in half an hour later
const SUN_DOWN := 19.3
const MOON_UP := 20.0
const MOON_DOWN := 5.0

## air: the mist far things turn into. top: the sky overhead. cloud: how light clouds are
## up, down: what the sky gives a face that looks up, and what comes back from the ground
## sun: the sun, or at night the moon. glow: the air towards it. beams: how thick its light stands between the trees
## near: the light on hands, food and people. key: the light over the counter
## fire, lamps: the camp fire and the lanterns. stars. mist: the mist on the ground. far: how far one sees, in metres
const TABLE := [
	{at = 0.0, air = "1d2b31", top = "0a1119", cloud = "27343c", up = [0.20, 0.30, 0.35], down = [0.13, 0.12, 0.12], sun = [0.34, 0.50, 0.66], glow = [0.030, 0.055, 0.070], beams = 0.35,
		near = "7f95a3", near_power = 0.44, key = "ffb273", key_power = 0.80, fire = 0.88, lamps = 1.0, stars = 1.0, mist = 0.16, far = 31.0},
	{at = 4.6, air = "1f2e36", top = "101b26", cloud = "2c3b45", up = [0.21, 0.31, 0.37], down = [0.13, 0.12, 0.12], sun = [0.30, 0.45, 0.60], glow = [0.026, 0.048, 0.062], beams = 0.30,
		near = "8197a6", near_power = 0.45, key = "ffb273", key_power = 0.80, fire = 0.88, lamps = 1.0, stars = 0.8, mist = 0.34, far = 29.0},
	{at = 5.7, air = "45565f", top = "3a4c62", cloud = "5d6674", up = [0.42, 0.52, 0.60], down = [0.22, 0.20, 0.20], sun = [0.0, 0.0, 0.0], glow = [0.10, 0.050, 0.030], beams = 0.0,
		near = "97a5ae", near_power = 0.62, key = "ffbd88", key_power = 0.74, fire = 0.84, lamps = 1.0, stars = 0.12, mist = 0.62, far = 27.0},
	{at = 7.0, air = "6d7a83", top = "6d8496", cloud = "b59f94", up = [0.66, 0.72, 0.72], down = [0.33, 0.29, 0.25], sun = [2.3, 1.42, 0.80], glow = [0.34, 0.185, 0.085], beams = 1.15,
		near = "bdb8b0", near_power = 0.72, key = "ffd9b8", key_power = 0.62, fire = 0.62, lamps = 0.0, stars = 0.0, mist = 0.55, far = 30.0},
	{at = 9.0, air = "848f86", top = "8ba0a5", cloud = "c3c5bd", up = [0.86, 0.95, 0.88], down = [0.42, 0.37, 0.28], sun = [2.5, 2.00, 1.35], glow = [0.17, 0.135, 0.075], beams = 0.75,
		near = "c6cbc0", near_power = 0.84, key = "fff0d8", key_power = 0.56, fire = 0.46, lamps = 0.0, stars = 0.0, mist = 0.22, far = 36.0},
	{at = 12.5, air = "89957f", top = "97abb0", cloud = "ced1c8", up = [0.96, 1.05, 0.93], down = [0.48, 0.43, 0.31], sun = [2.12, 1.87, 1.38], glow = [0.08, 0.075, 0.045], beams = 0.50,
		near = "cdd1c2", near_power = 0.90, key = "fff4e0", key_power = 0.55, fire = 0.42, lamps = 0.0, stars = 0.0, mist = 0.0, far = 40.0},
	{at = 15.5, air = "8a8f73", top = "95a7a8", cloud = "d0cbb8", up = [0.90, 0.96, 0.82], down = [0.47, 0.41, 0.28], sun = [2.5, 1.92, 1.19], glow = [0.15, 0.115, 0.050], beams = 0.60,
		near = "cdcab4", near_power = 0.86, key = "ffeccc", key_power = 0.56, fire = 0.45, lamps = 0.0, stars = 0.0, mist = 0.0, far = 38.0},
	{at = 17.6, air = "7c6b4c", top = "8c9191", cloud = "d6ad83", up = [0.72, 0.70, 0.58], down = [0.42, 0.33, 0.21], sun = [3.1, 1.75, 0.72], glow = [0.33, 0.170, 0.050], beams = 1.05,
		near = "c9b594", near_power = 0.76, key = "ffd0a0", key_power = 0.60, fire = 0.58, lamps = 0.0, stars = 0.0, mist = 0.06, far = 35.0},
	{at = 18.8, air = "5c5250", top = "646b80", cloud = "b87d6a", up = [0.52, 0.55, 0.58], down = [0.31, 0.24, 0.18], sun = [1.7, 0.66, 0.26], glow = [0.42, 0.155, 0.050], beams = 0.80,
		near = "a99c98", near_power = 0.64, key = "ffbd86", key_power = 0.74, fire = 0.76, lamps = 0.6, stars = 0.0, mist = 0.10, far = 34.0},
	{at = 19.8, air = "38505a", top = "33455c", cloud = "4f5a6e", up = [0.44, 0.58, 0.60], down = [0.26, 0.21, 0.17], sun = [0.0, 0.0, 0.0], glow = [0.060, 0.030, 0.020], beams = 0.0,
		near = "8a9ca0", near_power = 0.62, key = "ffb273", key_power = 0.82, fire = 0.88, lamps = 1.0, stars = 0.25, mist = 0.12, far = 34.0},
	{at = 21.2, air = "213138", top = "0e1822", cloud = "2b3942", up = [0.23, 0.34, 0.39], down = [0.15, 0.13, 0.12], sun = [0.32, 0.47, 0.62], glow = [0.030, 0.055, 0.070], beams = 0.32,
		near = "8197a4", near_power = 0.46, key = "ffb273", key_power = 0.80, fire = 0.88, lamps = 1.0, stars = 0.95, mist = 0.14, far = 32.0},
]
static var _rows := []


## everything at this hour. Colours come out as they are written, sums of light as Vector3
static func at(hour: float) -> Dictionary:
	if _rows.is_empty():
		for r: Dictionary in TABLE:
			var n := {}
			for k: String in r:
				n[k] = Color(r[k]) if r[k] is String else Vector3(r[k][0], r[k][1], r[k][2]) if r[k] is Array else r[k]
			_rows.append(n)
	hour = fposmod(hour, 24.0)
	var i := _rows.size() - 1
	while _rows[i].at > hour:
		i -= 1
	var a: Dictionary = _rows[i]
	var b: Dictionary = _rows[(i + 1) % _rows.size()]
	var f: float = (hour - a.at) / (fposmod(b.at - a.at, 24.0))
	var out := {}
	for k: String in a:
		out[k] = lerp(a[k], b[k], f)
	# nothing shines from under the ground, and sun and moon change places while neither can be seen
	out.sun *= smoothstep(0.0, 0.15, Sun.to(way(hour)).y)
	out.glow *= smoothstep(0.0, 0.5, minf(absf(hour - MOON_DOWN), absf(hour - MOON_UP)))
	return out


static func day(hour: float) -> bool:
	hour = fposmod(hour, 24.0)
	return hour > MOON_DOWN and hour < MOON_UP


## how far the sun, or at night the moon, has come on its way over the camp: 0 it rises, 1 it is gone (look/sun.gd)
static func way(hour: float) -> float:
	hour = fposmod(hour, 24.0)
	if day(hour):
		return clampf(inverse_lerp(SUN_UP, SUN_DOWN, hour), 0.0, 1.0)
	return clampf(fposmod(hour - MOON_UP + 1.0, 24.0) - 1.0, 0.0, 24.0 - MOON_UP + MOON_DOWN) / (24.0 - MOON_UP + MOON_DOWN)


## clouds pass before the sun: 1 it is free, 0.65 it is behind one. The same for everybody, for it only asks the hour
static func unclouded(hour: float) -> float:
	var c := sin(hour * 7.3) + sin(hour * 11.9 + 1.7) + 0.7 * sin(hour * 23.0 + 0.4)
	return lerpf(0.65, 1.0, smoothstep(-1.5, 0.1, c))
