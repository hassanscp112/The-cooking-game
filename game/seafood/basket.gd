extends Pantry.Crate
## The reed basket in the pool: two carp lie on wet leaves in it, just above the water. A crate like those on the counter, see pantry/pantry.gd


func build() -> void:
	var m := MeshInstance3D.new()
	m.mesh = Seafood._mesh("Basket")
	m.material_override = Paint.mat(Seafood.SHEET)
	add_child(m)
	var s := CylinderShape3D.new()
	s.radius = 0.24
	s.height = 0.15
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.075
	add_child(c)


func over(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x / 0.27, q.z / 0.21).length() < 1.1 and q.y > -0.1 and q.y < 0.5
