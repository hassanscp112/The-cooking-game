class_name Fingers
## The bones of one hand. Works out how far each finger can close around a thing, and moves them there softly.
## Round a handle they close the way tools/art/make_fist.py worked it out once for all thicknesses and slants (assets/hands/fist.json):
## the four go over it and under it, the thumb comes from the other side, and they meet.

const NAMES := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
## how far each joint bends when a finger is fully closed, in radians
const BEND := [[0.75, 0.75, 1.15], [1.45, 1.75, 1.1], [1.5, 1.75, 1.1], [1.55, 1.75, 1.1], [1.6, 1.75, 1.1]]
const OPEN := -0.12
const POCKET := 0.35           # how much further one finger can bend than its neighbours, in radians

static var _joints := []      # [finger][joint 0..3] in hand space (right hand)
static var _radii := []
static var _fist := {}        # see fist()

var side := 1.0               # 1 right, -1 left
var now := PackedFloat32Array()        # how far each joint is bent
var want := PackedFloat32Array()
var slant := 0.0                        # the four don't fold straight across, but along a handle that lies at a slant in the palm
var want_slant := 0.0
var thumb := PackedVector3Array()       # and what the thumb's three joints turn besides, to come round from the other side
var want_thumb := PackedVector3Array()
var spread := 0.0
var want_spread := 0.0
var speed := 14.0
var _bones: Array[PackedInt32Array] = []
var _skeleton: Skeleton3D


static func _load() -> void:
	if _joints:
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/hands/hand.json"))
	for n in NAMES:
		var j := []
		for q in d[n].j:
			j.append(Vector3(q[0], q[1], q[2]))
		_joints.append(j)
		_radii.append(d[n].r)
	_fist = JSON.parse_string(FileAccess.get_file_as_string("res://assets/hands/fist.json"))


func _init(which_side: float) -> void:
	_load()
	side = which_side
	now.resize(15)
	want.resize(15)
	thumb.resize(3)
	want_thumb.resize(3)


func attach(sk: Skeleton3D) -> void:
	_skeleton = sk
	for n in NAMES:
		_bones.append(PackedInt32Array([sk.find_bone(n + "1"), sk.find_bone(n + "2"), sk.find_bone(n + "3")]))


func joint(f: int, k: int) -> Vector3:
	var v: Vector3 = _joints[f][k]
	return Vector3(v.x * side, v.y, v.z)


func axis(f: int) -> Vector3:
	if f == 0:
		var a := Vector3(-0.60, -0.42, 0.55).normalized()
		return Vector3(a.x, a.y * side, a.z * side)
	return Vector3.LEFT


## one closing amount per finger, 0 straight, 1 fist
func pose(first: float, index: float, middle: float, ring: float, pinky: float, fan := 0.0) -> void:
	_plain()
	var c := [first, index, middle, ring, pinky]
	for f in 5:
		for k in 3:
			want[f * 3 + k] = c[f] * BEND[f][k]
	want_spread = fan


func _plain() -> void:
	want_slant = 0.0
	want_thumb.fill(Vector3.ZERO)


## Where the middle of a handle of this thickness lies in the closed hand, in hand space
static func hollow(r: float) -> Vector3:
	_load()
	return Vector3(0, -float(_fist.palm) - r, float(_fist.z[0]) + float(_fist.z[1]) * r)


