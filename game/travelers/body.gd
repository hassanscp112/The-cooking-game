class_name Body
extends Node3D
## How a traveler carries itself: walks along a way without its feet sliding, turns on the spot by stepping, sits down, looks at things,
## and holds things with its hands. What it does and why is decided in traveler.gd; this only makes it look like somebody with weight.

signal there                               # came to the end of its way
signal stepped(foot: int, hard: float)     # a sole comes down
signal sat                                 # and the rest of it, on its seat

const STANCE := 0.62                       # part of a stride a foot stays on the ground when it walks,
const TROT := 0.42                         # and when it trots
const OUT := 0.20                          # toes point out a little
const BEHIND := 0.36                       # what the first traveler sits on is so far behind its feet; the others: see `behind`
const LEG := 0.686                         # the first traveler's legs, to which walking was tuned

var puppet: Puppet
var ground := Callable()                   # Vector3 -> height
var pace := 0.92                           # metres a second when it walks in its own time
var tired := 1.0                           # how bent it walks

# its measures, read from its bones
var wide := 0.115                          # feet apart, from the middle
var behind := BEHIND
var twist := 0.0                           # its shoulders are so far round, radians: a cloak goes with them
var log_under := {}                         # the log it sits on, a and b its ends, r its thickness: for the cloak that hangs over it
var ball := Vector3(0, 0.035, -0.135)      # the ball of the foot seen from the ankle's foot point
var heel := Vector3(0, 0.0, 0.065)
var legs := 1.0                            # how long its legs are against the first one's
var arms_out := 0.20                       # hanging arms: how far from the body

# where it is
var spot := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var hurry := 1.0                           # so much faster than its own pace, as long as it has a good way to go
var want_yaw := 0.0
var _turn_speed := 0.0
var _way: Curve3D
var _gone := 0.0
var _phase := 0.0
var _high := 0.0                           # smoothed ground under it

# feet, in the world
var _sole: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _sole_yaw: Array[float] = [0.0, 0.0]
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _from_yaw: Array[float] = [0.0, 0.0]
var _step: Array[float] = [-1.0, -1.0]                  # -1 stands, 0..1 on its way
var _pitch: Array[float] = [0.0, 0.0]
var _lift: Array[float] = [0.0, 0.0]
var _toes: Array[float] = [0.0, 0.0]
var _step_time := 0.24
var _jump := -1.0                                        # -1 stands on the ground, 0..1 in the air
var _jump_high := 0.0
var _up := 0.0

# posture: every value follows its goal like something with weight
var _back := Soft.new(Vector3.ZERO, 1.7, 0.52)
var _sway := Soft.new(Vector3.ZERO, 2.2, 0.6)
var _head := Soft.new(Vector3.ZERO, 1.8, 0.56)       # pitch, yaw, roll in its own space
var _shrug := Soft.new(Vector2.ZERO, 2.2, 0.45)
var _swing := Soft.new(Vector2.ZERO, 1.6, 0.42)       # hanging arms
var lean := Vector3.ZERO                   # what the acting adds: x forward, y turn, z to its right
var gives := 0.0                          # and so much to its right it leans out of somebody's way
var shift := Vector3.ZERO                  # hips
var stoop := 0.0                           # a very tall one bends its knees so much under the cart's roof, metres
var bows := 0.0                            # and so much for somebody small at its hand, wherever it walks
var _bowed := 0.0
var shrug := Vector2.ZERO
var tilt := Vector3.ZERO                   # head on top of where it looks: x up, y left, z to its shoulder
var look := Callable()                     # gives a point in the world to look at; without it the head just goes along
var breath := 1.0
var _t := 0.0

# sitting
var seat := 0.0                            # height of what it sits on
var bottom := 0.115                        # hips above that
var lap := 0.14                            # hands above the knees
var reaching := false                      # its hands are at something that doesn't come closer
var _stretch := 0.0
var sitting := 0.0                         # 0 stands, 1 sits
var _sit_way := 0.0                        # direction: 1 down, -1 up
var _sit_time := 1.5
var _drop := Soft.new(0.0, 2.2, 0.35)      # the last bit it falls onto the seat

