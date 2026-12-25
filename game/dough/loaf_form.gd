class_name LoafForm
extends RefCounted
## The body of a piece of bread, raw or baked, as a few numbers: from a ball over a boat with pointed ends to a long rope. It lies along X, its
## underside at 0. ShapedDough and Loaf are both this, and dough/crust_look.gdshaderinc knows the same sums, so that nobody sees one become the other.

const DOWN := 0.26               # settled, its widest place is so high up, as a part of its height

var long := 0.10                 # metres from end to end
var half := Vector2(0.024, 0.024)            # in its middle: half as wide, half as high
var low := 0.5                   # how high its widest place is: 0.5 round
var cap := 0.05                  # so much of each end is rounded, metres
var sharp := 0.5                 # 0.5 its ends are round, 1 they are pointed
var flat := 0.0                  # 0 round underneath .. 1 it lies flat


## Rolled round and this long: x half as thick as it is in its middle, y so much of each end is rounded. `ml` in cubic metres
static func measure(ml: float, l: float, sharp_ := 0.5) -> Vector2:
	var fat := sqrt(ml / (PI * l * 0.7))
	var c := l * 0.5
	var tip := clampf(sharp_ * 2.0 - 1.0, 0.0, 1.0)
	var lost := 2.0 * (1.0 - lerpf(2.0 / 3.0, 8.0 / 15.0, tip))          # of both ends together, for each metre of cap
	for i in 5:
		c = lerpf(l * 0.5, minf(1.7 * fat, l * 0.5), smoothstep(1.9, 5.5, l / (2.0 * fat)) * (1.0 - tip))
		fat = sqrt(ml / (PI * maxf(l - c * lost, 0.001)))
	return Vector2(fat, c)


## how much of its box a cut through it fills, for one metre of half width and one of whole height
static func fills(low_: float, flat_: float) -> float:
	return (1.0 - low_) * PI * 0.5 + 2.0 * low_ * (0.7854 + flat_ * (0.1962 - 0.0546 * flat_))


## Out of what it is: so much dough, rolled this long. `sat`: how far it has settled on the table, 0..1. `rise`: how far the oven has blown it up,
## and `much`: by how much it can
func out_of(ml: float, l: float, sharp_: float, sat: float, rise: float, much: float) -> void:
	var m := measure(ml, l, sharp_)
	var q := sat * smoothstep(0.011, 0.021, m.x)             # a thin rope stays round
	var stout := smoothstep(3.0, 1.15, l / (2.0 * m.x))
	long = l * (1.0 + 0.26 * q * stout)
	sharp = sharp_
	flat = q
	low = lerpf(0.5, DOWN, q)
	half.x = m.x * (1.0 + 0.28 * q)
	half.y = PI * m.x * m.x * l / long / (half.x * fills(low, flat)) * 0.5
	cap = m.y * long / l
	if rise > 0.0:                                           # mostly upwards
		half.y *= 1.0 + rise * (0.06 + 0.40 * much)
		half.x *= 1.0 + rise * (0.02 + 0.09 * much)
		var more := 1.0 + rise * lerpf(0.02, 0.02 + 0.09 * much, stout)
		long *= more
		cap *= more


## how thick it is there, 0..1 of what it is in its middle
func at(s: float) -> float:
	var d := clampf((absf(s) - (long * 0.5 - cap)) / cap, 0.0, 1.0)
	return pow(maxf(1.0 - d * d, 0.0), sharp)


## A place on its skin. `a`: round it, 0 at its side (+Z), a quarter on is its top
func skin(s: float, a: float) -> Vector3:
	var f := at(s)
	return Vector3(s, 2.0 * half.y * (f * up(a) + low * (1.0 - f)), cos(a) * half.x * f)


## 0..1 of its height there
func up(a: float) -> float:
	var sn := sin(a)
	if sn > 0.0:
		return low + (1.0 - low) * sn
	var n := 2.0 + 2.0 * flat
	return low * (1.0 - pow(maxf(1.0 - pow(absf(cos(a)), n), 0.0), 1.0 / n))


