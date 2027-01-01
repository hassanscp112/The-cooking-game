class_name Runner
extends Body
## How friends see a cook move: quick legs, leaning a little into turns, arms that swing, a jump with the arms up and pedalling feet, a soft
## landing, and a wobble when somebody bumps into them. Everything comes from what the cook tells anyway (head, place, yaw, pitch, air): how fast
## it runs, turns, brakes or slides is worked out here, so it fits whatever speeds core/stride.gd has.
## The game only calls wear, follow, shoulder and shoved (and threw, caught). A hand that holds or does something is never touched.

const EYES := 1.64                         # above the ground, when it stands straight
const RUNS := 2.6                          # metres a second: from here on it is a run,
const FLAT_OUT := 5.6                      # and here it runs as hard as it can
const FUNK := 0.45                         # how much it tips, nods, sways and squashes. 1 was the first try, Hassan: "a bit too much funky"
const BENDS := 0.36                        # how far a cook bends over the table, see Cook.LEAN

var cook: Cook
var feet := Vector3.ZERO                   # between its feet, on the ground
var air := 0.0                             # how high above it
var _soles := 0.0                          # how high its feet are, so that a log under them counts as ground
var going := Vector3.ZERO                  # metres a second, along the ground
var _gaze := Vector2.ZERO                  # yaw and pitch of the eyes
var _over := 0.0                           # metres it bends forward
var _pull := Vector3.ZERO                  # how it speeds up, brakes and is pulled into a turn
var _rise := 0.0
var _skid := 0.0                           # 1: slides on its heels
var _quick := 0.0                          # how fast it ran a moment ago
var _pedal := 0.0
var _wild := [0.0, 0.0]                    # how much of each arm does what it likes
var _tips := Soft.new(Vector2.ZERO, 1.9, 0.62)            # the whole cook tips over: x to its right, y forward
var _knocked := Soft.new(Vector2.ZERO, 1.35, 0.34)        # the same from a shove
var _squash := Soft.new(0.0, 2.9, 0.42)                   # shorter and wider, or longer and thinner
var _bob := Soft.new(Vector2.ZERO, 2.3, 0.48)             # the head lags behind and nods
var _spin := Soft.new(0.0, 2.2, 0.35)                     # the shoulders after a throw
var _down := 0.0                           # 1: it sits on the ground, its legs straight out, see Cook.sit
var _deep := 0.0                           # metres its head is lower than bending over a table brings it: it goes down on its haunches for what lies on the ground
var _new := true
var _nods := 0.0                           # 1: it chews


## puts the body on a friend's cook
static func wear(who: Cook, seat: int) -> Runner:
	var r := Runner.new()
	r.name = "Runner"
	r.cook = who
	r.top_level = true
	who.add_child(r)
	var kind := "cook_%d" % (seat % 4)
	r.setup(Figure.build(kind))
	r.ground = func(p: Vector3) -> float:
		var h := Clearing.bed(Vector2(p.x, p.z))
		return h if r._soles < h + 0.08 else who.kitchen.ground_for(Vector2(p.x, p.z), r._soles)      # looking for logs takes time: only when it is up there, or in deep water
	r.puppet.clothes.fit(Figure.of(kind, "back"), Figure.of(kind, "skirt"), Figure.of(kind, "thigh"))
	Mirror.shows(r)                                                        # it wades through the pond
	r._step_time = 0.17
	r.tired = 0.0
	return r


