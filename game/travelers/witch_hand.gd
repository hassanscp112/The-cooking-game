class_name WitchHand
extends Node3D
## One of the witch's hands with its long arm. Others say where the palm should be and what the fingers do;
## here it becomes living movement: the elbow trails, fingers follow one after the other, the sleeve hangs and swings.
##
## Hand space: zero is the middle of the palm, fingers point to -Z, the back of the hand is +Y.
## Everything is in the space of the parent (the traveler's place at the counter), in metres.

const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const EAVE := Vector2(0.60, 1.96)              # the roof's edge as seen from the counter's edge: how far out, how high. The arm has to go round it
const SHARE := [[1.0, 0.9, 0.0, 0.0], [1.0, 0.95, 0.8, 0.45], [1.0, 0.95, 0.8, 0.45], [1.0, 0.95, 0.8, 0.45], [1.0, 0.95, 0.8, 0.45]]

static var _sizes := {}
var side := 1.0                                # 1 her right hand, -1 her left
var palm := Transform3D(Basis(), Vector3(0, 4.5, 1.2))      # where the palm is wanted
var fan := PackedFloat32Array([0, 0, 0, 0, 0])              # for each finger: sideways,
var lift := PackedFloat32Array([0, 0, 0, 0, 0])             # bend at the knuckle (minus is up),
var curl := PackedFloat32Array([0.2, 0.2, 0.2, 0.2, 0.2])   # bend of all the joints beyond it
var stands := PackedFloat32Array([0, 0, 0, 0, 0])           # 1: this fingertip stays on `floor_y`, whatever the hand does
var floor_y := 1.0
var tremble := 1.0
var shown := Transform3D()                     # where the palm really is, after all the swinging

var _sk: Skeleton3D
var _mesh: MeshInstance3D
var _bone := {}
var _rest := []                                # [finger][joint] resting place of the joint in its parent
var _tip := []                                 # [finger] tip in the last joint's space
var _nail := []
var _at := Soft.new(Vector3(0, 4.5, 1.2), 2.4, 0.85)
var _turn := Soft.new(Vector4(0, 0, 0, 1), 2.1, 0.72)
var _elbow := Soft.new(Vector3(0, 1, 0.4), 1.5, 0.6)
var _up := Soft.new(Vector3(0, 1, 0.2), 0.9, 0.6)
var _hang := Soft.new(Vector3(0, -1, 0), 1.2, 0.35)
var _f := []                                   # [finger] of Soft(Vector3(fan, lift, curl))
var _down := PackedFloat32Array([0, 0, 0, 0, 0])
var _t := randf() * 50.0


func setup(which: float, skin: Material) -> void:
	side = which
	if _sizes.is_empty():
		_sizes = JSON.parse_string(FileAccess.get_file_as_string("res://assets/travelers/witch.json"))
	var m: Node3D = load("res://assets/travelers/witch_%s.glb" % ("right" if side > 0 else "left")).instantiate()
	add_child(m)
	Paint.dress(m, skin)
	_sk = m.find_children("*", "Skeleton3D", true, false)[0]
	_mesh = m.find_children("*", "MeshInstance3D", true, false)[0]
	_mesh.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in _sk.get_bone_count():
		_bone[_sk.get_bone_name(i)] = i
	for n in 5:
		var js := []
		var k := 1
		while _bone.has(FINGERS[n] + str(k)):
			js.append(_sk.get_bone_rest(_bone[FINGERS[n] + str(k)]))
			k += 1
		js[0] = Transform3D(Basis(), Vector3(0, 0, _sizes.wrist)) * js[0]      # from the wrist's space into hand space
		_rest.append(js)
		var s: Dictionary = _sizes.fingers[FINGERS[n]]
		_tip.append(Vector3(0, -float(s.tip) * 0.9, -float(s.len[-1])))
		_nail.append(Vector3(0, -float(s.tip) * 0.5, -float(s.len[-1]) - float(s.nail)))
		_f.append(Soft.new(Vector3(0, 0, 0.2), [3.0, 3.6, 3.2, 2.8, 2.4][n], 0.68))


## a joint chain with these bends; gives the last joint in hand space
func _chain(n: int, v: Vector3) -> Transform3D:
	var t: Transform3D = _rest[n][0]
	t.basis = t.basis * Basis(Vector3.UP, -v.x * side) * Basis(Vector3.RIGHT, -v.y)
	for k in range(1, _rest[n].size()):
		var r: Transform3D = _rest[n][k]
		t = t * r
		t.basis = t.basis * Basis(Vector3.RIGHT, -v.z * float(SHARE[n][k]))
	return t


func tip_at(n: int, v: Vector3) -> Vector3:
	return _chain(n, v) * _tip[n]


func nail_at(n: int, v: Vector3) -> Vector3:
	return _chain(n, v) * _nail[n]


## where the palm must be so that this finger, bent like this, touches `spot` with its nail
func touching(n: int, v: Vector3, turned: Basis, spot: Vector3) -> Transform3D:
	return Transform3D(turned, spot - turned * nail_at(n, v))


## the bends that bring a fingertip to a point in hand space
func reach(n: int, to: Vector3, start := Vector3(0, 0.3, 0.5)) -> Vector3:
	var v := start
	var step := 0.35
	var best := tip_at(n, v).distance_squared_to(to)
	while step > 0.004:
		var better := false
		for a in 3:
			for s in [-1.0, 1.0]:
				var w := v
				w[a] += s * step * (0.5 if a == 0 else 1.0)
				w = w.clamp(Vector3(-0.55, -0.9, -0.15), Vector3(0.55, 1.6, 1.7))
				var d := tip_at(n, w).distance_squared_to(to)
				if d < best:
					best = d
					v = w
					better = true
		if not better:
			step *= 0.5
	return v


