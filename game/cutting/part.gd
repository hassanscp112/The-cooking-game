extends RefCounted
## The foods this thread made for soup, pizza and grill. How the first two take the knife stands in foods.gd, like for all others.

var title := "Foods"
var sounds := "res://cutting/sound/"

const FILE := "res://cutting/art/foods.glb"
const SALAD := "res://cutting/art/salad.glb"

var cards := {
	potato = {model = "Potato", mass = 0.27, sound = "soft", solid = [{egg = Vector3(0.002, 0.0305, 0), half = Vector3(0.040, 0.0305, 0.051)}], grips = [{ball = Vector3(0.002, 0.0305, 0), r = 0.036}], food = true, goes_in = true, palm = 14.0},
	beetroot = {model = "Beetroot", mass = 0.25, sound = "soft", solid = [{egg = Vector3(0, 0.0385, -0.002), half = Vector3(0.0385, 0.0385, 0.041)}, {bar = Vector3(0, 0.0385, 0.036), to = Vector3(0, 0.0385, 0.052), r = 0.009}],
		grips = [{ball = Vector3(0, 0.0385, 0), r = 0.040}], food = true, goes_in = true, palm = 14.0},
	pepper = {model = "Pepper", file = FILE, mass = 0.17, sound = "soft", solid = [{box = Vector3(0.002, 0.0380, 0.001), half = Vector3(0.0345, 0.0375, 0.0395)}, {bar = Vector3(0.003, 0.0390, 0.040), to = Vector3(0.008, 0.0450, 0.068), r = 0.006}],
		grips = [{ball = Vector3(0.002, 0.0390, 0), r = 0.040}], food = true, goes_in = true, palm = 14.0},
	garlic = {model = "Garlic", file = FILE, mass = 0.06, sound = "soft", solid = [{egg = Vector3(0, 0.0235, 0), half = Vector3(0.0300, 0.0235, 0.0300)}, {bar = Vector3(0, 0.040, 0), to = Vector3(0, 0.058, 0), r = 0.005}],
		grips = [{ball = Vector3(0, 0.0235, 0), r = 0.029}], food = true, goes_in = true, palm = 14.0},
	spinach = {model = "Spinach", file = FILE, mass = 0.24, sound = "soft", solid = [{box = Vector3(0, 0.013, -0.018), half = Vector3(0.060, 0.013, 0.045)}, {bar = Vector3(0, 0.0095, 0.030), to = Vector3(0, 0.0095, 0.090), r = 0.0095}],
		grips = [{bar = Vector3(0, 0.0095, 0.045), to = Vector3(0, 0.0095, 0.092), r = 0.0095}], food = true, goes_in = true, palm = 14.0},
	parsley = {model = "Parsley", file = FILE, mass = 0.06, sound = "soft", solid = [{box = Vector3(0, 0.013, -0.018), half = Vector3(0.045, 0.013, 0.040)}, {bar = Vector3(0, 0.0070, 0.030), to = Vector3(0, 0.0070, 0.094), r = 0.0070}],
		grips = [{bar = Vector3(0, 0.0070, 0.045), to = Vector3(0, 0.0070, 0.094), r = 0.0070}], food = true, goes_in = true, palm = 14.0},
	chicken = {model = "Chicken", file = FILE, mass = 0.37, sound = "soft", solid = [{bar = Vector3(0, 0.0390, -0.046), to = Vector3(0, 0.0390, -0.030), r = 0.0385}, {bar = Vector3(0, 0.0310, -0.012), to = Vector3(0, 0.0235, 0.020), r = 0.0225}, {bar = Vector3(0, 0.0215, 0.028), to = Vector3(0, 0.0125, 0.072), r = 0.0100}],
		grips = [{bar = Vector3(0, 0.0170, 0.045), to = Vector3(0, 0.0115, 0.070), r = 0.0100}, {ball = Vector3(0, 0.0390, -0.038), r = 0.038}], food = true, goes_in = true, palm = 14.0},
	chicken_bone = {model = "Chicken_Bone", file = FILE, mass = 0.04, sound = "wood", solid = [{bar = Vector3(0, 0.0120, -0.066), to = Vector3(0, 0.0120, 0.071), r = 0.0095}, {bar = Vector3(-0.004, 0.0120, -0.068), to = Vector3(0.004, 0.0120, -0.068), r = 0.0118}, {bar = Vector3(-0.004, 0.0120, 0.073), to = Vector3(0.004, 0.0120, 0.073), r = 0.0108}],
		grips = [{bar = Vector3(0, 0.0120, -0.045), to = Vector3(0, 0.0120, 0.045), r = 0.0075}], food = true, goes_in = true, palm = 14.0},
	bone = {model = "Bone", file = FILE, mass = 0.33, sound = "wood", solid = [{bar = Vector3(0, 0.0230, -0.040), to = Vector3(0, 0.0230, 0.030), r = 0.0215}, {bar = Vector3(-0.012, 0.0250, 0.050), to = Vector3(0.012, 0.0250, 0.050), r = 0.0245}, {bar = Vector3(0, 0.0230, -0.0625), to = Vector3(0, 0.0230, -0.044), r = 0.0225}],
		grips = [{bar = Vector3(0, 0.0235, -0.030), to = Vector3(0, 0.0235, 0.015), r = 0.0210}], food = true, goes_in = true, palm = 14.0},
	cucumber = {model = "Cucumber", file = SALAD, mass = 0.24, sound = "soft", solid = [{bar = Vector3(-0.0065, 0.0215, -0.072), to = Vector3(0, 0.0230, 0), r = 0.0205}, {bar = Vector3(0, 0.0230, 0), to = Vector3(-0.0090, 0.0218, 0.070), r = 0.0195}],
		grips = [{bar = Vector3(-0.0030, 0.0225, -0.045), to = Vector3(-0.0030, 0.0225, 0.045), r = 0.0220}], food = true, goes_in = true, palm = 14.0},
	aubergine = {model = "Aubergine", file = SALAD, mass = 0.44, sound = "soft", solid = [{bar = Vector3(0.0030, 0.0385, -0.049), to = Vector3(0, 0.0385, -0.018), r = 0.0370}, {bar = Vector3(0.0010, 0.0330, 0.010), to = Vector3(0.0035, 0.0285, 0.032), r = 0.0275}, {bar = Vector3(0.0055, 0.0245, 0.045), to = Vector3(0.0090, 0.0240, 0.066), r = 0.0225}, {bar = Vector3(0.0115, 0.0320, 0.082), to = Vector3(0.0140, 0.0400, 0.102), r = 0.0065}],
		grips = [{bar = Vector3(0.0020, 0.0310, 0.012), to = Vector3(0.0075, 0.0245, 0.052), r = 0.0270}, {ball = Vector3(0.0015, 0.0385, -0.034), r = 0.0370}], food = true, goes_in = true, palm = 14.0},
	marinated_beef = {model = "Marinated_Beef", file = FILE, mass = 4.7, sound = "soft", solid = [{bar = Vector3(0.006, 0.066, -0.066), to = Vector3(0.006, 0.066, 0.066), r = 0.065}, {box = Vector3(0.006, 0.040, 0), half = Vector3(0.076, 0.040, 0.112)}, {box = Vector3(0.006, 0.066, 0), half = Vector3(0.034, 0.034, 0.1335)}],
		grips = [{ball = Vector3(0.006, 0.066, 0.078), r = 0.068}, {ball = Vector3(0.006, 0.066, -0.078), r = 0.068}], food = true, two = true},
	marinated_chicken = {model = "Marinated_Chicken", file = FILE, mass = 4.1, sound = "soft", solid = [{bar = Vector3(0.006, 0.064, -0.064), to = Vector3(0.006, 0.064, 0.064), r = 0.063}, {box = Vector3(0.006, 0.040, 0), half = Vector3(0.072, 0.040, 0.110)}, {box = Vector3(0.006, 0.064, 0), half = Vector3(0.033, 0.033, 0.1305)}],
		grips = [{ball = Vector3(0.006, 0.064, 0.076), r = 0.066}, {ball = Vector3(0.006, 0.064, -0.076), r = 0.066}], food = true, two = true},
}

