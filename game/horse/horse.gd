class_name Horse
extends Node3D
## A horse in a hood that hangs over its whole face: there is nothing to see in it, so it says everything with its ears, its neck, its tail
## and its hooves. It is told where to go, what is worth a look and how it feels; how it stands, steps, breathes and swishes
## is its own business. Hooves never slide: each one stays where it came down until it is lifted again.

signal stepped(foot: int, hard: float)
signal arrived
signal bites                                      # while it chews

## how it holds its ears: the standing one, the hanging one. Forward is less, outwards is less for the first and more for the other
const MOODS := {
	calm = [Vector3.ZERO, Vector3.ZERO],
	happy = [Vector3(-0.05, 0, -0.32), Vector3(0, 0, 0.12)],
	begging = [Vector3(-0.34, 0, 0.10), Vector3(-0.25, 0, -0.60)],
	sniffing = [Vector3(-0.40, 0.2, 0.05), Vector3(-0.35, 0, -0.25)],
	asleep = [Vector3(-0.35, 0, -0.45), Vector3(0, 0, 0.20)],
	yuck = [Vector3(1.05, 0, -0.10), Vector3(0.80, 0, 0.10)]}
const MOUTH := Vector3(0, 1.300, -1.300)          # in the skeleton at rest: under the edge of the hood
const NOSE_DOWN := 0.24                           # so much its nose points below what it looks at, radians
const ORDER: Array[float] = [0.25, 0.75, 0.0, 0.5]       # when each hoof is lifted in a stride: right hind, right fore, left hind, left fore
const PAIRS: Array[float] = [0.5, 1.0, 0.0, 0.5]         # and in a trot: always the two that stand crosswise
const JUMPS: Array[float] = [0.12, 0.55, 0.0, 0.42]      # and in a gallop: the two behind, the two before, and all four are in the air
const LONGEST := 0.45                             # so far a hoof may be from where it belongs, metres
const UNDER := 0.07                               # walking, all four come down so much further under its belly
const DOWN := 0.62                                # so much of a stride a hoof stands,
const QUICK := 0.45                               # and in a trot
const TROTS := Vector2(1.35, 1.8)                 # it changes over between these, metres a second,
const GALLOPS := Vector2(5.4, 6.4)                # and to a gallop
const LOOKS := {brown = "res://assets/horse/horse.png", grey = "res://assets/horse/horse_grey.png", dun = "res://assets/horse/horse_dun.png", black = "res://assets/horse/horse_black.png"}

var bones: HorseBones
var pace := 1.25                                  # metres a second
var brisk := 0.7                                  # how hard it stops, metres a second squared: more when somebody waits for it, then it turns quicker, too
var ground := func(_p: Vector3) -> float: return 0.0
var watch := Callable()                           # gives the place it looks at, or null
var led := Callable()                             # something else says where it is while this is there: led(dt) sets position, yaw, speed and _turning. See travel/travel.gd
var turns := Vector2(-1.75, 1.75)                  # so far its head turns, to the right and to the left: less where somebody stands beside it
var reined := false                               # it is before a cart: it looks where it goes, and the collar holds its blanket
var nose := Callable()                            # gives the place its nose wants to be at, or null
var low := 0.0                                    # how low it carries its head: 0 as usual, 1 at the height of a table, 2 at its hooves
var quiet := 0.0                                  # 1: asleep
var speed := 0.0
var yaw := 0.0
var _path: Array[Vector3] = []
var _from := Vector3.ZERO                         # where the piece of the way began that it is on
var _end := INF                                   # and which way it stands at the end of it
var _turning := 0.0
var supple := 0.14                                # so far its back bends in a turn. Between two shafts there is less room for that, see travel/travel.gd
var _beat := 0.0                                  # where in its stride it is
var _going := false
var _trot := 0.0                                  # 0 walks, 1 trots
var _jump := 0.0                                  # 1 gallops
var _feet: Array[Dictionary] = []
var _t := 0.0
var _luck := RandomNumberGenerator.new()
var _drop := Soft.new(0.0, 0.8, 1.0)
var _sway := Soft.new(Vector3.ZERO, 0.5, 1.0)     # lean of the trunk while it rests a leg
var _rested := 0.0                                # until it changes the leg
var _rest_leg := 2
var _slack: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _aim := Soft.new(Vector2.ZERO, 0.85, 0.85)    # where it looks: up, left
var _low := Soft.new(0.0, 0.55, 1.0)
var _hang := Soft.new(Vector2.ZERO, 1.9, 0.28)    # the ear that hangs
var _flick: Array[float] = [0.0, 0.0]
var _next_flick := 2.0
var _swish := 0.0
var _swish_side := 1.0
var _next_swish := 3.0
var _shake := 0.0                                 # shakes its head: seconds left
var _was_aim := Vector2.ZERO
var _nose_low := 0.0
var _nose_out := 0.0
var _feels := ""                                  # its mood, and for how long
var _feels_t := 0.0
var _chew := 0.0
var _bite := 0.0
var _nod := 0.0
var _paw := 0.0                                   # scrapes the ground with its left fore: how much of it is left
var _eager := 0.0
var _ears: Array[Soft] = [Soft.new(Vector3.ZERO, 1.6, 0.6), Soft.new(Vector3.ZERO, 1.3, 0.45)]
var _tail_lag := Soft.new(0.0, 0.9, 0.35)


