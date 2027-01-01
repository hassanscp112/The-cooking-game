class_name Tumble
extends RefCounted
## Food that lies loose in a pan: it slides, piles up, is thrown, turns over in the air and is caught again.
##
## This is a small physics of its own and not the engine's: a pan is thin and fast, and a real one would throw half of the food
## through its own bottom. Every piece is a box with rounded corners that knows the inside of the pan as a line (radius, height).
## Everything is in the world; a piece at rest is kept in the pan's own space and goes with it, and costs nothing.
##
## It is kind: what leaves the pan upwards is aimed so that it comes down where the pan is. Only a really hard throw goes wrong.

const G := 9.8
const STEP := 1.0 / 120.0
const LEFT := 0.024              # touching nothing for so long: it flies
const MEET := 1.0 / 60.0         # and so often they push each other
const SLIP := 0.30               # friction on hot iron with a little fat
const DRY := 0.62                # and without
const SOFT := 0.86               # corners are round: a box reaches less far than its corners would
const FULL := 44                 # more than this, and it does fall over the rim
const GLUED := 0.25              # sticks more than this: it doesn't slide any more
const RIPS := Vector2(24.0, 70.0)     # metres a second squared that tear it off, when it sticks a little and when it sticks fast
const CELL := 0.045              # neighbours are looked for this far apart

class Bit:
	var id := 0
	var half := Vector3.ONE * 0.01      # half the size of its box
	var box := Transform3D()            # how the box lies in the thing: middle and axes
	var flat := 0.02                    # how wide it is seen from above when it lies
	var at := Transform3D()             # its box in the world
	var v := Vector3.ZERO
	var w := Vector3.ZERO               # radians a second
	var rests := false
	var seat := Transform3D()           # its box in the pan, while it rests
	var calm := 0.0                     # seconds without moving
	var air := 0.0                      # seconds since it last touched anything
	var flew := 0.0                     # how long the last flight took, for the sound of the landing
	var side := 1                       # which side is down: 0 1 2 for +x +y +z of the box, 3 4 5 for the other three
	var lean := Vector3.ZERO            # what lies under one edge of it tilts it
	var tall := 0.01                    # half its height as it lies now
	var wild := false                   # thrown too hard: nobody helps it back
	var under := false                  # it lies on others, not on the iron
	var goal := Transform3D()           # where a friend says it lies in the pan
	var glides := 0.0                   # seconds in which it still slides there
	var ends := 1                       # and with this side down
	var stuck := 0.0                    # how fast it sticks to the iron, 0 to 1
	var glued := false                  # so fast that it goes wherever the pan goes
	var hold := Transform3D()           # and where that is, in the pan
	var swims := false                  # the oil carries it
	var light := 1.12                   # how well: under 1 it sinks
	var wet := false                    # a raw egg: it lies where it lies, nothing pushes it and it pushes nothing
	var loose := 0.0                    # chopped: 1 when every chip lies on its own
	var slick := 1.0                    # how much of the friction it feels: butter glides on what melts under it
	var far := 0.0                      # from the middle of the pan, one step ago
	var over_blade := 0.0               # seconds in which the turner slides under it instead of pushing it

var wall: Array = []             # the inside of the pan: [radius, height] from the bottom to the rim
var brim := Vector2.ZERO
var plain := 0.098               # so far from the middle its floor is flat
var bits: Array[Bit] = []
var jerk := 0.0                 # how hard the hand stops the pan just now, metres a second squared: on a slow screen the pictures don't show it
var oil := 1.0                   # 1: it slides, 0: it nearly sticks
var feel := 1.0                  # how much of the pan's own movement the food feels. Less while somebody walks around with it
var kind := 1.0                  # how much the throw is helped
var keeps := false               # what is pushed stops at the rim. Only who tosses or tips the pan throws something out of it
var stop := Vector2.ZERO         # so far from its middle that is, and how fast something comes in that lies half over it, metres in one step
var guided := true               # my pan: I say how a throw leaves it. False: a friend tells me
var now := Transform3D()         # where the pan is
var speed := Vector3.ZERO
var spin := Vector3.ZERO
var awake := false
var landed: Array[Bit] = []      # since the last frame: came down hard enough to be heard
var flown: Array[Bit] = []       # and these have just left the iron upwards
var out: Array[Bit] = []         # over the rim and below it: no longer mine
var torn: Array[Bit] = []        # and these were stuck and have just been torn off
var pool: PanPool                # what stands in the pan, if somebody looks after that
var home := Vector3.ZERO         # where the pan will be when things come down
var blades: Array = []           # turners that go over the iron right now: [where the blade is, how fast it goes], in the world
var _quiet := 0.0                # seconds since the pan moved or something came down
var _idle := 0.0                 # seconds since the pan moved
var _since := 0.0
var _fresh := true
var _full := 0.0                 # how much of the floor is covered
var _pv := Vector3.ZERO          # the pan's speed one step ago
var _pw := Vector3.ZERO
var _rng := RandomNumberGenerator.new()


