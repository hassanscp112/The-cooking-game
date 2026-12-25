extends RefCounted
## Firewood: logs that split where the axe hits, the chopping block, armfuls and the stacks. See woods.gd
var title := "Woods"
var node := "res://wood/woods.gd"
var cards := {
	wood = {own = "res://wood/wood_piece.gd", mass = 1.0, sound = "wood", solid = [{bar = Vector3(0, -0.10, 0), to = Vector3(0, 0.10, 0), r = 0.05}], grips = [{bar = Vector3(0, -0.08, 0), to = Vector3(0, 0.08, 0), r = 0.03, diag = 0.0, any = true}]},
	# its handle runs along Z towards the cook, its edge looks down
	axe = {own = "res://wood/wood_tool.gd", model = "Axe", file = "res://wood/wood.glb", mass = 1.4, sound = "iron", solid = [{box = Vector3(0, -0.055, 0.004), half = Vector3(0.019, 0.095, 0.050)}, {bar = Vector3(0, -0.001, 0.05), to = Vector3(0, -0.007, 0.28), r = 0.0155}, {bar = Vector3(0, -0.007, 0.28), to = Vector3(0, 0.001, 0.635), r = 0.0160}],
		grips = [{bar = Vector3(0, 0.000, 0.590), to = Vector3(0, -0.006, 0.400), r = 0.0155, back = Vector3(1, 0.05, 0), diag = 18.0, any = true}], carry = Vector3(24, 0, 0), lay = Vector3(0, 0, 90)},
	armful = {own = "res://wood/armful.gd", mass = 3.0, sound = "wood", two = true, solid = [{box = Vector3(0, 0.06, 0), half = Vector3(0.16, 0.06, 0.12)}],
		grips = [{bar = Vector3(0.17, 0.0, -0.02), to = Vector3(0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}, {bar = Vector3(-0.17, 0.0, -0.02), to = Vector3(-0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}]},
}