## once a frame, after the cook knows where it is
func follow(dt: float) -> void:
	if dt <= 0.0:
		return
	_nods = move_toward(_nods, 1.0 if cook.chews > 0.0 else 0.0, dt * 8.0)
	puppet.knees = 0.22
	puppet.clothes.lets = 0.12
	if cook.rides:
		_straddle(cook.sits.call(), dt)
		return
	if cook.sits.is_valid() and cook.on_log:
		_perch(cook.sits.call(), dt)
		return
	if cook.sits.is_valid():
		_ride(cook.sits.call(), dt)
		return
	sitting = 0.0
	log_under = {}
	twist = 0.0
	_down = move_toward(_down, 1.0 if cook._sits > 0.0 else 0.0, dt * (5.0 if cook._sits > 0.0 else 2.6))
	_soles = cook.head.y - EYES + 0.05 + 0.80 * _down + _deep
	var high := _ground(Vector3(cook.head.x, 0, cook.head.z))
	var was_air := air
	# read off its head, which never jumps from one height to another; what it tells about being in the air only settles small doubts
	var over_it := cook.head.y - EYES - high if _down == 0.0 else 0.0
	air = maxf(0.0, over_it) if cook.air > 0.02 or over_it > 0.12 else 0.0
	# bending over the table takes the head forward and a little down: the feet stay where they are
	_over = lerpf(_over, clampf(-over_it / 0.12, 0.0, BENDS), 1.0 - exp(-12.0 * dt))
	_deep = lerpf(_deep, clampf(-over_it - 0.12, 0.0, 1.05) if _down == 0.0 and cook.air <= 0.02 else 0.0, 1.0 - exp(-10.0 * dt))
	var at := Vector3(cook.head.x, 0, cook.head.z) - dir(cook.yaw) * (_over + _crouch().z)
	if _new or at.distance_to(feet) > 1.6:
		if _new:
			sitting = 0.0                                                  # out of the wheelbarrow
		_new = false
		feet = at
		going = Vector3.ZERO
		_pull = Vector3.ZERO
		_gaze = Vector2(cook.yaw, cook.pitch)
		puppet.clothes.fresh = true
		stand_at(at, cook.yaw)
	var v := (at - feet) / dt
	feet = at
	var before := going
	going = going.lerp(v, 1.0 - exp(-16.0 * dt))
	_pull = _pull.lerp((going - before) / dt, 1.0 - exp(-14.0 * dt))
	_rise = lerpf(_rise, (air - was_air) / dt, 1.0 - exp(-30.0 * dt))
	if was_air > 0.03 and air <= 0.03:
		_landed(minf(_rise, -1.0))
	_gaze = Vector2(cook.yaw, cook.pitch)
	frame(dt)
	for n in 2:
		_arm(n, dt)


## it sits in the wheelbarrow and holds on to both sides: `on` is the place it sits on, looking ahead
func _ride(on: Transform3D, dt: float) -> void:
	_t += dt
	_new = true                                                            # when it gets out it begins anew
	transform = on
	yaw = on.basis.get_euler().y
	puppet.hips = Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.115, 0.0))
	var look := clampf(angle_difference(yaw, cook.yaw), -1.3, 1.3)
	puppet.back = Vector3(-0.10 + 0.02 * sin(_t * 2.0), look * 0.4, 0)
	puppet.shrug = [0.03, 0.03]
	puppet.neck = Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, clampf(cook.pitch * 0.75, -0.9, 0.6))
	puppet.bones.scale = Vector3.ONE
	sitting = 1.0                                                          # its skirt goes under it, not down through the boards
	puppet.trunk()
	for s in 2:
		puppet.foot[s] = Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(Puppet.SIGN[s] * 0.115, puppet.ankle + 0.045, -0.50))
		puppet.toe[s] = 0.0
		var h: Hand = cook.hands[s]
		if h.held == null and h.mood == "rest":
			var k: float = Puppet.SIGN[s]
			h.aim = on * Transform3D(_hand_turn(Vector3(k * 0.25, -0.75, -0.62), Vector3(-k, -0.2, 0)), Vector3(k * 0.315, 0.215, -0.08))
		puppet.hand[s] = Transform3D(Basis(), (transform * puppet.bones.transform).affine_inverse() * h.shown.origin)
		puppet.elbow[s] = Vector3(Puppet.SIGN[s] * 0.8, -0.5, 0.4)
	puppet.limbs(dt)


