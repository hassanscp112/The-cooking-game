class_name Puppet
extends RefCounted
## Moves the bones of a traveler, whatever its size. Everything is given in the traveler's own space: zero on the ground between
## its feet, looking to -Z. The measures come from the skeleton itself, so a taller or thinner figure needs no new numbers.
##
## Bones it knows (R and L): hips spine chest neck head, collar_ arm_ elbow_ hand_, thigh_ knee_ foot_ toe_, and every bone
## that starts with thumb_ or finger_ and ends in _R or _L closes with the hand. At rest no bone is turned.

const SIDES := ["R", "L"]
const SIGN: Array[float] = [1.0, -1.0]

var bones: Skeleton3D
var at := {}                          # name -> number
var up := PackedInt32Array()          # parents
var rest := PackedVector3Array()      # where each joint is at rest
var place := PackedVector3Array()     # where it is now
var turn: Array[Basis] = []           # and how far it is turned from its rest
var fingers := [[], []]

# what the movement sets, every frame
var hips := Transform3D()
var back := Vector3.ZERO              # bend of the back, spread over spine and chest: x nods forward (negative), y turns, z leans
var neck := Basis()                   # the head's turn in the traveler's space
var shrug: Array[float] = [0.0, 0.0]               # shoulders up, metres
var foot: Array[Transform3D] = [Transform3D(), Transform3D()]        # ankles
var toe: Array[float] = [0.0, 0.0]                 # how far the toes bend up, radians
var hand: Array[Transform3D] = [Transform3D(), Transform3D()]        # wrists
var elbow: Array[Vector3] = [Vector3(0.40, -0.90, 0.35), Vector3(-0.40, -0.90, 0.35)]      # where the elbows point
var close: Array[float] = [0.25, 0.25]             # hands: 0 flat, 1 fist
var tall_leg := 0.0
var ankle := 0.0


func _init(skeleton: Skeleton3D) -> void:
	bones = skeleton
	for i in bones.get_bone_count():
		var n := bones.get_bone_name(i)
		at[n] = i
		up.append(bones.get_bone_parent(i))
		rest.append(bones.get_bone_global_rest(i).origin)
		turn.append(Basis())
		for s in 2:
			if (n.begins_with("finger_") or n.begins_with("thumb_")) and n.ends_with("_" + SIDES[s]):
				fingers[s].append(i)
	place = rest.duplicate()
	hips.origin = rest[at.hips]
	neck = Basis()
	tall_leg = _long("thigh_R", "knee_R") + _long("knee_R", "foot_R")
	ankle = rest[at.foot_R].y
	for s in 2:
		foot[s].origin = rest[at["foot_" + SIDES[s]]]
		hand[s].origin = rest[at["hand_" + SIDES[s]]]


func _long(a: String, b: String) -> float:
	return rest[at[a]].distance_to(rest[at[b]])


func arm_length() -> float:
	return _long("arm_R", "elbow_R") + _long("elbow_R", "hand_R")


## which way a wrist has to be turned so that its fingers point along `along` and its palm looks to `palm`
func wrist(s: int, along: Vector3, palm: Vector3) -> Basis:
	var out := rest[at["hand_" + SIDES[s]]] - rest[at["elbow_" + SIDES[s]]]
	return _square(along, palm) * _square(out, Vector3(-SIGN[s], 0, 0)).transposed()


## a frame with its -Y along `a` and its Z as near to `b` as it can be
static func _square(a: Vector3, b: Vector3) -> Basis:
	var y := -a.normalized()
	var x := y.cross(b)
	x = x.normalized() if x.length_squared() > 1e-8 else y.cross(Vector3(0.31, 0.2, 0.9)).normalized()
	return Basis(x, y, x.cross(y))


func _child(n: String, b: Basis) -> int:
	var i: int = at[n]
	var p := up[i]
	place[i] = place[p] + turn[p] * (rest[i] - rest[p])
	turn[i] = b
	return i