func _init(inside: Array, floor_y: float) -> void:
	wall = [[0.0, floor_y]] + inside
	brim = Vector2(inside[-1][0], inside[-1][1])
	plain = inside[0][0]
	stop = Vector2(brim.x - 0.004, 0.0012) if brim.y > 0.02 else Vector2(plain + 0.004, 0.006)


# ---------------------------------------------------------------- the pan's inside

## height and slope of the inside, this far from the middle
func ground(r: float) -> Vector2:
	for i in wall.size() - 1:
		if r < float(wall[i + 1][0]):
			var a: Array = wall[i]
			var b: Array = wall[i + 1]
			var s := (float(b[1]) - float(a[1])) / (float(b[0]) - float(a[0]))
			return Vector2(float(a[1]) + s * (r - float(a[0])), s)
	return Vector2(brim.y, 3.0)


## the slope without corners, or everything would hop over the bends of the line
func _slope(r: float) -> float:
	return (ground(maxf(0.0, r - 0.007)).y + ground(r).y + ground(minf(brim.x - 0.0005, r + 0.007)).y) / 3.0


static func _axis(b: Basis, i: int) -> Vector3:
	return b.x if i == 0 else b.y if i == 1 else b.z


## how far a box reaches towards n
static func reach(b: Basis, h: Vector3, n: Vector3) -> float:
	var x := absf(b.x.dot(n)) * h.x
	var y := absf(b.y.dot(n)) * h.y
	var z := absf(b.z.dot(n)) * h.z
	# between a ball and a box: flat on a side it is exact, over a corner it is rounded
	return lerpf(sqrt(x * x + y * y + z * z), x + y + z, 0.35) * 1.0


## how thick it is there, half of it, straight through its middle. A slice that leans reaches far down, but only with its edge
static func thick(b: Basis, h: Vector3, n: Vector3) -> float:
	return minf(h.x / maxf(absf(b.x.dot(n)), 0.02), minf(h.y / maxf(absf(b.y.dot(n)), 0.02), h.z / maxf(absf(b.z.dot(n)), 0.02)))


static func _tall(b: Bit, up: Vector3) -> float:
	return lerpf(reach(b.at.basis, b.half, up), thick(b.at.basis, b.half, up), 0.65)


# ---------------------------------------------------------------- coming and going

func add(id: int, half: Vector3, box: Transform3D, thing_at: Transform3D, v: Vector3, w := Vector3.ZERO) -> Bit:
	var b := Bit.new()
	b.id = id
	b.half = half
	b.box = box
	b.at = thing_at.orthonormalized() * box
	b.v = v
	b.w = w
	var s := [half.x, half.y, half.z]
	s.sort()
	b.flat = (float(s[1]) + float(s[2])) * 0.5
	b.air = 0.05
	bits.append(b)
	wake()
	return b


func find(id: int) -> Bit:
	for b in bits:
		if b.id == id:
			return b
	return null


func drop(id: int) -> void:
	for i in bits.size():
		if bits[i].id == id:
			bits.remove_at(i)
			wake()                                            # what lay on it falls
			return


## where the thing itself is, not its box
func place(b: Bit) -> Transform3D:
	return b.at * b.box.affine_inverse()


func wake() -> void:
	awake = true
	_quiet = 0.0
	_idle = 0.0
	for b in bits:
		b.calm = 0.0
		if b.rests:
			b.rests = false
			b.at = now * b.seat
			b.v = speed + spin.cross(b.at.origin - now.origin)
			b.w = spin


func flying() -> int:
	var n := 0
	for b in bits:
		n += int(b.air > 0.06 and not b.rests)
	return n


