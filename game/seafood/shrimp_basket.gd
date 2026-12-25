extends Pantry.Crate
## A smaller reed basket in the pool, beside that of the carp: shrimps on wet leaves

const SMALL := Vector3(0.66, 0.70, 0.66)
## those that only fill it up: x, z, turned. They lie flat, a C each, like the real ones on top of them
const UNDER := [[-0.115, -0.005, 40.0], [-0.040, -0.012, 215.0], [0.040, -0.008, 120.0], [0.118, 0.008, 300.0], [-0.030, 0.074, 10.0], [0.030, -0.088, 170.0]]


func build() -> void:
	var m := MeshInstance3D.new()
	m.mesh = Seafood._mesh("Basket")
	m.material_override = Paint.mat(Seafood.SHEET)
	m.scale = SMALL
	add_child(m)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Foods.whole("shrimp").to_mesh(Vector3.ZERO)
	mm.instance_count = UNDER.size()
	for k in UNDER.size():
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, deg_to_rad(UNDER[k][2])) * Basis(Vector3.BACK, PI / 2), Vector3(UNDER[k][0], 0.060 + 0.002 * (k % 2), UNDER[k][1])))
	var look := Shrimp.lying()
	look.set_shader_parameter("lit", 0.4)                     # so pale among the leaves that one sees from the bank what it is
	var h := MultiMeshInstance3D.new()
	h.multimesh = mm
	h.material_override = look
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(h)
	var s := CylinderShape3D.new()
	s.radius = 0.155
	s.height = 0.105
	var c := CollisionShape3D.new()
	c.shape = s
	c.position.y = 0.0525
	add_child(c)


func over(p: Vector3) -> bool:
	var q := global_transform.affine_inverse() * p
	return Vector2(q.x / 0.165, q.z / 0.13).length() < 1.1 and q.y > -0.1 and q.y < 0.4
