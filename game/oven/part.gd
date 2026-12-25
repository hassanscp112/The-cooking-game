extends RefCounted
## The clay oven on its own two wheels, see core/plugs.gd.

var title := "Oven"
var node := "res://oven/oven.gd"
var sounds := "res://oven/sound/"
var cards := {
	peel = {own = "res://oven/peel.gd", model = "Peel", file = "res://oven/tools.glb", paint = "res://oven/tools.png", mass = 0.9, sound = "wood", points = 0.0,
		solid = [{box = Vector3(0, 0.002, -0.85), half = Vector3(0.17, 0.006, 0.19)}, {bar = Vector3(0, 0.005, -0.66), to = Vector3(0, 0.022, 0.38), r = 0.0145}],
		grips = [{bar = Vector3(0, 0.006, -0.60), to = Vector3(0, 0.022, 0.36), r = 0.0145, back = Vector3(0.45, 1, 0), diag = 12.0}]},
	oven_door = {own = "res://oven/door.gd", model = "Door", file = "res://oven/tools.glb", paint = "res://oven/tools.png", mass = 1.6, sound = "wood", points = 0.0,
		solid = [{box = Vector3(0, -0.005, -0.059), half = Vector3(0.190, 0.107, 0.019)}, {box = Vector3(0, 0.118, -0.059), half = Vector3(0.105, 0.020, 0.019)}, {bar = Vector3(-0.056, 0, 0), to = Vector3(0.056, 0, 0), r = 0.0138}],
		grips = [{bar = Vector3(-0.052, 0, 0), to = Vector3(0.052, 0, 0), r = 0.0138, back = Vector3(0, 0.55, 1)}]},
}