func way(s: float, a: float) -> Vector3:
	var f := at(s)
	if f < 0.02:
		return Vector3(signf(s), 0, 0)
	var sn := sin(a)
	var cs := cos(a)
	var side: float
	var high: float
	if sn > 0.0:
		side = cs / half.x
		high = sn / (2.0 * half.y * (1.0 - low))
	else:
		var n := 2.0 + 2.0 * flat
		side = signf(cs) * pow(absf(cs), n - 1.0) / half.x
		high = -pow(maxf(1.0 - pow(absf(cs), n), 0.0), (n - 1.0) / n) / (2.0 * half.y * low)
	var n_ := Vector3(0, high, side).normalized()
	var slope := (at(s - 0.002) - at(s + 0.002)) / 0.004 * (cs * half.x * n_.z + (up(a) - low) * 2.0 * half.y * n_.y)
	return (n_ + Vector3(clampf(slope, -3.0, 3.0), 0, 0)).normalized()


## how high it stands there
func height(x: float, z: float) -> float:
	var f := at(x)
	var w := absf(z) / maxf(half.x * f, 1e-5)
	return 0.0 if w >= 1.0 else 2.0 * half.y * (f * lerpf(low, 1.0, sqrt(1.0 - w * w)) + low * (1.0 - f))


## how far it reaches from its middle this way, seen from above
func edge(u: Vector2) -> float:
	var a := 0.0
	var b := long * 0.5
	for i in 12:
		var m := (a + b) * 0.5
		if absf(u.x * m) < long * 0.5 and absf(u.y * m) < half.x * at(u.x * m):
			a = m
		else:
			b = m
	return maxf(a, 0.004)


## where the rings of the net are, 0..1: more of them where it gets thin
func ring(x: float) -> float:
	var t := absf(x * 2.0 - 1.0)
	var c0 := minf(cap / (long * 0.5), 0.88)
	var u := t / 0.70 * (1.0 - c0) if t < 0.70 else 1.0 - c0 + c0 * sin((t - 0.70) / 0.30 * 1.5708)
	return signf(x - 0.5) * u * long * 0.5


## its closed body for the knife, on every device the same
func lump(rings := 30, spokes := 18) -> Lump:
	var l := Lump.new()
	var rim := PackedVector3Array()                          # one cut through its middle, from its axis
	var out := PackedVector3Array()
	var tilt := PackedFloat32Array()
	for k in spokes:
		var a := TAU * k / spokes
		var n := way(0.0, a)
		rim.append(Vector3(0, 2.0 * half.y * (up(a) - low), cos(a) * half.x))
		out.append(n)
		tilt.append(rim[k].dot(n))
	var axis := 2.0 * half.y * low
	var grey := Vector2(0.5, 0.25)
	for i in rings:
		var s := ring((i + 1.0) / (rings + 1.0))
		var f := at(s)
		var slope := (at(s - 0.002) - at(s + 0.002)) / 0.004
		for k in spokes:
			l.p.append(Vector3(s, axis + rim[k].y * f, rim[k].z * f))
			l.n.append((out[k] + Vector3(clampf(slope * tilt[k], -3.0, 3.0), 0, 0)).normalized())
			l.uv.append(grey)
	for e: float in [-1.0, 1.0]:
		l.p.append(Vector3(e * long * 0.5, axis, 0))
		l.n.append(Vector3(e, 0, 0))
		l.uv.append(grey)
	for i in rings - 1:
		for k in spokes:
			var a := i * spokes + k
			var b := i * spokes + (k + 1) % spokes
			l.t.append_array([a, a + spokes, b + spokes, a, b + spokes, b])
	var z := (rings - 1) * spokes
	for k in spokes:
		var b := (k + 1) % spokes
		l.t.append_array([rings * spokes, k, b, rings * spokes + 1, z + b, z + k])
	l.weigh()
	return l


func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("long_", long)
	m.set_shader_parameter("half_", half)
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("cap", cap)
	m.set_shader_parameter("sharp", sharp)
	m.set_shader_parameter("flat_", flat)


func pack() -> PackedFloat32Array:
	return PackedFloat32Array([long, half.x, half.y, low, cap, sharp, flat])


static func from(a: PackedFloat32Array) -> LoafForm:
	var f := LoafForm.new()
	if a.size() == 7 and not Array(a).any(func(x: float) -> bool: return not is_finite(x)):
		f.long = clampf(a[0], 0.02, 0.7)
		f.half = Vector2(clampf(a[1], 0.004, 0.15), clampf(a[2], 0.004, 0.15))
		f.low = clampf(a[3], 0.1, 0.9)
		f.cap = clampf(a[4], 0.002, f.long * 0.5)
		f.sharp = clampf(a[5], 0.3, 1.5)
		f.flat = clampf(a[6], 0.0, 1.0)
	return f
