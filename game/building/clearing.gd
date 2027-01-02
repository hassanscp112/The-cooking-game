class_name HouseClearing
extends RefCounted
## Takes the plants away where a house stands, and gives them back where it stands no longer. Works on any land whose plants stand in MultiMeshes.
var land: Node3D
var house: House
var _known := {}                                            # node: [[row, its place in the house's measures, its twelve numbers, gone], ...]
var _last := []


func _init(l: Node3D, h: House) -> void:
	land = l
	house = h


## looks for plants that have come new, and sorts out all of them anew when the house has changed
func tidy() -> void:
	var back := house.transform.affine_inverse()
	var far := HousePlan.LONG.y + 2.0
	var new := false
	for n: Node in land.get_children():
		if not n is MultiMeshInstance3D or _known.has(n):
			continue
		var m := n as MultiMeshInstance3D
		_known[n] = []
		if m.multimesh == null or m.multimesh.instance_count < 2 or m.extra_cull_margin > 1000.0:
			continue
		var box: AABB = m.transform * (m.custom_aabb if m.custom_aabb.size != Vector3.ZERO else m.get_aabb())
		if not box.grow(far).has_point(house.position) or box.size.y > 12.0:
			continue
		for i in m.multimesh.instance_count:
			var t := m.multimesh.get_instance_transform(i)
			var q := back * (m.transform * t.origin)
			if q.x > -1.0 and q.z > -1.0 and q.x < far and q.z < far and absf(q.y) < 1.5:
				_known[n].append([i, q, t, false])
				new = true
	for n: Variant in _known.keys():
		if not is_instance_valid(n):
			_known.erase(n)
	var now := [house.plan.long.duplicate(), _known.size()]
	if now == _last and not new:
		return
	_last = now
	var l := house.plan.long
	for n: MultiMeshInstance3D in _known:
		for r: Array in _known[n]:
			var q: Vector3 = r[1]
			var in_ := (q.x > -0.12 and q.x < l[0] + 0.15 and q.z > -0.12 and q.z < HousePlan.DEEP) or (q.z > -0.12 and q.z < l[1] + 0.15 and q.x > -0.12 and q.x < HousePlan.DEEP)
			if in_ != r[3]:
				r[3] = in_
				n.multimesh.set_instance_transform(r[0], Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (r[2] as Transform3D).origin - Vector3(0, 3, 0)) if in_ else r[2])
