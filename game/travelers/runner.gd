class_name Runner
extends Body
## How friends see a cook move: quick silly legs, leaning into turns, arms that fly about, a jump with pedalling feet, a squashy landing,
## and a wobble when somebody bumps into them. Everything comes from what the cook tells anyway (head, place, yaw, pitch, air): how fast
## it runs, turns, brakes or slides is worked out here, so it fits whatever speeds core/stride.gd has.
## The game only calls wear, follow, shoulder and shoved (and threw, caught). A hand that holds or does something is never touched.

const EYES := 1.64                         # above the ground, when it stands straight
const RUNS := 2.6                          # metres a second: from here on it is a run,
const FLIES := 5.6                         # and from here on the arms go up in the air
const BENDS := 0.36                        # how far a cook bends over the table, see Cook.LEAN

var cook: Cook
var feet := Vector3.ZERO                   # between its feet, on the ground
var air := 0.0                             # how high above it
var going := Vector3.ZERO                  # metres a second, along the ground
var _gaze := Vector2.ZERO                  # yaw and pitch of the eyes
var _over := 0.0                           # metres it bends forward
var _pull := Vector3.ZERO                  # how it speeds up, brakes and is pulled into a turn
var _rise := 0.0
var _skid := 0.0                           # 1: slides on its heels
var _pedal := 0.0
var _wild := [0.0, 0.0]                    # how much of each arm does what it likes
var _tips := Soft.new(Vector2.ZERO, 1.7, 0.42)            # the whole cook tips over: x to its right, y forward
var _knocked := Soft.new(Vector2.ZERO, 1.25, 0.24)        # the same from a shove
var _squash := Soft.new(0.0, 2.7, 0.26)                   # shorter and wider, or longer and thinner
var _bob := Soft.new(Vector2.ZERO, 2.1, 0.30)             # the head lags behind and nods
var _spin := Soft.new(0.0, 2.2, 0.35)                     # the shoulders after a throw
var _new := true


## puts the body on a friend's cook
static func wear(who: Cook, seat: int) -> Runner:
	var r := Runner.new()
	r.name = "Runner"
	r.cook = who
	r.top_level = true
	who.add_child(r)
	var kind := "cook_%d" % (seat % 4)
	r.setup(Figure.build(kind) if Figure.KINDS.has(kind) else _until_it_is_there(seat))
	r.ground = func(p: Vector3) -> float: return Clearing.high(Vector2(p.x, p.z))
	if Figure.KINDS.has(kind):
		r.puppet.clothes.fit(Figure.of(kind, "back"), Figure.of(kind, "skirt"), Figure.of(kind, "thigh"))
	r._step_time = 0.17
	r.tired = 0.0
	return r


## the old hood on a grey body with legs, as long as the cooks' own figures are not made
static func _until_it_is_there(seat: int) -> Skeleton3D:
	var sk := StandIn.build("", 1.0, 0.85, false)
	var paint := Paint.mat("res://assets/hands/cook.png").duplicate()
	paint.set_shader_parameter("band", Cook.COLORS[seat % 4])
	for n in sk.get_node("on_head").get_children():
		n.free()
	for what: String in ["Hood", "Eyes"]:
		if Paint.has("res://assets/hands/cook.glb", what):
			var m := Paint.part("res://assets/hands/cook.glb", what)
			m.material_override = paint if what == "Hood" else Paint.mat("res://assets/hands/cook.png", 1.4)
			m.position = Vector3(0, EYES - 1.54, 0.01)
			sk.get_node("on_head").add_child(m)
	return sk


## once a frame, after the cook knows where it is
func follow(dt: float) -> void:
	if dt <= 0.0:
		return
	var up: Variant = cook.get("air")
	var high := _ground(Vector3(cook.head.x, 0, cook.head.z))
	var was_air := air
	air = maxf(0.0, float(up)) if up != null else 0.0
	# bending over the table takes the head forward and a little down: the feet stay where they are
	_over = lerpf(_over, clampf((EYES + high + air - cook.head.y) / 0.12, 0.0, BENDS), 1.0 - exp(-12.0 * dt))
	var at := Vector3(cook.head.x, 0, cook.head.z) - dir(cook.yaw) * _over
	if _new or at.distance_to(feet) > 1.6:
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


## somebody ran into it: metres a second, in the world
func shoved(push: Vector3) -> void:
	var p := transform.basis.inverse() * push
	_knocked.speed += Vector2(p.x, -p.z) * 1.15
	_bob.speed -= Vector2(p.x, -p.z) * 1.6
	_squash.speed -= push.length() * 0.25
	for s in 2:
		if _step[s] < 0.0 and going.length() < 0.5:
			_from[s] = _sole[s]
			_from_yaw[s] = _sole_yaw[s]
			_step[s] = 0.0 if s == (0 if p.x > 0.0 else 1) else -1.0


