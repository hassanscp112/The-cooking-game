class_name Cards
## Every thing you can pick up, as a card with its values. A new thing needs a model and a card, not new code.
##
## model     piece of the model file
## solid     its simple solid shapes (see ShapeMath)
## grips     where a hand can hold it:
##             {bar = from, to = the end at the thumb, r, back = which way the back of a right hand faces, diag = how slanted it lies in the palm}
##             {rim = radius, y}      held by its side, thumb over the rim
##             {ball = centre, r}     held from above
##             {edge = half size, y}  a flat thing, held by its nearest edge
## carry     how it is turned in the hand while you carry it, degrees
## lay       how it is turned when it lies down, degrees
## points    a tool that keeps pointing away from you, turned in by this much (radians)
## palm      small enough to lie in the palm: the hand turns over so you can see it
## two       takes both hands
## bulk      comes in heaps: in a bowl you take the bowl, not one of them
## goes_in   may be dropped into a pot
## covers    what it is the lid of
## tray      half size and height of a flat top that other things ride on

const KIT := "res://assets/cart/kit.glb"
const KIT_PAINT := "res://assets/cart/kit.png"
const FOOD := "res://assets/food/food.glb"
const FOOD_PAINT := "res://assets/food/food.png"

static var all := {
	bowl = {model = "Soup_Bowl", mass = 0.4, sound = "clay", solid = [{wall = [[0.034, 0.012], [0.055, 0.026], [0.071, 0.050], [0.080, 0.0735]], thick = 0.008, floor = 0.013}],
		grips = [{rim = 0.084, y = 0.050}]},
	pot = {model = "Copper_Pot", mass = 2.4, sound = "copper", solid = [{wall = [[0.118, 0.008], [0.143, 0.035], [0.152, 0.160]], thick = 0.012, floor = 0.010},
			{bar = Vector3(0.198, 0.130, -0.03), to = Vector3(0.198, 0.130, 0.03), r = 0.010}, {bar = Vector3(-0.198, 0.130, -0.03), to = Vector3(-0.198, 0.130, 0.03), r = 0.010}],
		grips = [{bar = Vector3(0.198, 0.130, 0.02), to = Vector3(0.198, 0.130, -0.02), r = 0.010, loop = true, diag = 34.0},
			{bar = Vector3(-0.198, 0.130, 0.02), to = Vector3(-0.198, 0.130, -0.02), r = 0.010, loop = true, diag = 34.0}], two = true},
	lid = {model = "Copper_Pot_Lid", mass = 0.8, sound = "copper", solid = [{can = 0.0, to_y = 0.018, r = 0.172}, {can = 0.018, to_y = 0.045, r = 0.10}, {ball = Vector3(0, 0.084, 0), r = 0.021}, {can = 0.045, to_y = 0.075, r = 0.010}],
		grips = [{ball = Vector3(0, 0.084, 0), r = 0.021}], covers = "pot"},
	jug = {model = "Clay_Jug", mass = 1.2, sound = "clay", solid = [{can = 0.0, to_y = 0.03, r = 0.066}, {can = 0.03, to_y = 0.16, r = 0.088}, {can = 0.16, to_y = 0.20, r = 0.064}, {can = 0.20, to_y = 0.268, r = 0.052},
			{bar = Vector3(0.119, 0.150, 0), to = Vector3(0.117, 0.222, 0), r = 0.010}],
		grips = [{bar = Vector3(0.119, 0.162, 0), to = Vector3(0.117, 0.205, 0), r = 0.010, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]},
	mortar = {model = "Mortar", mass = 1.7, sound = "stone", solid = [{wall = [[0.036, 0.036], [0.056, 0.064], [0.063, 0.119]], thick = 0.014, floor = 0.036}], grips = [{rim = 0.076, y = 0.066}]},
	pestle = {model = "Pestle", mass = 0.35, sound = "stone", solid = [{bar = Vector3(0, 0, 0.018), to = Vector3(0, 0, 0.152), r = 0.015}],
		grips = [{bar = Vector3(0, 0, 0.085), to = Vector3(0, 0, 0.125), r = 0.012, back = Vector3(1, 0, -0.1), diag = -12.0}], carry = Vector3(-62, 0, 0)},
	ladle = {model = "Ladle", mass = 0.35, sound = "wood", solid = [{wall = [[0.012, -0.018], [0.031, -0.008], [0.037, 0.012]], thick = 0.005, floor = -0.016, base = -0.024}, {bar = Vector3(0, 0.022, 0.05), to = Vector3(0, 0.335, 0.300), r = 0.010}],
		grips = [{bar = Vector3(0, 0.165, 0.163), to = Vector3(0, 0.265, 0.243), r = 0.011, back = Vector3(1, 0.1, 0), diag = -16.0}], carry = Vector3(58, 0, 0), lay = Vector3(47, 0, 0), points = 0.25},
	knife = {model = "Kitchen_Knife", mass = 0.3, sound = "iron", solid = [{box = Vector3(0, -0.002, -0.135), half = Vector3(0.004, 0.021, 0.098)}, {bar = Vector3(0, 0, -0.022), to = Vector3(0, 0, 0.064), r = 0.012}],
		grips = [{bar = Vector3(0, 0, 0.055), to = Vector3(0, 0, -0.012), r = 0.012, back = Vector3(1, 0.05, 0), diag = 48.0}], carry = Vector3(-9, 0, 0)},
	board = {model = "Cutting_Board", mass = 1.4, sound = "wood", solid = [{box = Vector3(0, 0.0175, 0), half = Vector3(0.155, 0.017, 0.230)}, {box = Vector3(0, 0.0175, 0.282), half = Vector3(0.034, 0.017, 0.054)}],
		grips = [{bar = Vector3(0, 0.0175, 0.310), to = Vector3(0, 0.0175, 0.275), r = 0.026, back = Vector3(0, 1, 0), diag = 80.0}, {edge = Vector2(0.155, 0.230), y = 0.034}], tray = Vector3(0.155, 0.034, 0.230), two = true},
	pan = {model = "Skillet", mass = 1.5, sound = "iron", solid = [{wall = [[0.092, 0.014], [0.112, 0.055]], thick = 0.010, floor = 0.016}, {bar = Vector3(0, 0.020, 0.13), to = Vector3(0, 0.022, 0.440), r = 0.010}],
		grips = [{bar = Vector3(0, 0.022, 0.400), to = Vector3(0, 0.021, 0.22), r = 0.011, back = Vector3(1, -0.2, 0), diag = 52.0}]},
	basket = {model = "Bread_Basket", mass = 0.6, sound = "wood", solid = [{wall = [[0.150, 0.012], [0.190, 0.055], [0.232, 0.106]], thick = 0.016, floor = 0.014, squash = 0.82}], grips = [{rim = 0.243, y = 0.080}], two = true},
	loaf_1 = {model = "Bread_Loaf_1", mass = 0.45, sound = "soft", solid = [{egg = Vector3(0, 0.043, 0), half = Vector3(0.090, 0.044, 0.083)}], grips = [{ball = Vector3(0, 0.043, 0), r = 0.045}], palm = 100.0, goes_in = true},
	loaf_2 = {model = "Bread_Loaf_3", mass = 0.45, sound = "soft", solid = [{egg = Vector3(0, 0.043, 0), half = Vector3(0.088, 0.044, 0.091)}], grips = [{ball = Vector3(0, 0.043, 0), r = 0.045}], palm = 100.0, goes_in = true},
	onion = {model = "Onion", mass = 0.18, sound = "soft", solid = [{egg = Vector3(0, 0.036, 0), half = Vector3(0.041, 0.036, 0.041)}], grips = [{ball = Vector3(0, 0.036, 0), r = 0.038}], food = true, goes_in = true, palm = 100.0},
	carrot = {model = "Carrot", mass = 0.12, sound = "soft", solid = [{bar = Vector3(0, 0.020, 0.052), to = Vector3(0, 0.017, 0.010), r = 0.0195}, {bar = Vector3(0, 0.017, 0.010), to = Vector3(0, 0.011, -0.080), r = 0.012}],
		grips = [{bar = Vector3(0, 0.02, 0.05), to = Vector3(0, 0.016, -0.02), r = 0.018, back = Vector3(0, 1, 0), diag = 74.0}], food = true, goes_in = true, palm = 100.0},
	walnut = {model = "Walnut", mass = 0.03, sound = "nut", solid = [{ball = Vector3(0, 0.0165, 0), r = 0.0165}], grips = [{ball = Vector3(0, 0.0165, 0), r = 0.0165}], food = true, goes_in = true, palm = 100.0, bulk = true},
	mushroom = {model = "Mushroom", mass = 0.05, sound = "soft", solid = [{egg = Vector3(0, 0.043, 0), half = Vector3(0.035, 0.017, 0.033)}, {can = 0.0, to_y = 0.034, r = 0.012}], grips = [{ball = Vector3(0, 0.040, 0), r = 0.031}], food = true, goes_in = true, palm = 100.0},
	meat = {model = "Meat", mass = 0.70, sound = "soft", solid = [{bar = Vector3(0, 0.036, 0.034), to = Vector3(0, 0.036, -0.034), r = 0.038}], grips = [{ball = Vector3(0, 0.036, 0), r = 0.042}], food = true, goes_in = true, palm = 100.0},
}
