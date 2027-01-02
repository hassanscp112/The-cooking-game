extends RefCounted
## The mortar and the cold food: crushing by hand, hummus, sauces, salads. See core/plugs.gd

const FILE := "res://mortar/art/mortar.glb"
const SERVED := "res://mortar/served.gd"

var title := "Mortars"
var node := "res://mortar/mortars.gd"
var sounds := "res://mortar/sound/"
var cards := {
	stone_mortar = {model = "Mortar", file = FILE, mass = 6.0, sound = "stone", heap = [],                    # heap: no rice in here, see grains/grains.gd
		solid = [{wall = [[0.050, 0.041], [0.0895, 0.080], [0.103, 0.133]], thick = 0.016, floor = 0.036}],
		holds = [[0.004, 0.034], [0.019, 0.0345], [0.039, 0.0375], [0.060, 0.046], [0.077, 0.060], [0.0895, 0.080], [0.097, 0.104], [0.1025, 0.131]],
		grips = [{rim = 0.112, y = 0.110}], two = true},
	stone_pestle = {model = "Pestle", file = FILE, mass = 0.5, sound = "wood",
		solid = [{bar = Vector3(0, 0, 0.030), to = Vector3(0, 0, 0.034), r = 0.030}, {bar = Vector3(0, 0, 0.060), to = Vector3(0, 0, 0.222), r = 0.0155}],
		grips = [{bar = Vector3(0, 0, 0.140), to = Vector3(0, 0, 0.200), r = 0.0145, back = Vector3(1, 0, -0.1), diag = -12.0}], carry = Vector3(-62, 0, 0)},
	mixing_spoon = {model = "Spoon", file = FILE, mass = 0.12, sound = "wood", stirs = true,
		solid = [{box = Vector3(0, 0.006, 0), half = Vector3(0.028, 0.008, 0.040)}, {bar = Vector3(0, 0.014, 0.055), to = Vector3(0, 0.044, 0.250), r = 0.0085}],
		grips = [{bar = Vector3(0, 0.030, 0.155), to = Vector3(0, 0.039, 0.215), r = 0.0095, back = Vector3(1, 0.1, 0), diag = -14.0}], carry = Vector3(30, 0, 0), points = 0.2},
	mixing_bowl = {model = "Mixing_Bowl", file = FILE, mass = 0.9, sound = "wood", own = SERVED, eaten = {how = "scoop", high = 0.050, wide = 0.110},
		solid = [{wall = [[0.056, 0.016], [0.108, 0.046], [0.1325, 0.106]], thick = 0.009, floor = 0.014}],
		holds = [[0.004, 0.012], [0.053, 0.015], [0.083, 0.0245], [0.108, 0.046], [0.1235, 0.075], [0.130, 0.099], [0.1325, 0.106]],
		grips = [{rim = 0.137, y = 0.080}], two = true},
	flat_plate = {model = "Plate", file = FILE, mass = 0.5, sound = "clay", own = SERVED, eaten = {how = "scoop", high = 0.022, wide = 0.085},
		solid = [{wall = [[0.092, 0.0125], [0.106, 0.0165], [0.1235, 0.0255]], thick = 0.006, floor = 0.011}],
		holds = [[0.004, 0.0108], [0.050, 0.011], [0.092, 0.0125], [0.106, 0.0165], [0.118, 0.0235], [0.1225, 0.0255]],
		grips = [{rim = 0.122, y = 0.020}]},
	spice_bowl = {model = "Spice_Bowl", file = FILE, mass = 0.10, sound = "clay", bare = true, heap = [],
		solid = [{wall = [[0.018, 0.0062], [0.029, 0.011], [0.040, 0.032]], thick = 0.004, floor = 0.0058}],
		grips = [{rim = 0.0405, y = 0.022}]},
	deep_bowl = {model = "Deep_Bowl", file = FILE, mass = 0.35, sound = "clay", bare = true, heap = [],
		solid = [{wall = [[0.034, 0.0108], [0.055, 0.0192], [0.076, 0.056]], thick = 0.007, floor = 0.010}],
		grips = [{rim = 0.077, y = 0.040}]},
	pinch = {model = "Pinch", file = FILE, mass = 0.004, sound = "", solid = [{ball = Vector3(0, 0.004, 0), r = 0.007}],
		grips = [{ball = Vector3(0, 0.004, 0), r = 0.008}]},
	lemon_jug = _jug("lemon_juice", 240.0, 45.0).merged({box = "mortar_box"}),
	tahini_jug = _jug("tahini", 270.0, 24.0),
	yogurt_jug = _jug("yogurt", 270.0, 32.0),
	# fills all of it again on a journey. Only as it is sold, see market/market.gd and stock/stock.gd
	mortar_box = {own = "res://mortar/box.gd", model = "Spice_Box", file = "res://mortar/art/box.glb", paint = "res://mortar/art/box.png", mass = 0.9, sound = "wood", stiff = true,
		solid = [{box = Vector3(0, 0.027, 0), half = Vector3(0.147, 0.027, 0.057)}, {bar = Vector3(-0.145, 0.112, 0), to = Vector3(0.145, 0.112, 0), r = 0.011}],
		grips = [{bar = Vector3(0.050, 0.112, 0), to = Vector3(-0.050, 0.112, 0), r = 0.0085, back = Vector3(0, 1, 0), diag = 0.0, any = true}]},
	# what is left of an aubergine when its burnt skin is pulled off, see input/jobs/mortar_peel.gd
	aubergine_flesh = {model = "Aubergine_Flesh", file = "res://mortar/art/aubergine_flesh.glb", mass = 0.30, sound = "wet", solid = [{bar = Vector3(0.0026, 0.0268, -0.044), to = Vector3(0, 0.0268, -0.016), r = 0.0250}, {bar = Vector3(0.0008, 0.0232, 0.008), to = Vector3(0.0030, 0.0200, 0.028), r = 0.0190}, {bar = Vector3(0.0045, 0.0172, 0.038), to = Vector3(0.0070, 0.0160, 0.060), r = 0.0140}],
		grips = [{bar = Vector3(0.0018, 0.0236, 0.006), to = Vector3(0.0055, 0.0192, 0.042), r = 0.0200}, {ball = Vector3(0.0012, 0.0268, -0.030), r = 0.0255}], food = true, goes_in = true, palm = 14.0},
}

