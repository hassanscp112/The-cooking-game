class_name Hand
extends Node3D
## One hand. The whole game only knows this: where a hand is (`aim`), and how hard it closes (`squeeze`).
## A mouse, a finger, a VR controller, a test or a friend on the network all just set those two.

const MOODS := ["rest", "press", "reach", "fist", "steady"]
const CATCH := 0.10              # seconds a hand takes to settle on what it grabs
const PALM := Vector3(0, -0.045, -0.030)      # about where the middle of a held thing is, seen from the hand
const FORE := 0.276              # wrist to elbow, metres
const UPPER := 0.31

var cook: Cook
var side := 1.0                  # 1 right, -1 left
var number := 0
var aim := Transform3D()
var squeeze := 0.0
var held: Item
var grip := Transform3D()        # this hand's place in the held thing's space
var use := Transform3D()         # the grip it is shifting to, or has
var mood := "rest"               # what empty fingers do, one of MOODS
var push := 0.0                  # 0..1 how firmly it leans on something
var reach_to: Item               # the thing it is about to take, so the fingers open to fit
var near := 0.0                  # 0..1 how nearly it is there: the fingers close with it
var tied: Item                   # a friend's hand on something heavy that isn't lifted: it sits there, whatever the news say
var fingers: Fingers
var shown := Transform3D()
var elbow := Vector3.ZERO       # where its arm bends, in the world

var _model: Node3D
var _sk: Skeleton3D
var _wrist := 0
var _palm := 1
var _elbow := 2
var _from := Transform3D()
var _t := 1.0
var _grip_from := Transform3D()
var _shift := 1.0
var _shift_long := 0.3
var _fit := PackedFloat32Array()
var _fit_key := ""
var _tie := Transform3D()
var _gave: Item                  # what a friend has just let go of: if it flies, that was a throw
var _gave_t := 0.0


func setup(c: Cook, n: int) -> void:
	cook = c
	number = n
	side = 1.0 if n == 0 else -1.0
	name = "Right" if n == 0 else "Left"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	_model = load("res://assets/hands/hand_%s.glb" % ("right" if n == 0 else "left")).instantiate()
	add_child(_model)
	Paint.dress(_model, cook.sleeve)
	_sk = _model.find_children("*", "Skeleton3D", true, false)[0]
	_wrist = _sk.find_bone("Wrist")
	_palm = _sk.find_bone("Palm")
	_elbow = _sk.find_bone("Elbow")
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.5
	fingers = Fingers.new(side)
	fingers.attach(_sk)


func hold(it: Item, g: Transform3D, fast := 0.0) -> void:
	if cook.runner and it.holders.size() < 2 and fast > 2.5:
		cook.runner.caught(number)
	_gave = null
	held = it
	grip = g
	use = g
	_shift = 1.0
	_from = shown
	_t = 0.0
	reach_to = null
	fingers.speed = 20.0
	fingers.wrap(it.shapes(), g)


## takes hold of the same thing in another way, without letting go of it
func shift(to: Transform3D, secs: float) -> void:
	if held == null or to.is_equal_approx(use):
		return
	use = to
	_grip_from = grip
	_shift = 0.0
	_shift_long = maxf(secs, 0.05)
	fingers.speed = 12.0
	fingers.wrap(held.shapes(), to)


func shifting(dt: float) -> void:
	if held and _shift < 1.0:
		_shift = minf(1.0, _shift + dt / _shift_long)
		grip = use
		if _shift < 1.0:                                       # round the thing, not through it
			var e := smoothstep(0.0, 1.0, _shift)
			var b := Basis(_grip_from.basis.get_rotation_quaternion().slerp(use.basis.get_rotation_quaternion(), e))
			grip = Transform3D(b, (_grip_from * PALM).lerp(use * PALM, e) - b * PALM)


func let_go() -> void:
	_gave = held if cook.runner else null
	_gave_t = 0.25
	held = null
	_from = shown
	_t = 0.0
	fingers.speed = 11.0
	_fit_key = ""


## this friend's hand holds on to a thing that nobody lifts, here in the world. Every frame anew; `g`: how it closes round it, in its space
func tie(it: Item, at: Transform3D, g: Transform3D) -> void:
	if tied != it:
		_from = shown
		_t = 0.0
	tied = it
	_tie = at
	grip = g


func untie(it: Item) -> void:
	if tied == it:
		tied = null
		_from = shown
		_t = 0.0


