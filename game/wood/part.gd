extends RefCounted
## Firewood: logs that split where the axe hits, the chopping block, armfuls and the stacks. See woods.gd
var title := "Woods"
var node := "res://wood/woods.gd"
var cards := {
	wood = {own = "res://wood/wood_piece.gd", mass = 1.0, sound = "wood", solid = [{bar = Vector3(0, -0.10, 0), to = Vector3(0, 0.10, 0), r = 0.05}], grips = [{bar = Vector3(0, -0.08, 0), to = Vector3(0, 0.08, 0), r = 0.03, diag = 0.0, any = true}]},
	# its handle runs along Z towards the cook, its edge looks down
	axe = {own = "res://wood/wood_tool.gd", model = "Axe", file = "res://wood/wood.glb", mass = 1.4, sound = "iron", solid = [{box = Vector3(0, -0.055, 0.004), half = Vector3(0.019, 0.095, 0.050)}, {bar = Vector3(0, -0.001, 0.05), to = Vector3(0, -0.007, 0.28), r = 0.0155}, {bar = Vector3(0, -0.007, 0.28), to = Vector3(0, 0.001, 0.635), r = 0.0160}],
		grips = [{bar = Vector3(0, 0.000, 0.590), to = Vector3(0, -0.006, 0.400), r = 0.0155, back = Vector3(1, 0.05, 0), diag = 18.0, any = true}], carry = Vector3(24, 0, 0), lay = Vector3(0, 0, 90)},
	# the small saw: its handle towards the cook, its teeth look down
	saw = {own = "res://wood/wood_tool.gd", model = "Saw", file = "res://wood/wood.glb", mass = 0.7, sound = "iron", solid = [{box = Vector3(0, -0.004, -0.30), half = Vector3(0.004, 0.036, 0.26)}, {box = Vector3(0, -0.005, -0.012), half = Vector3(0.015, 0.060, 0.055)}],
		grips = [{bar = Vector3(0, 0.030, 0.010), to = Vector3(0, -0.044, 0.016), r = 0.0155, back = Vector3(1, 0, 0), diag = 10.0, mug = true, thin = true}], carry = Vector3(14, 0, 38), lay = Vector3(0, 0, 90)},
	# the long one: a handle at each end, one for you and one for a friend
	long_saw = {own = "res://wood/wood_tool.gd", model = "Long_Saw", file = "res://wood/wood.glb", mass = 1.8, sound = "iron", solid = [{box = Vector3(0, -0.015, 0), half = Vector3(0.004, 0.062, 0.66)}, {bar = Vector3(0, -0.02, 0.674), to = Vector3(0, 0.24, 0.676), r = 0.016}, {bar = Vector3(0, -0.02, -0.674), to = Vector3(0, 0.24, -0.676), r = 0.016}],
		grips = [{bar = Vector3(0, 0.075, 0.674), to = Vector3(0, 0.215, 0.676), r = 0.0160, back = Vector3(1, 0, 0), diag = 6.0, mug = true, thin = true}, {bar = Vector3(0, 0.215, -0.676), to = Vector3(0, 0.075, -0.674), r = 0.0160, back = Vector3(-1, 0, 0), diag = 6.0, mug = true, thin = true}], carry = Vector3(9, 0, 26), lay = Vector3(0, 0, 90)},
	# the wheelbarrow. Zero is between its handles, its wheel is ahead at -Z. Its bed, its wheel, both handles, then the four walls of its box
	barrow = {own = "res://wood/barrow.gd", mass = 14.0, sound = "wood", two = true, solid = [{box = Vector3(0, -0.125, -0.862), half = Vector3(0.235, 0.045, 0.345)}, {bar = Vector3(0, -0.223, -1.478), to = Vector3(0, -0.223, -1.472), r = 0.22}, {bar = Vector3(0.232, -0.080, -0.45), to = Vector3(0.289, 0.010, 0.05), r = 0.020}, {bar = Vector3(-0.232, -0.080, -0.45), to = Vector3(-0.289, 0.010, 0.05), r = 0.020},
		{box = Vector3(0.275, 0.000, -0.895), half = Vector3(0.030, 0.115, 0.400)}, {box = Vector3(-0.275, 0.000, -0.895), half = Vector3(0.030, 0.115, 0.400)}, {box = Vector3(0, 0.025, -1.275), half = Vector3(0.290, 0.130, 0.055)}, {box = Vector3(0, 0.022, -0.490), half = Vector3(0.290, 0.085, 0.030)}],
		grips = [{bar = Vector3(0.2788, -0.0115, -0.045), to = Vector3(0.2862, 0.0045, 0.014), r = 0.0170, back = Vector3(1, 0, 0), diag = 0.0}, {bar = Vector3(-0.2788, -0.0115, -0.045), to = Vector3(-0.2862, 0.0045, 0.014), r = 0.0170, back = Vector3(-1, 0, 0), diag = 0.0}]},
	armful = {own = "res://wood/armful.gd", mass = 3.0, sound = "wood", two = true, solid = [{box = Vector3(0, 0.06, 0), half = Vector3(0.16, 0.06, 0.12)}],
		grips = [{bar = Vector3(0.17, 0.0, -0.02), to = Vector3(0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}, {bar = Vector3(-0.17, 0.0, -0.02), to = Vector3(-0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}]},
}
