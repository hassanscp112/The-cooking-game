extends RefCounted
## The wood fire: real pieces lie in it, burn down and leave embers, and a rake to pull the embers out to the edge. See fire.gd
var title := "Fire"
var node := "res://fire/fire.gd"
var cards := {
	# its handle runs along Z towards the cook, the half round blade hangs down at the far end
	rake = {own = "res://wood/wood_tool.gd", model = "Rake", file = "res://wood/wood.glb", mass = 0.8, sound = "iron", solid = [{bar = Vector3(0, 0, 0.02), to = Vector3(0, 0, 0.95), r = 0.013}, {box = Vector3(0, -0.035, 0.0), half = Vector3(0.075, 0.035, 0.006)}],
		grips = [{bar = Vector3(0, 0, 0.88), to = Vector3(0, 0, 0.62), r = 0.0135, back = Vector3(1, 0.05, 0), diag = 18.0, any = true}], carry = Vector3(30, 0, 0), lay = Vector3(0, 0, 0)},
}
