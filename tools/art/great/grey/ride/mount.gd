extends RefCounted
## The horse: how it is steered, and how it finds its way round trunks, walls and deep water. The numbers are those of the game (ride/ride.gd)

const TROT := 5.4
const GALLOP := 10.5
const BACKS := 1.4
const TURN := 2.1
const ASIDE := 9.0
const PUSH := 4.6
const STOP := 3.4
const BRAKE := 7.5
const EAGER := 4.5
const NIMBLE := 7.0
const SHOULDERS := 0.65
const LOOKS := 8.5                                            # so far ahead it sees what stands in its way, metres,
const ROUND := [0.14, 0.28, 0.45, 0.65, 0.90, 1.2, 1.6, 2.2]      # and so far it turns aside for it, radians
const WADES := 0.9                                            # deeper than that it doesn't go
const STEEP := 0.95                                           # and no steeper than that

var land: RefCounted
var at := Vector2.ZERO                                        # on the land
var yaw := 0.0
var v := 0.0
var turning := 0.0
var _push := 0.0
var _trunks := PackedVector3Array()
var _asked := Vector2.INF
var stuck := 0.0
var _steps_back := 0.0                                        # its nose is against something: so long it still steps back
var means := 0.0                                              # where the rider wants to go. Round a tree it leaves that way, and comes back to it
var _stand := 0.0                                            # how high it stands now


func ahead(a := yaw) -> Vector2:
	return Vector2(-sin(a), -cos(a))


## so much room is there, less than 0: something stands here
func room(p: Vector2) -> float:
	if _asked.distance_squared_to(p) > 320.0:
		_asked = at
		_stand = land.floor_at(at.x, at.y)
		_trunks = land.trunks(at.x, at.y, 20.0)
	var r: float = minf(land.walls(p.x, p.y), 50.0)             # never endless: one takes the difference of two
	for t in _trunks:
		r = minf(r, Vector2(t.x - p.x, t.y - p.y).length() - t.z)
	var d: Array = land.deck(p.x, p.y)
	if d:
		if absf(d[0] - _stand) > 0.8 and p.distance_squared_to(at) < 9.0:      # one comes onto a bridge at its ends, not over the rail
			return -1.0
		return minf(r, 2.15 - d[1])                              # the rail
	if land.deep(p.x, p.y) > WADES:
		return -1.0
	return r


## how far it comes if it turns aside by `off` from where it looks, as sharply as it can, and then goes straight
func _free(off: float, far: float, rate: float) -> float:
	var p := at + ahead() * 0.8
	var a := yaw
	var to := yaw + off
	var d := 0.0
	while d < far:
		var s := 0.5
		a = move_toward(a, to, rate * s)
		p += ahead(a) * s
		d += s
		if room(p) < SHOULDERS + 0.08:
			return d - s
	return far