func _init(number := 1) -> void:
	_luck.seed = number * 104729
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF      # it moves in every picture, like body.gd: or it is drawn a step behind whoever sits on it


## `hide`: parts it doesn't wear: Collar, Blanket, Packs
func dress(look := "brown", hide: Array = []) -> void:
	var whole: Node = (load("res://assets/horse/horse.glb") as PackedScene).instantiate()
	var sk: Skeleton3D = whole if whole is Skeleton3D else whole.find_children("*", "Skeleton3D", true, false)[0]
	if sk.get_parent():
		sk.get_parent().remove_child(sk)
		whole.free()
	sk.owner = null
	var m := ShaderMaterial.new()
	m.shader = preload("res://travelers/traveler.gdshader")
	m.set_shader_parameter("paint", load(LOOKS[look]))
	for n: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
		n.owner = null
		n.material_override = m
		n.extra_cull_margin = 0.8
		n.visible = String(n.name) not in hide
	add_child(sk)
	bones = HorseBones.new(sk)
	for n in 4:
		_feet.append({at = Vector3.ZERO, turn = 0.0, up = false, t = 0.0, early = false, from = Vector3.ZERO, from_turn = 0.0, from_roll = 0.0, roll = 0.0, high = 0.0, was = 0.0})
	stand_at(position, yaw)


## Something more on the same bones, out of a file of its own, like the saddle
static func also(sk: Skeleton3D, model: String, paint: String) -> Array[MeshInstance3D]:
	var whole: Node = (load(model) as PackedScene).instantiate()
	var m := ShaderMaterial.new()
	m.shader = preload("res://travelers/traveler.gdshader")
	m.set_shader_parameter("paint", load(paint))
	var out: Array[MeshInstance3D] = []
	for n: MeshInstance3D in whole.find_children("*", "MeshInstance3D", true, false):
		n.get_parent().remove_child(n)
		n.owner = null
		n.material_override = m
		n.extra_cull_margin = 0.8
		sk.add_child(n)
		n.skeleton = NodePath("..")
		out.append(n)
	whole.free()
	return out


func stand_at(p: Vector3, facing: float) -> void:
	yaw = facing
	position = Vector3(p.x, ground.call(p), p.z)
	speed = 0.0
	_path.clear()
	for n in 4:
		var f := _feet[n]
		f.at = _home(n, position, yaw)
		f.turn = yaw
		f.up = false
		f.roll = 0.0
		f.high = 0.0
	_apply()


var _goal := Vector3.ZERO                         # where it was told to end


func walk(points: Array, facing := INF) -> void:
	_path.assign(points)
	_goal = _path[-1] if _path else position
	_from = position
	_end = facing


