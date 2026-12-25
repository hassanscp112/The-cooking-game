class_name KebabBoard
extends Table
## The board at the end of the manqal, where the bread waits and the sumac stands. A table like the others for putting things down, see core/table.gd;
## the manqal itself is under it, and takes it along when it goes somewhere else.

func _init() -> void:
	spot = "manqal"
	half = Manqal.BOARD.size * 0.5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0, 0.044, half.y * 2.0)
	box.margin = 0.004
	c.shape = box
	c.position.y = -0.022
	b.add_child(c)
	add_child(b)


## `m`: where the manqal is
func goes_to(m: Transform3D) -> void:
	var c := Manqal.BOARD.get_center()
	transform = m * Transform3D(Basis(), Vector3(c.x, Manqal.BOARD_TOP, c.y))
	at = Vector2(position.x, position.z)
	turn = m.basis.get_euler().y
	top = position.y
