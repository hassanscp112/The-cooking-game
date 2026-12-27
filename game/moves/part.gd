extends RefCounted
## Players put the stations where they like. How it works, and what a new station has to do for it: moves/README.md. See core/plugs.gd

var title := "Moves"
var node := "res://moves/moves.gd"

var cards := {
	# no thing one sees: what both hands hold of a station that is carried, see haul.gd
	shift = {own = "res://moves/shift.gd", mass = 9.0, sound = "metal", two = true, hangs = true, solid = [{box = Vector3(0, 0.02, 0), half = Vector3(0.01, 0.01, 0.01)}], grips = []},
	haul = {own = "res://moves/haul.gd", mass = 20.0, sound = "wood", two = true, hangs = true, solid = [{box = Vector3(0, 0.4, 0), half = Vector3(0.02, 0.02, 0.02)}], grips = []},
}
