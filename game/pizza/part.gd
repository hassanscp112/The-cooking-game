extends RefCounted
## What lies on a flat dough and makes a pizza of it: sauce, cheese and anything else, see core/plugs.gd.

const HANDFUL := {own = "res://pizza/handful.gd", mass = 0.06, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{egg = Vector3(0, 0.016, 0), half = Vector3(0.036, 0.018, 0.036)}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.030}]}
const HANDFUL_LIGHT := {own = "res://pizza/handful.gd", mass = 0.01, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{egg = Vector3(0, 0.016, 0), half = Vector3(0.036, 0.018, 0.036)}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.030}]}

var title := "Pizzas"
var node := "res://pizza/pizzas.gd"
var cards := {
	sauce_crock = {model = "Crock", file = "res://pizza/pizza.glb", paint = "res://pizza/pots.png", mass = 2.2, sound = "clay", two = true, filled = [{tomato_sauce = 2300.0}, 22.0],
		solid = [{wall = [[0.086, 0.014], [0.112, 0.034], [0.121, 0.070], [0.119, 0.104]], thick = 0.012, floor = 0.013}], grips = [{rim = 0.127, y = 0.092}]},
	melting_cheese = HANDFUL,
	black_olives = HANDFUL,
	green_olives = HANDFUL,
	corn = HANDFUL,
	basil = HANDFUL_LIGHT,
	mozzarella = HANDFUL,
}
var drinks := {
	tomato_sauce = {colour = Color(0.80, 0.21, 0.07), tint = 7.0, thick = 0.75, fat = 0.25, cloud = 1.0},
}