## how the knife goes through them, see foods.gd
var foods := {
	pepper = {axis = 2, hard = 0.009, skins = 1, snap = 1.0, glide = 1.0, saw = false, opens = 0.06, falls = 0.9, out = Color(0.62, 0.66, 0.26), juice = 0.45, density = 930.0, spray = 0.12, wet = Color(0.80, 0.86, 0.52), sound = "hollow", hollow = true,
		paint = "res://cutting/art/pepper.png", leaf = 0.0470, done = Color(0.86, 0.80, 0.50), pale = 0.35, tint = Color(0.98, 0.90, 0.62)},
	garlic = {axis = 1, hard = 0.005, skins = 2, snap = 0.8, glide = 0.9, saw = false, opens = 0.05, falls = 0.8, out = Color(0.90, 0.84, 0.62), juice = 0.35, density = 1050.0, spray = 0.06, wet = Color(0.93, 0.90, 0.74), sound = "onion", hollow = true, smash = true,
		paint = "res://cutting/art/garlic.png", done = Color(0.95, 0.86, 0.62), browns = 0.35, dark = Color(0.30, 0.17, 0.07), light = Color(0.82, 0.66, 0.36)},
	spinach = {axis = 2, hard = 0.002, skins = 0, snap = 1.0, glide = 1.1, saw = false, opens = 0.03, falls = 0.5, out = Color(0.36, 0.44, 0.18), juice = 0.20, density = 3900.0, spray = 0.0, sound = "leaf", leaves = true,
		paint = "res://cutting/art/spinach.png", done = Color(0.82, 0.80, 0.46), pale = 0.30, tint = Color(0.96, 0.78, 0.46), lift = 1.15},
	parsley = {axis = 2, hard = 0.002, skins = 0, snap = 1.0, glide = 1.1, saw = false, opens = 0.03, falls = 0.5, out = Color(0.42, 0.52, 0.20), juice = 0.15, density = 2200.0, spray = 0.0, sound = "leaf", leaves = true,
		paint = "res://cutting/art/parsley.png", done = Color(0.88, 0.74, 0.50), pale = 0.25, tint = Color(0.94, 0.84, 0.52), lift = 0.95},
	chicken = {axis = 2, hard = 0.004, skins = 1, snap = 1.0, glide = 0.35, saw = false, opens = 0.12, falls = 0.5, out = Color(0.86, 0.74, 0.46), juice = 0.55, density = 1050.0, spray = 0.0, sound = "meat",
		paint = "res://cutting/art/chicken.png", browns = 0.85, dark = Color(0.36, 0.18, 0.07), light = Color(0.86, 0.62, 0.36), pale = 0.30, tint = Color(0.98, 0.90, 0.74),
		bone = [Vector3(0, 0.0485, -0.0806), Vector3(0, 0.0100, 0.0832), 0.0068], off_bone = {meat = "Chicken_Meat", bone = "chicken_bone", at = Transform3D(Basis(Vector3.RIGHT, 0.23081), Vector3(0, 0.01785, -0.00275))}},
	chicken_bone = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 0.0, saw = false, opens = 0.0, falls = 0.0, out = Color(0.90, 0.82, 0.60), juice = 0.1, density = 1200.0, spray = 0.0, sound = "bone", never = true,
		paint = "res://cutting/art/chicken_bone.png", done = Color(0.98, 0.94, 0.84), pale = 0.4, tint = Color(1.0, 0.97, 0.88)},
	bone = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 0.0, saw = false, opens = 0.0, falls = 0.0, out = Color(0.88, 0.76, 0.52), juice = 0.35, density = 1300.0, spray = 0.0, sound = "bone", never = true,
		paint = "res://cutting/art/bone.png", done = Color(0.98, 0.92, 0.80), pale = 0.4, tint = Color(1.0, 0.96, 0.86)},
	cucumber = {axis = 2, hard = 0.007, skins = 1, snap = 0.80, glide = 0.95, saw = false, opens = 0.08, falls = 1.0, out = Color(0.72, 0.78, 0.40), juice = 0.62, density = 1000.0, spray = 0.20, wet = Color(0.86, 0.92, 0.62), sound = "hollow", leaf = 0.0905,
		paint = "res://cutting/art/cucumber.png", done = Color(0.90, 0.88, 0.62), pale = 0.35, tint = Color(0.96, 0.93, 0.70)},
	aubergine = {axis = 2, hard = 0.006, skins = 1, snap = 1.0, glide = 0.85, saw = false, opens = 0.06, falls = 0.8, out = Color(0.56, 0.44, 0.24), juice = 0.10, density = 950.0, spray = 0.0, sound = "soft", leaf = 0.0800,
		paint = "res://cutting/art/aubergine.png", browns = 0.80, dark = Color(0.24, 0.13, 0.055), light = Color(0.74, 0.54, 0.27), pale = 0.30, tint = Color(0.90, 0.80, 0.56), lift = 0.95},
	marinated_beef = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.16, falls = 0.45, out = Color(0.62, 0.38, 0.26), juice = 0.60, density = 1050.0, spray = 0.0, sound = "meat", sheets = true,
		paint = "res://cutting/art/marinated_beef.png", browns = 1.0, dark = Color(0.27, 0.125, 0.06), light = Color(0.63, 0.44, 0.27)},
	marinated_chicken = {axis = 2, hard = 0.004, skins = 0, snap = 1.0, glide = 0.10, saw = true, opens = 0.16, falls = 0.45, out = Color(0.78, 0.60, 0.30), juice = 0.50, density = 1050.0, spray = 0.0, sound = "meat", sheets = true,
		paint = "res://cutting/art/marinated_chicken.png", browns = 1.0, dark = Color(0.42, 0.22, 0.08), light = Color(0.80, 0.64, 0.42)},
}