## the middle of all that is in the air, or of everything
func middle() -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for b in bits:
		if b.air > 0.06 and not b.rests:
			sum += b.at.origin
			n += 1
	return sum / n if n else now.origin


## it comes off the iron, and leaves something of itself there
func rip(b: Bit) -> void:
	b.stuck = 0.0
	b.glued = false
	torn.append(b)
	wake()


# ---------------------------------------------------------------- every frame

## its whole station has just been moved, and the pan with it: nothing in here feels anything of it
func carried(to: Transform3D) -> void:
	var by := to * now.affine_inverse()
	for b in bits:
		b.at = by * b.at
		b.v = by.basis * b.v
		b.w = by.basis * b.w
	now = to


func frame(pan: Transform3D, dt: float) -> void:
	landed.clear()
	flown.clear()
	out.clear()
	torn.clear()
	if _fresh:
		_fresh = false
		now = pan
	if dt <= 0.0:
		return
	var was := now
	var v1 := (pan.origin - was.origin) / dt
	var w1 := Glide._turned(pan.basis * was.basis.inverse()) / dt
	if v1.length() > 9.0:                                     # carried off through the kitchen or put back: everything goes along
		for b in bits:
			b.at = pan * was.affine_inverse() * b.at
		now = pan
		speed = Vector3.ZERO
		spin = Vector3.ZERO
		return
	var push := (v1 - speed).length() / dt * feel
	var pull := maxf((speed - v1).dot(pan.basis.y) / dt * feel, jerk)
	jerk = 0.0
	for b in bits:
		var fast := b.wet or b.stuck > GLUED and (b.glued or b.rests or b.air < 0.02 and b.calm > 0.1)
		if fast and not b.glued:
			b.hold = b.seat if b.rests else now.affine_inverse() * b.at
		b.glued = fast
		if fast and guided and not b.wet and pull > lerpf(RIPS.x, RIPS.y, b.stuck):
			rip(b)
	if not awake and blades.any(func(k: Array) -> bool: return (k[1] as Vector3).length() > 0.02):
		wake()
	for b in bits:
		b.over_blade = maxf(0.0, b.over_blade - dt)
	if not awake and (push > 1.6 or w1.length() * feel > 0.35 or pan.basis.y.angle_to(Vector3.UP) > 0.10 and (w1 - spin).length() > 0.02):
		wake()
	if not awake:
		now = pan
		speed = v1
		spin = w1
		_pv = v1
		_pw = w1
		for b in bits:
			if b.glides > 0.0:
				var s := minf(1.0, dt / b.glides)
				b.glides -= dt
				b.seat = b.seat.interpolate_with(b.goal, s)
				b.side = b.ends
			b.at = pan * b.seat
		return
	var n := clampi(roundi(dt / STEP), 1, 6)
	var h := dt / n
	for k in n:
		var t := was.interpolate_with(pan, float(k + 1) / n)
		t.origin = was.origin.lerp(pan.origin, float(k + 1) / n)
		var v := speed.lerp(v1, minf(1.0, float(k + 1) / n * 1.5))
		var w := spin.lerp(w1, minf(1.0, float(k + 1) / n * 1.5))
		_since += h
		var crowd := _since > MEET * 0.98                     # as often on a fast screen as on a slow one
		_step(t, v, w, h, _since if crowd else 0.0)
		if crowd:
			_since = 0.0
	speed = v1
	spin = w1
	_pv = v1
	_pw = w1
	now = pan
	_idle = 0.0 if push > 1.6 or w1.length() * feel > 0.35 else _idle + dt
	if _idle > 1.1:                                           # what still trembles calms down
		for b in bits:
			if b.air < 0.09:
				b.v = speed + (b.v - speed) * exp(-dt * 9.0)
				b.w = spin + (b.w - spin) * exp(-dt * 9.0)
	_quiet = 0.0 if push > 1.6 or w1.length() * feel > 0.35 or landed else _quiet + dt
	_rest(dt)