var foods := {
	aubergine_flesh = {axis = 2, hard = 0.002, skins = 0, snap = 1.0, glide = 1.2, saw = false, opens = 0.04, falls = 0.4, out = Color(0.56, 0.44, 0.24), juice = 0.45, density = 820.0, spray = 0.0, sound = "wet", gloss = 0.75, sinks = 0.0065,
		paint = "res://mortar/art/aubergine_flesh.png", done = Color(0.98, 0.97, 0.90), pale = 0.1, tint = Color(0.92, 0.84, 0.62), lift = 0.95},
}

var shapes := {
	aubergine_flesh = {from = -0.0870, to = 0.0776, volume = 2.928e-04, spine = [Vector3(0.0056, 0.0258, 0.0088), Vector3(0.0040, 0.0258, 0.0226), Vector3(0.0026, 0.0258, 0.0290), Vector3(0.0015, 0.0258, 0.0321), Vector3(0.0006, 0.0258, 0.0332), Vector3(0.0001, 0.0257, 0.0336), Vector3(0.0000, 0.0249, 0.0326), Vector3(0.0002, 0.0240, 0.0314), Vector3(0.0007, 0.0224, 0.0294), Vector3(0.0016, 0.0208, 0.0274), Vector3(0.0028, 0.0191, 0.0251), Vector3(0.0042, 0.0173, 0.0229), Vector3(0.0059, 0.0157, 0.0208), Vector3(0.0077, 0.0143, 0.0188), Vector3(0.0097, 0.0146, 0.0160), Vector3(0.0117, 0.0158, 0.0088)]},
}

## what flows out of the jugs, and what crushed spices do to a soup. Everything else about them stands in cooking/larder.gd
var drinks := {
	lemon_juice = {colour = Color(0.93, 0.87, 0.58), tint = 0.6, thick = 0.02, fat = 0.0, cloud = 0.45},
	tahini = {colour = Color(0.86, 0.79, 0.62), tint = 4.5, thick = 0.80, fat = 0.4, cloud = 1.0},
	yogurt = {colour = Color(0.95, 0.93, 0.87), tint = 4.0, thick = 0.60, fat = 0.0, cloud = 1.0},
	black_pepper = {colour = Color(0.36, 0.28, 0.20), tint = 5.0, thick = 0.2, fat = 0.0, cloud = 0.7},
	cumin = {colour = Color(0.55, 0.40, 0.20), tint = 10.0, thick = 0.3, fat = 0.0, cloud = 0.8},
	coriander_seed = {colour = Color(0.68, 0.55, 0.34), tint = 8.0, thick = 0.3, fat = 0.0, cloud = 0.7},
	sesame = {colour = Color(0.80, 0.68, 0.47), tint = 6.0, thick = 0.6, fat = 0.6, cloud = 0.9},
	sumac = {colour = Color(0.52, 0.12, 0.13), tint = 14.0, thick = 0.2, fat = 0.0, cloud = 0.6},
	cardamom = {colour = Color(0.58, 0.56, 0.36), tint = 6.0, thick = 0.1, fat = 0.0, cloud = 0.6},
	dried_lime = {colour = Color(0.30, 0.20, 0.11), tint = 16.0, thick = 0.1, fat = 0.0, cloud = 0.6},
	bulgur = {colour = Color(0.74, 0.56, 0.32), tint = 6.0, thick = 2.6, fat = 0.0, cloud = 0.8},
	chickpeas = {colour = Color(0.91, 0.77, 0.42), tint = 9.0, thick = 1.3, fat = 0.1, cloud = 0.7},
}


## one small jug that is never empty for long. most: it lets out so many millilitres a second, look: how it shines, see liquids.gd
static func _jug(what: String, ml: float, most: float) -> Dictionary:
	return {model = "Small_Jug", file = FILE, mass = 0.45, sound = "clay", filled = [{what: ml}, 15.0], refills = true, heap = [], most = most, look = Vector3(0.36, 0.22, 0.14),
		holds = [[0.0250, 0.008], [0.0365, 0.020], [0.0405, 0.038], [0.0385, 0.054], [0.0328, 0.067], [0.0312, 0.075], [0.0350, 0.085]],
		solid = [{wall = [[0.0312, 0.066], [0.0312, 0.075], [0.0350, 0.085]], thick = 0.005, floor = 0.060}, {can = 0.0, to_y = 0.012, r = 0.034}, {can = 0.012, to_y = 0.058, r = 0.0445},
			{bar = Vector3(0.046, 0.034, 0), to = Vector3(0.066, 0.054, 0), r = 0.006}, {bar = Vector3(0.066, 0.056, 0), to = Vector3(0.056, 0.080, 0), r = 0.006}],
		grips = [{bar = Vector3(0.0655, 0.050, 0), to = Vector3(0.0640, 0.074, 0), r = 0.0065, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]}
