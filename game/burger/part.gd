extends RefCounted
## Smash burgers: a ball of minced beef, pressed flat on hot iron, and everything one can pile on top of it. See core/plugs.gd

const FOODS := "res://burger/art/foods.glb"
const IRON := "res://burger/art/iron.glb"
const PAINT := "res://burger/art/iron.png"

var title := "Burger"
var node := "res://burger/burgers.gd"
var sounds := "res://burger/sound/"

## what travelers wish for and pay, and how the plate comes to a new cart: see evening/README.md
var makes := ["burger"]
var dishes := {burger = {coins = 8, word = "a burger", names = ["Stack", "Bun", "Tower"], wishes = {
	smash = {say = "Something flat that was round before.", want = {what = ["burger"]}},
	drip = {say = "It should drip on my knees.", want = {what = ["burger"], has = ["melting_cheese"]}, foods = ["melting_cheese"], no = "My knees are dry."},
	high = {say = "As high as it goes.", want = {what = ["burger"], grams = [440.0, 99999.0]}, from = 3, no = "I could see over it."},
}}}
var gift := {id = "burger", price = 130, look = "Crate", say = "An iron plate. I sat on it.", counter = "burgers", makes = ["burger"], foods = ["bun_bottom", "cheese_block"], after = ["pan"]}

var cards := {
	iron_plate = {model = "Plate", file = IRON, paint = PAINT, mass = 6.0, sound = "iron", hangs = true, pool = true, fries = true, keeps = true, shine = 0.3, most = 120.0,
		solid = [{wall = [[0.182, 0.0044], [0.190, 0.0066], [0.1955, 0.0125]], thick = 0.005, floor = 0.0042}], grips = [{rim = 0.200, y = 0.010}]},
	smasher = {model = "Press", file = IRON, paint = PAINT, mass = 1.1, sound = "iron", solid = [{can = 0.0, to_y = 0.0165, r = 0.0555}, {bar = Vector3(0.046, 0.0565, 0), to = Vector3(-0.046, 0.0565, 0), r = 0.0135}],
		grips = [{bar = Vector3(0.026, 0.0565, 0), to = Vector3(-0.026, 0.0565, 0), r = 0.0137, back = Vector3(0, 1, 0), diag = 0.0, any = true}]},
	# mince that is salted and mixed already, see input/jobs/burger_ball.gd. The kebab's bowl, smaller
	mince_bowl = {own = "res://kebab/basin.gd", model = "Basin", file = "res://kebab/kebab.glb", paint = "res://kebab/kebab.png", size = 0.72, ready = true, mass = 0.9, sound = "wood", tint = Color.WHITE, two = true,
		solid = [{wall = [[0.0576, 0.0115], [0.090, 0.0288], [0.105, 0.0576]], thick = 0.0086, floor = 0.010}], grips = [{rim = 0.1123, y = 0.040}]},
	patty = {own = "res://burger/patty.gd", mass = 0.1, sound = "flop", food = true, goes_in = true, palm = true, solid = [{can = 0.0, to_y = 0.05, r = 0.030}], grips = [{ball = Vector3(0, 0.028, 0), r = 0.028}],
		eaten = {how = "bite", sound = "grab", loud = 0.3}},
	bun_bottom = {model = "BunBottom", file = FOODS, food = true, goes_in = true, mass = 0.045, sound = "soft", solid = [{can = 0.0, to_y = 0.021, r = 0.056}], grips = [{edge = Vector2(0.058, 0.058), y = 0.010}], palm = true,
		eaten = {how = "bite", sound = "grab", loud = 0.3, inside = Vector2(0.25, 0.75)}},
	bun_top = {model = "BunTop", file = FOODS, food = true, goes_in = true, mass = 0.055, sound = "soft", solid = [{can = 0.0, to_y = 0.020, r = 0.057}, {can = 0.020, to_y = 0.037, r = 0.036}], grips = [{edge = Vector2(0.058, 0.058), y = 0.014}], palm = true,
		eaten = {how = "bite", sound = "grab", loud = 0.3, inside = Vector2(0.25, 0.75)}},
	cheese_block = {model = "Cheese", file = FOODS, food = true, goes_in = true, mass = 0.9, sound = "soft", solid = [{box = Vector3(0, 0.0448, 0), half = Vector3(0.0445, 0.0448, 0.0660)}], grips = [{ball = Vector3(0, 0.050, 0), r = 0.044}]},
}
var foods := {
	bun_bottom = {axis = 1, hard = 0.010, skins = 1, snap = 1.0, glide = 0.30, saw = true, opens = 0.05, falls = 0.5, out = Color(0.80, 0.66, 0.42), juice = 0.03, density = 205.0, spray = 0.0, sound = "soft", paint = "res://burger/art/bunbottom.png"},
	bun_top = {axis = 1, hard = 0.010, skins = 1, snap = 1.0, glide = 0.30, saw = true, opens = 0.05, falls = 0.5, out = Color(0.80, 0.66, 0.42), juice = 0.03, density = 185.0, spray = 0.0, sound = "soft", paint = "res://burger/art/buntop.png"},
	cheese_block = {axis = 2, hard = 0.003, skins = 0, snap = 1.0, glide = 0.75, saw = false, opens = 0.03, falls = 0.9, out = Color(0.84, 0.69, 0.40), juice = 0.12, density = 870.0, spray = 0.0, sound = "soft", paint = "res://burger/art/cheese.png"},
}
var shapes := {
	bun_top = {from = 0.0000, to = 0.0384, volume = 3.000e-04, spine = [Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602), Vector3(0.0000, 0.0000, 0.0602)]},
	bun_bottom = {from = 0.0000, to = 0.0211, volume = 2.197e-04, spine = [Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595), Vector3(0.0000, 0.0000, 0.0595)]},
	cheese_block = {from = -0.0666, to = 0.0666, volume = 1.038e-03, spine = [Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448), Vector3(0.0000, 0.0448, 0.0448)]},
}
## Beside the iron, within arm's reach of it: whole buns, and slices of cheese. In the pantry the block of cheese, for whoever cuts slices or cubes of his own
var crates := {
	bun_bottom = {by = "stoves", at = Vector3(0.910, 0.262, 0), half = Vector3(0.136, 0.044, 0.084), stays = true, places = [[-0.061, 0.050, -0.002, 0, 24, 3], [0.061, 0.051, 0.003, 0, 150, -3]],
		heap = {like = "bun_top", many = [[2, 1, 0.010, 0.122, 0.0]], turn = 180.0, tip = 5.0, high = 0.048}},
	cheese_block = {rack = Vector2(4.38, 2), bare = [[0.094, -0.089, 0.0]], also = ["cheese_slices"]},
	cheese_slices = {card = "cheese_block", own = "res://burger/slices.gd", by = "stoves", at = Vector3(0.694, 0.284, 4), stays = true},
}