## It sits on a horse, a leg at each side, its feet in the stirrups or where those would be: `on` is the place on its back, looking ahead. See ride/ride.gd
func _straddle(on: Transform3D, dt: float) -> void:
	_t += dt
	_new = true                                                            # when it gets down it begins anew
	transform = on
	yaw = on.basis.get_euler().y
	spot = on.origin
	sitting = 0.0
	log_under = {}
	var ride: Ride = cook.rides
	var fast := clampf(absf(ride.v) / Ride.GALLOP, 0.0, 1.0)
	var look := clampf(angle_difference(yaw, cook.yaw), -1.35, 1.35)
	var leans := clampf(ride.turning * ride.v * 0.022, -0.16, 0.16)        # into the bend
	var bob: float = ride.back_moves()
	puppet.knees = 1.5
	puppet.clothes.lets = 0.12 + absf(ride.v) * dt
	puppet.hips = Transform3D(Basis(Vector3.UP, look * 0.06) * Basis(Vector3.RIGHT, -0.04 - 0.10 * fast) * Basis(Vector3.BACK, leans * 0.5), Vector3(0, bottom + bob * 0.5, 0.0))
	puppet.back = Vector3(-0.08 - 0.20 * fast - bob * 1.2 + 0.016 * sin(_t * 1.7), look * 0.38, leans * 0.5)
	twist = puppet.hips.basis.get_euler().y + puppet.back.y
	puppet.shrug = [0.0, 0.0]
	puppet.neck = Basis(Vector3.UP, look * 0.7) * Basis(Vector3.RIGHT, clampf(cook.pitch * 0.75, -0.9, 0.6) + _chew() + bob * 0.8)
	puppet.bones.scale = Vector3.ONE
	puppet.trunk()
	for s in 2:
		var k: float = Puppet.SIGN[s]
		var to := transform.affine_inverse() * ride.stirrup(k)
		puppet.foot[s] = Transform3D(to.basis * Basis(Vector3.UP, -k * 0.22), to.origin + to.basis * Vector3(0, puppet.ankle, 0.05))
		puppet.toe[s] = 0.0
		var h: Hand = cook.hands[s]
		if h.held == null and h.mood == "rest" and cook.lap.is_valid() and ride.sat():
			h.aim = cook.lap.call(k)
		puppet.hand[s] = Transform3D(Basis(), (transform * puppet.bones.transform).affine_inverse() * h.shown.origin)
		puppet.elbow[s] = Vector3(k * 0.45, -1.0, 0.25)
	puppet.limbs(dt)


## what chewing does to the head: radians up and down
func _chew() -> float:
	return 0.07 * _nods * sin(_t * 21.0)


