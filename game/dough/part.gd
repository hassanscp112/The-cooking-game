extends RefCounted
## Flour, dough, bread and noodles, see core/plugs.gd

var title := "Bakery"
var node := "res://dough/bakery.gd"
var sounds := "res://dough/sound/"
var cards := {
	dough = {own = "res://dough/dough.gd"},
	pin = {model = "Pin", file = "res://dough/bakery.glb", paint = "res://dough/bakery.png", mass = 0.5, sound = "wood", solid = [{bar = Vector3(-0.23, 0, 0), to = Vector3(0.23, 0, 0), r = 0.0205}],
		grips = [{bar = Vector3(0.222, 0, 0), to = Vector3(0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}, {bar = Vector3(-0.222, 0, 0), to = Vector3(-0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}], two = true},
}