## all five at once: [[fan, lift, curl], ...], thumb first
func pose(p: Array, stand := 0.0) -> void:
	for n in 5:
		fan[n] = p[n][0]
		lift[n] = p[n][1]
		curl[n] = p[n][2]
		stands[n] = stand


func finger(n: int, v: Vector3) -> void:
	fan[n] = v.x
	lift[n] = v.y
	curl[n] = v.z


func jump() -> void:
	_at.jump(palm.origin)
	var q := palm.basis.get_rotation_quaternion()
	_turn.jump(Vector4(q.x, q.y, q.z, q.w))
	for n in 5:
		_f[n].jump(Vector3(fan[n], lift[n], curl[n]))
		_down[n] = stands[n]


func frame(dt: float) -> void:
	_t += dt
	# ---- the palm: it follows, and it is never quite still
	var alive := Vector3(sin(_t * 1.7) * 0.0022 + sin(_t * 4.1) * 0.0008, sin(_t * 1.13 + 1.0) * 0.0030, sin(_t * 1.4 + 2.0) * 0.0020) * tremble
	var p: Vector3 = _at.follow(palm.origin + alive, dt)
	var q := palm.basis.get_rotation_quaternion()
	var qv := Vector4(q.x, q.y, q.z, q.w)
	if qv.dot(_turn.now) < 0.0:
		qv = -qv
	var qn: Vector4 = _turn.follow(qv, dt).normalized()
	_turn.now = qn
	shown = Transform3D(Basis(Quaternion(qn.x, qn.y, qn.z, qn.w)), p)
	# ---- the arm: out under the roof's edge, then up into the dark
	var wrist := shown * Vector3(0, 0, _sizes.wrist)
	var out := Vector3(side * 0.10, 1.0, 0.42).normalized()
	if wrist.y < EAVE.y:
		var round_it := Vector3(side * 0.05, EAVE.y - wrist.y, EAVE.x - wrist.z)
		if round_it.z / round_it.y > out.z / out.y:
			out = round_it.normalized()
	var el: Vector3 = _elbow.follow(out, dt).normalized()
	if wrist.y < EAVE.y and el.y > 0.0:                          # the swing may not go through the roof
		var need := (EAVE.x - wrist.z) / (EAVE.y - wrist.y)
		if el.z / el.y < need:
			el = Vector3(el.x, el.y, need * el.y).normalized()
	var elbow := wrist + el * float(_sizes.forearm)
	var ua: Vector3 = _up.follow(Vector3(side * 0.16, 1.0, 0.10 + 0.25 * clampf(1.4 - el.y, 0.0, 1.0)).normalized(), dt).normalized()
	var shoulder := elbow + ua * float(_sizes.arm)
	var roll := shown.basis.y.lerp(Vector3(0, 0.3, -1), 0.35)
	var fore := Transform3D(_aim(-el, roll), elbow)
	var arm := Transform3D(_aim(-ua, fore.basis.y), shoulder)
	_bone_to(_bone.Arm, arm)
	_bone_to(_bone.Forearm, arm.affine_inverse() * fore)
	_bone_to(_bone.Hand, fore.affine_inverse() * Transform3D(shown.basis, wrist))
	# ---- the sleeve hangs from the arm and swings after it
	var hang: Vector3 = _hang.follow((-el).slerp(Vector3.DOWN, 0.6), dt).normalized()
	var bend := (-el).angle_to(hang)
	if bend > 0.001:
		var ax := fore.basis.inverse() * (-el).cross(hang).normalized()
		bend = minf(bend, 0.24)
		for s in 2:
			var i: int = _bone["Sleeve%d" % (s + 1)]
			_sk.set_bone_pose_rotation(i, _sk.get_bone_rest(i).basis.get_rotation_quaternion() * Quaternion(ax, bend * (0.55 if s == 0 else 0.45)))
	# ---- fingers
	for n in 5:
		var want := Vector3(fan[n], lift[n], curl[n])
		_down[n] = move_toward(_down[n], stands[n], dt * 7.0)
		var v: Vector3 = _f[n].follow(want, dt)
		v.y += sin(_t * (1.3 + n * 0.21) + n * 1.7) * 0.012 * tremble
		if _down[n] > 0.0:
			v.y = lerpf(v.y, _stand(n, v), smoothstep(0.0, 1.0, _down[n]))
		for k in _rest[n].size():
			var i: int = _bone[FINGERS[n] + str(k + 1)]
			var r: Basis = _sk.get_bone_rest(i).basis
			if k == 0:
				r = r * Basis(Vector3.UP, -v.x * side) * Basis(Vector3.RIGHT, -v.y)
			else:
				r = r * Basis(Vector3.RIGHT, -v.z * float(SHARE[n][k]))
			_sk.set_bone_pose_rotation(i, r.get_rotation_quaternion())


## the knuckle bend with which this fingertip just touches the table
func _stand(n: int, v: Vector3) -> float:
	var a := -0.8
	var b := 1.5
	for i in 9:
		var m := (a + b) * 0.5
		var c := shown * _chain(n, Vector3(v.x, m, v.z))
		if minf((c * _tip[n]).y, (c * _nail[n]).y) > floor_y + 0.002:
			a = m
		else:
			b = m
	return a


func _aim(toward: Vector3, up: Vector3) -> Basis:
	var z := -toward
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z)


func _bone_to(i: int, t: Transform3D) -> void:
	_sk.set_bone_pose_position(i, t.origin)
	_sk.set_bone_pose_rotation(i, t.basis.orthonormalized().get_rotation_quaternion())