## it sits on a log, feet on the ground before it, the cloak over the bark: `on` is the place on the bark, looking ahead. See yum/yum.gd
func _perch(on: Transform3D, dt: float) -> void:
	_t += dt
	_new = true                                                            # when it gets up it begins anew
	yaw = on.basis.get_euler().y
	var ahead := dir(yaw)
	var at := on.origin + ahead * behind
	var low := maxf(Clearing.high(Vector2(at.x, at.z)), on.origin.y - 0.56)      # on a high trunk the feet hang
	transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, low, at.z))
	spot = at
	seat = on.origin.y - low
	sitting = 1.0
	log_under = cook.on_log
	var look := clampf(angle_difference(yaw, cook.yaw), -1.35, 1.35)
	var across := 0.0                                                      # who hands something to a neighbour with the far arm turns their shoulders
	for s in 2:
		if cook.hands[s].held:
			var to := basis.inverse() * (cook.hands[s].shown.origin - at)
			across += clampf(-to.x * Puppet.SIGN[s] - 0.10, 0.0, 0.5) * Puppet.SIGN[s]
	puppet.hips = Transform3D(Basis(Vector3.UP, look * 0.12 + across * 0.4) * Basis(Vector3.RIGHT, 0.10), Vector3(0, seat + bottom, behind))
	puppet.back = Vector3(-0.13 + 0.016 * sin(_t * 1.7), clampf(look * 0.38 + across * 0.6, -0.65, 0.65), 0.02 * sin(_t * 0.8))
	twist = puppet.hips.basis.get_euler().y + puppet.back.y
	puppet.shrug = [0.0, 0.0]
	puppet.neck = Basis(Vector3.UP, look * 0.62) * Basis(Vector3.RIGHT, clampf(cook.pitch * 0.75, -0.9, 0.6) + _chew())
	puppet.bones.scale = Vector3.ONE
	puppet.trunk()
	for s in 2:
		var k: float = Puppet.SIGN[s]
		puppet.foot[s] = Transform3D(Basis(Vector3.UP, -k * OUT), Vector3(k * wide * 1.1, puppet.ankle, -0.03 if s == 0 else 0.05))
		puppet.toe[s] = 0.0
		var h: Hand = cook.hands[s]
		if h.held == null and h.mood == "rest":
			var knee := transform * puppet.bones.transform * on_knee(s).origin
			h.aim = Transform3D(_hand_turn(basis * Vector3(-k * 0.22, -0.32, -1), basis * Vector3(-k * 0.15, -1, 0.2)), knee)
			if cook.lap.is_valid():
				h.aim = cook.lap.call(k)
		puppet.hand[s] = Transform3D(Basis(), (transform * puppet.bones.transform).affine_inverse() * h.shown.origin)
		puppet.elbow[s] = Vector3(k * 0.45, -1.0, 0.05)
		if h.elbow != Vector3.ZERO:                                        # its own arms are not seen, only the cape lies on them: it goes part of the way with the arm one sees, or it slips off the shoulder
			var root: Vector3 = puppet.place[puppet.at["arm_" + Puppet.SIDES[s]]]
			var to := ((transform * puppet.bones.transform).affine_inverse() * h.elbow - root).normalized()
			var chest: Basis = puppet.turn[puppet.at.chest]
			var hangs := Vector3(k * 0.30, -0.95, 0.0)
			to = chest.inverse() * to
			to.z = minf(to.z, 0.0)                                        # nor behind it: there the tunic comes through
			var on_arm := hangs.lerp(to, lerpf(1.0, 0.55, smoothstep(0.3, 1.1, hangs.angle_to(to))))
			puppet.hand[s].origin = root + chest * on_arm.normalized() * puppet.arm_length() * 0.97
	puppet.limbs(dt)


## somebody ran into it: metres a second, in the world
func shoved(push: Vector3) -> void:
	var p := transform.basis.inverse() * push
	_knocked.speed += Vector2(p.x, -p.z) * 0.90
	_bob.speed -= Vector2(p.x, -p.z) * 1.6 * FUNK
	_squash.speed -= push.length() * 0.25 * FUNK
	for s in 2:
		if _step[s] < 0.0 and going.length() < 0.5:
			_from[s] = _sole[s]
			_from_yaw[s] = _sole_yaw[s]
			_step[s] = 0.0 if s == (0 if p.x > 0.0 else 1) else -1.0


func threw(hand: int) -> void:
	_spin.speed += Puppet.SIGN[hand] * 4.5
	_tips.speed += Vector2(0.0, 1.8) * FUNK


func caught(_hand: int) -> void:
	_tips.speed -= Vector2(0.0, 2.2) * FUNK
	_squash.speed -= 0.9 * FUNK


func _landed(fall: float) -> void:
	_squash.speed += fall * 1.05 * FUNK
	_bob.speed += Vector2(0.0, 2.2) * FUNK
	for s in 2:
		_sole[s] = _home(s, yaw)
		_sole[s].y = 0.0
		_step[s] = -1.0
		stepped.emit(s, 1.0)


## where an arm begins, in the world
func shoulder(side: float) -> Vector3:
	return transform * (puppet.bones.transform * arm_root(0 if side > 0.0 else 1))


