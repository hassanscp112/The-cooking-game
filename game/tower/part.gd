extends RefCounted
## The shawarma tower: a clay hearth with coals that stand on edge, and an upright bar before them. The meat on it is in shawarma/. See core/plugs.gd

var title := "Tower"
var node := "res://tower/tower.gd"

var cards := {
	tower_wheel = {model = "Block", file = "res://spit/spit.glb", own = "res://spit/wheel.gd", mass = 6.0, sound = "wood", tint = Color.WHITE,
		solid = [{bar = Vector3(0, 0, -0.030), to = Vector3(0, 0, 0.030), r = 0.200}],
		grips = [{rim = 0.200, y = 0.0}]},
}
