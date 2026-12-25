class_name LowTable
extends Table
## The low table in front of the log at the fish's side of the fire: the sauces stand on it, and the big tray everybody eats from.
## A table like the others for putting things down, see core/table.gd.

const PLACE := Vector2(1.38, 5.28)
const TURN := 0.984                      # its long side runs along the log: x to its end next to the cart, z to the log


static func here() -> LowTable:
	var t := LowTable.new()
	t.spot = "low"
	t.name = "Table_low"
	t.at = PLACE
	t.turn = TURN
	t.half = Vector2(0.545, 0.250)
	t.top = 0.62
	return t


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var low := Clearing.high(at)
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))
	var m := Paint.part(Seafood.GEAR, "Eating_Table")
	m.material_override = Paint.mat(Seafood.SHEET)
	m.position.y = top - 0.62
	add_child(m)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	for s: Array in [[Vector3(half.x, 0.03, half.y), Vector3(0, top - 0.03, 0)], [Vector3(0.09, 0.28, 0.11), Vector3(-0.35, 0.28 + low, 0.0)], [Vector3(0.09, 0.28, 0.11), Vector3(0.35, 0.28 + low, 0.0)]]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.004
		c.shape = box
		c.position = s[1]
		b.add_child(c)
	add_child(b)
