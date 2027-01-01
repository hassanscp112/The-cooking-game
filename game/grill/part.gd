extends RefCounted
## The barbecue: an iron grate over a bowl of coals for steaks, ribs and whatever else is flat enough, a sauce to brush on, spices to rub in, and the
## round boards it is served on. See core/plugs.gd. This file names no class of the game: they are being collected while it loads

const FILE := "res://grill/grill.glb"
const OWN := "res://grill/iron.gd"

var title := "Grill"
var node := "res://grill/grill.gd"

var cards := {
	# open: bars instead of a floor, so it holds nothing that runs. See grill/grate.gd
	grate = {model = "Grate", file = FILE, own = OWN, mass = 4.0, sound = "iron", hangs = true, pool = true, bare = true, fries = true, keeps = true, open = true,
		solid = [{wall = [[0.266, 0.0072], [0.279, 0.0110], [0.288, 0.0157]], thick = 0.006, floor = 0.0072}], grips = [{rim = 0.290, y = 0.010}]},
	# flips: it goes under things and turns them over, in every pan, see input/jobs/pan_turn.gd
	grill_turner = {flips = true, model = "Turner", file = FILE, own = OWN, mass = 0.42, sound = "iron", solid = [{box = Vector3(0, 0.0015, -0.006), half = Vector3(0.046, 0.0020, 0.052)}, {bar = Vector3(0, 0.014, 0.062), to = Vector3(0, 0.112, 0.235), r = 0.006},
			{bar = Vector3(0, 0.122, 0.270), to = Vector3(0, 0.147, 0.400), r = 0.0135}],
		grips = [{bar = Vector3(0, 0.142, 0.376), to = Vector3(0, 0.128, 0.310), r = 0.0135, back = Vector3(1, 0.1, 0), diag = 40.0}], carry = Vector3(4, 0, 0), points = 0.2, tray = Vector3(0.046, 0.003, 0.050)},
	serving_board = {model = "Board", file = FILE, own = OWN, mass = 0.9, sound = "wood", solid = [{can = 0.0, to_y = 0.0125, r = 0.160}, {box = Vector3(0, 0.0095, 0.196), half = Vector3(0.026, 0.0080, 0.032)}],
		grips = [{bar = Vector3(0, 0.0120, 0.222), to = Vector3(0, 0.0120, 0.190), r = 0.014, back = Vector3(0, 1, 0), diag = 80.0}, {rim = 0.165, y = 0.012}], tray = Vector3(0.126, 0.0125, 0.126), eaten = {how = "share"}},
	rub_bowl = {model = "Rub_Bowl", heap = "Rub_Heap", file = FILE, own = OWN, mass = 0.22, sound = "wood", solid = [{can = 0.0, to_y = 0.044, r = 0.050}],
		grips = [{rim = 0.052, y = 0.032}], dry = "meat_rub", grain = "powder", pinch = 2.0, dust = Color(0.42, 0.135, 0.050)},
	bbq_pot = {model = "Sauce_Pot", file = "res://seafood/art/gear.glb", paint = "res://seafood/art/gear.png", mass = 1.1, sound = "clay", filled = [{bbq_sauce = 620.0}, 45.0], refills = true, sauces = true, look = Vector3(0.36, 0.22, 0.14),
		holds = [[0.004, 0.011], [0.060, 0.013], [0.071, 0.018], [0.082, 0.036], [0.0815, 0.066], [0.0725, 0.086]],
		solid = [{wall = [[0.074, 0.012], [0.082, 0.036], [0.0815, 0.066], [0.0745, 0.094]], thick = 0.010, floor = 0.011}], grips = [{rim = 0.086, y = 0.080}]},
}

## tomatoes and date syrup boiled down together, with a little pomegranate. What it tastes of stands in cooking/larder.gd
var drinks := {
	bbq_sauce = {colour = Color(0.34, 0.085, 0.030), tint = 12.0, thick = 0.85, fat = 0.0, cloud = 1.0, pulp = 0.1},
}
