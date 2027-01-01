class_name AnimalCart
extends Table
## The hand cart with the straw: the raw animals lie on it, one of each large kind, two hens, a duck and a turkey, and one takes what one feels like.
## Who has taken one finds another there after a while. A table like any other for everybody who asks the kitchen for one.

const TOP := 0.46                            # the same numbers are in tools/art/animals_cart.py
const STRAW := 0.045
const HALF_ := Vector2(0.80, 0.46)

## where each of them lies: [kind, x, z, degrees]. Its neck looks to its own -z. The large ones lie along the cart, the birds with their shanks to the cook
const SLOTS := [["sheep", -0.27, 0.045, 90.0], ["goat", -0.29, 0.300, 90.0], ["calf", -0.25, -0.275, 90.0],
	["hen", 0.385, 0.235, 7.0], ["hen", 0.625, 0.255, -9.0], ["duck", 0.40, -0.175, -5.0], ["turkey", 0.645, -0.170, 8.0]]


static func make() -> AnimalCart:
	var b := AnimalCart.new()
	var p := Places.at("animal_cart")
	b.name = "Animal_Cart"
	b.spot = "animal_cart"
	b.at = Vector2(p.origin.x, p.origin.z)
	b.half = HALF_
	b.turn = p.basis.get_euler().y
	b.top = p.origin.y + TOP + STRAW
	return b


func slot(i: int) -> Transform3D:
	var s: Array = SLOTS[i]
	return global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(s[3])), Vector3(s[1], TOP + STRAW + float(Cards.all[s[0]].low) - 0.018, s[2]))


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	transform = Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, top - TOP - STRAW, at.y))
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.friction = 1.0
	for s: Array in [[Vector3(HALF_.x, 0.06, HALF_.y + 0.02), Vector3(0, TOP + STRAW - 0.06, 0)], [Vector3(HALF_.x, 0.06, 0.012), Vector3(0, TOP + 0.055, -HALF_.y - 0.012)],
			[Vector3(0.30, 0.28, 0.035), Vector3(0.06, 0.28, HALF_.y + 0.072)], [Vector3(0.30, 0.28, 0.035), Vector3(0.06, 0.28, -HALF_.y - 0.072)]]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[0] * 2.0
		box.margin = 0.004
		c.shape = box
		c.position = s[1]
		b.add_child(c)
	add_child(b)
