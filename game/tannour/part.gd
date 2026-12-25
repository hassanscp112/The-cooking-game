extends RefCounted
## The clay jar for flatbread, see core/plugs.gd and tannour/README.md. The bread itself is dough/flatbread.gd.

const FILE := "res://tannour/tannour.glb"
const PAINT := "res://tannour/tools.png"

var title := "Tannour"
var node := "res://tannour/tannour.gd"
var cards := {
	tannour_cushion = {own = "res://tannour/cushion.gd", model = "Cushion", file = FILE, paint = PAINT, mass = 0.45, sound = "soft",
		solid = [{can = -0.104, to_y = -0.044, r = 0.120}, {bar = Vector3(-0.046, 0, 0), to = Vector3(0.046, 0, 0), r = 0.0135}, {box = Vector3(0, -0.028, 0), half = Vector3(0.046, 0.017, 0.013)}],      # no hole under the handle for the pointer
		grips = [{bar = Vector3(-0.045, 0, 0), to = Vector3(0.045, 0, 0), r = 0.0135, back = Vector3(0, 1, 0)}]},
	tannour_hook = {own = "res://tannour/hook.gd", model = "Hook", file = FILE, paint = PAINT, mass = 0.35, sound = "iron",
		solid = [{bar = Vector3(0, 0, 0.066), to = Vector3(0, 0, -0.066), r = 0.0135}, {bar = Vector3(0, 0, -0.07), to = Vector3(0, 0, -0.49), r = 0.009}],
		grips = [{bar = Vector3(0, 0, 0.062), to = Vector3(0, 0, -0.060), r = 0.0135, back = Vector3(0.2, 1, 0), diag = 12.0}]},
}
