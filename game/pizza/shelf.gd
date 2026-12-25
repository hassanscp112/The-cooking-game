class_name PizzaShelf
extends Table
## The shelf behind the bakers' table: cheese, sauce and all that goes on a pizza stands on it, out of the way of flour and dough.
## It is a small table by itself, 10 cm higher, so things can be put down on it as on any other.

const UP := 0.10
const LONG := 0.64               # half of it
const DEEP := 0.1525
const BACK := 0.4775             # its middle, from the middle of the table

var behind: Table


static func of(t: Table) -> PizzaShelf:
	var s := PizzaShelf.new()
	s.behind = t
	s.name = "Pizza_Shelf"
	s.spot = "pizza_shelf"
	s.at = t.out(Vector2(0, BACK))
	s.half = Vector2(LONG, DEEP)
	s.top = t.top + UP
	s.turn = t.turn
	return s


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(behind.at.x, behind.top, behind.at.y))
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	for s: Array in [[Vector3(LONG, 0.013, DEEP), Vector3(0, UP - 0.013, BACK)], [Vector3(LONG, 0.025, 0.010), Vector3(0, UP + 0.019, 0.636)],
			[Vector3(0.024, 0.44, 0.023), Vector3(-0.545, -0.40, 0.591)], [Vector3(0.024, 0.44, 0.023), Vector3(0.545, -0.40, 0.591)]]:      # plank, lip and legs
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.003
		c.shape = box
		c.position = s[1]
		b.add_child(c)
	add_child(b)