## one drawn frame
func show_frame(dt: float, local: bool) -> void:
	_t = minf(1.0, _t + dt / CATCH)
	if _gave:
		_gave_t -= dt
		if is_instance_valid(_gave) and _gave.pace().length() > 3.0:
			cook.runner.threw(number)
			_gave = null
		elif _gave_t <= 0.0:
			_gave = null
	var goal := aim
	if held:
		goal = held.drawn() * grip
	elif is_instance_valid(tied):
		goal = _tie
		reach_to = tied
		mood = "steady"
	if _t < 1.0:
		var e := _t * _t * (3.0 - 2.0 * _t)
		shown = _from.interpolate_with(goal, e)
	elif held or tied:
		shown = goal
	elif local:
		shown = goal
	else:
		shown = shown.interpolate_with(goal, 1.0 - exp(-40.0 * dt))
	global_transform = shown
	if held == null:
		_empty_fingers()
	fingers.update(dt)
	_arm()


func _empty_fingers() -> void:
	match mood:
		"press":
			fingers.speed = 18.0
			fingers.pose(0.05, 0.02 + push * 0.10, 0.02 + push * 0.12, 0.03 + push * 0.10, 0.05 + push * 0.08, 0.10)
		"fist":
			fingers.pose(0.55, 0.8, 0.85, 0.85, 0.9)
		"reach":
			fingers.speed = 13.0
			if reach_to:
				# close to the thing already, but not touching yet
				var key := "%d|%.2v" % [reach_to.id, grip.origin * 3.0]
				if key != _fit_key:
					_fit_key = key
					fingers.wrap(reach_to.shapes(), grip)
					_fit = fingers.want.duplicate()
				for i in 15:
					fingers.want[i] = lerpf(0.02, _fit[i], lerpf(0.42, 0.92, near))
				fingers.want_spread = 0.09
		"steady":                                             # holds something still without taking it
			fingers.speed = 16.0
			if reach_to:
				var key := "s%d|%.2v" % [reach_to.id, grip.origin * 3.0]
				if key != _fit_key:
					_fit_key = key
					fingers.wrap(reach_to.shapes(), grip)
					_fit = fingers.want.duplicate()
				for i in 15:
					fingers.want[i] = _fit[i]
			else:
				fingers.pose(0.35, 0.4, 0.42, 0.45, 0.5, 0.04)
		_:
			fingers.speed = 9.0
			var b := sin(Time.get_ticks_msec() * 0.0011 + number * 2.0) * 0.015      # never quite still
			fingers.pose(0.18 + b, 0.16 + b, 0.20 + b * 1.3, 0.24 + b, 0.28 + b, 0.03)


## forearm and sleeve follow the shoulder; the hand itself stays exactly where it is
func _arm() -> void:
	var inv := shown.affine_inverse()
	var w := Vector3(0, 0, 0.054)
	var s: Vector3 = inv * cook.shoulder(side)
	var to := s - w
	var far := clampf(to.length(), 0.05, FORE + UPPER - 0.005)
	var dir := to.normalized()
	var along := (FORE * FORE - UPPER * UPPER + far * far) / (2.0 * far)
	var off := sqrt(maxf(FORE * FORE - along * along, 0.0))
	var pole := inv.basis * (cook.facing() * Vector3(side * 0.55, -1.0, 0.25))
	pole = (pole - dir * pole.dot(dir)).normalized()
	var d := (dir * along + pole * off).normalized()
	var ang := Vector3.BACK.angle_to(d)
	if ang > 1.15:                                    # a wrist only bends so far
		d = Vector3.BACK.slerp(d, 1.15 / ang).normalized()
	var r := Quaternion(Vector3.BACK, d)
	_sk.set_bone_pose_rotation(_wrist, r)
	var back := r.inverse()
	_sk.set_bone_pose_rotation(_palm, back)
	_sk.set_bone_pose_position(_palm, back * Vector3(0, 0, -0.024))
	var e := w + d * FORE
	elbow = shown * e
	var up := (back * (s - e)).normalized()
	var a2 := Vector3.BACK.angle_to(up)
	if a2 > 2.2:
		up = Vector3.BACK.slerp(up, 2.2 / a2).normalized()
	_sk.set_bone_pose_rotation(_elbow, Quaternion(Vector3.BACK, up))
	_sk.set_bone_pose_scale(_elbow, Vector3(1, 1, maxf(1.0, (s - e).length() / UPPER)))   # you can reach further than this arm is long


## the points of this hand that press into soft food: [place, radius]
func press_points() -> Array:
	var out := [[aim * Vector3(0.0, -0.004, 0.012), 0.036], [aim * Vector3(-0.004 * side, 0.0, -0.034), 0.030]]
	for f in 5:
		var p: Array = fingers._chain(f, [fingers.now[f * 3], fingers.now[f * 3 + 1], fingers.now[f * 3 + 2]])
		out.append([aim * ((p[3] as Vector3) * 0.75 + (p[2] as Vector3) * 0.25), 0.0125])
	return out
