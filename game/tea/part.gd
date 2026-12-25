extends RefCounted
## Iraqi tea: the kettle on its coals, the small pot that steeps on top of it, six waisted glasses on a copper tray, sugar and spices.
## Shapes and sizes come from tools/art/tea.py, the same numbers stand there.

const FILE := "res://tea/art/tea.glb"
const PAINT := "res://tea/art/tea.png"

var title := "Tea"
var node := "res://tea/tea.gd"

## tint: a spoon of it colours a whole pot. "stewed" is what strong fire makes of tea: dark, dull and harsh
var drinks := {
	tea = {colour = Color(0.62, 0.34, 0.09), thin = Color(0.84, 0.67, 0.38), tint = 1.0, thick = 0.0, fat = 0.0, cloud = 0.40},
	stewed = {colour = Color(0.27, 0.14, 0.06), thin = Color(0.62, 0.45, 0.25), tint = 2.0, thick = 0.02, fat = 0.0, cloud = 0.45},
}

## what somebody may ask for when there is mint in the camp, see evening/worth.gd
var dishes := {tea = {coins = 3, word = "tea", names = ["Glass", "Hour", "Leaf"], wishes = {
	mint = {say = "Tea, with something green swimming in it.", want = {what = ["tea"], has = ["mint"]}, foods = ["mint"]}}}}

