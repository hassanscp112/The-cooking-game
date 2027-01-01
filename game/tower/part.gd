extends RefCounted
## The shawarma tower: a clay hearth with coals that stand on edge, and an upright bar before them. The meat on it is in shawarma/. See core/plugs.gd

var title := "Tower"
var node := "res://tower/tower.gd"

var cards := {
	tower_wheel = {model = "Block", file = "res://spit/spit.glb", own = "res://spit/wheel.gd", mass = 6.0, sound = "wood", tint = Color.WHITE,
		solid = [{bar = Vector3(0, 0, -0.030), to = Vector3(0, 0, 0.030), r = 0.200}],
		grips = [{rim = 0.200, y = 0.0}]},
	fire_iron_short = {model = "Iron_Short", file = "res://spit/fire_iron.glb", own = "res://spit/fire_iron.gd", mass = 2.0, sound = "iron", tint = Color.WHITE, fixed = true,
		solid = [{bar = Vector3(0, 0, -0.200), to = Vector3(0, 0, 0.060), r = 0.042}, {bar = Vector3(0, 0, -0.235), to = Vector3(0, 0, -0.200), r = 0.016}],
		grips = [{bar = Vector3(0, 0, 0.045), to = Vector3(0, 0, -0.045), r = 0.0165, back = Vector3(1, 0.05, 0), diag = 18.0, any = true}]},
}