# a small one: the log is too high for its legs, and so is the counter
const NEARER := 0.17                       # hanging at an edge it is so much nearer to it, metres
var dangles := false                       # they hang down from its seat, and swing
var swings := 1.0                          # so wildly, 0 not at all
var climb := 0.0                           # pulls itself up so high, metres; 0 lets go again
var raised := 0.0                          # so high it is now
var led := Callable()                      # how fast it has to go to stay beside somebody, instead of its own pace
var _top := 0.3
var _falls := 0.0
var _kicks := 0.0
var _swinging := 1.0
var _swung := 0.0

# kneeling
const KNEE := 0.070                        # a knee joint above the ground it kneels on
const TUCKED := -1.25                      # a foot behind it stands on its toes, radians
var kneeling := 0.0                        # 0 stands, 1 on both knees
var _kneel_way := 0.0
var _kneel_time := 1.0

# hands
var hands: Array[Way] = [Way.new(), Way.new()]
var close := Vector2(0.35, 0.35)
var _close := Soft.new(Vector2(0.35, 0.35), 2.0, 0.9)
var before_hands := Callable()             # called with the time that passed, once the shoulders are where they will be


func setup(skeleton: Skeleton3D) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(skeleton)
	puppet = Puppet.new(skeleton)
	puppet.clothes = Clothes.new(self)
	var foot := puppet.rest[puppet.at.foot_R]
	var toe := puppet.rest[puppet.at.toe_R]
	legs = puppet.tall_leg / LEG
	wide = puppet.rest[puppet.at.thigh_R].x * 1.095
	behind = 1.04 * puppet.rest[puppet.at.thigh_R].distance_to(puppet.rest[puppet.at.knee_R])
	ball = Vector3(0, toe.y, toe.z - foot.z - 0.010)
	heel = Vector3(0, 0, (foot.z - toe.z) * 0.52)
	for s in 2:
		hands[s].jump(hang.bind(s))


var far_off := false             # so far away that nobody sees more of it than where it is: then it isn't worked out how it stands there


func stand_at(p: Vector3, facing: float) -> void:
	spot = Vector3(p.x, 0, p.z)
	yaw = facing
	want_yaw = facing
	_way = null
	speed = 0.0
	_high = _ground(spot)
	if far_off:
		position = Vector3(spot.x, _high, spot.z)
		return
	for s in 2:
		_sole[s] = _home(s, yaw)
		_sole_yaw[s] = yaw - Puppet.SIGN[s] * OUT
		_step[s] = -1.0
	for s in 2:
		hands[s].jump(hang.bind(s))
	frame(0.0)


# ------------------------------------------------------------ where to go

func _ground(p: Vector3) -> float:
	return ground.call(p) if ground.is_valid() else 0.0


static func dir(a: float) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))


static func yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


## walks through these points and turns to `facing` at the end (INF: stays the way it came)
func walk(points: Array, facing := INF) -> void:
	var list := corners(points)
	take_way(rounded(list) if list.size() > 1 else null, facing)


## from here through these points, without those it stands on already
func corners(points: Array) -> Array:
	var list := [spot]
	for p: Vector3 in points:
		if Vector2(p.x - list[-1].x, p.z - list[-1].z).length() > 0.12:
			list.append(Vector3(p.x, 0, p.z))
	return list


## With its corners rounded off, `soft` of the usual. `first`, `last`: this piece of it stays as straight as it is
func rounded(list: Array, soft := 1.0, first := false, last := false) -> Curve3D:
	var out := Curve3D.new()
	out.bake_interval = 0.08
	for i in list.size():
		var before: Vector3 = list[maxi(i - 1, 0)]
		var after: Vector3 = list[mini(i + 1, list.size() - 1)]
		var d := (after - before) * 0.5
		var a := d.limit_length((list[i] - before).length()) * 0.36 * soft
		var b := d.limit_length((after - list[i]).length()) * 0.36 * soft
		if i == 1 and first:                                     # here it turns round
			a = (list[i] - before) * 0.3
			b = (after - list[i]).normalized() * minf(0.3, b.length())
		if i == list.size() - 2 and last and not (i == 1 and first):
			b = (after - list[i]) * 0.3
			a = b.normalized() * minf(0.3, a.length())
		out.add_point(list[i], -a, b)
	return out


