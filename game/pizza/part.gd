extends RefCounted
## What lies on a flat dough and makes a pizza of it: sauce, cheese and anything else, see core/plugs.gd.
## Nothing may be preloaded here: that would wake up classes which ask for the lines of all parts before all parts are there.

const HANDFUL := {own = "res://pizza/handful.gd", mass = 0.06, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{egg = Vector3(0, 0.016, 0), half = Vector3(0.036, 0.018, 0.036)}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.030}]}
const HANDFUL_LIGHT := {own = "res://pizza/handful.gd", mass = 0.01, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{egg = Vector3(0, 0.016, 0), half = Vector3(0.036, 0.018, 0.036)}], grips = [{ball = Vector3(0, 0.014, 0), r = 0.030}]}

var title := "Pizzas"
var node := "res://pizza/pizzas.gd"
var cards := {
	sauce_crock = {model = "Crock", file = "res://pizza/pizza.glb", paint = "res://pizza/pots.png", mass = 2.2, sound = "clay", two = true, filled = [{tomato_sauce = 2300.0}, 22.0], refills = true,
		solid = [{wall = [[0.086, 0.014], [0.112, 0.034], [0.121, 0.070], [0.119, 0.104]], thick = 0.012, floor = 0.013}], grips = [{rim = 0.127, y = 0.092}]},
	pizza_wheel = {model = "Wheel", file = "res://pizza/wheel.glb", paint = "res://pizza/wheel.png", own = "res://pizza/pizza_wheel.gd", called = "Pizza cutter", mass = 0.25, sound = "iron", lay = Vector3(0, 0, 90),
		solid = [{box = Vector3(0, 0, 0), half = Vector3(0.005, 0.046, 0.046)}, {bar = Vector3(0, 0, 0.040), to = Vector3(0, 0, 0.176), r = 0.0145}],
		grips = [{bar = Vector3(0, 0, 0.170), to = Vector3(0, 0, 0.092), r = 0.0145, back = Vector3(1, 0.05, 0), diag = 48.0}]},
	pizza_slice = {own = "res://pizza/slice.gd", mass = 0.1, sound = "soft", goes_in = true, palm = 14.0, solid = [{box = Vector3(0, 0.007, 0), half = Vector3(0.05, 0.006, 0.05)}], grips = [{ball = Vector3(0, 0.009, 0), r = 0.010}]},
	melting_cheese = HANDFUL,
	black_olives = HANDFUL,
	green_olives = HANDFUL,
	corn = HANDFUL,
	basil = HANDFUL_LIGHT,
	mozzarella = HANDFUL,
	sujuk = {model = "Sujuk", file = "res://pizza/sujuk.glb", mass = 0.21, sound = "soft", solid = [{bar = Vector3(0.003, 0.0185, 0.084), to = Vector3(0.003, 0.0185, -0.084), r = 0.0182}],
		grips = [{bar = Vector3(0.005, 0.0185, 0.05), to = Vector3(0.005, 0.0185, -0.05), r = 0.0182, back = Vector3(0, 1, 0), diag = 74.0, any = true}], food = true, goes_in = true, palm = 14.0},
}
## a dried beef sausage, to be sliced
var foods := {
	sujuk = {axis = 2, hard = 0.005, skins = 1, snap = 1.0, glide = 0.62, saw = false, opens = 0.05, falls = 0.9, out = Color(0.66, 0.20, 0.07), juice = 0.32, density = 1020.0, spray = 0.0, sound = "dense",
		browns = 0.75, dark = Color(0.24, 0.085, 0.045), light = Color(0.74, 0.42, 0.22), paint = "res://pizza/sujuk.png"},
}
var shapes := {
	sujuk = {from = -0.1024, to = 0.1024, volume = 2.048e-04, spine = [Vector3(0.0000, 0.0185, 0.0182), Vector3(0.0012, 0.0185, 0.0182), Vector3(0.0023, 0.0185, 0.0182), Vector3(0.0034, 0.0185, 0.0182), Vector3(0.0043, 0.0185, 0.0182), Vector3(0.0050, 0.0185, 0.0182), Vector3(0.0055, 0.0185, 0.0182), Vector3(0.0057, 0.0185, 0.0182), Vector3(0.0057, 0.0185, 0.0182), Vector3(0.0055, 0.0185, 0.0182), Vector3(0.0050, 0.0185, 0.0182), Vector3(0.0043, 0.0185, 0.0182), Vector3(0.0034, 0.0185, 0.0182), Vector3(0.0023, 0.0185, 0.0182), Vector3(0.0012, 0.0185, 0.0182), Vector3(0.0000, 0.0185, 0.0182)]},
}
var crates := {
	sujuk = {by = "end_right", at = Vector3(1.31, -0.09, 0), under = 5},
}
var drinks := {
	tomato_sauce = {colour = Color(0.80, 0.21, 0.07), tint = 7.0, thick = 0.75, fat = 0.25, cloud = 1.0},
}