func walking() -> bool:
	return not _path.is_empty() or _end != INF or absf(_turning) > 0.05


static func dir(a: float) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))


static func yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _order(n: int) -> float:
	return lerpf(lerpf(ORDER[n], PAIRS[n], _trot), JUMPS[n], _jump)


func _stands() -> float:
	return minf(lerpf(DOWN, QUICK, _trot), 0.64 / (0.52 + 0.40 * absf(speed)))      # and never longer than its legs reach


func _home(n: int, p: Vector3, a: float) -> Vector3:
	var w := p + Basis(Vector3.UP, a) * (bones.home[n] + Vector3(0, 0, (UNDER + 0.055 * _trot if n < 2 else -UNDER) * clampf(speed, 0.0, 1.0)))
	w.y = ground.call(w)
	return w


## where its mouth is, somewhere in the dark
func mouth() -> Vector3:
	return global_transform * bones.carried("head", MOUTH)


## a mood for a while, see MOODS; then it is calm again, or goes on sleeping
func feel(what: String, secs := 2.5) -> void:
	_feels = what
	_feels_t = secs


func feels() -> String:
	return _feels if _feels_t > 0.0 else "asleep" if quiet > 0.5 else "calm"


func chew(secs := 2.4) -> void:
	_chew = secs
	_bite = 0.0


func nod() -> void:
	_nod = 1.0


func shake() -> void:
	_shake = 0.9


## come on, give it to me
func paw(times := 2) -> void:
	if speed < 0.02 and _paw <= 0.0 and not _feet[1].up:
		_paw = times
		_rest_leg = 0


func swish() -> void:
	_swish = 1.0
	_swish_side = -_swish_side


# ------------------------------------------------------------ every frame

func _process(dt: float) -> void:
	if visible and bones:
		frame(minf(dt, 0.1))


func frame(dt: float) -> void:
	_t += dt
	_travel(dt)
	_step(dt)
	_idle(dt)
	_trunk(dt)
	_look(dt)
	_mood(dt)
	_apply()


func _mood(dt: float) -> void:
	_feels_t = maxf(0.0, _feels_t - dt)
	_nod = move_toward(_nod, 0.0, dt * 1.3)
	_eager = move_toward(_eager, 1.0 if feels() == "begging" else 0.0, dt * 2.0)
	if _chew > 0.0:
		_chew = maxf(0.0, _chew - dt)
		_bite += dt * 2.6
		if _bite >= 1.0:
			_bite -= 1.0
			bites.emit()


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _past(a: Vector3, b: Vector3) -> bool:
	return _flat(b - a).dot(_flat(position - b)) > 0.0


## the point on its way that is so much further on than itself: it looks there, so it cuts corners like anybody
func _ahead(far: float) -> Vector3:
	var a := _from
	var way := _flat(_path[0] - a)
	var p := a + way * clampf(_flat(position - a).dot(way) / maxf(way.length_squared(), 0.0001), 0.0, 1.0)
	for b: Vector3 in _path:
		var d := _flat(b - p).length()
		if d >= far:
			return p.lerp(b, far / d)
		far -= d
		p = b
	return p