func _step(t: Transform3D, pv: Vector3, pw: Vector3, dt: float, crowd: float) -> void:
	var off := 1.0 - feel
	if off > 0.0:                                             # carried along without feeling it
		for b in bits:
			if b.air < 0.06:
				var q := b.at.origin - t.origin
				b.v += (pv + pw.cross(q) - _pv - _pw.cross(q)) * off
	if keeps:
		var before := now.affine_inverse()
		for b in bits:
			var l := before * b.at.origin
			b.far = sqrt(l.x * l.x + l.z * l.z)
	_pv = pv
	_pw = pw
	now = t
	var inv := t.affine_inverse()
	var up := t.basis.y
	var mu := lerpf(DRY, SLIP, oil)
	for b in bits:
		if b.glued:
			b.at = t * b.hold
			b.v = pv + pw.cross(b.at.origin - t.origin)
			b.w = pw
			b.air = 0.0
			b.under = false
			continue
		b.v.y -= G * dt
		b.swims = false
		if pool and pool.ml > 25.0 and b.air < 0.5:
			_float(b, inv, pv, pw, dt)
		var p := b.at.origin + b.v * dt
		var turn := b.w.length()
		var bs := b.at.basis
		if turn > 0.01:
			bs = Basis(b.w / turn, turn * dt) * bs
		b.air += dt
		var l := inv * p
		var r := sqrt(l.x * l.x + l.z * l.z)
		if r < brim.x + 0.004 and l.y > -0.03 and l.y < brim.y + 0.06:
			var g := ground(r)
			var s := _slope(r) if r < brim.x else 0.0
			var nl := Vector3(-s * l.x / maxf(r, 0.0001), 1.0, -s * l.z / maxf(r, 0.0001)).normalized()
			var n := t.basis * nl
			var far := reach(bs, b.half, n) * (0.98 if s < 0.2 else 0.9)
			var deep := far - (l.y - g.x) * nl.y
			if deep > 0.0:
				var hit := b.air
				p += n * minf(deep, 0.02) * (0.5 if deep < 0.004 else 0.9)
				var vs := pv + pw.cross(p - t.origin)
				var rel := b.v - vs
				var into := rel.dot(n)
				var push := 0.0
				if into < 0.0:
					push = -into * (1.0 + (0.22 if into < -0.35 else 0.0))
					b.v += n * push
					if hit > 0.07 and into < -0.25:
						b.flew = hit
						landed.append(b)
				var along := rel - n * into
				var slide := along.length()
				if slide > 0.0001:
					var brake := minf(slide, mu * b.slick * maxf(push, G * dt * 0.7))
					b.v -= along / slide * brake
				# it topples onto the nearest side, and turns with the bend of the wall as it slides up there
				b.air = 0.0
				b.under = false
				_topple(b, bs, n, pw, dt, along)
		b.at = Transform3D(bs, p)
	if crowd > 0.0:
		for b in bits:
			if b.flat > 0.017 and b.air < 0.06 and not b.glued:
				_edges(b, t, inv)
		_crowd(up, crowd)
		for k: Array in blades:
			for b in bits:
				_shove(b, k[0], k[1], crowd)
		for b in bits:
			if b.glued:                                       # whatever pushes it, it stays
				b.at = t * b.hold
				b.v = pv + pw.cross(b.at.origin - t.origin)
				b.w = pw
	if keeps and t.basis.y.y > 0.93:
		for b in bits:
			if not b.glued:
				_stop(b, inv)
	for b in bits:
		if b.air > LEFT and b.air - dt <= LEFT:               # it has just left the iron
			var fast := (b.v - pv * Vector3(1, 0, 1)).dot(Vector3.UP)
			if guided and fast > 0.55 and b.v.y > pv.y - 0.05:
				_aim(b)
				flown.append(b)


## Here it ends: no piece gets further out than the rim, whoever pushes it. What came down half beside it slides in. What flies is left alone
func _stop(b: Bit, inv: Transform3D) -> void:
	var l := inv * b.at.origin
	if l.y > brim.y + b.flat + 0.02 or l.y < -0.03:
		return
	var r := sqrt(l.x * l.x + l.z * l.z)
	var over := r - maxf(maxf(0.0, stop.x - b.flat * 1.06), b.far - stop.y)
	if over <= 0.0:
		return
	var away := now.basis * Vector3(l.x / r, 0, l.z / r)
	b.at.origin -= away * over
	var goes := (b.v - _pv).dot(away)
	if goes > 0.0:
		b.v -= away * goes