## along this line, as rounded() makes it. null: it is there already. For so many metres, `backwards`, it goes on looking where it looks now
func take_way(way: Curve3D, facing: float, backwards := 0.0) -> void:
	_facing_after = facing
	_backwards = backwards
	_facing_back = want_yaw
	var on := _way != null and speed > 0.1                       # goes on walking, only another way
	_way = way
	if way == null:
		want_yaw = facing if facing != INF else yaw
		_done.call_deferred()
		return
	if not on:
		_phase = STANCE
	_gone = 0.0


var _facing_after := INF
var _backwards := 0.0
var _facing_back := 0.0
const TURN_ROOM := 0.3                         # metres in which somebody turns round who starts off in another direction


func _done() -> void:
	there.emit()


func walking() -> bool:
	return _way != null


func left_to_go() -> float:
	return _way.get_baked_length() - _gone if _way else 0.0


func stop() -> void:
	if _way:
		var end := minf(_gone + 0.45 * speed * speed + 0.1, _way.get_baked_length())
		var short := Curve3D.new()
		for i in 9:
			short.add_point(_way.sample_baked(lerpf(_gone, end, i / 8.0)))
		_way = short
		_backwards = maxf(0.0, _backwards - _gone)
		_gone = 0.0
		_facing_after = INF


func _heading(d: float) -> float:
	var l := _way.get_baked_length()
	var a := _way.sample_baked(clampf(d - 0.10, 0.0, l))
	var b := _way.sample_baked(clampf(d + 0.10, 0.0, l))
	return yaw_to(b - a) if a.distance_squared_to(b) > 1e-6 else yaw


## the same, but it may be going backwards there
func _looks(at: float, more: float) -> float:
	return _facing_back if at < _backwards else _heading(at + more)


func _home(s: int, a: float) -> Vector3:
	var r := Vector3(cos(a), 0, -sin(a))
	return spot + r * Puppet.SIGN[s] * wide * (1.0 + 0.45 * sitting) - dir(a) * 0.01


## how fast it goes by itself when it has so far to go
func top_speed(left: float) -> float:
	return pace * lerpf(1.0, hurry, smoothstep(1.5, 5.0, left))


## how fast it may go right now, however fast it wants to
func _at_most(fast: float) -> float:
	return fast


func _travel(dt: float) -> void:
	if _way:
		var left := _way.get_baked_length() - _gone              # (left_to_go() also counts what somebody still waits for, see Traveler)
		var top := _at_most(led.call() if led.is_valid() else top_speed(left))
		var want := minf(top, sqrt(maxf(0.0, 2.0 * 1.6 * left)) + 0.05)
		if _gone < _backwards:
			want = minf(want, sqrt(4.0 * (_backwards - _gone)) + 0.25)
		speed = move_toward(speed, want, dt * (3.2 if want > speed else 4.0) * (2.0 if led.is_valid() else 1.0))
		# somebody who starts off in another direction turns first
		var off := absf(angle_difference(yaw, _looks(_gone, 0.25)))
		if off > 0.9 and _gone < _backwards + TURN_ROOM:
			speed = minf(speed, 0.25)
		_gone += speed * dt
		var q := _way.sample_baked(_gone)
		spot = Vector3(q.x, 0, q.z)
		want_yaw = _looks(_gone, 0.22)
		if left <= 0.015:
			_way = null
			if _facing_after != INF:
				want_yaw = _facing_after
			there.emit()
	else:
		speed = move_toward(speed, 0.0, dt * 4.0)
	_face_round(dt)


func _face_round(dt: float) -> void:
	var d := angle_difference(yaw, want_yaw)
	var quick := (3.6 if _way else 3.2) * turns_round()
	_turn_speed = move_toward(_turn_speed, clampf(d * 5.5, -quick, quick), dt * 16.0)
	yaw += _turn_speed * dt
	_high = lerpf(_high, _ground(spot), 1.0 - exp(-7.0 * dt)) if dt > 0.0 else _ground(spot)


## so much its shoulders turn with its steps and its look
func twists() -> float:
	return 1.0


## how quickly it turns, 1: as quickly as anybody by itself
func turns_round() -> float:
	return 1.0


## where it is when it has gone so much further, and which way it looks there
func _foot_goes(far: float) -> Array:
	var at := minf(_gone + far, _way.get_baked_length())
	return [_way.sample_baked(at), _looks(at, 0.0)]


func turned() -> bool:
	return absf(angle_difference(yaw, want_yaw)) < 0.06 and _step[0] < 0.0 and _step[1] < 0.0