func _travel(dt: float) -> void:
	if led.is_valid():
		led.call(dt)
		return
	var want := 0.0
	var turn_to := 0.0
	if _path:
		while _path.size() > 1 and (_past(_from, _path[0]) or _flat(_path[0] - position).length() < 0.3):
			_from = _path.pop_front()
		var d := _flat(_path[0] - position)
		var left := d.length()
		for i in _path.size() - 1:
			left += _flat(_path[i] - _path[i + 1]).length()
		if _path.size() == 1 and (d.length() < (0.03 if brisk <= 1.0 or _end == INF else 0.45) or d.dot(dir(yaw)) < 0.0 and d.length() < 0.3):
			_goal = _path.pop_front()
			if _path.is_empty() and _end == INF:
				arrived.emit()
		else:
			turn_to = wrapf(yaw_to(_flat(_ahead(0.35 + 0.65 * speed) - position)) - yaw, -PI, PI)
			want = minf(pace, sqrt(2.0 * brisk * left) + 0.05) * clampf(1.6 - absf(turn_to), 0.12, 1.0)
	elif _end != INF:
		turn_to = wrapf(_end - yaw, -PI, PI)
		if brisk > 1.0:                                       # in a hurry it takes the last steps while it turns
			position = position.move_toward(Vector3(_goal.x, position.y, _goal.z), dt * 0.6)
		if absf(turn_to) < 0.02 and (brisk <= 1.0 or _flat(_goal - position).length() < 0.02):
			yaw = _end
			_end = INF
			turn_to = 0.0
			arrived.emit()
	speed = move_toward(speed, want, dt * (0.9 + brisk if want > speed else 1.7 + brisk))
	var most := lerpf(0.75, 1.15, _trot) * (0.3 + brisk)
	_turning = move_toward(_turning, clampf(turn_to * 2.2 * clampf(brisk, 1.0, 2.0), -most, most), dt * 3.0 * clampf(brisk, 1.0, 2.0))
	yaw = wrapf(yaw + _turning * dt, -PI, PI)
	position += dir(yaw) * speed * dt


func _step(dt: float) -> void:
	var v := maxf(absf(speed), absf(_turning) * 0.55)         # it steps back, too, see travel/travel.gd
	_trot = move_toward(_trot, smoothstep(TROTS.x, TROTS.y, speed), dt * 2.5)
	_jump = move_toward(_jump, smoothstep(GALLOPS.x, GALLOPS.y, speed), dt * 2.5)
	var secs := (0.52 + 0.40 * v) / maxf(v, 0.18)             # one whole stride
	var moving := v > 0.06
	if moving:
		_beat = fposmod(_beat + dt / secs, 1.0) if _going else 0.93        # it sets off with its left fore
	_going = moving
	for n in 4:
		var f := _feet[n]
		var p := fposmod(_beat - _order(n) + 1.0, 1.0)         # 0: it is lifted now
		var air := 1.0 - _stands()
		if not f.up:
			var lift_now := moving and p < air * 0.6
			if moving and not lift_now:                          # it changes its gait or its mind: no leg stays behind longer than it is
				var off: Vector3 = (f.at as Vector3) - position - Basis(Vector3.UP, yaw) * bones.home[n]
				lift_now = Vector2(off.x, off.z).length() > LONGEST
				f.early = lift_now and p > air
			if not moving and not _feet.any(func(o: Dictionary) -> bool: return o.up):
				var off: Vector3 = _home(n, position, yaw) - f.at
				lift_now = Vector2(off.x, off.z).length() > 0.045 and _slack[n] < 0.05 or absf(wrapf(f.turn - yaw, -PI, PI)) > 0.15
			if lift_now:
				f.up = true
				f.t = 0.0
				f.from = f.at
				f.from_turn = f.turn
				f.from_roll = f.roll
		if f.up:
			f.early = f.early and p > air
			var left := (1.0 - float(f.t)) * 0.42                # so long until it comes down: with the beat, when there is one
			if moving:
				left = ((1.0 + air - p) if f.early else maxf(0.0 if f.t > 0.5 else 0.14, air - p)) * secs
			f.t = minf(1.0, f.t + (1.0 - float(f.t)) * minf(1.0, dt / maxf(left, 0.001)))
			var ahead: float = left + (_stands() * secs * 0.5 if moving else 0.0)      # it comes down so that the body is right over it in the middle of its standing
			var a := yaw + _turning * ahead
			var to := _home(n, position + dir(yaw + _turning * ahead * 0.5) * speed * ahead, a)
			var e: float = smoothstep(0.0, 1.0, f.t)
			var hop := sin(PI * pow(f.t, 0.85))
			var much := clampf(0.35 + v * 0.65, 0.35, 1.0)
			f.at = f.from.lerp(to, e)
			f.turn = lerp_angle(f.from_turn, a, e)
			f.high = hop * (0.125 if n < 2 else 0.095) * much * (1.0 + 0.8 * _jump)
			f.roll = lerpf(f.from_roll, 0.0, e) - 1.0 * much * sin(PI * pow(f.t, 0.78)) * (1.0 if f.t < 0.9 else (1.0 - f.t) * 10.0)
			if f.t >= 1.0:
				f.up = false
				f.at = to
				f.high = 0.0
				f.roll = 0.0
				stepped.emit(n, clampf(0.4 + absf(speed) * 0.5, 0.3, 1.0))
		elif moving:                                         # the heel comes up before the whole hoof does
			var late := smoothstep(0.72, 1.0, p)
			f.roll = -(0.42 if n < 2 else 0.62) * late * minf(1.0, absf(speed))
		else:
			f.roll = move_toward(f.roll, -0.62 * _slack[n], dt * 1.4)


