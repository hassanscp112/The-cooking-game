extends RefCounted
## Shawarma: a roll of marinated slices that lies over the coals, and one that stands before them as a tower. See core/plugs.gd

var title := "Shawarma"
var node := "res://shawarma/shawarma.gd"
var sounds := "res://shawarma/sound/"

## what travelers wish for and pay, and how spit and tower come to a new cart: see evening/README.md
var makes := ["shawarma"]
var dishes := {shawarma = {coins = 9, word = "shawarma", names = ["Turn", "Wrap", "Curl"], wishes = {
	thin = {say = "Thin slices. I want to count them.", want = {what = ["shawarma"]}},
	turning = {say = "I watched it turn for an hour. Now I want some.", want = {what = ["shawarma"]}},
	feathers = {say = "The one with feathers. Without the feathers.", want = {what = ["shawarma"], has = ["chicken"]}, no = "This one never had feathers."},
}}}
var gift := {id = "shawarma", station = "tower", price = 240, look = "Spit", say = "It has to stand up straight. I had to, too.", stands = Vector3(Places.GROUND.tower.at.x, 0.0, Places.GROUND.tower.at.y), makes = ["shawarma"], parts = ["Spit", "Tower", "Shawarma"], foods = ["marinated_beef", "marinated_chicken"], after = "flour"}

const FILE := "res://shawarma/shawarma.glb"
const PAINT := "res://shawarma/shawarma.png"

var cards := {
	long_knife = {model = "Long_Knife", file = FILE, own = "res://kebab/plain.gd", peg = 0.12, paint = PAINT, mass = 0.35, sound = "iron", tint = Color.WHITE,      # its edge is down, -Y
		solid = [{box = Vector3(0, -0.005, -0.215), half = Vector3(0.003, 0.018, 0.160)}, {bar = Vector3(0, 0, -0.035), to = Vector3(0, 0, 0.110), r = 0.0135}],
		grips = [{bar = Vector3(0, 0, 0.080), to = Vector3(0, 0, 0.004), r = 0.0135, back = Vector3(1, 0.05, 0), diag = 48.0}], carry = Vector3(-9, 0, 0)},
	shavings = {model = "", own = "res://shawarma/shavings.gd", mass = 0.1, sound = "soft", tint = Color.WHITE, goes_in = true,
		solid = [{can = 0.0, to_y = 0.034, r = 0.056}], grips = [{ball = Vector3(0, 0.018, 0), r = 0.036}], palm = 14.0},
	slices = {model = "", own = "res://shawarma/slices.gd", mass = 1.6, sound = "soft", tint = Color.WHITE, two = true,
		solid = [{can = 0.0, to_y = 0.130, r = 0.130}], grips = [{rim = 0.136, y = 0.060}]},
}
