extends RefCounted
## The foods that came with the complete soup system. How they take the knife stands in foods.gd, like for all others.

var title := "Foods"
var cards := {
	potato = {model = "Potato", mass = 0.27, sound = "soft", solid = [{egg = Vector3(0.002, 0.0305, 0), half = Vector3(0.040, 0.0305, 0.051)}], grips = [{ball = Vector3(0.002, 0.0305, 0), r = 0.036}], food = true, goes_in = true, palm = 14.0},
	beetroot = {model = "Beetroot", mass = 0.25, sound = "soft", solid = [{egg = Vector3(0, 0.0385, -0.002), half = Vector3(0.0385, 0.0385, 0.041)}, {bar = Vector3(0, 0.0385, 0.036), to = Vector3(0, 0.0385, 0.052), r = 0.009}],
		grips = [{ball = Vector3(0, 0.0385, 0), r = 0.040}], food = true, goes_in = true, palm = 14.0},
}
