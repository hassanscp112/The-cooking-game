extends RefCounted
## The foods this thread made for soup, pizza and grill. How the first two take the knife stands in foods.gd, like for all others.

var title := "Foods"

const FILE := "res://cutting/art/foods.glb"

var cards := {
	potato = {model = "Potato", mass = 0.27, sound = "soft", solid = [{egg = Vector3(0.002, 0.0305, 0), half = Vector3(0.040, 0.0305, 0.051)}], grips = [{ball = Vector3(0.002, 0.0305, 0), r = 0.036}], food = true, goes_in = true, palm = 14.0},
	beetroot = {model = "Beetroot", mass = 0.25, sound = "soft", solid = [{egg = Vector3(0, 0.0385, -0.002), half = Vector3(0.0385, 0.0385, 0.041)}, {bar = Vector3(0, 0.0385, 0.036), to = Vector3(0, 0.0385, 0.052), r = 0.009}],
		grips = [{ball = Vector3(0, 0.0385, 0), r = 0.040}], food = true, goes_in = true, palm = 14.0},
	pepper = {model = "Pepper", file = FILE, mass = 0.17, sound = "soft", solid = [{box = Vector3(0.002, 0.0380, 0.001), half = Vector3(0.0345, 0.0375, 0.0395)}, {bar = Vector3(0.003, 0.0390, 0.040), to = Vector3(0.008, 0.0450, 0.068), r = 0.006}],
		grips = [{ball = Vector3(0.002, 0.0390, 0), r = 0.040}], food = true, goes_in = true, palm = 14.0},
}

## how the knife goes through them, see foods.gd
var foods := {
	pepper = {axis = 2, hard = 0.009, skins = 1, snap = 1.0, glide = 1.0, saw = false, opens = 0.06, falls = 0.9, out = Color(0.62, 0.66, 0.26), juice = 0.45, density = 930.0, spray = 0.12, wet = Color(0.80, 0.86, 0.52), sound = "hollow", hollow = true,
		paint = "res://cutting/art/pepper.png", leaf = 0.0470, done = Color(0.86, 0.80, 0.50), pale = 0.35, tint = Color(0.98, 0.90, 0.62)},
}

## its picture on the slate, seven dots by seven, nothing like a cross
var chalk := {
	pepper = {picture = ["....#..", "...#...", ".##.##.", "#######", "#######", ".#####.", ".##.##."], colour = Color(0.46, 0.64, 0.26), order = 1.45},
}

## made by tools/art/knife_foods.py: where the middle of each runs, and how wide it is there
var shapes := {
	pepper = {from = -0.0467, to = 0.0480, volume = 1.745e-04, spine = [Vector3(-0.0028, 0.0369, 0.0282), Vector3(-0.0026, 0.0365, 0.0325), Vector3(-0.0023, 0.0363, 0.0353), Vector3(-0.0018, 0.0362, 0.0377), Vector3(-0.0012, 0.0364, 0.0389), Vector3(-0.0005, 0.0366, 0.0400), Vector3(0.0002, 0.0371, 0.0410), Vector3(0.0008, 0.0376, 0.0417), Vector3(0.0015, 0.0381, 0.0424), Vector3(0.0020, 0.0386, 0.0431), Vector3(0.0024, 0.0390, 0.0436), Vector3(0.0027, 0.0392, 0.0442), Vector3(0.0028, 0.0393, 0.0432), Vector3(0.0028, 0.0392, 0.0418), Vector3(0.0025, 0.0389, 0.0374), Vector3(0.0021, 0.0385, 0.0311)]},
}
