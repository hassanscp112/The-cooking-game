extends RefCounted
## Fish and shrimp from the grill, see core/plugs.gd

const FILE := "res://seafood/art/fish.glb"
const OWN := "res://seafood/carp.gd"

var title := "Seafood"
var node := "res://seafood/seafood.gd"

var cards := {
	carp = {model = "Fish_Big", file = FILE, own = OWN, mass = 2.3, sound = "soft", food = true,
		solid = [{box = Vector3(0, 0, -0.080), half = Vector3(0.038, 0.074, 0.125)}, {box = Vector3(0, 0, 0.085), half = Vector3(0.016, 0.036, 0.050)}, {box = Vector3(0, 0, 0.165), half = Vector3(0.004, 0.036, 0.036)}],
		grips = [{bar = Vector3(0, 0, 0.072), to = Vector3(0, 0, 0.118), r = 0.020, back = Vector3(1, 0, 0), diag = 20.0, any = true}], carry = Vector3(-38, 0, 0), lay = Vector3(0, 0, 90)},
	carp_open = {model = "Carp_Open", file = FILE, own = OWN, mass = 2.2, sound = "soft", food = true, two = true,
		solid = [{box = Vector3(0, 0.020, -0.075), half = Vector3(0.140, 0.019, 0.130)}, {box = Vector3(0, 0.012, 0.085), half = Vector3(0.060, 0.011, 0.040)}, {box = Vector3(0, 0.006, 0.160), half = Vector3(0.036, 0.005, 0.040)}],
		grips = [{edge = Vector2(0.150, 0.19), y = 0.030}]},
}

var foods := {
	carp = {axis = 2, hard = 0.006, skins = 1, snap = 1.0, glide = 0.42, saw = false, opens = 0.10, falls = 0.5, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), leaf = 0.112, paint = "res://seafood/art/fish_big.png",
		back = {line = PackedVector3Array([Vector3(0, 0.0653, -0.2100), Vector3(0, 0.0762, -0.1668), Vector3(0, 0.0795, -0.1236), Vector3(0, 0.0758, -0.0804), Vector3(0, 0.0681, -0.0372), Vector3(0, 0.0548, 0.0060), Vector3(0, 0.0371, 0.0492), Vector3(0, 0.0243, 0.1140)]), deep = 0.045, opens = "carp_open"}},
	carp_open = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.35, saw = true, opens = 0.12, falls = 0.3, out = Color(0.80, 0.72, 0.52), juice = 0.60, density = 1010.0, spray = 0.0, sound = "meat",
		browns = 1.0, dark = Color(0.56, 0.42, 0.29), light = Color(0.93, 0.85, 0.71), paint = "res://seafood/art/fish_big.png"},
}

## the middle of the closed fish and half its height, from front to tail: printed by tools/art/make_fish.py
var shapes := {
	carp = {from = -0.21, to = 0.114, wide = Vector2(0.50, 1.0), spine = [Vector3(0, -0.0037, 0.0690), Vector3(0, -0.0021, 0.0748), Vector3(0, -0.0019, 0.0781), Vector3(0, -0.0014, 0.0792), Vector3(0, -0.0004, 0.0799), Vector3(0, 0.0000, 0.0796), Vector3(0, -0.0014, 0.0772), Vector3(0, -0.0023, 0.0735), Vector3(0, -0.0012, 0.0693), Vector3(0, -0.0013, 0.0633), Vector3(0, -0.0017, 0.0565), Vector3(0, -0.0017, 0.0492), Vector3(0, -0.0038, 0.0409), Vector3(0, -0.0051, 0.0345), Vector3(0, -0.0048, 0.0305), Vector3(0, -0.0037, 0.0280)]},
	carp_open = {from = -0.21, to = 0.114, wide = Vector2(1.0, 1.0), spine = [Vector3(0, -0.0037, 0.0690), Vector3(0, -0.0021, 0.0748), Vector3(0, -0.0019, 0.0781), Vector3(0, -0.0014, 0.0792), Vector3(0, -0.0004, 0.0799), Vector3(0, 0.0000, 0.0796), Vector3(0, -0.0014, 0.0772), Vector3(0, -0.0023, 0.0735), Vector3(0, -0.0012, 0.0693), Vector3(0, -0.0013, 0.0633), Vector3(0, -0.0017, 0.0565), Vector3(0, -0.0017, 0.0492), Vector3(0, -0.0038, 0.0409), Vector3(0, -0.0051, 0.0345), Vector3(0, -0.0048, 0.0305), Vector3(0, -0.0037, 0.0280)]},
}
