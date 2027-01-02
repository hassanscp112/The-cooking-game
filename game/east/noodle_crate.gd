extends Pantry.Crate
## A flat box with nests of dry rice noodles. They are all real ones, each with its own place: a painted heap of something so fine looked like a rug.

## x, y, z and how it is turned
const LIE := [[-0.066, 0.016, -0.052, 20.0], [0.064, 0.016, -0.050, 75.0], [-0.062, 0.016, 0.060, 130.0], [0.066, 0.016, 0.062, 200.0], [0.000, 0.049, 0.004, 40.0]]


func build() -> void:
	var m := MeshInstance3D.new()
	m.mesh = Pantry._box(half)
	m.material_override = Paint.mat("res://assets/scans/wood.png", 0.0, Color(1.05, 0.90, 0.72))
	add_child(m)
	for p: Array in LIE:
		places.append(transform * Transform3D(Basis(Vector3.UP, deg_to_rad(p[3])), Vector3(p[0], p[1], p[2])))
		ids.append(-1)
		gone.append(0.0)
	(kitchen.get_node("Pantry") as Pantry)._solid(self, 0.016, false)


## one of them again: dry, raw and whole
func accepts(it: Item) -> bool:
	return it is NoodleBundle and it.kind == kind and it.cooked < 0.05 and it.wet < 0.05 and it.brown.length() < 0.05 and it.grams > NoodleBundle.NEST.grams * 0.95