func step(keys: Vector2, fast: bool, whoa: bool, dt: float) -> void:
	var want := 0.0
	var brake := STOP
	if keys.y < -0.3:
		want = GALLOP if fast else TROT
	elif keys.y > 0.3:
		if v < 0.05:
			want = -BACKS
		brake = BRAKE
	elif whoa:
		brake = BRAKE
	_asked = at
	_trunks = land.trunks(at.x, at.y, 18.0)
	_stand = land.floor_at(at.x, at.y)
	var most := minf(TURN, ASIDE / maxf(absf(v), 0.1))
	var turn := -keys.x * most
	var up := _rise(at, ahead())
	if want > 0.0 and up > 0.25:                                # uphill it gets slower
		want *= clampf(1.0 - (up - 0.25) * 1.2, 0.3, 1.0)
	if keys.x != 0.0 or want <= 0.0:
		means = yaw
	elif absf(angle_difference(yaw, means)) > 1.3:              # so far aside that it is a new way
		means = yaw + 1.3 * signf(angle_difference(yaw, means))
	if want > 0.0:
		var q := maxf(absf(v), 1.6)
		var rate := minf(TURN, ASIDE / q) / q                    # radians a metre
		var aim := angle_difference(yaw, means) if keys.x == 0.0 else clampf(-keys.x * most * 0.45, -0.9, 0.9)
		var far := maxf(LOOKS, v * v / (1.2 * BRAKE) + 2.5)
		var got := _free(aim, far, rate)
		var to := aim
		if got < far:
			var cost := far - got
			for e: float in ROUND:
				for side: float in [1.0, -1.0]:
					var r := _free(aim + e * side, far, rate)
					var c := far - r + e * 2.2 + (0.5 if side * turning < -0.1 else 0.0)      # and it doesn't dither between left and right
					if c < cost - 0.01:
						cost = c
						got = r
						to = aim + e * side
				if cost < e * 2.2 + 1.0:                          # all that is wider costs more
					break
		if got < far or keys.x == 0.0:
			turn = clampf(to * 4.0, -most, most)
		if got < far:
			var may := maxf(1.3 if got > 0.4 else 0.0, sqrt(2.0 * BRAKE * 0.6 * maxf(0.0, got - 0.4)))
			if may < want:
				want = may
				brake = BRAKE
			if got < 0.5:                                         # right before it: turn on the spot
				turn = most * (signf(to) if to != 0.0 else 1.0)
	if keys.y < -0.3 and absf(v) < 0.3:
		stuck += dt
		if stuck > 0.35:
			stuck = 0.0
			_steps_back = 0.9
	elif _steps_back <= 0.0:
		stuck = 0.0
	if _steps_back > 0.0:
		_steps_back = 0.0 if keys.y >= -0.3 else _steps_back - dt
		want = -BACKS
		brake = BRAKE
	turning += (turn - turning) * (1.0 - exp(-NIMBLE * dt))
	if absf(turning) < 0.01 and turn == 0.0:
		turning = 0.0
	var was := v
	_push += ((want - v) * EAGER * EAGER - 2.0 * EAGER * _push) * minf(dt, 0.05)
	_push = clampf(_push, -brake, PUSH if want >= 0.0 else 1.5)
	v += _push * dt
	if was * v < 0.0 or want == 0.0 and absf(v) < 0.06:
		v = 0.0
		_push = 0.0
	_goes(dt)


func _rise(p: Vector2, d: Vector2) -> float:
	return (land.floor_at(p.x + d.x * 0.7, p.y + d.y * 0.7) - land.floor_at(p.x - d.x * 0.7, p.y - d.y * 0.7)) / 1.4


func _tight(p: Vector2, a: float) -> float:
	var r := INF
	for z: float in [0.80, 0.0, -0.70]:
		r = minf(r, room(p + ahead(a) * z))
	return r - SHOULDERS


func _goes(dt: float) -> void:
	var p := at
	var a := yaw
	yaw = wrapf(yaw + turning * dt, -PI, PI)
	var d := ahead()
	at += d * v * dt
	if v == 0.0 and turning == 0.0:
		return
	var before := _tight(p, a)
	var now := _tight(at, yaw)
	if now < 0.0:
		for n in 3:
			for z: float in [0.80, 0.0, -0.70]:
				var q := at + d * z
				var r := room(q) - SHOULDERS
				if r < 0.0:
					var o := Vector2(room(q + Vector2(0.06, 0)) - room(q - Vector2(0.06, 0)), room(q + Vector2(0, 0.06)) - room(q - Vector2(0, 0.06)))
					if o.length() > 0.001:
						at += o.normalized() * minf(-r, (absf(v) * 0.6 + 1.0) * dt)
		now = _tight(at, yaw)
		if absf(v) > 0.3:
			v = signf(v) * minf(absf(v), maxf(0.0, (at - p).dot(d) * signf(v)) / dt + 0.2)
	var way := (at - p).normalized()
	if now < -0.05 and now < before - 0.0001 or v != 0.0 and _rise(at, way) > STEEP:
		at = p
		yaw = a if now < -0.05 else yaw
		v = 0.0
		_push = 0.0


func stands(p: Vector2, a: float) -> void:
	at = p
	yaw = a
	means = a
	v = 0.0
	turning = 0.0
	_push = 0.0
