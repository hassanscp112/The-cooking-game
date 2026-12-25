extends RefCounted
## Every noodle of the game: pulled by hand or cut from a sheet, in the water, on the sticks, in the bowl. See core/plugs.gd

var title := "Noodles"
var node := "res://noodles/noodles.gd"
## a traveler brings the two bowls and the sticks, and these are the wishes: see evening/README.md
var makes := ["noodles"]
var gift := {id = "ramen", price = 160, look = "Crate", say = "Two big bowls and long sticks. I drank out of my hood until now.", stands = Vector3(1.555, 1.0, 0.30), makes = ["noodles"], after = "flour"}
var dishes := {noodles = {wishes = {
	ramen_egg = {say = "Long noodles, and half an egg on top. Or both halves.", want = {what = ["noodles"], has = ["egg"]}, foods = ["egg"]},
	ramen_meat = {say = "Noodles under a warm blanket of meat.", want = {what = ["noodles"], has = ["meat"]}, foods = ["meat"], from = 2},
	ramen_forest = {say = "Noodles and mushrooms. I will tell the forest.", want = {what = ["noodles"], has = ["mushroom"]}, foods = ["mushroom"], from = 2},
	ramen_hill = {say = "Noodles with a hill on top. I want to dig.", want = {what = ["noodles"], least = 5}, from = 4},
}}}
var cards := {
	# a bundle: its zero is where a hand holds it, and it hangs down from there
	noodles = {own = "res://noodles/bundle.gd", mass = 0.15, sound = "soft", food = true, goes_in = true,
		solid = [{can = 0.0, to_y = 0.034, r = 0.062}], grips = [{bar = Vector3(0.03, 0.030, 0), to = Vector3(-0.03, 0.030, 0), r = 0.012, back = Vector3(0, 1, 0), diag = 0.0}]},
	# the long cooking sticks: zero at their tips
	noodle_sticks = {own = "res://noodles/sticks.gd", model = "Sticks", file = "res://noodles/sticks.glb", paint = "res://noodles/sticks.png", mass = 0.06, sound = "wood",
		solid = [{bar = Vector3(0, 0, 0.008), to = Vector3(0, 0, 0.392), r = 0.0075}], reach = 0.80,
		grips = [{bar = Vector3(0, 0, 0.36), to = Vector3(0, 0, 0.27), r = 0.010, back = Vector3(0.6, 1, 0), diag = 34.0}], carry = Vector3(-24, 0, 0), points = 0.30},
	# wide and heavy, for a whole meal. Its wall as in tools/art/noodle_bowl.py
	noodle_bowl = {model = "Noodle_Bowl", file = "res://noodles/bowl.glb", paint = "res://noodles/bowl.png", mass = 0.7, sound = "clay",
		solid = [{wall = [[0.036, 0.012], [0.050, 0.0155], [0.072, 0.028], [0.0885, 0.049], [0.0975, 0.0765]], thick = 0.006, floor = 0.0125}],
		grips = [{rim = 0.1015, y = 0.052}], gentle = 0.07, eaten = {how = "sip", high = 0.0775, wide = 0.1015, lump = Color(0.84, 0.70, 0.44)}},
	# chopped spring onions, to strew: see garnish.gd
	scallions = {model = "Scallions", file = "res://noodles/scallions.glb", paint = "res://noodles/scallions.png", mass = 0.2, sound = "clay", solid = [{can = 0.0, to_y = 0.043, r = 0.048}],
		grips = [{rim = 0.051, y = 0.028}], dry = "scallion", grain = "leaf", pinch = 5.0, dust = Color(0.42, 0.60, 0.24)},
	# egg out of the pan's nest, boiled: see boiled_egg.gd
	boiled_egg = {own = "res://noodles/boiled_egg.gd", model = "Boiled_Egg", file = "res://noodles/boiled_egg.glb", mass = 0.093, sound = "soft", food = true, goes_in = true, palm = 14.0,
		solid = [{bar = Vector3(0, 0, -0.0095), to = Vector3(0, 0, 0.0095), r = 0.0255}], grips = [{ball = Vector3.ZERO, r = 0.0265}], eaten = {how = "bite", sound = "grab", loud = 0.3}},
}
## it holds together under the knife, and its white is as even as cheese
var foods := {
	boiled_egg = {axis = 2, hard = 0.0, skins = 0, snap = 1.0, glide = 1.1, saw = false, opens = 0.06, falls = 0.45, out = Color(0.88, 0.80, 0.62), juice = 0.22, density = 1030.0, spray = 0.0, sound = "soft",
		paint = "res://noodles/boiled_egg.png", done = Color(1, 1, 1), pale = 0.10, tint = Color(0.97, 0.95, 0.88)},
}
## made by tools/art/noodle_egg.py
var shapes := {
	boiled_egg = {from = -0.0349, to = 0.0349, volume = 9.024e-05, spine = [Vector3(0.0000, 0.0000, 0.0026), Vector3(0.0000, 0.0000, 0.0135), Vector3(0.0000, 0.0000, 0.0184), Vector3(0.0000, 0.0000, 0.0217), Vector3(0.0000, 0.0000, 0.0234), Vector3(0.0000, 0.0000, 0.0248), Vector3(0.0000, 0.0000, 0.0252), Vector3(0.0000, 0.0000, 0.0255), Vector3(0.0000, 0.0000, 0.0250), Vector3(0.0000, 0.0000, 0.0243), Vector3(0.0000, 0.0000, 0.0230), Vector3(0.0000, 0.0000, 0.0212), Vector3(0.0000, 0.0000, 0.0190), Vector3(0.0000, 0.0000, 0.0158), Vector3(0.0000, 0.0000, 0.0112), Vector3(0.0000, 0.0000, 0.0026)]},
}