# ------------------------------------------------------------ feet

func _walk_feet(dt: float) -> void:
	var stride := (0.50 + 0.42 * speed / sqrt(legs)) * legs                # long legs: longer steps, not quicker ones
	var down := lerpf(STANCE, TROT, smoothstep(1.3, 2.4, speed))
	_phase = fposmod(_phase + dt * speed / stride, 1.0)
	var firm := clampf(speed / 0.8, 0.25, 1.0)
	for s in 2:
		var q := fposmod(_phase + 0.5 * s, 1.0)
		if q < down:
			if _step[s] >= 0.0:
				_step[s] = -1.0
				stepped.emit(s, firm)
			var u := q / down
			var want := 0.30 * (1.0 - u / 0.14) if u < 0.14 else (-0.80 * pow((u - 0.60) / 0.40, 1.5) if u > 0.60 else 0.0)
			_pitch[s] = lerpf(_pitch[s], want * firm, 1.0 - exp(-30.0 * dt))
			_toes[s] = maxf(0.0, -_pitch[s])
			_lift[s] = 0.0
		else:
			if _step[s] < 0.0:
				_from[s] = _sole[s]
				_from_yaw[s] = _sole_yaw[s]
			var t := (q - down) / (1.0 - down)
			_step[s] = t
			var there_ := _foot_goes((1.0 - q + down * 0.5) * stride)
			var a: float = there_[1]
			var c: Vector3 = there_[0]
			var r := Vector3(cos(a), 0, -sin(a))
			var to := Vector3(c.x, 0, c.z) + r * Puppet.SIGN[s] * wide * 0.72
			var e := t * t * (3.0 - 2.0 * t)
			_sole[s] = _from[s].lerp(to, e)
			_sole[s].y = 0.0
			_sole_yaw[s] = lerp_angle(_from_yaw[s], a - Puppet.SIGN[s] * OUT * 0.8, e)
			_lift[s] = (0.085 * sin(PI * pow(t, 0.8)) + (0.02 + 0.05 * smoothstep(1.2, 2.4, speed)) * sin(PI * t) * sin(PI * t)) * firm * minf(1.0, 0.35 + 0.65 * legs)
			var want := lerpf(-0.80, -0.25, smoothstep(0.0, 0.45, t)) if t < 0.45 else lerpf(-0.25, 0.30, smoothstep(0.45, 0.95, t))
			_pitch[s] = lerpf(_pitch[s], want * firm, 1.0 - exp(-24.0 * dt))
			_toes[s] = maxf(0.0, -_pitch[s]) * (1.0 - smoothstep(0.0, 0.5, t))


func _stand_feet(dt: float) -> void:
	for s in 2:
		if _step[s] >= 0.0:
			_step[s] = minf(1.0, _step[s] + dt / _step_time)
			var t: float = _step[s]
			var e := t * t * (3.0 - 2.0 * t)
			var aim := yaw + clampf(angle_difference(yaw, want_yaw), -0.55, 0.55)
			_sole[s] = _from[s].lerp(_home(s, aim), e)
			_sole[s].y = 0.0
			_sole_yaw[s] = lerp_angle(_from_yaw[s], aim - Puppet.SIGN[s] * OUT, e)
			_lift[s] = 0.055 * sin(PI * t) * minf(1.0, 0.35 + 0.65 * legs)
			_pitch[s] = -0.42 * sin(PI * pow(t, 0.6)) * (1.0 - t)
			_toes[s] = maxf(0.0, -_pitch[s]) * 0.7
			if t >= 1.0:
				_step[s] = -1.0
				stepped.emit(s, 0.45)
		else:
			_pitch[s] = move_toward(_pitch[s], 0.0, dt * 3.5)
			_toes[s] = maxf(0.0, -_pitch[s])
			_lift[s] = 0.0
	if _step[0] >= 0.0 or _step[1] >= 0.0 or (sitting > 0.05 and _sit_way == 0.0):
		return
	var worst := -1
	var most := 1.0
	for s in 2:
		var off: float = Vector2(_sole[s].x - _home(s, yaw).x, _sole[s].z - _home(s, yaw).z).length() / 0.06
		off = maxf(off, absf(angle_difference(_sole_yaw[s], yaw - Puppet.SIGN[s] * OUT)) / 0.42)
		if off > most:
			most = off
			worst = s
	if worst >= 0:
		_from[worst] = _sole[worst]
		_from_yaw[worst] = _sole_yaw[worst]
		_step[worst] = 0.0