## its picture on the slate, seven dots by seven, nothing like a cross
var chalk := {
	pepper = {picture = ["....#..", "...#...", ".##.##.", "#######", "#######", ".#####.", ".##.##."], colour = Color(0.46, 0.64, 0.26), order = 1.45},
	cucumber = {picture = ["....##.", "...####", "..####.", ".####..", "####...", "###....", ".#....."], colour = Color(0.50, 0.70, 0.34), order = 1.5},
	aubergine = {picture = [".....##", "...###.", "..####.", ".#####.", "######.", "#####..", ".###..."], colour = Color(0.56, 0.36, 0.56), order = 1.55},
}

## a small market of its own at the end of the table for salads and the mortar, in the plan of that table: x along it, z towards the cart
var crates := {
	cucumber = {at = Vector3(3.47, -2.92, -12.6), under = 5},
	aubergine = {at = Vector3(3.755, -2.857, -12.6), under = 5},
}

## made by tools/art/knife_foods.py and salad_foods.py: where the middle of each runs, and how wide it is there
var shapes := {
	pepper = {from = -0.0467, to = 0.0480, volume = 1.745e-04, spine = [Vector3(-0.0028, 0.0369, 0.0282), Vector3(-0.0026, 0.0365, 0.0325), Vector3(-0.0023, 0.0363, 0.0353), Vector3(-0.0018, 0.0362, 0.0377), Vector3(-0.0012, 0.0364, 0.0389), Vector3(-0.0005, 0.0366, 0.0400), Vector3(0.0002, 0.0371, 0.0410), Vector3(0.0008, 0.0376, 0.0417), Vector3(0.0015, 0.0381, 0.0424), Vector3(0.0020, 0.0386, 0.0431), Vector3(0.0024, 0.0390, 0.0436), Vector3(0.0027, 0.0392, 0.0442), Vector3(0.0028, 0.0393, 0.0432), Vector3(0.0028, 0.0392, 0.0418), Vector3(0.0025, 0.0389, 0.0374), Vector3(0.0021, 0.0385, 0.0311)]},
	marinated_beef = {from = -0.1344, to = 0.1344, volume = 4.521e-03, spine = [Vector3(0.0037, 0.0637, 0.0535), Vector3(0.0053, 0.0637, 0.0651), Vector3(0.0066, 0.0637, 0.0715), Vector3(0.0074, 0.0637, 0.0742), Vector3(0.0077, 0.0637, 0.0753), Vector3(0.0074, 0.0637, 0.0764), Vector3(0.0066, 0.0637, 0.0767), Vector3(0.0054, 0.0637, 0.0771), Vector3(0.0037, 0.0637, 0.0769), Vector3(0.0018, 0.0637, 0.0763), Vector3(-0.0002, 0.0637, 0.0755), Vector3(-0.0022, 0.0637, 0.0738), Vector3(-0.0041, 0.0637, 0.0720), Vector3(-0.0056, 0.0637, 0.0682), Vector3(-0.0068, 0.0637, 0.0604), Vector3(-0.0075, 0.0637, 0.0535)], wide = Vector2(1.16, 0.94)},
	marinated_chicken = {from = -0.1312, to = 0.1312, volume = 3.985e-03, spine = [Vector3(0.0037, 0.0609, 0.0516), Vector3(0.0053, 0.0609, 0.0628), Vector3(0.0066, 0.0609, 0.0690), Vector3(0.0074, 0.0609, 0.0717), Vector3(0.0077, 0.0609, 0.0727), Vector3(0.0074, 0.0609, 0.0737), Vector3(0.0066, 0.0609, 0.0741), Vector3(0.0054, 0.0609, 0.0744), Vector3(0.0037, 0.0609, 0.0742), Vector3(0.0018, 0.0609, 0.0737), Vector3(-0.0002, 0.0609, 0.0729), Vector3(-0.0022, 0.0609, 0.0712), Vector3(-0.0041, 0.0609, 0.0695), Vector3(-0.0056, 0.0609, 0.0658), Vector3(-0.0068, 0.0609, 0.0583), Vector3(-0.0075, 0.0609, 0.0516)], wide = Vector2(1.14, 0.92)},
	garlic = {from = 0.0000, to = 0.0634, volume = 6.741e-05, spine = [Vector3(0.0000, 0.0000, 0.0038), Vector3(0.0000, 0.0000, 0.0215), Vector3(0.0000, 0.0000, 0.0268), Vector3(0.0000, 0.0000, 0.0296), Vector3(0.0000, 0.0000, 0.0306), Vector3(0.0000, 0.0000, 0.0299), Vector3(0.0000, -0.0000, 0.0288), Vector3(0.0000, -0.0000, 0.0250), Vector3(0.0000, -0.0000, 0.0211), Vector3(0.0001, -0.0001, 0.0166), Vector3(0.0002, -0.0003, 0.0117), Vector3(0.0002, -0.0004, 0.0089), Vector3(-0.0000, -0.0005, 0.0063), Vector3(-0.0003, -0.0004, 0.0052), Vector3(-0.0007, -0.0002, 0.0046), Vector3(-0.0009, 0.0001, 0.0033)]},
	spinach = {from = -0.0703, to = 0.1001, volume = 6.559e-05, spine = [Vector3(0.0065, 0.0168, 0.0408), Vector3(-0.0047, 0.0167, 0.0592), Vector3(-0.0037, 0.0174, 0.0639), Vector3(-0.0050, 0.0180, 0.0677), Vector3(0.0002, 0.0183, 0.0735), Vector3(0.0004, 0.0184, 0.0737), Vector3(0.0004, 0.0177, 0.0737), Vector3(0.0008, 0.0174, 0.0707), Vector3(-0.0006, 0.0174, 0.0635), Vector3(0.0043, 0.0168, 0.0586), Vector3(0.0054, 0.0160, 0.0498), Vector3(0.0084, 0.0140, 0.0237), Vector3(-0.0007, 0.0127, 0.0143), Vector3(-0.0007, 0.0112, 0.0143), Vector3(-0.0002, 0.0084, 0.0137), Vector3(-0.0002, 0.0084, 0.0137)]},
	parsley = {from = -0.0653, to = 0.1030, volume = 2.697e-05, spine = [Vector3(-0.0066, 0.0206, 0.0230), Vector3(0.0007, 0.0205, 0.0375), Vector3(-0.0010, 0.0207, 0.0542), Vector3(-0.0010, 0.0200, 0.0542), Vector3(-0.0010, 0.0200, 0.0542), Vector3(-0.0001, 0.0197, 0.0557), Vector3(-0.0001, 0.0184, 0.0557), Vector3(-0.0013, 0.0179, 0.0545), Vector3(-0.0050, 0.0149, 0.0477), Vector3(-0.0090, 0.0156, 0.0271), Vector3(-0.0003, 0.0107, 0.0121), Vector3(-0.0003, 0.0107, 0.0121), Vector3(-0.0003, 0.0107, 0.0121), Vector3(-0.0003, 0.0059, 0.0102), Vector3(-0.0003, 0.0059, 0.0102), Vector3(-0.0003, 0.0059, 0.0102)]},
	chicken = {from = -0.0814, to = 0.0845, volume = 3.560e-04, spine = [Vector3(0.0000, 0.0487, 0.0090), Vector3(0.0000, 0.0461, 0.0306), Vector3(0.0000, 0.0435, 0.0368), Vector3(0.0000, 0.0409, 0.0392), Vector3(0.0000, 0.0383, 0.0396), Vector3(0.0000, 0.0357, 0.0379), Vector3(0.0000, 0.0331, 0.0347), Vector3(0.0000, 0.0305, 0.0306), Vector3(0.0000, 0.0279, 0.0255), Vector3(0.0000, 0.0253, 0.0203), Vector3(0.0000, 0.0227, 0.0156), Vector3(0.0000, 0.0201, 0.0123), Vector3(0.0000, 0.0175, 0.0097), Vector3(0.0000, 0.0149, 0.0090), Vector3(0.0000, 0.0123, 0.0118), Vector3(0.0000, 0.0097, 0.0090)]},
	chicken_bone = {from = -0.0814, to = 0.0845, volume = 3.357e-05, spine = [Vector3(0.0000, 0.0120, 0.0084), Vector3(0.0000, 0.0120, 0.0127), Vector3(0.0000, 0.0120, 0.0093), Vector3(0.0000, 0.0120, 0.0075), Vector3(0.0000, 0.0120, 0.0071), Vector3(0.0000, 0.0120, 0.0067), Vector3(0.0000, 0.0120, 0.0066), Vector3(0.0000, 0.0120, 0.0065), Vector3(0.0000, 0.0120, 0.0064), Vector3(0.0000, 0.0120, 0.0065), Vector3(0.0000, 0.0120, 0.0066), Vector3(0.0000, 0.0120, 0.0068), Vector3(0.0000, 0.0120, 0.0069), Vector3(0.0000, 0.0120, 0.0072), Vector3(0.0000, 0.0120, 0.0118), Vector3(0.0000, 0.0120, 0.0090)]},
	bone = {from = -0.0640, to = 0.0704, volume = 2.523e-04, spine = [Vector3(0.0000, 0.0245, 0.0246), Vector3(0.0000, 0.0245, 0.0245), Vector3(0.0000, 0.0245, 0.0230), Vector3(0.0000, 0.0245, 0.0221), Vector3(0.0000, 0.0245, 0.0212), Vector3(0.0000, 0.0245, 0.0207), Vector3(0.0000, 0.0246, 0.0207), Vector3(0.0000, 0.0248, 0.0207), Vector3(0.0000, 0.0253, 0.0219), Vector3(0.0000, 0.0259, 0.0232), Vector3(0.0000, 0.0266, 0.0263), Vector3(0.0000, 0.0272, 0.0302), Vector3(0.0000, 0.0276, 0.0347), Vector3(0.0000, 0.0277, 0.0365), Vector3(0.0000, 0.0277, 0.0329), Vector3(0.0000, 0.0277, 0.0166)]},
	cucumber = {from = -0.0928, to = 0.0924, volume = 2.377e-04, spine = [Vector3(-0.0113, 0.0213, 0.0077), Vector3(-0.0093, 0.0211, 0.0168), Vector3(-0.0077, 0.0211, 0.0197), Vector3(-0.0062, 0.0213, 0.0211), Vector3(-0.0048, 0.0217, 0.0218), Vector3(-0.0033, 0.0222, 0.0222), Vector3(-0.0018, 0.0228, 0.0225), Vector3(-0.0005, 0.0232, 0.0226), Vector3(0.0004, 0.0235, 0.0226), Vector3(0.0005, 0.0236, 0.0224), Vector3(-0.0002, 0.0234, 0.0221), Vector3(-0.0020, 0.0231, 0.0216), Vector3(-0.0046, 0.0226, 0.0207), Vector3(-0.0077, 0.0220, 0.0191), Vector3(-0.0110, 0.0215, 0.0158), Vector3(-0.0141, 0.0212, 0.0077)]},
	aubergine = {from = -0.0870, to = 0.0790, volume = 4.608e-04, spine = [Vector3(0.0051, 0.0393, 0.0110), Vector3(0.0036, 0.0393, 0.0253), Vector3(0.0023, 0.0393, 0.0324), Vector3(0.0013, 0.0393, 0.0359), Vector3(0.0006, 0.0393, 0.0371), Vector3(0.0001, 0.0392, 0.0375), Vector3(0.0000, 0.0380, 0.0363), Vector3(0.0002, 0.0367, 0.0349), Vector3(0.0007, 0.0345, 0.0327), Vector3(0.0015, 0.0322, 0.0304), Vector3(0.0026, 0.0297, 0.0278), Vector3(0.0040, 0.0274, 0.0253), Vector3(0.0055, 0.0251, 0.0230), Vector3(0.0072, 0.0233, 0.0208), Vector3(0.0090, 0.0240, 0.0181), Vector3(0.0109, 0.0257, 0.0110)]},
}
