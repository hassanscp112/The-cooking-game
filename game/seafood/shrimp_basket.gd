extends Pantry.Crate
## A smaller reed basket in the pool, beside that of the carp: shrimps on wet leaves

const SMALL := Vector3(0.62, 0.52, 0.62)
const HEAP := {many = [[4, 3, 0.080, 0.056, 0.052], [4, 2, 0.099, 0.052, 0.062]], turn = 180.0, tip = 80.0}


func build() -> void:
	var m := MeshInstance3D.new()
	m.mesh = Seafood._mesh("Basket")
	m.material_override = Paint.mat(Seafood.SHEET)
	m.scale = SMALL
	add_child(m)
	var h: MultiMeshInstance3D = (get_parent() as Pantry)._heap("shrimp", HEAP)
	h.material_override = Shrimp.lying()
	add_child(h)
	var s := CylinderShape3D.new()
	s.radius = 0.145
	s.height = 0.11
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.055
	add_child(c)


func over(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x / 0.165, q.z / 0.13).length() < 1.1 and q.y > -0.1 and q.y < 0.4