## both feet off the ground
func jump(high: float) -> void:
	if _jump < 0.0 and _way == null and sitting == 0.0 and raised == 0.0:
		_jump = 0.0
		_jump_high = high


func _fly(dt: float) -> void:
	if _jump < 0.0:
		return
	_jump += dt / (2.0 * sqrt(2.0 * _jump_high / 7.0))
	_up = 4.0 * _jump_high * _jump * (1.0 - _jump)
	if _jump >= 1.0 or _way:
		_jump = -1.0
		_up = 0.0
		for s in 2:
			stepped.emit(s, 1.0)


## a small step in place, for somebody who can't stand still
func shuffle(s: int) -> void:
	if _step[0] < 0.0 and _step[1] < 0.0 and _way == null and not is_down() and raised == 0.0:
		_from[s] = _sole[s]
		_from_yaw[s] = _sole_yaw[s]
		_step[s] = 0.0


func _set_feet() -> void:
	var inv := global_transform.affine_inverse() if is_inside_tree() else transform.affine_inverse()
	var turn_in := inv.basis
	for s in 2:
		var g := _ground(_sole[s])
		var flat := Basis(Vector3.UP, _sole_yaw[s])
		var ankle := Vector3(0, puppet.ankle, 0)
		var th: float = _pitch[s] - (0.55 * _up / _jump_high if _up > 0.0 else 0.0)
		var pivot := ball if th < 0.0 else heel
		var b := flat * Basis(Vector3.RIGHT, th)
		var p: Vector3 = Vector3(_sole[s].x, g + _lift[s] + _up, _sole[s].z) + flat * pivot + b * (ankle - pivot)
		puppet.foot[s] = Transform3D(turn_in * b, inv * p)
		puppet.toe[s] = _toes[s]


# ------------------------------------------------------------ sitting

## sits down on something `high` above the ground, half a step behind its feet
func sit(high: float, secs := 0.85) -> void:
	seat = high
	_sit_way = 1.0
	_sit_time = secs


func rise(secs := 0.75) -> void:
	_sit_way = -1.0
	_sit_time = secs


func _sit(dt: float) -> void:
	if _sit_way == 0.0:
		return
	var before := sitting
	sitting = clampf(sitting + _sit_way * dt / _sit_time, 0.0, 1.0)
	if _sit_way > 0.0 and before < 0.86 and sitting >= 0.86:
		_drop.speed = -0.70                                      # the last bit is a fall
		sat.emit()
	if sitting == 0.0 or sitting == 1.0:
		_sit_way = 0.0


# ------------------------------------------------------------ kneeling

## one knee, then the other
func kneel(secs := 1.0) -> void:
	_kneel_way = 1.0
	_kneel_time = secs


func unkneel(secs := 0.85) -> void:
	_kneel_way = -1.0
	_kneel_time = secs


func is_down() -> bool:
	return sitting > 0.0 or kneeling > 0.0


func _kneel(dt: float) -> void:
	if _kneel_way == 0.0:
		return
	var before := kneeling
	kneeling = clampf(kneeling + _kneel_way * dt / _kneel_time, 0.0, 1.0)
	if _kneel_way > 0.0 and before < 0.55 and kneeling >= 0.55:
		stepped.emit(0, 0.8)
	if kneeling == 0.0 or kneeling == 1.0:
		if _kneel_way > 0.0:
			stepped.emit(1, 0.8)
		_kneel_way = 0.0


## the hips' height on both knees, and where the ankle of leg s is then: the shin on the ground, the foot on its toes
func _on_knees(s: int) -> Array:
	var side: String = Puppet.SIDES[s]
	var hip: Vector3 = puppet.rest[puppet.at["thigh_" + side]]
	var knee: Vector3 = puppet.rest[puppet.at["knee_" + side]]
	var thigh := hip.distance_to(knee)
	var shin := knee.distance_to(puppet.rest[puppet.at["foot_" + side]])
	var ahead := 0.20 * thigh
	var b := Basis(Vector3.RIGHT, TUCKED)
	var high := ball.y + (b * (Vector3(0, puppet.ankle, 0) - ball)).y
	var back := sqrt(maxf(0.01, shin * shin - (high - KNEE) * (high - KNEE)))
	return [KNEE + sqrt(thigh * thigh - ahead * ahead) + puppet.rest[puppet.at.hips].y - hip.y,
			Transform3D(b, Vector3(Puppet.SIGN[s] * wide * 1.15, high, puppet.rest[puppet.at.hips].z - ahead + back))]