func threw(hand: int) -> void:
	_spin.speed += Puppet.SIGN[hand] * 7.0
	_tips.speed += Vector2(0.0, 1.8)


func caught(_hand: int) -> void:
	_tips.speed -= Vector2(0.0, 2.2)
	_squash.speed -= 0.9


func _landed(fall: float) -> void:
	_squash.speed += fall * 1.05
	_bob.speed += Vector2(0.0, 2.2)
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
	var flat_out := smoothstep(RUNS, FLIES, speed)
	var flying := smoothstep(0.02, 0.16, air)

	# the hips turn to where it runs, the eyes stay on what it looks at; backwards it runs backwards
	var side := angle_difference(_gaze.x, yaw_to(going)) if speed > 0.4 else 0.0
	if absf(side) > PI * 0.56:
		side -= PI * signf(side)
	want_yaw = _gaze.x + clampf(side, -1.0, 1.0) * run
	yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-(11.0 if run > 0.1 else 8.0) * dt)) if dt > 0.0 else want_yaw
	_high = lerpf(_high, _ground(spot), 1.0 - exp(-14.0 * dt)) if dt > 0.0 else _ground(spot)
	position = Vector3(spot.x, _high + air, spot.z)
	rotation = Vector3(0, yaw, 0)
	var own := basis.inverse()
	var pull := own * _pull
	var along := own * going

	# feet
	var brakes := -_pull.dot(going.normalized()) if speed > 0.6 else 0.0
	_skid = move_toward(_skid, smoothstep(9.0, 16.0, brakes) * smoothstep(1.0, 2.2, speed), dt * (12.0 if brakes > 9.0 else 5.0))
	if air <= 0.03:
		if _skid > 0.35:
			_slide_feet(dt)
		elif speed > 0.35:
			_run_feet(dt)
		else:
			_stand_feet(dt)
	_set_feet()
	_pedal += dt * lerpf(2.2, 3.4, flat_out)
	if flying > 0.0:
		_feet_in_air(flying, along)

	# it tips forward when it speeds up, backward when it brakes, and into every turn
	var lean_to := Vector2(clampf(pull.x * 0.022, -0.50, 0.50), clampf(-along.z * 0.042 - pull.z * 0.010, -0.42, 0.40))
	lean_to.y -= 0.30 * _skid
	var tips: Vector2 = _tips.follow(lean_to, dt)
	var knock: Vector2 = _knocked.follow(Vector2.ZERO, dt)
	knock = knock.limit_length(0.62)
	var all := Basis.from_euler(Vector3(-(tips.y + knock.y), 0, -(tips.x + knock.x)))
	var ph := TAU * _phase
	var beat := run * (1.0 - _skid) * (1.0 - flying)

	# hips: up and down twice for every two steps, and swinging from side to side
	var hop := (0.030 + 0.035 * flat_out) * -cos(2.0 * ph - 0.9) * beat
	var rest_hip: Vector3 = puppet.rest[puppet.at.hips]
	var sink := 0.018 + 0.030 * run + 0.10 * _skid + 0.05 * absf(knock.x) + 0.10 * _over
	var h: Vector3 = _sway.follow(Vector3(_carry_over(), -sink, 0.42 * _over * 0.35), dt) if dt > 0.0 else Vector3(0, -sink, 0)
	var hip := all * (rest_hip + h) + Vector3(0, hop, 0)
	var turn := all * Basis.from_euler(Vector3(-0.06 * run, 0.20 * cos(ph) * beat, 0.11 * sin(ph - 0.4) * beat))
	if air <= 0.03:
		hip.y = clampf(_highest(hip, turn), minf(hip.y, rest_hip.y * lerpf(0.84, 0.62, _skid)), hip.y)      # a foot that is left behind comes off the ground
	puppet.hips = Transform3D(turn, hip)

	# back: the shoulders turn against the hips, and stay with the eyes
	var twist := clampf(angle_difference(yaw, _gaze.x), -1.2, 1.2)
	var throws: float = _spin.follow(0.0, dt)
	var b: Vector3 = _back.follow(Vector3(-(0.03 + 0.10 * run + 0.16 * flat_out + 2.0 * _over) + 0.25 * _skid, twist * 0.55 - 0.30 * cos(ph) * beat + throws, -0.5 * knock.x - 0.09 * sin(ph) * beat), dt)
	puppet.back = b + Vector3(0.016 * sin(_t * 1.9) * (1.0 - run), 0, 0.02 * sin(_t * 0.9) * (1.0 - run))
	puppet.shrug = [0.03 * flat_out + 0.05 * flying, 0.03 * flat_out + 0.05 * flying]

	# the head: where it looks, plus a nod that comes too late
	var bob: Vector2 = _bob.follow(Vector2(-pull.x * 0.012, pull.z * 0.012), dt)
	bob = bob.limit_length(0.55)
	var g := Vector3(clampf(_gaze.y * 0.75, -0.9, 0.6) - bob.y - 0.10 * beat * cos(2.0 * ph + 0.6), twist, -bob.x + 0.5 * knock.x + 0.12 * sin(ph + 0.5) * beat)
	puppet.neck = Basis(Vector3.UP, g.y) * Basis(Vector3.RIGHT, g.x) * Basis(Vector3.BACK, g.z)

	# longer on its way up, shorter when it comes down
	var q: float = _squash.follow(clampf(_rise * 0.030, -0.06, 0.10) * flying - 0.05 * _skid, dt)
	q = clampf(q, -0.30, 0.18) + 0.018 * -cos(2.0 * ph - 0.9) * beat
	puppet.bones.scale = Vector3(1.0 - q * 0.55, 1.0 + q, 1.0 - q * 0.55)
	puppet.trunk()
	for s in 2:                                                          # its own arms are not seen: the hands bring theirs
		puppet.hand[s] = Transform3D(Basis(), arm_root(s) + Vector3(0, -0.4, 0))
	puppet.limbs(dt)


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
	return (0.62 + 0.27 * speed) * legs