# ------------------------------------------------------------ the whole body

func frame(dt: float) -> void:
	_t += dt
	speed = going.length()
	spot = feet
	var run := smoothstep(0.35, RUNS, speed)
	var flat_out := smoothstep(RUNS, FLAT_OUT, speed)
	var flying := smoothstep(0.02, 0.16, air)

	# the hips turn to where it runs, the eyes stay on what it looks at; backwards it runs backwards
	var side := angle_difference(_gaze.x, yaw_to(going)) if speed > 0.4 else 0.0
	if absf(side) > PI * 0.56:
		side -= PI * signf(side)
	want_yaw = _gaze.x + clampf(side, -1.0, 1.0) * run
	yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-(11.0 if run > 0.1 else 8.0) * dt)) if dt > 0.0 else want_yaw
	var on := _ground(spot) + air
	_high = lerpf(_high, on, 1.0 - exp(-14.0 * dt)) if dt > 0.0 and air == 0.0 else on
	position = Vector3(spot.x, _high, spot.z)
	rotation = Vector3(0, yaw, 0)
	var own := basis.inverse()
	var pull := own * _pull
	var along := own * going

	# feet
	var brakes := -_pull.dot(going.normalized()) if speed > 0.6 else 0.0
	_quick = maxf(speed, move_toward(_quick, speed, dt * 14.0))
	_skid = move_toward(_skid, smoothstep(12.0, 20.0, brakes) * smoothstep(4.3, 5.3, _quick) * smoothstep(0.8, 1.8, speed), dt * (12.0 if brakes > 12.0 else 6.0))      # only out of a sprint, stopped dead
	if air <= 0.03:
		if _skid > 0.35:
			_slide_feet(dt)
		elif speed > 0.35:
			_run_feet(dt)
		else:
			_stand_feet(dt)
	_set_feet()
	if _down > 0.0:
		_sit_down()
	_pedal += dt * lerpf(2.2, 3.4, flat_out)
	if flying > 0.0:
		_feet_in_air(flying, along)

	# it tips forward when it speeds up, backward when it brakes, and into every turn
	var lean_to := Vector2(clampf(pull.x * 0.022, -0.50, 0.50), clampf(-along.z * 0.042 - pull.z * 0.010, -0.42, 0.40)) * FUNK
	lean_to.y -= 0.20 * _skid
	var tips: Vector2 = _tips.follow(lean_to, dt)
	var knock: Vector2 = _knocked.follow(Vector2.ZERO, dt)
	knock = knock.limit_length(0.42)
	var all := Basis.from_euler(Vector3(-(tips.y + knock.y), 0, -(tips.x + knock.x)))
	var ph := TAU * _phase
	var beat := run * (1.0 - _skid) * (1.0 - flying)
	var sways := beat * FUNK

	# hips: up and down twice for every two steps, and swinging from side to side
	var hop := (0.022 + 0.014 * flat_out) * -cos(2.0 * ph - 0.9) * beat
	var rest_hip: Vector3 = puppet.rest[puppet.at.hips]
	var sink := 0.018 + 0.030 * run + 0.10 * _skid + 0.05 * absf(knock.x) + 0.10 * _over
	var h: Vector3 = _sway.follow(Vector3(_carry_over(), -sink, 0.42 * _over * 0.35), dt) if dt > 0.0 else Vector3(0, -sink, 0)
	var hip := all * (rest_hip + h) + Vector3(0, hop, 0)
	var turn := all * Basis.from_euler(Vector3(-0.06 * run, 0.14 * cos(ph) * beat, 0.11 * sin(ph - 0.4) * sways))
	if air <= 0.03:
		hip.y = clampf(_highest(hip, turn), minf(hip.y, rest_hip.y * lerpf(0.84, 0.62, _skid)), hip.y)      # a foot that is left behind comes off the ground
	var low := _crouch()
	hip += Vector3(0, -low.x, 0.30 * low.x)
	if _down > 0.0:
		hip = hip.lerp(Vector3(rest_hip.x, 0.17, rest_hip.z), _down)
		turn = Basis(Vector3.RIGHT, 0.30 * _down) * turn
	puppet.hips = Transform3D(turn, hip)

	# back: the shoulders turn against the hips, and stay with the eyes
	var glance := clampf(angle_difference(yaw, _gaze.x), -1.2, 1.2)
	var throws: float = _spin.follow(0.0, dt)
	var b: Vector3 = _back.follow(Vector3(-(0.03 + 0.08 * run + 0.09 * flat_out + 2.0 * _over) - low.y + 0.18 * _skid, glance * 0.55 - 0.20 * cos(ph) * beat + throws, -0.5 * knock.x - 0.09 * sin(ph) * sways), dt)
	puppet.back = b + Vector3(0.016 * sin(_t * 1.9) * (1.0 - run), 0, 0.02 * sin(_t * 0.9) * (1.0 - run))
	puppet.shrug = [0.03 * flat_out + 0.05 * flying, 0.03 * flat_out + 0.05 * flying]

	# the head: where it looks, plus a nod that comes too late
	var bob: Vector2 = _bob.follow(Vector2(-pull.x, pull.z) * 0.012 * FUNK, dt)
	bob = bob.limit_length(0.30)
	var g := Vector3(clampf(_gaze.y * 0.75, -0.9, 0.6) + _chew() - bob.y - 0.10 * sways * cos(2.0 * ph + 0.6), glance, -bob.x + 0.5 * knock.x + 0.12 * sin(ph + 0.5) * sways)
	puppet.neck = Basis(Vector3.UP, g.y) * Basis(Vector3.RIGHT, g.x) * Basis(Vector3.BACK, g.z)

	# longer on its way up, shorter when it comes down
	var q: float = _squash.follow(clampf(_rise * 0.030, -0.06, 0.10) * FUNK * flying - 0.02 * _skid, dt)
	q = clampf(q, -0.15, 0.08) + 0.018 * -cos(2.0 * ph - 0.9) * sways
	puppet.bones.scale = Vector3(1.0 - q * 0.55, 1.0 + q, 1.0 - q * 0.55)
	puppet.trunk()
	var inv := (transform * puppet.bones.transform).affine_inverse()
	for s in 2:                                                          # its own arms are not seen, the hands bring theirs; but the cape lies on them
		puppet.hand[s] = Transform3D(Basis(), inv * cook.hands[s].shown.origin)
		puppet.elbow[s] = puppet.turn[puppet.at.chest].inverse() * (inv.basis * (cook.facing() * Vector3(Puppet.SIGN[s] * 0.55, -1.0, 0.25)))
	puppet.limbs(dt)


