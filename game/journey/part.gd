extends RefCounted
## The journey: an open cart instead of the cooking cart, a fire one builds, a cart that fills up. See README.md here.
## In the endless game this piece is there too, and does nothing at all.

var title := "Journey"
var node := "res://journey/journey.gd"
var gift := {id = "roof", price = 60, look = "Roof", journey = true, parts = [], say = "Four hoops and a good cloth. Carry it to your cart."}      # see roof.gd
var sounds := "res://journey/sound/"
const PIECE := "res://journey/piece.gd"      # what the first fire is made of
const ARMS := [{bar = Vector3(0.17, 0.0, -0.02), to = Vector3(0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}, {bar = Vector3(-0.17, 0.0, -0.02), to = Vector3(-0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}]
var cards := {
	fire_stone = {called = "Stone", own = PIECE, mass = 6.0, sound = "clay", two = true, spot = Vector3(0.0, -0.37, -0.60), solid = [{ball = Vector3(0, 0.1, 0), r = 0.1}], grips = []},
	fire_leaf = {called = "Dry leaves", own = PIECE, mass = 0.12, sound = "soft", solid = [{can = 0.0, to_y = 0.075, r = 0.105}], grips = [{ball = Vector3(0, 0.040, 0), r = 0.040}], palm = 10.0},
	fire_stick = {called = "Stick", own = PIECE, mass = 0.25, sound = "wood", solid = [], grips = []},
	fire_log = {called = "Firewood", own = PIECE, mass = 0.9, sound = "wood", solid = [], grips = []},
	fire_flint = {called = "Flint", own = PIECE, mass = 0.2, sound = "clay", solid = [], grips = [{ball = Vector3(0, 0.030, 0), r = 0.032}]},
	bundle_roof = {own = "res://journey/kit.gd", mass = 4.0, sound = "wood", two = true, solid = [{box = Vector3(0, 0.13, 0), half = Vector3(0.58, 0.13, 0.13)}], grips = ARMS},
}