## deep oil carries it, and holds it back
func _float(b: Bit, inv: Transform3D, pv: Vector3, pw: Vector3, dt: float) -> void:
	var l := inv * b.at.origin
	var r := sqrt(l.x * l.x + l.z * l.z)
	if r > brim.x:
		return
	var deep := pool.depth(l.x, l.z)
	if deep < 0.004:
		return
	var tall := maxf(_tall(b, now.basis.y), 0.002)
	var under := clampf((ground(r).x + deep - (l.y - tall)) / (tall * 2.0), 0.0, 1.0)
	if under <= 0.0:
		return
	b.swims = deep > tall * 1.3 and under > 0.3
	b.v.y += G * b.light * under * dt
	var with := pv + pw.cross(b.at.origin - now.origin)
	b.v += (with - b.v) * (1.0 - exp(-dt * 5.0 * under))
	b.w += (pw - b.w) * (1.0 - exp(-dt * 7.0 * under))
	if b.swims:
		if b.air > 0.1 and b.v.y - with.y < -0.2:             # a splash
			b.flew = b.air
			landed.append(b)
		b.air = minf(b.air, 0.02)
		b.under = false


## A slice is wide: its edges must not stick through the wall of the pan either. They push it up and inwards, and turn it
func _edges(b: Bit, t: Transform3D, inv: Transform3D) -> void:
	var bs := inv.basis * b.at.basis
	var l := inv * b.at.origin
	var far := sqrt(l.x * l.x + l.z * l.z)
	if far < 0.02:
		return
	# the point of it that reaches furthest out and down, half a lentil, half a box
	var d := Vector3(l.x / far, -1.0, l.z / far)
	var x := d.dot(bs.x) * b.half.x
	var y := d.dot(bs.y) * b.half.y
	var z := d.dot(bs.z) * b.half.z
	var arm := (bs.x * b.half.x * x + bs.y * b.half.y * y + bs.z * b.half.z * z) / maxf(sqrt(x * x + y * y + z * z), 0.0001)
	arm = arm.lerp(bs.x * b.half.x * signf(x) + bs.y * b.half.y * signf(y) + bs.z * b.half.z * signf(z), 0.5)      # half slices have corners
	var e := l + arm
	var r := sqrt(e.x * e.x + e.z * e.z)
	if r > brim.x and e.y > brim.y - 0.002:                   # over the rim: it may
		return
	var deepest := ground(r).x - e.y
	if deepest <= 0.0005:
		return
	deepest = minf(deepest, 0.012)
	var out_l := Vector3(l.x + arm.x, 0, l.z + arm.z).normalized()
	var push := t.basis * (Vector3.UP * 0.55 - out_l * 0.45)
	b.at.origin += push * deepest * 0.85
	var a_w := t.basis * arm
	b.at.basis = Basis((a_w.cross(t.basis.y)).normalized(), minf(0.10, deepest / maxf(a_w.length(), 0.01) * 0.35)) * b.at.basis
	b.lean = (b.lean - t.basis * out_l * deepest * 14.0).limit_length(0.8)
	var into := (b.v - _pv).dot(push)
	if into < 0.0:
		b.v -= push * into


const BLADE := Vector2(0.040, 0.046)     # half the size of a turner's blade
const SHOVES := 0.65             # metres a second: faster than this it goes over a piece instead of flinging it over the rim

## the turner comes along: it gets under the edge of a piece and pushes it ahead
func _shove(b: Bit, at: Transform3D, v: Vector3, dt: float) -> void:
	if b.wet or b.over_blade > 0.0 or b.air > 0.06:
		return
	var way := v - _pv
	way -= now.basis.y * way.dot(now.basis.y)
	var fast := way.length()
	var l := at.affine_inverse() * b.at.origin
	var hx := BLADE.x + b.flat * 0.72
	var hz := BLADE.y + b.flat * 0.72
	if absf(l.x) > hx or absf(l.z) > hz or l.y > 0.030 + b.tall or fast < 0.02:
		return
	way /= fast
	fast = minf(fast, SHOVES)
	var w := at.basis.inverse() * way
	var out_x := (hx - l.x * signf(w.x)) / absf(w.x) if absf(w.x) > 0.05 else INF
	var out_z := (hz - l.z * signf(w.z)) / absf(w.z) if absf(w.z) > 0.05 else INF
	var far := minf(out_x, out_z)
	if far <= 0.0:
		return
	if b.stuck > 0.0:                                         # it loosens what sticks
		b.stuck = maxf(0.0, b.stuck - dt * (2.0 + fast * 14.0))
		b.glued = b.stuck > GLUED
		if b.glued:
			return
	b.at.origin += way * minf(far, fast * dt * 1.15 + 0.0015)
	var along := (b.v - _pv).dot(way)
	if along < fast:
		b.v += way * (fast - along)
	b.v += now.basis.y * 0.03
	# its edge goes up on the blade
	b.lean = (b.lean + way * 0.10 * minf(1.0, fast * 4.0)).limit_length(0.45)
	b.calm = 0.0