func _idle(dt: float) -> void:
	if _paw > 0.0:
		var was := _paw
		_paw = maxf(0.0, _paw - dt * 1.25) if absf(speed) < 0.05 else 0.0
		if fposmod(was, 1.0) > 0.64 and fposmod(_paw, 1.0) <= 0.64:
			stepped.emit(1, 0.8)
	var still := not walking() and absf(speed) < 0.05
	_rested -= dt
	if not still:
		_rested = maxf(_rested, 1.5)
	elif _rested < 0.0:                                      # changes the hind leg it rests; now and then it stands on all four
		_rested = _luck.randf_range(9.0, 20.0)
		_rest_leg = [3, 2, 0][1 if _rest_leg == 3 else 0] if _luck.randf() < 0.85 else 0
	for n in 4:
		_slack[n] = move_toward(_slack[n], 1.0 if still and n == _rest_leg and n > 1 and _rested < 60.0 and not _feet[n].up else 0.0, dt * 0.9)
	_next_flick -= dt
	if _next_flick < 0.0:
		_next_flick = _luck.randf_range(1.2, 5.0) * (1.0 + 2.0 * quiet)
		_flick[0 if _luck.randf() < 0.75 else 1] = 1.0
	for s in 2:
		_flick[s] = move_toward(_flick[s], 0.0, dt * 3.2)
	_next_swish -= dt
	if _next_swish < 0.0:
		_next_swish = _luck.randf_range(3.0, 9.0) * (1.0 + quiet)
		swish()
	_swish = move_toward(_swish, 0.0, dt * 0.85)
	_shake = move_toward(_shake, 0.0, dt)


