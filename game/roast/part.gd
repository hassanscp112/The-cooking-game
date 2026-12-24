extends RefCounted
## The roast that hangs beside the camp fire, see core/plugs.gd.

var title := "Roast"
var node := "res://roast/roast.gd"
var cards := {
	lamb_leg = {model = "Leg", file = "res://roast/roast.glb", mass = 2.6, sound = "soft", hangs = true,
		solid = [{egg = Vector3(0.012, -0.335, 0.004), half = Vector3(0.118, 0.185, 0.118)}, {bar = Vector3(0, -0.02, 0), to = Vector3(0, -0.20, 0), r = 0.045}],
		grips = [{ball = Vector3(0.012, -0.335, 0.004), r = 0.118}]},
}