## where a joint is right now, and a point that rides along with it
func joint(n: String) -> Vector3:
	return place[at[n]]


func carried(n: String, rest_point: Vector3) -> Vector3:
	return place[at[n]] + turn[at[n]] * (rest_point - rest[at[n]])


## two bones that together reach for a point
func _reach(first: String, second: String, last: String, to: Vector3, hint: Vector3, rest_hint: Vector3) -> void:
	var a: int = at[first]
	var b: int = at[second]
	var c: int = at[last]
	var l1 := rest[a].distance_to(rest[b])
	var l2 := rest[b].distance_to(rest[c])
	var d := to - place[a]
	var far := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	var dir := d.normalized() if d.length_squared() > 1e-8 else Vector3.DOWN
	var side := hint - dir * hint.dot(dir)
	side = side.normalized() if side.length_squared() > 1e-6 else dir.cross(Vector3.RIGHT).normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var mid := place[a] + dir * x + side * sqrt(maxf(0.0, l1 * l1 - x * x))
	turn[a] = _square(mid - place[a], side) * _square(rest[b] - rest[a], rest_hint).transposed()
	place[b] = mid
	turn[b] = _square(place[a] + dir * far - mid, side) * _square(rest[c] - rest[b], rest_hint).transposed()
	place[c] = place[a] + dir * far


func show() -> void:
	var h: int = at.hips
	place[h] = hips.origin
	turn[h] = hips.basis
	_child("spine", hips.basis * Basis.from_euler(back * 0.45))
	var c := _child("chest", hips.basis * Basis.from_euler(back))
	var nod := turn[c].get_rotation_quaternion().slerp(neck.get_rotation_quaternion(), 0.45)
	_child("neck", Basis(nod))
	_child("head", neck)
	for s in 2:
		var n: String = SIDES[s]
		_child("thigh_" + n, hips.basis)
		_reach("thigh_" + n, "knee_" + n, "foot_" + n, foot[s].origin, hips.basis * Vector3(SIGN[s] * 0.22, 0, -1) + foot[s].basis * Vector3(0, 0, -0.6), Vector3(0, 0, -1))
		turn[at["foot_" + n]] = foot[s].basis
		_child("toe_" + n, foot[s].basis * Basis(Vector3.RIGHT, toe[s]))
		var k := _child("collar_" + n, turn[c])
		place[k] += turn[c] * Vector3(0, shrug[s], 0)
		_child("arm_" + n, turn[c])
		_reach("arm_" + n, "elbow_" + n, "hand_" + n, hand[s].origin, turn[c] * elbow[s], Vector3(0, 0, 1))
		turn[at["hand_" + n]] = hand[s].basis
		for f: int in fingers[s]:
			_curl(f, s)
	for i in up.size():
		var p := up[i]
		if p < 0:
			bones.set_bone_pose_position(i, place[i])
			bones.set_bone_pose_rotation(i, turn[i].get_rotation_quaternion())
		else:
			bones.set_bone_pose_rotation(i, (turn[p].transposed() * turn[i]).get_rotation_quaternion())
			if i == at["collar_R"] or i == at["collar_L"]:
				bones.set_bone_pose_position(i, turn[p].transposed() * (place[i] - place[p]))


func _curl(i: int, s: int) -> void:
	var n := bones.get_bone_name(i)
	var hand_at: int = at["hand_" + SIDES[s]]
	var along := (rest[hand_at] - rest[at["elbow_" + SIDES[s]]]).normalized()
	var palm := Vector3(-SIGN[s], 0, 0)
	palm = (palm - along * palm.dot(along)).normalized()
	var axis := along.cross(palm)                                # turning about this takes the finger into the palm
	var p := up[i]
	place[i] = place[p] + turn[p] * (rest[i] - rest[p])
	var much: float = close[s] * (0.75 if n.begins_with("thumb_") else 1.35)
	turn[i] = turn[p] * Basis(axis.normalized(), much)