## legs straight out, toes up
func _sit_down() -> void:
	for s in 2:
		var to := Transform3D(Basis(Vector3.UP, -Puppet.SIGN[s] * 0.25) * Basis(Vector3.RIGHT, 1.15), Vector3(Puppet.SIGN[s] * 0.20, 0.09, -0.70 * legs))
		var f: Transform3D = puppet.foot[s]
		puppet.foot[s] = Transform3D(Basis(f.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), _down)), f.origin.lerp(to.origin, _down) + Vector3.UP * 0.12 * sin(PI * _down))


## how it gets its head so low: metres the hips go down, radians the back bends for the rest, and metres the head is then before the feet
func _crouch() -> Vector3:
	if _deep < 0.002:
		return Vector3.ZERO
	var hip: float = puppet.rest[puppet.at.hips].y
	var sinks := minf(_deep * 0.80, hip - 0.28)
	var tall := EYES - hip
	var bends := acos(clampf(1.0 - (_deep - sinks) / tall, 0.15, 1.0))
	return Vector3(sinks, bends, maxf(0.0, tall * sin(bends) - 0.30 * sinks))


func _carry_over() -> float:
	var out := 0.0
	if speed <= 0.35:
		for s in 2:
			if _step[s] >= 0.0:
				out = -Puppet.SIGN[s] * 0.05 * sin(PI * _step[s])
	return out


