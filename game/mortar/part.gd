extends RefCounted
## The mortar and the cold food: crushing by hand, hummus, sauces, salads. See core/plugs.gd

const FILE := "res://mortar/art/mortar.glb"

var title := "Mortars"
var node := "res://mortar/mortars.gd"
var cards := {
	stone_mortar = {model = "Mortar", file = FILE, mass = 6.0, sound = "stone",
		solid = [{wall = [[0.050, 0.041], [0.0895, 0.080], [0.103, 0.133]], thick = 0.016, floor = 0.036}],
		holds = [[0.004, 0.034], [0.019, 0.0345], [0.039, 0.0375], [0.060, 0.046], [0.077, 0.060], [0.0895, 0.080], [0.097, 0.104], [0.1025, 0.131]],
		grips = [{rim = 0.112, y = 0.110}], two = true},
	stone_pestle = {model = "Pestle", file = FILE, mass = 0.5, sound = "wood",
		solid = [{bar = Vector3(0, 0, 0.030), to = Vector3(0, 0, 0.034), r = 0.030}, {bar = Vector3(0, 0, 0.060), to = Vector3(0, 0, 0.222), r = 0.0155}],
		grips = [{bar = Vector3(0, 0, 0.140), to = Vector3(0, 0, 0.200), r = 0.0145, back = Vector3(1, 0, -0.1), diag = -12.0}], carry = Vector3(-62, 0, 0)},
	mixing_spoon = {model = "Spoon", file = FILE, mass = 0.12, sound = "wood",
		solid = [{box = Vector3(0, 0.006, 0), half = Vector3(0.028, 0.008, 0.040)}, {bar = Vector3(0, 0.014, 0.055), to = Vector3(0, 0.044, 0.250), r = 0.0085}],
		grips = [{bar = Vector3(0, 0.030, 0.155), to = Vector3(0, 0.039, 0.215), r = 0.0095, back = Vector3(1, 0.1, 0), diag = -14.0}], carry = Vector3(30, 0, 0), points = 0.2},
	mixing_bowl = {model = "Mixing_Bowl", file = FILE, mass = 0.9, sound = "wood",
		solid = [{wall = [[0.056, 0.016], [0.108, 0.046], [0.1325, 0.106]], thick = 0.009, floor = 0.014}],
		holds = [[0.004, 0.012], [0.053, 0.015], [0.083, 0.0245], [0.108, 0.046], [0.1235, 0.075], [0.130, 0.099], [0.1325, 0.106]],
		grips = [{rim = 0.137, y = 0.080}], two = true},
	flat_plate = {model = "Plate", file = FILE, mass = 0.5, sound = "clay",
		solid = [{wall = [[0.092, 0.0125], [0.106, 0.0165], [0.1235, 0.0255]], thick = 0.006, floor = 0.011}],
		holds = [[0.004, 0.0108], [0.050, 0.011], [0.092, 0.0125], [0.106, 0.0165], [0.118, 0.0235], [0.1225, 0.0255]],
		grips = [{rim = 0.122, y = 0.020}]},
	spice_bowl = {model = "Spice_Bowl", file = FILE, mass = 0.10, sound = "clay", dry = true,
		solid = [{wall = [[0.018, 0.0062], [0.029, 0.011], [0.040, 0.032]], thick = 0.004, floor = 0.0058}],
		grips = [{rim = 0.0405, y = 0.022}]},
	deep_bowl = {model = "Deep_Bowl", file = FILE, mass = 0.35, sound = "clay", dry = true,
		solid = [{wall = [[0.034, 0.0108], [0.055, 0.0192], [0.076, 0.056]], thick = 0.007, floor = 0.010}],
		grips = [{rim = 0.077, y = 0.040}]},
}
