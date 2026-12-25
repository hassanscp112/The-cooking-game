extends RefCounted
## Flour, dough, bread and noodles, see core/plugs.gd

var title := "Bakery"
var node := "res://dough/bakery.gd"
var sounds := "res://dough/sound/"
const FILE := "res://dough/bakery.glb"
const PAINT := "res://dough/bakery.png"

var cards := {
	dough = {own = "res://dough/dough.gd"},
	pin = {model = "Pin", file = FILE, paint = PAINT, mass = 0.5, sound = "wood", solid = [{bar = Vector3(-0.23, 0, 0), to = Vector3(0.23, 0, 0), r = 0.0205}],
		grips = [{bar = Vector3(0.222, 0, 0), to = Vector3(0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}, {bar = Vector3(-0.222, 0, 0), to = Vector3(-0.142, 0, 0), r = 0.019, back = Vector3(0, 1, 0), diag = 12.0}], two = true},
	trough = {model = "Trough", file = FILE, paint = PAINT, mass = 2.0, sound = "wood", two = true, look = Vector3(0.10, 0.08, 0.05),
		solid = [{wall = [[0.104, 0.016], [0.146, 0.044], [0.166, 0.081]], thick = 0.010, floor = 0.013}], holds = [[0.030, 0.012], [0.070, 0.0125], [0.104, 0.016], [0.126, 0.026], [0.146, 0.044], [0.160, 0.066], [0.166, 0.081]],
		grips = [{rim = 0.176, y = 0.070}]},
	flour_dish = {model = "Flour_Dish", file = FILE, paint = PAINT, mass = 0.4, sound = "clay", dry = "flour", grain = "powder", pinch = 9.0, dust = Color(0.80, 0.755, 0.66), solid = [{can = 0.0, to_y = 0.034, r = 0.052}], grips = [{rim = 0.054, y = 0.022}]},
	cloth = {own = "res://dough/cloth.gd", model = "", mass = 0.12, sound = "soft", solid = [{can = 0.0, to_y = 0.02, r = 0.08}], grips = [{rim = 0.03, y = 0.034}]},
	flour_sack = {own = "res://dolma/thing.gd", model = "Rice_Sack", file = "res://dolma/kit.glb", paint = "res://dolma/kit.png", mass = 3.0, sound = "wicker", two = true, grains = {flour = 3500.0}, refills = true,
		solid = [{wall = [[0.108, 0.030], [0.116, 0.120], [0.110, 0.200], [0.112, 0.252]], thick = 0.026, floor = 0.026}],
		heap = [[0.100, 0.028], [0.114, 0.100], [0.113, 0.150], [0.110, 0.200], [0.108, 0.240]], grips = [{rim = 0.142, y = 0.150}]},
	water_jug = {model = "Clay_Jug", mass = 1.2, sound = "clay", tint = Color(0.80, 0.86, 0.90), filled = [{water = 3060.0}, 14.0], refills = true, holds = JUG, solid = JUG_SOLID, grips = JUG_GRIPS},
}

const JUG := [[0.055, 0.012], [0.078, 0.060], [0.086, 0.105], [0.075, 0.140], [0.048, 0.178], [0.038, 0.215], [0.042, 0.264]]
const JUG_SOLID := [{wall = [[0.044, 0.165], [0.040, 0.200], [0.042, 0.264]], thick = 0.008, floor = 0.160}, {can = 0.0, to_y = 0.03, r = 0.066}, {can = 0.03, to_y = 0.16, r = 0.088},
	{bar = Vector3(0.124, 0.122, 0), to = Vector3(0.153, 0.174, 0), r = 0.009}, {bar = Vector3(0.154, 0.178, 0), to = Vector3(0.144, 0.235, 0), r = 0.009}]
const JUG_GRIPS := [{bar = Vector3(0.151, 0.166, 0), to = Vector3(0.151, 0.218, 0), r = 0.010, back = Vector3(1, 0, 0), diag = 8.0, mug = true}]