func _kneeling_feet() -> void:
	for s in 2:
		var e := smoothstep(0.0, 0.50, kneeling) if s == 0 else smoothstep(0.50, 1.0, kneeling)
		var to: Transform3D = _on_knees(s)[1]
		to.origin.y += _ground(spot + Basis(Vector3.UP, yaw) * to.origin) - position.y
		puppet.foot[s] = Transform3D(puppet.foot[s].basis.orthonormalized().slerp(to.basis, e), puppet.foot[s].origin.lerp(to.origin, e) + Vector3(0, 0.05 * sin(PI * e), 0))
		puppet.toe[s] = lerpf(puppet.toe[s], -TUCKED * 0.92, e)


# ------------------------------------------------------------ legs in the air

## up at an edge, by its arms: quickly at first; and down again it simply falls
func _climb(dt: float) -> void:
	if climb > 0.0:
		_top = climb
	if raised < climb:
		raised = minf(climb, raised + dt * (0.25 + (climb - raised) * 8.0))
		_falls = 0.0
		_kicks = 1.0
	elif raised > climb:
		_falls += 9.0 * dt
		raised = maxf(climb, raised - _falls * dt)
		if raised == 0.0:
			_falls = 0.0
			_sway.speed = Vector3(0, -0.9, 0)                            # into its knees
			for s in 2:
				_sole[s] = _home(s, yaw)
				stepped.emit(s, 0.8)
	_kicks = move_toward(_kicks, 0.35, dt * 0.7)


## The ankles of legs that don't reach the ground. `sits`: from the knees, over the edge of its seat; or straight down, kicking
func _in_the_air(hip: Vector3, turn: Basis, much: float, sits: bool) -> void:
	for s in 2:
		var side: String = Puppet.SIDES[s]
		var knee: Vector3 = puppet.rest[puppet.at["knee_" + side]]
		var from: Vector3 = hip + turn * (puppet.rest[puppet.at["thigh_" + side]] - puppet.rest[puppet.at.hips])
		var thigh := knee.distance_to(puppet.rest[puppet.at["thigh_" + side]])
		var shin := knee.distance_to(puppet.rest[puppet.at["foot_" + side]])
		var a := 0.0
		var to := from
		if sits:
			a = 0.34 + _swinging * (0.36 * sin(_swung + PI * s) + 0.08 * sin(_swung * 0.31))      # only forward: behind them is the log
			to += Vector3(Puppet.SIGN[s] * 0.012, -0.10 * thigh, -0.985 * thigh) + Vector3(0, -cos(a), -sin(a)) * shin
		else:
			a = -0.22 + _kicks * 0.55 * sin(_t * 15.0 + PI * s)
			to += Vector3(0, -cos(a), -sin(a)) * (thigh + shin) * 0.95
		var b := Basis(Vector3.RIGHT, a - 0.45)
		puppet.foot[s] = Transform3D(puppet.foot[s].basis.orthonormalized().slerp(b, much), puppet.foot[s].origin.lerp(to, much))
		puppet.toe[s] = lerpf(puppet.toe[s], 0.0, much)


# ------------------------------------------------------------ everything together

