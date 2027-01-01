class_name PizzaShelf
extends Table
## The step behind the bakers' bench: cheese, sauce and all that goes on a pizza stands on it, out of the way of flour and dough.
## It is a small table by itself, 10 cm higher and as long as the bench, so things can be put down on it as on any other.
## It comes with the oven, later than the bench. Its body: "Step" in pizza/art/bench.glb, see tools/stations/bakers_bench.py

const UP := 0.10
const LONG := 1.05               # half of it
const DEEP := 0.1475

var behind: Table


static func of(t: Table) -> PizzaShelf:
	var s := PizzaShelf.new()
	s.behind = t
	s.name = "Pizza_Shelf"
	s.spot = "pizza_shelf"
	s.at = t.out(Vector2(0, t.half.y + DEEP))
	s.half = Vector2(LONG, DEEP)
	s.top = t.top + UP
	s.turn = t.turn
	return s


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, 0, at.y))
	var skin := Stations._skin("Step", "res://pizza/art/bench")
	skin.position.z = -behind.half.y - DEEP                  # drawn in the bench's own measures
	add_child(skin)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.8
	for s: Array in [[Vector3(LONG, 0.060, DEEP), Vector3(0, top - 0.060, 0)], [Vector3(LONG, 0.042, 0.010), Vector3(0, top + 0.004, DEEP + 0.010)],      # boards, lip and legs
			[Vector3(0.029, 0.42, 0.025), Vector3(-0.96, 0.42, 0.105)], [Vector3(0.029, 0.42, 0.025), Vector3(0.02, 0.42, 0.105)], [Vector3(0.029, 0.42, 0.025), Vector3(0.98, 0.42, 0.105)]]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.003
		c.shape = box
		c.position = s[1]
		b.add_child(c)
	add_child(b)
