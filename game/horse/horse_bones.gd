class_name HorseBones
extends RefCounted
## Moves the bones of a horse. Everything is given in the horse's own space: zero on the ground between its four feet, looking to -Z.
## The measures come from the skeleton, so a taller horse needs no new numbers. At rest no bone is turned.
## Feet: 0 right fore, 1 left fore, 2 right hind, 3 left hind.

const FORE := ["blade", "arm", "elbow", "knee", "fet", "hoof"]
const HIND := ["thigh", "stifle", "hock", "het", "hhoof"]
const SOLE := Vector3(0, -0.075, -0.012)          # the middle of the sole, from the hoof's joint
const TOE := 0.052                                # and its tip so far before that

var bones: Skeleton3D
var at := {}
var up := PackedInt32Array()
var rest := PackedVector3Array()
var place := PackedVector3Array()
var turn: Array[Basis] = []
var home: Array[Vector3] = []                     # the four soles at rest

# what the movement sets, every frame
var lift := Vector3.ZERO                          # the trunk, away from its rest
var tilt := Vector3.ZERO                          # nose up, turned to its left, leaning to its left; about the loins
var bend := Vector3.ZERO                          # the same for the chest against the loins
var neck := Vector3.ZERO                          # and for the neck against the chest
var head := Basis()                               # the head, in the horse's own space
var sole: Array[Transform3D] = [Transform3D(), Transform3D(), Transform3D(), Transform3D()]
var fold: Array[float] = [0.0, 0.0, 0.0, 0.0]     # how far a fetlock gives way under the weight, radians
var tail: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]      # each piece against the one above: back, to its left
var ear: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var jaw := 0.0
var tuft := Vector2.ZERO                         # loose cloth against the head: what hangs over its face, the peak, the cord
var flap: Array[float] = [0.0, 0.0]               # the sides of the blanket, away from the belly
var too_far := 0.0                                # so much lower the trunk would have to be for every hoof to reach its place
var _legs: Array[Dictionary] = []


func _init(skeleton: Skeleton3D) -> void:
	bones = skeleton
	for i in bones.get_bone_count():
		at[bones.get_bone_name(i)] = i
		up.append(bones.get_bone_parent(i))
		rest.append(bones.get_bone_global_rest(i).origin)
		turn.append(Basis())
	place = rest.duplicate()
	for n in 4:
		var d := {side = "_R" if n % 2 == 0 else "_L"}
		for b: String in FORE if n < 2 else HIND:
			d[b] = at[b + d.side]
		d.end = d.hoof if n < 2 else d.hhoof
		d.ankle = d.fet if n < 2 else d.het
		if n < 2:
			d.v1 = rest[d.knee] - rest[d.elbow]
			d.v2 = rest[d.fet] - rest[d.knee]
		else:                                             # stifle and hock always bend together, so thigh and cannon stay side by side: two bones again
			d.v1 = (rest[d.stifle] - rest[d.thigh]) + (rest[d.het] - rest[d.hock])
			d.v2 = rest[d.hock] - rest[d.stifle]
		d.sq1 = _square(d.v1, Vector3.FORWARD).transposed()
		d.sq2 = _square(d.v2, Vector3.FORWARD).transposed()
		_legs.append(d)
		home.append(rest[d.end] + SOLE)
		sole[n].origin = home[n]


## a frame with its -Y along `a` and its Z as near to `b` as it can be
static func _square(a: Vector3, b: Vector3) -> Basis:
	var y := -a.normalized()
	var x := y.cross(b).normalized()
	return Basis(x, y, x.cross(y))


func _child(i: int, b: Basis) -> void:
	var p := up[i]
	place[i] = place[p] + turn[p] * (rest[i] - rest[p])
	turn[i] = b


func joint(n: String) -> Vector3:
	return place[at[n]]


## where a point is now that rides along with a bone
func carried(n: String, rest_point: Vector3) -> Vector3:
	return place[at[n]] + turn[at[n]] * (rest_point - rest[at[n]])


