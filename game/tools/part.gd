extends RefCounted
## One cutting tool for each job, all of them on a wooden rest right beside the board, see rest.gd and core/plugs.gd.
##   the kitchen knife    slices, and the slices smaller: input/jobs/cut.gd, chop.gd
##   the cleaver          takes a big piece apart, a leg off a sheep: input/jobs/cleave.gd
##   the long knife       big thin sheets of meat for shawarma
## Made by tools/art/cutting_tools.py, painted on the kit's picture.

var title := "Tools"
var node := "res://tools/rest.gd"
var cards := {
	cleaver = {model = "Cleaver", file = "res://tools/tools.glb", paint = Cards.KIT_PAINT, mass = 0.75, sound = "iron", carry = Vector3(-9, 0, 0), lay = Vector3(0, 0, 90),
		solid = [{box = Vector3(0, -0.021, -0.158), half = Vector3(0.004, 0.056, 0.106)}, {bar = Vector3(0, 0.0085, -0.048), to = Vector3(0, 0.0085, 0.088), r = 0.0150}],
		grips = [{bar = Vector3(0, 0.0085, 0.076), to = Vector3(0, 0.0085, -0.004), r = 0.0140, back = Vector3(1, 0.05, 0), diag = 42.0}], chops = true},
}