## spout     where a pot lets it out, in its own space. It runs from there and nowhere else, as long as its lid is on or it isn't tipped the other way
## mouth     how wide the hole in the spout is, half
## most      so much runs out at most, millilitres a second
## lidded    its opening is closed: tipped away from the spout nothing comes out
## filled    what is in it when the evening starts, and how hot
## dry       what one can strew out of it, with grain, pinch and dust: see strew/strew.gd
var cards := {
	kettle = {model = "Kettle", file = FILE, paint = PAINT, mass = 1.7, sound = "copper",
		holds = [[0.073, 0.010], [0.084, 0.032], [0.0885, 0.056], [0.0855, 0.082], [0.074, 0.107], [0.0500, 0.129], [0.0478, 0.137], [0.0520, 0.1465]],
		spout = Vector3(-0.160, 0.1445, 0), mouth = 0.0075, most = 95.0, filled = [{water = 1750.0}, 96.0], look = Vector3(0.20, 0.15, 0.09),
		solid = [{wall = [[0.052, 0.126], [0.048, 0.137], [0.052, 0.1465]], thick = 0.004, floor = 0.120}, {can = 0.0, to_y = 0.024, r = 0.078}, {can = 0.024, to_y = 0.100, r = 0.092}, {can = 0.100, to_y = 0.125, r = 0.072},
			{bar = Vector3(-0.088, 0.045, 0), to = Vector3(-0.150, 0.136, 0), r = 0.010}, {bar = Vector3(0.090, 0.103, 0), to = Vector3(0.138, 0.106, 0), r = 0.008}, {bar = Vector3(0.144, 0.098, 0), to = Vector3(0.134, 0.048, 0), r = 0.009}],
		grips = [{bar = Vector3(0.136, 0.052, 0), to = Vector3(0.144, 0.098, 0), r = 0.0098, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]},
	quri = {model = "Quri", file = FILE, paint = PAINT, mass = 0.7, sound = "clay", covers = "kettle",
		holds = [[0.030, 0.0085], [0.048, 0.0215], [0.057, 0.034], [0.0605, 0.048], [0.0585, 0.062], [0.050, 0.0735], [0.040, 0.081], [0.0335, 0.086], [0.0355, 0.0922]],
		spout = Vector3(-0.1125, 0.0950, 0), mouth = 0.0050, most = 46.0, lidded = true, look = Vector3(0.16, 0.07, 0.03),
		solid = [{wall = [[0.036, 0.074], [0.0335, 0.086], [0.0355, 0.0922]], thick = 0.004, floor = 0.070}, {can = 0.0, to_y = 0.0125, r = 0.0440}, {can = 0.0175, to_y = 0.074, r = 0.0620}, {can = 0.092, to_y = 0.106, r = 0.030}, {ball = Vector3(0, 0.1165, 0), r = 0.009},
			{bar = Vector3(-0.060, 0.038, 0), to = Vector3(-0.104, 0.088, 0), r = 0.0075}, {bar = Vector3(0.060, 0.072, 0), to = Vector3(0.094, 0.074, 0), r = 0.007}, {bar = Vector3(0.102, 0.068, 0), to = Vector3(0.088, 0.032, 0), r = 0.0078}],
		grips = [{bar = Vector3(0.092, 0.036, 0), to = Vector3(0.102, 0.068, 0), r = 0.0082, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]},
	glass = {model = "Saucer", file = FILE, paint = PAINT, mass = 0.22, sound = "clay",
		holds = [[0.0200, 0.0160], [0.0252, 0.0190], [0.0268, 0.0260], [0.0240, 0.0390], [0.0207, 0.0530], [0.0199, 0.0620], [0.0211, 0.0730], [0.0241, 0.0870], [0.0275, 0.0975]],
		own_top = "res://tea/glass_top.gdshader", look = Vector3(0.30, 0.22, 0.14), most = 160.0,
		solid = [{wall = [[0.0215, 0.0190], [0.0275, 0.0975]], thick = 0.0022, floor = 0.016}, {can = 0.0, to_y = 0.0060, r = 0.0300}, {can = 0.0060, to_y = 0.0142, r = 0.0520}],
		grips = [{rim = 0.0285, y = 0.0720}]},
	tray = {model = "Tray", file = FILE, paint = PAINT, mass = 1.1, sound = "copper", solid = [{can = 0.0, to_y = 0.0032, r = 0.155}, {can = 0.0, to_y = 0.0150, r = 0.010}],
		grips = [{edge = Vector2(0.160, 0.160), y = 0.0150}], tray = Vector3(0.150, 0.0032, 0.150), two = true},
	tea_tin = {model = "Tea_Tin", file = FILE, paint = PAINT, mass = 0.3, sound = "copper", dry = "tea_leaves", grain = "leaf", pinch = 6.0, dust = Color(0.17, 0.11, 0.07), solid = [{can = 0.0, to_y = 0.058, r = 0.038}], grips = [{rim = 0.039, y = 0.036}]},
	sugar_bowl = {model = "Sugar_Bowl", file = FILE, paint = PAINT, mass = 0.4, sound = "clay", dry = "sugar", grain = "crystal", pinch = 5.0, dust = Color(0.93, 0.91, 0.86), solid = [{can = 0.0, to_y = 0.050, r = 0.043}], grips = [{rim = 0.044, y = 0.028}]},
	cardamom = {model = "Cardamom", file = FILE, paint = PAINT, mass = 0.15, sound = "clay", dry = "cardamom", grain = "pod", pinch = 1.2, dust = Color(0.50, 0.55, 0.26), solid = [{can = 0.0, to_y = 0.038, r = 0.030}], grips = [{rim = 0.031, y = 0.022}]},
	noomi = {model = "Noomi", file = FILE, paint = PAINT, mass = 0.2, sound = "clay", dry = "dried_lime", grain = "pod", pinch = 2.4, dust = Color(0.24, 0.16, 0.09), solid = [{can = 0.0, to_y = 0.046, r = 0.036}], grips = [{rim = 0.037, y = 0.022}]},
	cinnamon = {model = "Cinnamon", file = FILE, paint = PAINT, mass = 0.2, sound = "clay", dry = "cinnamon", grain = "leaf", pinch = 1.5, dust = Color(0.47, 0.25, 0.12), solid = [{can = 0.0, to_y = 0.046, r = 0.026}, {can = 0.046, to_y = 0.088, r = 0.020}], grips = [{rim = 0.027, y = 0.030}]},
}
