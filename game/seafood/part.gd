extends RefCounted
## Fish and shrimp from the grill, see core/plugs.gd

var title := "Seafood"

const FILE := "res://seafood/art/fish.glb"
const SPINE: Array[Vector3] = []

var cards := {
	carp_open = {model = "Carp_Fold", file = FILE, mass = 2.2, sound = "soft", own = "res://seafood/open_carp.gd",
		solid = [{box = Vector3(0, 0.020, -0.035), half = Vector3(0.140, 0.019, 0.170)}, {box = Vector3(0, 0.010, 0.165), half = Vector3(0.05, 0.009, 0.045)}],
		grips = [{edge = Vector2(0.150, 0.20), y = 0.03}], two = true},
}