func frame(dt: float) -> void:
	_t += dt
	_travel(dt)
	_climb(dt)
	position = Vector3(spot.x, _high, spot.z) + dir(yaw) * NEARER * smoothstep(0.35, 0.95, raised / _top)
	rotation = Vector3(0, yaw, 0)
	if _way:
		_walk_feet(dt)
	else:
		_stand_feet(dt)
	_sit(dt)
	_kneel(dt)
	_fly(dt)
	_set_feet()
	if kneeling > 0.0:
		_kneeling_feet()
	var firm := clampf(speed / 0.8, 0.0, 1.0)
	var ph := TAU * _phase

	# hips
	var bob := -(0.022 + 0.008 * smoothstep(0.8, 2.2, speed)) * cos(2.0 * (ph - 0.38)) * firm
	var over := 0.0                                              # stands on both feet, or leans over the one that carries
	if _way:
		over = 0.030 * sin(ph - 0.38) * firm
	else:
		for s in 2:
			if _step[s] >= 0.0:
				over = -Puppet.SIGN[s] * 0.045 * sin(PI * _step[s])
	var low_roof := stoop * (1.0 - smoothstep(1.65, 2.20, absf(spot.z))) * (1.0 - smoothstep(2.3, 2.8, absf(spot.x)))
	_bowed = move_toward(_bowed, bows, dt * 0.30)
	low_roof = maxf(low_roof, _bowed)
	var h := Vector3(over, bob - 0.018 - 0.012 * tired - low_roof, 0) + shift
	h = _sway.follow(h, dt) if dt > 0.0 else h
	if firm > 0.0:
		h.y = lerpf(h.y, bob - 0.018 - 0.012 * tired - low_roof + shift.y, firm)    # the bounce of a step must not lag
	var hip_rest: Vector3 = puppet.rest[puppet.at.hips]
	var hip := hip_rest + h + Vector3(0, _up, 0)
	var e := sitting * sitting * (3.0 - 2.0 * sitting)
	var bend := 0.0
	if sitting > 0.0:
		var down := smoothstep(0.12, 1.0, sitting)
		var low := Vector3(h.x * 0.4, seat + bottom, behind)
		hip = Vector3(lerpf(hip.x, low.x, e), lerpf(hip.y, low.y, down) + _drop.follow(0.0, dt), lerpf(hip.z, low.z, smoothstep(0.0, 0.85, sitting)))
		bend = 0.85 * sin(PI * clampf(sitting * 1.05, 0.0, 1.0)) * (1.0 - 0.25 * sitting)
		if dangles:                                                  # hops up backwards
			hip.y = lerpf(hip_rest.y + h.y, low.y, smoothstep(0.0, 0.7, sitting)) + 0.09 * sin(PI * sitting) + float(_drop.now) * 0.5
			bend *= 0.35
	if kneeling > 0.0:
		hip.y = lerpf(hip.y, float(_on_knees(0)[0]) + h.y * 0.4, smoothstep(0.10, 0.75, kneeling))
		bend += 0.30 * sin(PI * kneeling)
	var turn := Basis.from_euler(Vector3(-0.05 * firm - 0.45 * bend + 0.12 * e, 0.11 * cos(ph) * firm, 0.045 * sin(ph - 0.38) * firm))
	hip.y += raised
	var hangs := maxf(smoothstep(0.10, 0.40, sitting) if dangles else 0.0, smoothstep(0.0, 0.08, raised))
	hip.y = lerpf(minf(hip.y, _highest(hip, turn)), hip.y, hangs)
	if hangs > 0.0:
		_swinging = move_toward(_swinging, swings, dt * 1.5)
		_swung += dt * (2.2 + 2.6 * _swinging)
		_in_the_air(hip, turn, hangs, raised <= 0.0)
	puppet.hips = Transform3D(turn, hip)

	# back and shoulders
	var air := sin(_t * TAU * 0.23) * breath
	var want := Vector3(-(0.05 + 0.12 * tired + 0.09 * firm + 0.10 * e) - lean.x - _stretch, lean.y - 0.20 * cos(ph - 0.35) * firm * twists(), -lean.z - gives - 0.035 * sin(ph - 0.38) * firm)
	var b: Vector3 = _back.follow(want, dt) if dt > 0.0 else want
	puppet.back = b + Vector3(0.014 * air - 0.55 * bend, 0, 0)
	var sh: Vector2 = _shrug.follow(shrug, dt)
	puppet.shrug = [sh.x * puppet.small + 0.005 * air, sh.y * puppet.small + 0.005 * air]

	# head
	var gaze := Vector3(-0.10 * tired - 0.05 * firm, 0, 0)
	if look.is_valid():
		var p: Variant = look.call()
		if p is Vector3:
			gaze = _towards(p, "head")
			var most := looks_round()
			gaze.y = clampf(gaze.y, -most, most)
	gaze += tilt + Vector3(0.012 * air, 0.05 * cos(ph) * firm, 0)
	var g: Vector3 = _head.follow(gaze, dt) if dt > 0.0 else gaze
	puppet.neck = Basis(Vector3.UP, g.y) * Basis(Vector3.RIGHT, g.x) * Basis(Vector3.BACK, g.z)
	puppet.back.y += g.y * 0.22 * twists()                       # the shoulders come round with the look

	# hands
	_swing.follow(Vector2(cos(ph + PI), cos(ph)) * (0.42 + 0.12 * smoothstep(1.2, 2.4, speed)) * firm, dt)
	var c: Vector2 = _close.follow(close, dt)
	puppet.close = [clampf(c.x, 0.0, 1.0), clampf(c.y, 0.0, 1.0)]
	puppet.trunk()                                               # the hands need to know where the shoulders are now
	if before_hands.is_valid():
		before_hands.call(dt)
	for s in 2:
		puppet.hand[s] = hands[s].frame(dt)
	_bend_over(dt)
	puppet.limbs(dt)


