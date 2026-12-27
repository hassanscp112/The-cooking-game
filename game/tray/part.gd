extends RefCounted
## A wooden tray for what was cut or cooked. Hassan: "make it that the player can carry a tray or something like it and he can put the stuff on it
## that he cut or prepared and can go to the center tripod to put the stuff and cook". How it works: tray/README.md. See core/plugs.gd

var title := "Trays"
var node := "res://tray/trays.gd"

## The sizes are those of tools/art/tray.py. `takes`: the knife, a hand and a full board empty themselves onto it as they do into a pot (Heap.takes()).
## `ends`: where both hands go, see FlatHands._at_side(). `heaped`: so high above its floor something still belongs to it when it is lifted. The long sides are held by their edge: whoever stands at its short
## end takes it there, instead of reaching round to the far handle
var cards := {
	carry_tray = {model = "Carry_Tray", file = "res://tray/tray.glb", paint = "res://tray/tray.png", mass = 1.2, sound = "wood", two = true, takes = true, heaped = 0.15, ends = Vector2(0.236, 0.190),
		tray = Vector3(0.178, 0.016, 0.174),
		solid = [{box = Vector3(0, 0.008, 0), half = Vector3(0.190, 0.008, 0.190)},
			{box = Vector3(0, 0.01175, 0.182), half = Vector3(0.190, 0.01175, 0.008)}, {box = Vector3(0, 0.01175, -0.182), half = Vector3(0.190, 0.01175, 0.008)},
			{box = Vector3(0.184, 0.022, 0), half = Vector3(0.006, 0.022, 0.190)}, {box = Vector3(-0.184, 0.022, 0), half = Vector3(0.006, 0.022, 0.190)},
			{bar = Vector3(0.236, 0.044, -0.090), to = Vector3(0.236, 0.044, 0.090), r = 0.0135}, {bar = Vector3(-0.236, 0.044, -0.090), to = Vector3(-0.236, 0.044, 0.090), r = 0.0135}],
		grips = [{bar = Vector3(0.236, 0.044, -0.045), to = Vector3(0.236, 0.044, 0.045), r = 0.0135, rail = true}, {bar = Vector3(-0.236, 0.044, -0.045), to = Vector3(-0.236, 0.044, 0.045), r = 0.0135, rail = true},
			{edge = Vector2(0.190, 0.190), y = 0.0235}]},
}
