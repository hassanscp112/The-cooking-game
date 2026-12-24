class_name StandIn
## A plain grey figure to try the movement on, in any size: the movement has to fit whoever is modelled next. Same bones as the real ones.

const JOINTS := [
	["hips", "", Vector3(0, 0.92, 0)], ["spine", "hips", Vector3(0, 1.04, 0.01)], ["chest", "spine", Vector3(0, 1.20, 0.015)],
	["neck", "chest", Vector3(0, 1.45, 0.01)], ["head", "neck", Vector3(0, 1.54, -0.01)]]
const RIGHT := [
	["collar_", "chest", Vector3(0.05, 1.40, 0.0)], ["arm_", "collar_", Vector3(0.205, 1.385, 0.01)], ["elbow_", "arm_", Vector3(0.325, 1.135, 0.02)],
	["hand_", "elbow_", Vector3(0.42, 0.905, -0.01)], ["finger_a_", "hand_", Vector3(0.455, 0.815, -0.02)], ["finger_b_", "finger_a_", Vector3(0.475, 0.765, -0.025)],
	["thumb_a_", "hand_", Vector3(0.415, 0.865, -0.05)],
	["thigh_", "hips", Vector3(0.105, 0.90, 0.0)], ["knee_", "thigh_", Vector3(0.115, 0.50, -0.015)], ["foot_", "knee_", Vector3(0.12, 0.095, 0.03)],
	["toe_", "foot_", Vector3(0.125, 0.035, -0.105)]]


static func build(_kind := "", high := 1.0, broad := 1.0, arms := true) -> Skeleton3D:
	var sk := Skeleton3D.new()
	var list := JOINTS.duplicate(true)
	for s in 2:
		var x := Vector3(1 if s == 0 else -1, 1, 1)
		var n := "R" if s == 0 else "L"
		for j in RIGHT:
			list.append([j[0] + n, j[1] + n if String(j[1]).ends_with("_") else j[1], j[2] * x])
	var where := {}
	for j in list:
		j[2] = Vector3(j[2]) * Vector3(broad, high, high)
		var i := sk.add_bone(j[0])
		where[j[0]] = j[2]
		if j[1]:
			sk.set_bone_parent(i, sk.find_bone(j[1]))
		sk.set_bone_rest(i, Transform3D(Basis(), j[2] - (where[j[1]] if j[1] else Vector3.ZERO)))
	sk.reset_bone_poses()
	var grey := _mat(0.40)
	var dark := _mat(0.24)
	var k := Vector3(broad, high, high)
	_limb(sk, where, "hips", Vector3(-0.07, 0.95, 0) * k, Vector3(0.07, 0.95, 0) * k, 0.135 * broad, grey)
	_limb(sk, where, "spine", Vector3(0, 1.05, 0) * k, Vector3(0, 1.18, 0) * k, 0.15 * broad, dark)
	_limb(sk, where, "chest", Vector3(-0.08, 1.30, 0) * k, Vector3(0.08, 1.30, 0) * k, 0.165 * broad, grey)
	_limb(sk, where, "head", Vector3(0, 1.61, 0.01) * k, Vector3(0, 1.69, 0.02) * k, 0.178, dark)
	for n in ["R", "L"]:
		if arms:
			_limb(sk, where, "arm_" + n, where["arm_" + n], where["elbow_" + n], 0.062, grey)
			_limb(sk, where, "elbow_" + n, where["elbow_" + n], where["hand_" + n], 0.055, dark)
			_limb(sk, where, "hand_" + n, where["hand_" + n], where["finger_a_" + n], 0.042, grey)
			_limb(sk, where, "finger_a_" + n, where["finger_a_" + n], where["finger_b_" + n], 0.034, grey)
			_limb(sk, where, "finger_b_" + n, where["finger_b_" + n], where["finger_b_" + n] * 2.0 - where["finger_a_" + n], 0.030, grey)
			_limb(sk, where, "thumb_a_" + n, where["thumb_a_" + n], where["thumb_a_" + n] + Vector3(0, -0.045, -0.02), 0.022, grey)
		_limb(sk, where, "thigh_" + n, where["thigh_" + n], where["knee_" + n], 0.085, dark)
		_limb(sk, where, "knee_" + n, where["knee_" + n], where["foot_" + n], 0.068, grey)
		_limb(sk, where, "foot_" + n, where["foot_" + n] + Vector3(0, -0.038, 0.025), where["toe_" + n] + Vector3(0, 0.022, 0), 0.056, dark)
		_limb(sk, where, "toe_" + n, where["toe_" + n] + Vector3(0, 0.017, 0), where["toe_" + n] + Vector3(0, 0.015, -0.05), 0.050, dark)
	return sk


static func _mat(v: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(v, v, v * 1.02)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m


static func _limb(sk: Skeleton3D, where: Dictionary, bone: String, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var hold := sk.get_node_or_null("on_" + bone) as BoneAttachment3D
	if hold == null:
		hold = BoneAttachment3D.new()
		hold.name = "on_" + bone
		sk.add_child(hold)
		hold.bone_name = bone
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = a.distance_to(b) + 2.0 * r
	c.radial_segments = 10
	c.rings = 3
	var n := MeshInstance3D.new()
	n.mesh = c
	n.material_override = m
	n.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) if absf((b - a).normalized().y) < 0.9999 else Basis()
	n.position = (a + b) * 0.5 - where[bone]
	hold.add_child(n)