## a turner goes under it and turns its wrist: up it goes, and over. `axis`: what it turns round
func turn_over(b: Bit, axis: Vector3, up := 1.15) -> void:
	wake()
	b.stuck = 0.0
	b.glued = false
	axis = _long_way(b, axis)
	var fast := lerpf(up * 0.92, up * 1.12, smoothstep(0.02, 0.05, b.flat))
	if up > 1.0:                                              # a wide one has to go higher, or it stands on its edge halfway and falls back
		var wide := reach(b.at.basis, b.half, axis.cross(now.basis.y).normalized())
		fast = clampf(sqrt(2.0 * G * (wide + 0.012)), fast, 1.9)
	b.v = speed + Vector3.UP * fast
	b.w = axis * PI * G / (2.0 * b.v.y)
	b.at.origin += now.basis.y * 0.004
	b.over_blade = 0.5


## The turner goes for these: it slides under the others on its way instead of pushing them along, and what lies against them or half on them
## gives way a little, or there would be no room to turn over in
func make_room(ids: PackedInt32Array) -> void:
	for o in bits:
		if o.id in ids:
			continue
		o.over_blade = maxf(o.over_blade, 0.35)
		if o.glued or o.wet or o.flat < 0.017:
			continue
		for id in ids:
			var b := find(id)
			if b == null or b.flat < 0.017:
				continue
			var d := o.at.origin - b.at.origin
			d -= now.basis.y * d.dot(now.basis.y)
			var room := (o.flat + b.flat) * 0.95 - d.length()
			if room > 0.0 and d.length() > 0.001:
				o.v += d.normalized() * minf(sqrt(2.0 * SLIP * G * room), 0.55)
				break


## what is long is turned round its long side, whoever turns it: a fish, a leg, a steak on its bone
func _long_way(b: Bit, axis: Vector3) -> Vector3:
	var i := b.side % 3
	var one := (i + 1) % 3
	var two := (i + 2) % 3
	var is_long := one if b.half[one] > b.half[two] else two
	if b.half[is_long] < b.half[one + two - is_long] * 1.3:
		return axis.normalized()
	var a := _axis(b.at.basis, is_long)
	return a if a.dot(axis) >= 0.0 else -a


## what lies here, from the middle out
func around(p: Vector3, far: float) -> Array[Bit]:
	var out_: Array[Bit] = []
	for b in bits:
		var d := (now.affine_inverse() * (b.at.origin - p + now.origin)) * Vector3(1, 0, 1)
		if d.length() < far + b.flat * 0.6:
			out_.append(b)
	out_.sort_custom(func(a: Bit, b: Bit) -> bool: return a.at.origin.distance_squared_to(p) < b.at.origin.distance_squared_to(p))
	return out_


## which of the six sides wants to be down, on ground that looks towards n
static func _side_down(b: Bit, bs: Basis, n: Vector3) -> int:
	var least := minf(b.half.x, minf(b.half.y, b.half.z))
	var best := 0.0
	var k := 1
	for i in 3:
		var d := _axis(bs, i).dot(n)
		var much := absf(d) * pow(least / maxf(b.half[i], 0.001), 0.85)      # flat things would rather lie flat
		if b.half[i] == least:
			much = maxf(much, 0.33)                           # and no slice stands on its edge, however straight it came down
		if much > best:
			best = much
			k = i + (3 if d > 0.0 else 0)
	return k


## and how it gets there
func _topple(b: Bit, bs: Basis, n: Vector3, pw: Vector3, dt: float, along: Vector3) -> void:
	var least := minf(b.half.x, minf(b.half.y, b.half.z))
	b.side = _side_down(b, bs, n)
	var a := _axis(bs, b.side % 3) * (-1.0 if b.side < 3 else 1.0)
	var want := (n + b.lean).normalized()
	var turn := a.cross(want)
	var o := 34.0 if b.half.length() < 0.03 else 24.0          # small ones are down in no time
	var rel := b.w - pw
	rel += turn * (o * o) * dt
	rel *= exp(-1.7 * o * dt)
	var twist := rel.dot(n)
	rel -= n * twist * (1.0 - exp(-9.0 * dt))
	b.w = pw + rel
	b.lean *= exp(-14.0 * dt)
	var stubby := smoothstep(0.55, 0.9, least / maxf(b.flat, 0.001))
	if stubby > 0.0 and along.length() > 0.12:                   # and something round rolls
		b.w += n.cross(along) / maxf(least, 0.006) * stubby * (1.0 - exp(-10.0 * dt)) * 0.35


