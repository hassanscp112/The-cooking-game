extends RefCounted
## The big pot: too heavy to lift, on its own ring of stones and its own fire, and stirred with both hands on a ladle as long as a cook.
## Shapes and sizes come from tools/art/bigpot.py, the same numbers stand there.

const FILE := "res://bigpot/bigpot.glb"

var title := "BigPot"
var node := "res://bigpot/bigpot.gd"

## what the travelers leave for so many coins, see evening/gifts.gd
var gift := {id = "bigpot", station = "big_pot", price = 70, look = "Rice", makes = ["soup"], stands = Vector3(Places.GROUND.big_pot.at.x, 0.5, Places.GROUND.big_pot.at.y), say = "A pot for forty. I slept in it."}

## more      how much of what it looks it holds. It looks like three hundred litres; nobody could ever fill that
## dots      how fine the moving picture on the soup is
## deep      so much deeper the soup sounds round this ladle
## heavy_soup  so many times slower than a small pot it starts to turn, and comes to rest
var cards := {
	bigpot = {model = "Pot", file = FILE, paint = "res://bigpot/copper.png", own = "res://bigpot/pot.gd", mass = 90.0, sound = "copper", hangs = true,
		solid = [{wall = [[0.410, 0.296], [0.425, 0.318], [0.468, 0.365], [0.486, 0.430], [0.506, 0.600], [0.520, 0.764]], thick = 0.034, floor = 0.300},
			{bar = Vector3(0.604, 0.665, -0.080), to = Vector3(0.604, 0.665, 0.080), r = 0.015}, {bar = Vector3(-0.604, 0.665, -0.080), to = Vector3(-0.604, 0.665, 0.080), r = 0.015}],
		holds = [[0.360, 0.300], [0.425, 0.318], [0.468, 0.365], [0.486, 0.430], [0.506, 0.600], [0.520, 0.764]],
		more = 0.11, dots = 192, heavy_soup = 4.5, most = 1500.0, look = Vector3(0.20, 0.085, 0.035), filled = [{water = 26000.0}, 60.0],
		grips = [{rim = 0.560, y = 0.735, near = 2.2}]},
	bigladle = {model = "Ladle", file = FILE, paint = "res://bigpot/dark.png", own = "res://bigpot/ladle.gd", mass = 2.6, sound = "wood", dips = true, deep = 0.74, heavy = Vector3(0, 0.16, 0.36),
		solid = [{wall = [[0.036, -0.062], [0.066, -0.038], [0.080, -0.010], [0.0835, 0.017]], thick = 0.009, floor = -0.066, base = -0.074}, {bar = Vector3(0, 0.043, 0.130), to = Vector3(0, 0.640, 1.302), r = 0.0185}],
		grips = [{bar = Vector3(0, 0.300, 0.634), to = Vector3(0, 0.560, 1.145), r = 0.0180, back = Vector3(1, 0.35, 0), diag = 18.0}], look = Vector3(0.05, 0.045, 0.04), most = 700.0, two = true},
}
