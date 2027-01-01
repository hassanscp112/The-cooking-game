class_name Puppet
extends RefCounted
## Moves the bones of a traveler, whatever its size. Everything is given in the traveler's own space: zero on the ground between
## its feet, looking to -Z. The measures come from the skeleton itself, so a taller or thinner figure needs no new numbers.
##
## Bones it knows (R and L): hips spine chest neck head, collar_ arm_ elbow_ hand_, thigh_ knee_ foot_ toe_, and every bone
## that starts with thumb_ or finger_ and ends in _R or _L closes with the hand. At rest no bone is turned. What hangs is moved by
## clothes.gd. A bone nobody knows (a pack, a lantern) rides along with its parent; `helm` can be lifted, `visor` opened and
## the little `stove_door` shut.

const SIDES := ["R", "L"]
const SIGN: Array[float] = [1.0, -1.0]
const BENDS := 1.45                      # so far a wrist bends, radians
const FINGERS := 0.10                    # from the wrist to where they hold something, metres,
const KNUCKLES := 0.102                  # and to the last joint, in a grown-up's hand

var bones: Skeleton3D
var at := {}                          # name -> number
var up := PackedInt32Array()          # parents
var rest := PackedVector3Array()      # where each joint is at rest
var place := PackedVector3Array()     # where it is now
var turn: Array[Basis] = []           # and how far it is turned from its rest
var fingers := [[], []]
var small := 1.0                      # its hands against a grown-up's: a child's are smaller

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
var knees := 0.22                     # how far they point outwards, against to the front. On a horse a good deal more
var tall_leg := 0.0
var _side: Array[Dictionary] = []                  # numbers and measures of the limbs, looked up once
var _fist: Array[float] = [-1.0, -1.0]             # how the fingers were last set
var _body: Array[int] = []                         # bones that are set every frame: all but the fingers
var ankle := 0.0
var _riders: Array[int] = []                       # bones that only go along
var helm := Transform3D()                          # how the helmet is lifted off the head
var visor := 0.0                                   # how far the visor is open, radians
var door := 0.0                                      # how far a small door before its face is turned, radians
var clothes: Clothes                               # whatever hangs on it, if it wears any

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
	var far := 0.0
	for f: int in fingers[0]:
		far = maxf(far, rest[f].distance_to(rest[at.hand_R]))
	if far > 0.0 and far < KNUCKLES * 0.85:
		small = far / KNUCKLES
	place = rest.duplicate()
	hips.origin = rest[at.hips]
	neck = Basis()
	tall_leg = _long("thigh_R", "knee_R") + _long("knee_R", "foot_R")
	ankle = rest[at.foot_R].y
	for s in 2:
		_side.append(_measure(s))
	for i in up.size():
		if i not in fingers[0] and i not in fingers[1]:
			_body.append(i)
			if not _known(bones.get_bone_name(i)):
				_riders.append(i)
	for s in 2:
		foot[s].origin = rest[at["foot_" + SIDES[s]]]
		hand[s].origin = rest[at["hand_" + SIDES[s]]]


static func _known(n: String) -> bool:
	for k in ["cloak_", "hem_", "collar_", "arm_", "elbow_", "hand_", "thigh_", "knee_", "foot_", "toe_"]:
		if n.begins_with(k):
			return true
	return n in ["hips", "spine", "chest", "neck", "head", "tail", "tip", "bag"] or hangs(n)


## these fall straight down from where they are fixed, and swing
static func hangs(n: String) -> bool:
	return n == "lantern" or n.begins_with("hang_")


func _measure(s: int) -> Dictionary:
	var n: String = "_" + SIDES[s]
	var d := {}
	for b in ["thigh", "knee", "foot", "toe", "collar", "arm", "elbow", "hand"]:
		d[b] = at[b + n]
	d.leg = _limb(d.thigh, d.knee, d.foot, Vector3(0, 0, -1))
	d.reach = _limb(d.arm, d.elbow, d.hand, Vector3(0, 0, 1))
	var along := (rest[d.hand] - rest[d.elbow]).normalized()
	var palm := Vector3(-SIGN[s], 0, 0)
	palm = (palm - along * palm.dot(along)).normalized()
	d.curl = along.cross(palm).normalized()                      # turning about this takes a finger into the palm
	d.along = along
	d.wrist = _square(along, Vector3(-SIGN[s], 0, 0)).transposed()
	return d


func _limb(a: int, b: int, c: int, bends: Vector3) -> Array:
	return [a, b, c, rest[a].distance_to(rest[b]), rest[b].distance_to(rest[c]),
			_square(rest[b] - rest[a], bends).transposed(), _square(rest[c] - rest[b], bends).transposed()]


func _long(a: String, b: String) -> float:
	return rest[at[a]].distance_to(rest[at[b]])


func arm_length() -> float:
	return _long("arm_R", "elbow_R") + _long("elbow_R", "hand_R")


## how far a wrist is bent right now, radians: 0 hand and forearm in one line
func bent(s: int) -> float:
	var d := _side[s]
	return (turn[d.hand] * (d.along as Vector3)).angle_to(place[d.hand] - place[d.elbow])


## where its fingers hold something: right now, or with the wrist at `h`
func tips(s: int, h := Transform3D(turn[_side[s].hand], place[_side[s].hand])) -> Vector3:
	return h * ((_side[s].along as Vector3) * FINGERS * small)


## which way a wrist has to be turned so that its fingers point along `along` and its palm looks to `palm`
func wrist(s: int, along: Vector3, palm: Vector3) -> Basis:
	return _square(along, palm) * (_side[s].wrist as Basis)