## Up it goes. It comes down where the pan is, and what is big and lies alone turns over just once
func _aim(b: Bit) -> void:
	var up := minf(b.v.y, 3.4)
	var t := maxf(0.05, 2.0 * up / G)
	var goal := Vector3(home.x, 0, home.z)
	var from := Vector3(b.at.origin.x, 0, b.at.origin.z)
	var flat := Vector3(b.v.x, 0, b.v.z)
	var end := from + flat * t - goal
	var room := maxf(0.02, wall[1][0] - b.flat * 0.75)
	var wild := smoothstep(2.35, 3.1, up)                       # too hard: it flies where it wants
	b.wild = wild > 0.35
	var close := end.limit_length(room * (0.55 + 0.45 * _rng.randf()))
	end = end.lerp(close, kind * (1.0 - 0.75 * wild))
	b.v = (goal + end - from) / t + Vector3.UP * up
	var w := b.w
	var fast := w.length()
	if fast < 2.0:
		w = now.basis.x * 5.0
		fast = 5.0
	var big := smoothstep(0.022, 0.034, b.flat)
	fast = minf(fast, lerpf(26.0, 12.0, big))
	var turns := fast * t / PI
	var whole := maxf(1.0, 1.0 + 2.0 * roundf((turns - 1.0) * 0.5))      # an odd number of halves lands on the other side
	turns = lerpf(turns, whole, kind * lerpf(0.25, 0.92, big))
	b.w = w.normalized() * turns * PI / t + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()) * lerpf(2.5, 0.35, big)


# ---------------------------------------------------------------- pieces among each other

## They make room for each other. Flat ones slide on top of each other, that is how a heap comes about
func _crowd(up: Vector3, dt: float) -> void:
	var n := bits.size()
	if n < 2:
		return
	_full = 0.0
	for b in bits:
		_full += b.flat * b.flat / (plain * plain)
	var cells := {}
	var org := now.origin
	var bx := now.basis.x
	var bz := now.basis.z
	for i in n:
		bits[i].tall = _tall(bits[i], up)
		var d := bits[i].at.origin - org
		var c := Vector2i(floori(d.dot(bx) / CELL), floori(d.dot(bz) / CELL))
		if cells.has(c):
			cells[c].append(i)
		else:
			cells[c] = [i]
	for c: Vector2i in cells:
		var here: Array = cells[c]
		for i in here.size():
			for j in range(i + 1, here.size()):
				_apart(bits[here[i]], bits[here[j]], up, dt)
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
			var there: Variant = cells.get(c + o)
			if there != null:
				for i: int in here:
					for j: int in there:
						_apart(bits[i], bits[j], up, dt)


