class_name AnimalBench
extends Table
## Half of a split trunk on four stubs beside the spit. The raw animal lies on it, one cuts there, and what comes off a roast lands on it.
## A table like any other for everybody who asks the kitchen for one.

const TOP := 0.74                            # the same numbers are in tools/art/animals_bench.py
const LOW := 0.16                            # the board between its legs
const HALF_ := Vector2(0.64, 0.235)


static func make() -> AnimalBench:
	var b := AnimalBench.new()
	var p := Places.at("animal_bench")
	b.name = "Animal_Bench"
	b.spot = "animal_bench"
	b.at = Vector2(p.origin.x, p.origin.z)
	b.half = HALF_
	b.turn = p.basis.get_euler().y
	b.top = p.origin.y + TOP
	return b


## the slit at its end: the cleaver of this bench stands in it, its handle up
func slit() -> Transform3D:
	return global_transform * Transform3D(Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP), Vector3(0.667, TOP + 0.016, 0.150))


## on its lower board, between the legs: what had to make room on the spit lies there, this high its middle
func below() -> Transform3D:
	return global_transform * Transform3D(Basis(), Vector3(0, LOW + 0.147, 0))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, top - TOP, at.y))
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 0.9
	for s: Array in [[Vector3(HALF_.x, 0.05, HALF_.y), Vector3(0, TOP - 0.05, 0)], [Vector3(HALF_.x, 0.06, 0.14), Vector3(0, TOP - 0.15, 0)], [Vector3(0.04, 0.115, 0.10), Vector3(0.66, TOP - 0.145, 0.13)]]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.004
		c.shape = box
		c.position = s[1]
		b.add_child(c)
	add_child(b)
