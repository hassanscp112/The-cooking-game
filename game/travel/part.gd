extends RefCounted
## Travelling: the open cart, the horse that pulls it, who rides on it, and packing and unpacking by hand. Only in the journey, never in the endless
## cooking mode. See travel.gd, and the motions in input/jobs/travel_*.gd
var title := "Travel"
var node := "res://travel/travel.gd"
var cards := {
	travel_poles = {own = "res://travel/fold_tripod.gd", mass = 11.0, light = 1.8, sound = "wood", two = true, spot = Vector3(0.02, -0.50, -0.50), places = ["", "cart", "stand"],
		solid = [{bar = Vector3(0, 0.05, 0), to = Vector3(0, 2.32, 0), r = 0.095}], grips = [{bar = Vector3(0, 0.6, 0), to = Vector3(0, 1.8, 0), r = 0.095, back = Vector3(1, 0, 0), diag = 0.0}]},
}