func _trunk(dt: float) -> void:
	var go := clampf(absf(speed) / 0.9, 0.0, 1.0)
	var w := TAU * _beat
	var mean := 0.0
	var h: Array[float] = []
	for n in 4:
		h.append(_feet[n].at.y)
		mean += h[n] * 0.25
	position.y = lerpf(position.y, mean, 1.0 - exp(-9.0 * dt))
	var slope := atan2((h[0] + h[1] - h[2] - h[3]) * 0.5, bones.home[2].z - bones.home[0].z)
	var side := _slack[2] - _slack[3]                        # the hip over a resting leg sinks
	_sway.follow(Vector3(side, sin(_t * 0.43) * 0.5, sin(_t * 0.31 + 1.0) * 0.5), dt)
	var s: Vector3 = _sway.now
	var breath := sin(_t * TAU * lerpf(0.27, 0.17, quiet))
	_drop.follow(lerpf(0.030, 0.044, _trot) * go, dt)
	bones.lift = Vector3(-0.022 * s.x + 0.006 * s.y + 0.016 * sin(w) * go, -(_drop.now as float) - 0.012 * absf(s.x) + lerpf(lerpf(0.011 * cos(2.0 * w), 0.026 * cos(2.0 * w - 0.5), _trot), 0.050 * cos(w - 5.0), _jump) * go, 0.004 * s.z)
	bones.tilt = Vector3(slope + lerpf(0.010 * cos(2.0 * w + 0.9), 0.060 * cos(w - 3.4), _jump) * go, 0.020 * sin(w + 0.4) * go * (1.0 - _jump), -0.060 * s.x + 0.022 * sin(w) * go * (1.0 - _jump))      # galloping it rocks, once in a stride
	bones.bend = Vector3(-0.012 * cos(2.0 * w) * go + 0.004 * breath, clampf(_turning * 0.16, -supple, supple) - 0.016 * sin(w) * go, 0.050 * s.x - 0.020 * sin(w) * go)
	for i in 2:
		bones.flap[i] = 0.010 + 0.022 * (0.5 + 0.5 * breath) + (0.012 if reined else 0.05) * go * maxf(0.0, sin(w + PI * i))
	for n in 4:
		var f := _feet[n]
		var load_ := 0.0 if f.up else sin(PI * clampf((fposmod(_beat - _order(n) + 1.0, 1.0) - (1.0 - _stands())) / _stands(), 0.0, 1.0)) * go
		bones.fold[n] = 0.16 * load_ - 0.30 * _slack[n] - 0.35 * clampf(f.high * 8.0, 0.0, 1.0)
	# the tail: heavy, always a little late, and now and then after a fly
	_tail_lag.follow(-_turning * 0.5 + 0.10 * sin(w) * go, dt)
	var x := 1.0 - _swish
	var q := smoothstep(0.0, 0.22, x) * smoothstep(1.0, 0.45, x)
	var much: Array[float] = [0.22, 0.42, 0.52, 0.48]
	var back: Array[float] = [0.10, 0.02, -0.05, -0.04]
	for i in 4:
		var wave := sin(x * 9.5 - i * 0.75) * q * _swish_side * much[i]
		bones.tail[i] = Vector2(back[i] * (go + 0.6 * q), wave + (_tail_lag.now as float) * 0.30 + 0.025 * sin(_t * 0.9 - i * 0.6))


