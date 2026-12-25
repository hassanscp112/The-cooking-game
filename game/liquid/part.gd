extends RefCounted
## What only comes to be in a soup, see core/plugs.gd

var title := "Soup things"
var cards := {
	soft_egg = {model = "Egg", own = "res://liquid/soft_egg.gd", mass = 0.054, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{can = -0.006, to_y = 0.012, r = 0.032}],
		grips = [{edge = Vector2(0.032, 0.032), y = 0.004}]},
}
