extends RefCounted
## The journey: an open cart instead of the cooking cart, a fire one builds, a cart that fills up. See README.md here.
## In the endless game this piece is there too, and does nothing at all.

var title := "Journey"
var node := "res://journey/journey.gd"
var gift := {id = "roof", price = 60, look = "Crate", toy = true, journey = true, parts = [], say = "A roof for your cart. Small today, big tomorrow."}      # see roof.gd
var sounds := "res://journey/sound/"
const ARMS := [{bar = Vector3(0.17, 0.0, -0.02), to = Vector3(0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}, {bar = Vector3(-0.17, 0.0, -0.02), to = Vector3(-0.08, 0.0, -0.02), r = 0.012, back = Vector3(0, -1, 0), diag = 0.0}]
var cards := {
	stone_load = {own = "res://journey/load.gd", mass = 6.0, sound = "stone", two = true, solid = [{box = Vector3(0, 0.15, 0), half = Vector3(0.23, 0.15, 0.13)}], grips = ARMS},
	kindling_load = {own = "res://journey/load.gd", mass = 4.0, sound = "wood", two = true, solid = [{box = Vector3(0, 0.15, 0), half = Vector3(0.20, 0.15, 0.17)}], grips = ARMS},
}