## closed round a handle. `r`: how thick it is, half. `lean`: radians its thumb end leans towards the fingertips. `tight`: 0 open .. 1 closed
func fist(r: float, lean: float, tight := 1.0) -> void:
	var a := _between(_fist.r, r)
	var b := _between(_fist.slant, lean)
	var wide := (_fist.slant as Array).size()
	var row := PackedFloat32Array()
	row.resize(21)
	for i in 2:
		for k in 2:
			var part: float = (a.y if i else 1.0 - a.y) * (b.y if k else 1.0 - b.y)
			if part > 0.0:
				var from: Array = _fist.rows[(int(a.x) + i) * wide + int(b.x) + k]
				for n in 21:
					row[n] += from[n] * part
	var firm := tight * remap(clampf(r, 0.014, 0.045), 0.014, 0.045, 1.28, 1.08)      # felt gives: they press into it, and so reach further round
	want_spread = 0.0
	want_slant = lean * side
	for k in 3:
		want[k] = 0.0
		want_thumb[k] = Vector3(row[12 + k * 3], row[13 + k * 3] * side, row[14 + k * 3] * side) * tight
	for n in 12:
		want[3 + n] = row[n] * firm


static func _between(steps: Array, v: float) -> Vector2:
	for i in steps.size() - 1:
		if v < steps[i + 1] or i == steps.size() - 2:
			return Vector2(i, clampf((v - float(steps[i])) / (float(steps[i + 1]) - float(steps[i])), 0.0, 1.0))
	return Vector2.ZERO


## closes every finger around the shapes. `at` is the hand's place in the thing's own space.
func wrap(shapes: Array, at: Transform3D, limit := 1.0, squeeze := 0.0015) -> void:
	_plain()
	want_spread = 0.02
	for f in 5:
		var ang := [OPEN * 0.6, OPEN * 0.6, 0.05]
		var free := 0                       # joints before this one have come to rest
		var steps := 22
		for i in steps:
			if free > 2:
				break
			var trial := ang.duplicate()
			for k in range(free, 3):
				trial[k] = minf(trial[k] + BEND[f][k] / steps * 1.1, BEND[f][k] * limit)
			var hit := -1
			var p := _chain(f, trial)
			for k in range(2, -1, -1):
				if k < free:
					break
				var a: Vector3 = p[k]
				var b: Vector3 = p[k + 1]
				var r: float = (_radii[f][k] + _radii[f][k + 1]) * 0.5 - squeeze
				if ShapeMath.distance(shapes, at * b) < r or ShapeMath.distance(shapes, at * a.lerp(b, 0.5)) < r:
					hit = k
					break
			if hit >= 0:
				free = hit + 1
			else:
				ang = trial
		for k in 3:
			want[f * 3 + k] = ang[k]
	for k in 3:                                 # the four are in one pocket: none gets far ahead of the one that is held up
		var least := INF
		for f in range(1, 5):
			least = minf(least, want[f * 3 + k])
		for f in range(1, 5):
			want[f * 3 + k] = minf(want[f * 3 + k], least + POCKET)


func _chain(f: int, ang: Array) -> Array:
	var ax := axis(f)
	var b := Basis(Vector3.UP, _fan(f, want_spread))
	var p := [joint(f, 0)]
	for k in 3:
		b = b * Basis(ax, ang[k])
		p.append(p[k] + b * (joint(f, k + 1) - joint(f, k)))
	return p


func _fan(f: int, s: float) -> float:
	return s * side * (1.2 if f == 0 else 0.0)


func update(dt: float) -> void:
	var t := 1.0 - exp(-speed * dt)
	for i in 15:
		now[i] = lerpf(now[i], want[i], t)
	spread = lerpf(spread, want_spread, t)
	slant = lerpf(slant, want_slant, t)
	for k in 3:
		thumb[k] = thumb[k].lerp(want_thumb[k], t)
	if _skeleton == null:
		return
	for f in 5:
		var ax := axis(f)
		if f > 0:
			ax = ax.rotated(Vector3.UP, slant)
		for k in 3:
			var q := Quaternion(ax, now[f * 3 + k])
			if k == 0:
				q = Quaternion(Vector3.UP, _fan(f, spread)) * q
			if f == 0 and thumb[k].length_squared() > 0.000001:
				q = q * Quaternion(thumb[k].normalized(), thumb[k].length())
			_skeleton.set_bone_pose_rotation(_bones[f][k], q)