# ------------------------------------------------------------ feet

## quick little steps: how far it gets with a right and a left one
func _stride() -> float:
	return (0.55 + 0.21 * speed) * legs


func _run_feet(dt: float) -> void:
	var stride := _stride()
	var down := lerpf(STANCE, 0.34, smoothstep(1.2, 4.5, speed))         # so long a foot stays on the ground
	var kick := smoothstep(1.2, FLAT_OUT, speed)
	_phase = fposmod(_phase + dt * speed / stride, 1.0)
	var cycle := stride / speed                                            # seconds
	for s in 2:
		var q := fposmod(_phase + 0.5 * s, 1.0)
		var home := _home(s, yaw)
		home = spot + (home - spot) * lerpf(1.0, 0.55, kick)               # the faster, the nearer to one line
		if q < down:
			if _step[s] >= 0.0:
				_step[s] = -1.0
				stepped.emit(s, 0.5 + 0.5 * kick)
			var u := q / down
			_sole[s] = home + (_sole[s] - home).limit_length(lerpf(0.42, 0.54, kick) * legs)
			_pitch[s] = lerpf(_pitch[s], -0.9 * smoothstep(0.5, 1.0, u), 1.0 - exp(-40.0 * dt))
			_toes[s] = maxf(0.0, -_pitch[s]) * 0.8
			_lift[s] = 0.0
			_sole_yaw[s] = yaw - Puppet.SIGN[s] * OUT * (1.0 - kick)
		else:
			if _step[s] < 0.0:
				_from[s] = _sole[s]
				_from_yaw[s] = _sole_yaw[s]
			var t := (q - down) / (1.0 - down)
			_step[s] = t
			var to := home + going * cycle * ((1.0 - q) + down * 0.5)
			to = home + (to - home).limit_length(0.72 * legs)
			_sole[s] = _from[s].lerp(to, t * t * (3.0 - 2.0 * t))
			_sole[s].y = 0.0
			_sole_yaw[s] = lerp_angle(_from_yaw[s], yaw + Puppet.SIGN[s] * 0.10 * kick, t)
			_lift[s] = (0.09 + 0.17 * kick) * sin(PI * pow(t, 0.75))       # the heels fly up behind it
			var tuck := lerpf(-0.9, -1.45, kick) * sin(PI * minf(t * 1.25, 1.0)) + 0.35 * smoothstep(0.72, 1.0, t)
			_pitch[s] = lerpf(_pitch[s], tuck, 1.0 - exp(-34.0 * dt))
			_toes[s] = 0.0


## both heels in the ground, a good way ahead of it
func _slide_feet(dt: float) -> void:
	var ahead := going.normalized() * 0.34 * legs
	for s in 2:
		var to := _home(s, yaw) + ahead * (1.0 if s == 0 else 0.72)
		_sole[s] = _sole[s].lerp(to, 1.0 - exp(-26.0 * dt))
		_sole[s].y = 0.0
		_sole_yaw[s] = lerp_angle(_sole_yaw[s], yaw - Puppet.SIGN[s] * 0.32, 1.0 - exp(-20.0 * dt))
		_step[s] = -1.0
		_lift[s] = move_toward(_lift[s], 0.0, dt * 2.5)
		_pitch[s] = lerpf(_pitch[s], 0.42, 1.0 - exp(-22.0 * dt))
		_toes[s] = 0.0