func _run_feet(dt: float) -> void:
	var stride := _stride()
	var down := lerpf(STANCE, 0.34, smoothstep(1.2, 4.5, speed))         # so long a foot stays on the ground
	var kick := smoothstep(1.2, FLIES, speed)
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
			to = home + (to - home).limit_length(0.95 * legs)
			_sole[s] = _from[s].lerp(to, t * t * (3.0 - 2.0 * t))
			_sole[s].y = 0.0
			_sole_yaw[s] = lerp_angle(_from_yaw[s], yaw + Puppet.SIGN[s] * 0.10 * kick, t)
			_lift[s] = (0.09 + 0.26 * kick) * sin(PI * pow(t, 0.75))       # the heels fly up behind it
			var tuck := lerpf(-0.9, -1.75, kick) * sin(PI * minf(t * 1.25, 1.0)) + 0.35 * smoothstep(0.72, 1.0, t)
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

## an empty arm nobody needs does what it likes: swings when it walks, flaps when it runs flat out, flies up in a jump, goes round when it is shoved
func _arm(n: int, dt: float) -> void:
	var h: Hand = cook.hands[n]
	var free := h.held == null and h.mood == "rest"
	var knock := (_knocked.now as Vector2).length()
	var want := maxf(maxf(smoothstep(0.35, 1.4, speed), smoothstep(0.03, 0.15, air)), maxf(_skid, smoothstep(0.06, 0.20, knock))) if free else 0.0
	_wild[n] = move_toward(_wild[n], want, dt * 6.0) if free else 0.0
	if _wild[n] <= 0.001:
		return
	var k: float = Puppet.SIGN[n]
	var ph := TAU * (_phase + 0.5 * n)
	var fast := smoothstep(RUNS * 1.4, FLIES, speed)
	# where the arm points, seen from the chest: out, up, back
	var swing := -cos(ph) * lerpf(0.55, 1.15, smoothstep(0.5, RUNS, speed))
	var d := Vector3(k * 0.42, -0.90, -swing - 0.12)
	d = d.lerp(Vector3(k * (0.60 + 0.30 * sin(ph * 2.0 + n)), 0.80 + 0.22 * sin(ph * 2.0 + 1.3 * n), 0.28 + 0.42 * cos(ph * 2.0 + 0.8 * n)), fast)
	d = d.lerp(Vector3(k * 0.95, 0.55 + 0.35 * sin(_t * 21.0 + n * 2.0), 0.10), smoothstep(0.04, 0.22, air) * (1.0 - 0.4 * fast))
	var round_and_round := maxf(_skid, smoothstep(0.06, 0.22, knock))
	var a := _t * 15.0 + n * PI
	d = d.lerp(Vector3(k * 0.62, sin(a), -cos(a)), round_and_round)
	var chest := puppet.turn[puppet.at.chest]
	var out := (basis * chest * d).normalized()
	var root := shoulder(k)
	var bent := lerpf(0.80, 0.93, maxf(fast, round_and_round))
	var wrist := root + out * (Hand.FORE + Hand.UPPER) * bent
	var fingers := (out + basis * chest * Vector3(-k * 0.18, 0.25 * sin(ph * 2.0 + 2.0) * fast, -0.55 * (1.0 - fast))).normalized()      # they hang a little behind
	var palm := basis * chest * Vector3(-k, -0.25, 0)
	h.aim = h.aim.interpolate_with(Transform3D(_hand_turn(fingers, palm), wrist), _wild[n])


## a hand looks along its -Z, its palm along its -Y
static func _hand_turn(fingers: Vector3, palm: Vector3) -> Basis:
	var z := -fingers.normalized()
	var x := (-palm).cross(z).normalized()
	return Basis(x, z.cross(x), z)