## so far its head turns after something, radians
func looks_round() -> float:
	return 1.25


## how a head has to turn to look at a place in the world
func _towards(p: Vector3, bone: String) -> Vector3:
	var d: Vector3 = (transform.affine_inverse() * p) - (puppet.joint(bone) + Vector3(0, 0.08, 0))
	return Vector3(clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.85, 0.5), clampf(atan2(-d.x, -d.z), -1.25, 1.25), 0)


## arms too short for what the hands are at: the back helps, as much as it takes
func _bend_over(dt: float) -> void:
	if not reaching:
		_stretch = move_toward(_stretch, 0.0, dt * 0.6)
		return
	var short := -1.0
	for s in 2:
		short = maxf(short, puppet.hand[s].origin.distance_to(arm_root(s)) - puppet.arm_length() * 0.985)
	_stretch = clampf(_stretch + maxf(short, -0.05) * dt * 34.0, 0.0, 0.7)


## the hips can't be higher than the legs are long
func _highest(hip: Vector3, turn: Basis) -> float:
	var out := 9.0
	for s in 2:
		var joint: Vector3 = hip + turn * (puppet.rest[puppet.at["thigh_" + Puppet.SIDES[s]]] - puppet.rest[puppet.at.hips])
		var f: Vector3 = puppet.foot[s].origin
		var flat := Vector2(joint.x - f.x, joint.z - f.z).length()
		var l := puppet.tall_leg * 0.992
		out = minf(out, f.y + sqrt(maxf(0.01, l * l - flat * flat)) + hip.y - joint.y)
	return out


# ------------------------------------------------------------ goals for hands

func arm_root(s: int) -> Vector3:
	return puppet.joint("arm_" + Puppet.SIDES[s])


## the wrist at `p`, fingers along `along`, palm towards `palm`, all in its own space
func grip(s: int, p: Vector3, along: Vector3, palm: Vector3) -> Transform3D:
	return Transform3D(puppet.wrist(s, along, palm), p)


## an arm that just hangs, and swings when it walks
func hang(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var a: float = (_swing.now as Vector2)[s]
	var l := puppet.arm_length()
	var chest := puppet.turn[puppet.at.chest] if puppet else Basis()
	var side := Basis(Vector3.UP, chest.get_euler().y)
	var d := side * Vector3(k * arms_out, -0.95, -sin(a) - 0.10).normalized()
	return grip(s, arm_root(s) + d * l * (0.965 - 0.05 * maxf(0.0, sin(a))), side * Vector3(k * 0.04, -1, -0.12 - 0.9 * maxf(0.0, sin(a))), side * Vector3(-k, 0, 0.35))


## hand on its own thigh, while it kneels
func on_thigh(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var p := puppet.joint("thigh_" + Puppet.SIDES[s]).lerp(puppet.joint("knee_" + Puppet.SIDES[s]), 0.45)
	return grip(s, p + Vector3(k * 0.02, 0.09, 0.0) * puppet.small + Vector3(0, 0, -lap * 0.95), Vector3(-k * 0.25, -1.0, -0.15), Vector3(0, -0.15, 1))


## hand on its own knee, while it sits
func on_knee(s: int) -> Transform3D:
	var k: float = Puppet.SIGN[s]
	var p := puppet.joint("knee_" + Puppet.SIDES[s])
	return grip(s, p + Vector3(k * 0.02 * puppet.small, lap, 0.095 * puppet.small), Vector3(-k * 0.22, -0.32, -1), Vector3(-k * 0.15, -1, 0.2))
