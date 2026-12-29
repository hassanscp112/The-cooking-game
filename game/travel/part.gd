extends RefCounted
## Travelling: the open cart, the horse that pulls it, who rides on it, and packing and unpacking by hand. Only in the journey, never in the endless
## cooking mode. See travel.gd, and the motions in input/jobs/travel_*.gd
var title := "Travel"
var node := "res://travel/travel.gd"
var cards := {
	travel_poles = {own = "res://travel/fold_tripod.gd", mass = 11.0, light = 1.8, sound = "wood", two = true, spot = Vector3(0.02, -0.50, -0.50), places = ["", "cart", "stand"],
		solid = [{bar = Vector3(0, 0.05, 0), to = Vector3(0, 2.32, 0), r = 0.095}], grips = [{bar = Vector3(0, 0.6, 0), to = Vector3(0, 1.8, 0), r = 0.095, back = Vector3(1, 0, 0), diag = 0.0}]},
	travel_wedge = {own = "res://travel/wedge.gd", mass = 1.4, light = 0.5, sound = "wood", places = ["", "wheel", "peg"],
		solid = [{box = Vector3(0.0, 0.07, 0), half = Vector3(0.12, 0.06, 0.07)}, {bar = Vector3(-0.12, 0.096, 0), to = Vector3(-0.300, 0.150, 0), r = 0.015}],
		grips = [{bar = Vector3(-0.300, 0.150, 0), to = Vector3(-0.16, 0.108, 0), r = 0.015, back = Vector3(0, 1, 0), diag = 0.0}], carry = Vector3(0, 0, 12)},
}
