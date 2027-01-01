extends RefCounted
## The plates: whatever isn't a soup is served on one. Hassan, 2027-01-01: "there are no plates because you cannot serve other than soup easily".
## They stand in a pile beside the bowls. With a plate in one hand a click on any food brings it onto the plate, with food in the hand a click on a
## plate lays it there. The shape comes from tools/art/plates.py, the same numbers stand there.

var title := "Plates"
var node := "res://plates/plates.gd"

## a small thing, and early: from the first food on that is no soup somebody wants a plate
var gift := {id = "plates", price = 5, look = "Crate", counter = "plates", makes = [], after = "bread", say = "Six plates. There were seven."}

var cards := {
	dinner_plate = {model = "Dinner_Plate", file = "res://plates/plate.glb", paint = "res://plates/plate.png", own = "res://mortar/served.gd", called = "plate", mass = 0.6, sound = "clay", serves = true, heaped = 0.15,
		eaten = {how = "scoop", high = 0.022, wide = 0.095},
		solid = [{wall = [[0.0980, 0.0120], [0.1200, 0.0190], [0.1400, 0.0280]], thick = 0.006, floor = 0.0108}],
		holds = [[0.005, 0.0107], [0.050, 0.0109], [0.0980, 0.0117], [0.1075, 0.0132], [0.1200, 0.0188], [0.1370, 0.0262], [0.1430, 0.0284]],
		grips = [{rim = 0.143, y = 0.022}]},
}