func pose() -> void:
	var b: int = at.body
	place[b] = rest[b] + lift
	turn[b] = Basis.from_euler(tilt)
	var f: int = at.front
	_child(f, turn[b] * Basis.from_euler(bend))
	var most := 0.0                                       # the neck: more of the bend sits low, more of the turn high
	for n: Array in [["neck_a", 0.42, 0.30], ["neck_b", 0.74, 0.66], ["neck_c", 1.0, 1.0]]:
		_child(at[n[0]], turn[f] * Basis.from_euler(Vector3(neck.x * n[1], neck.y * n[2], neck.z * n[2])))
	_child(at.head, head)
	_child(at.jaw, head * Basis(Vector3.RIGHT, jaw))
	_child(at.brow, head * Basis.from_euler(Vector3(tuft.x, 0, tuft.y)))
	_child(at.cord, Basis(Vector3.UP, head.get_euler().y) * Basis.from_euler(Vector3(tuft.x * 2.0, 0, tuft.y * 1.6)))       # it hangs, however the head is held
	_child(at.peak, head * Basis.from_euler(Vector3(tuft.x * 0.8, 0, tuft.y * 0.8)))
	for s in 2:
		_child(at["ear" + ["_R", "_L"][s]], head * Basis.from_euler(ear[s]))
		_child(at["flap" + ["_R", "_L"][s]], turn[b] * Basis(Vector3.BACK, flap[s] * [1.0, -1.0][s]))
	for i in 4:
		var t: int = at["tail_%d" % i]
		_child(t, turn[up[t]] * Basis.from_euler(Vector3(tail[i].x, 0, tail[i].y)))
	for n in 4:
		most = maxf(most, _leg(n))
	too_far = most
	for i in up.size():
		var p := up[i]
		if p < 0:
			bones.set_bone_pose_position(i, place[i])
			bones.set_bone_pose_rotation(i, turn[i].get_rotation_quaternion())
		else:
			bones.set_bone_pose_rotation(i, (turn[p].transposed() * turn[i]).get_rotation_quaternion())


## from the hoof upwards and from the trunk downwards, until they meet
func _leg(n: int) -> float:
	var d := _legs[n]
	var hoof := sole[n].basis
	var pastern := hoof * Basis(Vector3.RIGHT, fold[n])
	var end := sole[n].origin - hoof * SOLE               # the hoof's joint
	var ankle: Vector3 = end - pastern * (rest[d.end] - rest[d.ankle])
	var root: int = d.elbow if n < 2 else d.thigh
	if n < 2:                                             # the shoulder blade swings along, that is half of a horse's stride
		var f: int = at.front
		var from := place[f] + turn[f] * (rest[d.blade] - rest[f])
		var reach := turn[f].transposed() * (ankle - from)
		var was := rest[d.ankle] - rest[d.blade]
		var swing := atan2(-reach.z, -reach.y) - atan2(-was.z, -was.y)
		var up_ := clampf(1.0 - reach.length() / was.length(), 0.0, 0.4)
		_child(d.blade, turn[f] * Basis(Vector3.RIGHT, swing * 0.62))
		_child(d.arm, turn[f] * Basis(Vector3.RIGHT, swing * 0.72 + up_ * 0.9))
		_child(d.elbow, turn[d.arm])
	else:
		_child(d.thigh, turn[at.body])
	var to := ankle - place[root]
	var l1: float = d.v1.length()
	var l2: float = d.v2.length()
	var far := clampf(to.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9985)
	var short := maxf(0.0, to.length() - far)
	var way := to.normalized()
	var ahead := turn[at.front if n < 2 else at.body] * Vector3.FORWARD
	ahead = (ahead - way * ahead.dot(way)).normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var mid := way * x + ahead * sqrt(maxf(0.0, l1 * l1 - x * x))
	var a := _square(mid, ahead) * (d.sq1 as Basis)
	var b := _square(way * far - mid, ahead) * (d.sq2 as Basis)
	if n < 2:
		turn[d.elbow] = a
		_child(d.knee, b)
	else:
		turn[d.thigh] = a
		_child(d.stifle, b)
		_child(d.hock, a)
	_child(d.ankle, pastern)
	_child(d.end, hoof)
	return short