func _look(dt: float) -> void:
	var go := clampf(absf(speed) / 0.9, 0.0, 1.0)
	_low.follow(low, dt)
	var l: float = _low.now
	var there: Variant = nose.call() if nose.is_valid() else null              # it stretches: a little lower or higher, a little further, until it is there
	var gap := Vector3.ZERO
	if there != null:
		gap = global_transform.affine_inverse() * (there as Vector3) - bones.carried("head", MOUTH)
		_nose_low = clampf(_nose_low - gap.y * 5.0 * dt, -0.45 - l, 1.9 - l)
		_nose_out = clampf(_nose_out + clampf(-gap.z, -0.3, 0.3) * 1.6 * dt, 0.0, 0.16)
	else:
		_nose_low = lerpf(_nose_low, 0.0, 1.0 - exp(-2.6 * dt))
		_nose_out = lerpf(_nose_out, 0.0, 1.0 - exp(-2.6 * dt))
	l += _nose_low
	bones.lift.z -= _nose_out
	var to: Variant = watch.call() if watch.is_valid() else null
	var want := Vector2(-0.28, 0.05 * sin(_t * 0.35))             # as it carries its head when nothing is worth a look
	if to != null:
		var from := bones.place[bones.at.head] + Vector3(0, -0.25, -0.2)
		var d: Vector3 = global_transform.affine_inverse() * (to as Vector3) - from
		want = Vector2(clampf(atan2(d.y, Vector2(d.x, d.z).length()) - NOSE_DOWN, -0.85, 0.32), atan2(-d.x, -d.z))
	if there != null:                                        # the nose goes first
		var d: Vector3 = global_transform.affine_inverse() * (there as Vector3) - bones.place[bones.at.head]
		want = Vector2(0.08, clampf(atan2(-d.x, -d.z), -1.6, 1.6))
	if reined:
		want = Vector2(clampf(want.x, -0.35, 0.0), clampf(want.y, -0.30, 0.30) + clampf(_turning * 0.35, -0.2, 0.2))
	want.y = clampf(want.y, turns.x, turns.y)
	_aim.follow(want, dt)
	var a: Vector2 = _aim.now
	var nod := lerpf(lerpf(0.045, 0.018, _trot) * cos(2.0 * TAU * _beat + 2.4), 0.075 * cos(TAU * _beat - 0.4), _jump) * go - 0.24 * sin(_nod * TAU * 2.0) * minf(1.0, _nod * 3.0)
	bones.neck = Vector3(nod * 0.6 - 0.62 * minf(l, 1.0) - 0.75 * maxf(0.0, l - 1.0) - 0.10 * absf(a.y) + 0.006 * sin(_t * 1.1), a.y * 0.58, 0.0)
	var tuck := maxf(a.x, bones.neck.x - 0.52 + 0.25 * absf(a.y))       # its chin stops at its neck
	var shaking := sin(_shake * 26.0) * 0.34 * minf(1.0, _shake * 3.0)
	bones.head = Basis.from_euler(Vector3(tuck + nod * 0.7 + 0.055 * sin(_t * 7.0) * _eager + 0.012 * sin(_t * 0.7), a.y, shaking - a.y * 0.10))
	bones.jaw = -0.13 * (0.5 - 0.5 * cos(_bite * TAU)) * minf(1.0, _chew * 4.0)
	# ears: the standing one turns to what it hears, the hanging one swings
	var moved := (a - _was_aim) / maxf(dt, 0.001)
	_was_aim = a
	_hang.follow(Vector2(clampf(moved.x * 0.12, -0.5, 0.5) - 0.18 * go * cos(2.0 * TAU * _beat), clampf(-moved.y * 0.14 + shaking * 2.0, -0.8, 0.8)), dt)
	var g: Vector2 = _hang.now
	var twitch := sin(_flick[0] * PI * 3.0) * _flick[0]
	var mood: Array = MOODS[feels()]
	var glad := sin(_t * 9.0) * 0.12 if _chew > 0.0 else 0.0
	bones.ear[0] = (_ears[0].follow(mood[0], dt) as Vector3) + Vector3(0.10 * g.x, -0.5 * twitch - 0.15 * a.y, -0.14 * twitch + g.y * 0.25 + glad)
	bones.ear[1] = (_ears[1].follow(mood[1], dt) as Vector3) + Vector3(g.x, 0.0, g.y + 0.45 * sin(_flick[1] * PI * 2.0) * _flick[1] - glad)
	bones.tuft = Vector2(g.x * 0.25, g.y * 0.4)


func _apply() -> void:
	rotation.y = yaw
	var back := global_transform.affine_inverse() if is_inside_tree() else transform.affine_inverse()
	for n in 4:
		var f := _feet[n]
		var b := Basis(Vector3.UP, wrapf(f.turn - yaw, -PI, PI)) * Basis(Vector3.RIGHT, f.roll)
		var p: Vector3 = back * (f.at as Vector3)
		var toe := Vector3(0, 0, -HorseBones.TOE)
		p += Basis(Vector3.UP, wrapf(f.turn - yaw, -PI, PI)) * toe - b * toe                # it tips over its toe
		p.y += f.high
		if n == 1 and _paw > 0.0:
			b *= _pawing(p)
			p += _pawed
		bones.sole[n] = Transform3D(b, p)
	bones.pose()


var _pawed := Vector3.ZERO


## up and forward, down, and back over the ground
func _pawing(_p: Vector3) -> Basis:
	var k := 1.0 - fposmod(_paw - 0.0001, 1.0)
	if k < 0.36:
		var e := k / 0.36
		_pawed = Vector3(0, 0.17 * sin(PI * pow(e, 0.8)), -0.13 * smoothstep(0.0, 1.0, e))
		return Basis(Vector3.RIGHT, -0.7 * sin(PI * e))
	if k < 0.86:
		var e := smoothstep(0.0, 1.0, (k - 0.36) / 0.5)
		_pawed = Vector3(0, 0.004, lerpf(-0.13, 0.04, e))
		return Basis(Vector3.RIGHT, -0.12 * sin(PI * e))
	var e := (k - 0.86) / 0.14
	_pawed = Vector3(0, 0.015 * sin(PI * e), 0.04 * (1.0 - e))
	return Basis()