func _apart(a: Bit, b: Bit, up: Vector3, dt: float) -> void:
	if a.wet or b.wet:
		return
	var d := b.at.origin - a.at.origin
	var wide := (a.flat + b.flat) * 0.92
	if absf(d.x) > wide or absf(d.z) > wide or absf(d.y) > wide:
		return
	var y := d.dot(up)
	var side := d - up * y
	var x := side.length()
	if x > wide:
		return
	var tall := (a.tall + b.tall) * 0.96
	var ways := side / x if x > 0.0005 else now.basis.x.rotated(up, float(a.id * 7 + b.id) * 1.3)
	var broad := (reach(a.at.basis, a.half, ways) + reach(b.at.basis, b.half, ways)) * 0.92
	if x > broad or absf(y) > tall:
		return
	var climb := tall * sqrt(maxf(0.0, 1.0 - (x / broad) * (x / broad))) - absf(y)      # as if both were lentils
	var part := broad * sqrt(maxf(0.0, 1.0 - (y / tall) * (y / tall))) - x
	if climb <= 0.0 or part <= 0.0:
		return
	if a.slick < 1.0 or b.slick < 1.0:                    # butter gives way, it never pushes the food about
		var one := a if a.slick < 1.0 else b
		one.at.origin += (ways if one == b else -ways) * minf(part, 0.004) * 0.35
		return
	var free := a.air > 0.06 and b.air > 0.06
	if a.loose > 0.5 and b.loose > 0.5 and not free and _full < 1.35:      # chips fill the gaps instead of making a heap
		var m := minf(part, 0.006) * 0.11
		a.at.origin -= ways * m
		b.at.origin += ways * m
	elif climb < part * 0.8 and not free:
		var top := b if y > 0.0 or y == 0.0 and b.id > a.id else a
		var low := a if top == b else b
		var over := up if top == b else -up
		top.at.origin += up * minf(climb, 0.006) * 0.45
		var into := (top.v - low.v).dot(up)
		if into < 0.0:
			if top.air > 0.07 and into < -0.3:
				top.flew = top.air
				landed.append(top)
			top.v -= up * into
			var rub := (top.v - low.v).slide(up)
			var brake := rub * (1.0 - exp(-7.0 * dt * 60.0 * 0.05)) * 0.5
			top.v -= brake
			low.v += brake * 0.5
		top.air = minf(top.air, low.air)                       # held up only as far as the one below is
		top.under = true
		# it leans over the edge of what is under it
		top.lean = (top.lean + (ways if over == up else -ways) * 0.55 * x / broad * minf(1.0, tall / (broad * 0.7))).limit_length(0.5)
		_topple(top, top.at.basis, up, spin, dt, Vector3.ZERO)
		# and slides off slowly if it hangs over far
		top.at.origin += (ways if top == b else -ways) * minf(part, 0.004) * 0.06
	else:
		var m := minf(part, 0.006) * (0.30 if not free else 0.12)
		a.at.origin -= ways * m
		b.at.origin += ways * m
		var closing := (b.v - a.v).dot(ways)
		if closing < 0.0:
			var e := ways * closing * 0.5 * (0.9 if not free else 0.5)
			a.v += e
			b.v -= e


# ---------------------------------------------------------------- lying still, falling out

func _rest(dt: float) -> void:
	var all := true
	var fast := 0.0
	var inv := now.affine_inverse()
	var tipped := now.basis.y.y < 0.90
	for i in range(bits.size() - 1, -1, -1):
		var b := bits[i]
		if not b.at.is_finite():                              # never seen, but it must not stay
			b.at = now * Transform3D(Basis(), Vector3(0, 0.03, 0))
			b.v = Vector3.ZERO
			b.w = Vector3.ZERO
		b.at.basis = b.at.basis.orthonormalized()
		var l := inv * b.at.origin
		var r := Vector2(l.x, l.z).length()
		var beside := r > brim.x + b.flat * 0.25
		if beside and not tipped and not b.wild and kind > 0.0 and l.y > 0.0 and l.y < brim.y + 0.03 and r < brim.x + 0.06 and bits.size() <= FULL:
			b.at.origin -= now.basis * Vector3(l.x, 0, l.z) / r * (r - brim.x + 0.004)      # it teeters on the rim, and drops in
			b.at.origin.y = maxf(b.at.origin.y, now.origin.y + brim.y)
			b.v = speed - now.basis * Vector3(l.x, 0, l.z) / r * 0.25
			beside = false
		if beside and (l.y < brim.y + 0.03 or tipped) or l.y < -0.05 or tipped and l.y > brim.y + 0.05 and b.v.y < speed.y:
			out.append(b)
			bits.remove_at(i)
			all = false
			continue
		var rel := b.v - speed - spin.cross(b.at.origin - now.origin)
		fast = maxf(fast, rel.length() if b.air < 0.09 else 1.0)
		var slow := b.air < 0.05 and rel.length() < 0.035 and (b.w - spin).length() < 0.5
		b.calm = b.calm + dt if slow else 0.0
		if b.calm < 0.22:
			all = false
	all = all or _quiet > 0.9 and fast < 0.14 or _idle > 1.9 and fast < 0.6                 # a heap never quite finds its peace by itself
	if all and (speed.length() * feel < 0.05 and spin.length() * feel < 0.08):
		awake = false
		for b in bits:
			b.rests = true
			b.v = Vector3.ZERO
			b.w = Vector3.ZERO
			b.seat = inv * b.at