## off the ground the legs go on running, on nothing
func _feet_in_air(much: float, along: Vector3) -> void:
	var on := clampf(along.length() / 3.0, 0.25, 1.0)
	for s in 2:
		var a := TAU * (_pedal + 0.5 * s)
		var p := Vector3(Puppet.SIGN[s] * wide * 1.05, puppet.ankle + 0.15 + 0.12 * sin(a), 0.03 - 0.25 * on * cos(a)) * Vector3(1, legs, legs)
		var b := Basis(Vector3.RIGHT, -0.55 + 0.55 * sin(a + 0.8))
		puppet.foot[s] = Transform3D(Basis(puppet.foot[s].basis.get_rotation_quaternion().slerp(b.get_rotation_quaternion(), much)), puppet.foot[s].origin.lerp(p, much))
		puppet.toe[s] = lerpf(puppet.toe[s], 0.0, much)


# ------------------------------------------------------------ arms

## an empty arm nobody needs: hangs down, swings when it walks, pumps with a bent elbow when it runs, goes up in a jump, and round when it is shoved
func _arm(n: int, dt: float) -> void:
	var h: Hand = cook.hands[n]
	var free := h.held == null and h.mood == "rest"
	var knock := (_knocked.now as Vector2).length()
	_wild[n] = move_toward(_wild[n], 1.0, dt * 5.0) if free else 0.0
	if _wild[n] <= 0.001:
		return
	var k: float = Puppet.SIGN[n]
	var ph := TAU * (_phase + 0.5 * n)
	var pumps := smoothstep(1.6, FLAT_OUT, speed)
	# where the arm points, seen from the chest: out, up, back
	var goes := smoothstep(0.15, 1.2, speed)
	var swing := -cos(ph) * lerpf(0.55, 1.15, smoothstep(0.5, RUNS, speed)) * goes + 0.03 * sin(_t * 1.3 + n * 1.7) * (1.0 - goes)
	var d := Vector3(k * lerpf(0.24, 0.30, goes), -0.90, -swing - 0.10)
	var ahead := -cos(ph)                                                  # 1: this hand is as far forward as it gets
	d = d.lerp(Vector3(k * 0.26, -0.62 + 0.26 * ahead, -0.30 - 0.62 * ahead), pumps)
	var up := smoothstep(0.10, 0.34, air)
	d = d.lerp(Vector3(k * 0.80, 0.62 + 0.12 * sin(_t * 13.0 + n * 2.0), -0.05), up)
	var round_and_round := maxf(0.6 * _skid, smoothstep(0.10, 0.26, knock))
	var a := _t * 13.0 + n * PI
	d = d.lerp(Vector3(k * 0.62, sin(a), -cos(a)), round_and_round)
	var chest := puppet.turn[puppet.at.chest]
	if _deep > 0.05:                                                       # down on its haunches they hang before its knees
		chest = Basis(chest.get_rotation_quaternion().slerp(Quaternion(Vector3.RIGHT, 0.45), smoothstep(0.05, 0.4, _deep)))
	var out := (basis * chest * d).normalized()
	var root := shoulder(k)
	var bent := lerpf(lerpf(0.96, 0.86, goes), 0.70 - 0.05 * ahead, pumps)
	bent = lerpf(bent, 0.90, maxf(up, round_and_round))
	var wrist := root + out * (Hand.FORE + Hand.UPPER) * bent
	var loose := out + basis * chest * Vector3(-k * 0.18, 0, -0.55)        # hanging, the fingers are a little behind
	var fist := basis * chest * Vector3(-k * 0.22, 0.10 + 0.45 * ahead, -1.0)      # running, they go where the forearm goes
	var fingers := loose.lerp(fist, pumps * (1.0 - maxf(up, round_and_round))).lerp(out, maxf(up, round_and_round)).normalized()
	var palm := basis * chest * Vector3(-k, -0.25, 0)
	h.aim = h.aim.interpolate_with(Transform3D(_hand_turn(fingers, palm), wrist), _wild[n])


## a hand looks along its -Z, its palm along its -Y
static func _hand_turn(fingers: Vector3, palm: Vector3) -> Basis:
	var z := -fingers.normalized()
	var x := (-palm).cross(z).normalized()
	return Basis(x, z.cross(x), z)