## a frame with its -Y along `a` and its Z as near to `b` as it can be
static func _square(a: Vector3, b: Vector3) -> Basis:
	var y := -a.normalized()
	var x := y.cross(b)
	x = x.normalized() if x.length_squared() > 1e-8 else y.cross(Vector3(0.31, 0.2, 0.9)).normalized()
	return Basis(x, y, x.cross(y))


func _child(i: int, b: Basis) -> void:
	var p := up[i]
	place[i] = place[p] + turn[p] * (rest[i] - rest[p])
	turn[i] = b


## where a joint is right now, and a point that rides along with it
func joint(n: String) -> Vector3:
	return place[at[n]]


func carried(n: String, rest_point: Vector3) -> Vector3:
	return place[at[n]] + turn[at[n]] * (rest_point - rest[at[n]])


## two bones that together reach for a point
func _reach(limb: Array, to: Vector3, hint: Vector3) -> void:
	var a: int = limb[0]
	var b: int = limb[1]
	var l1: float = limb[3]
	var l2: float = limb[4]
	var d := to - place[a]
	var far := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.998)
	var dir := d.normalized() if d.length_squared() > 1e-8 else Vector3.DOWN
	var side := hint - dir * hint.dot(dir)
	side = side.normalized() if side.length_squared() > 1e-6 else dir.cross(Vector3.RIGHT).normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var mid := place[a] + dir * x + side * sqrt(maxf(0.0, l1 * l1 - x * x))
	var end := place[a] + dir * far
	turn[a] = _square(mid - place[a], side) * (limb[5] as Basis)
	place[b] = mid
	turn[b] = _square(end - mid, side) * (limb[6] as Basis)
	place[limb[2]] = end


## An arm reaches for `h`. No wrist bends further than BENDS: first the elbow comes up behind the hand, then the hand turns the rest
## of the way about its fingertips, which stay where they are
func _arm(d: Dictionary, h: Transform3D, hint: Vector3) -> Basis:
	_reach(d.reach, h.origin, hint)
	var a := h.basis * (d.along as Vector3)
	var over := a.angle_to(place[d.hand] - place[d.elbow]) - BENDS
	if over <= 0.0:
		return h.basis
	hint = hint.normalized().lerp(-a, minf(over * 0.5, 0.25))
	_reach(d.reach, h.origin, hint)
	for i in 6:
		a = h.basis * (d.along as Vector3)
		var f := (place[d.hand] - place[d.elbow]).normalized()
		over = a.angle_to(f) - BENDS
		if over < 0.01:
			break
		var about := a.cross(f)
		if about.length_squared() < 1e-4:
			about = h.basis * (d.curl as Vector3)
		var tips := h.origin + a * FINGERS * small
		h.basis = Basis(about.normalized(), over) * h.basis
		if i == 5:                                                 # it can't be had without moving the fingertips
			break
		h.origin = tips - h.basis * (d.along as Vector3) * FINGERS * small
		_reach(d.reach, h.origin, hint)
	return h.basis


## first the trunk: after this the hands know where chest, head and shoulders are
func trunk() -> void:
	var h: int = at.hips
	var c: int = at.chest
	place[h] = hips.origin
	turn[h] = hips.basis
	_child(at.spine, hips.basis * Basis.from_euler(back * 0.45))
	_child(c, hips.basis * Basis.from_euler(back))
	_child(at.neck, Basis(turn[c].get_rotation_quaternion().slerp(neck.get_rotation_quaternion(), 0.45)))
	_child(at.head, neck)
	for s in 2:
		var d := _side[s]
		_child(d.collar, turn[c])
		place[d.collar] += turn[c] * Vector3(0, shrug[s], 0)
		_child(d.arm, turn[c])


## then arms and legs, and all of it onto the skeleton
func limbs(dt := 0.0) -> void:
	var c: int = at.chest
	for s in 2:
		var d := _side[s]
		_child(d.thigh, hips.basis)
		_reach(d.leg, foot[s].origin, hips.basis * Vector3(SIGN[s] * knees, 0, -1) + foot[s].basis * Vector3(0, 0, -0.6))
		turn[d.foot] = foot[s].basis
		_child(d.toe, foot[s].basis * Basis(Vector3.RIGHT, toe[s]))
		turn[d.hand] = _arm(d, hand[s], turn[c] * elbow[s])
		if absf(close[s] - _fist[s]) > 0.002:
			_fist[s] = close[s]
			for f: int in fingers[s]:
				var much: float = close[s] * (0.75 if bones.get_bone_name(f).begins_with("thumb_") else 1.35)
				bones.set_bone_pose_rotation(f, Quaternion(d.curl, much))
	if clothes:
		clothes.follow(dt)
	for i in _riders:
		_child(i, turn[up[i]])
		match bones.get_bone_name(i):
			"helm":
				turn[i] = turn[i] * helm.basis
				place[i] += turn[up[i]] * helm.origin
				bones.set_bone_pose_position(i, rest[i] - rest[up[i]] + helm.origin)
			"visor":
				turn[i] = turn[i] * Basis(Vector3.RIGHT, visor)
			"stove_door":
				turn[i] = turn[i] * Basis(Vector3.UP, door)
	for i in _body:
		var p := up[i]
		if p < 0:
			bones.set_bone_pose_position(i, place[i])
			bones.set_bone_pose_rotation(i, turn[i].get_rotation_quaternion())
		else:
			bones.set_bone_pose_rotation(i, (turn[p].transposed() * turn[i]).get_rotation_quaternion())
	for s in 2:
		var i: int = _side[s].collar
		bones.set_bone_pose_position(i, turn[c].transposed() * (place[i] - place[up[i]]))
