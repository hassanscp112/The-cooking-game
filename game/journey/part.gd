extends RefCounted
## The journey: an open cart instead of the cooking cart, a fire one builds, a cart that fills up. See README.md here.
## In the endless game this piece is there too, and does nothing at all.

var title := "Journey"
var node := "res://journey/journey.gd"
var gift := {id = "roof", price = 60, look = "Roof", journey = true, parts = [], say = "Four hoops, a shelf and a good cloth, all for your cart."}      # see roof.gd
var gifts := [{id = "kitchen", price = 180, look = "Kitchen", journey = true, parts = [], say = "A whole kitchen on wheels, and its horse."}]      # no load on a back: somebody leads it here, see kitchen_comes.gd
var sounds := "res://journey/sound/"
const LOAD := "res://journey/load.gd"        # what the first fire is made of
const ROOF := "res://journey/roof_part.gd"  # and the pieces of the roof
var cards := {
	fire_stones = {called = "Stones", own = LOAD, mass = 18.0, sound = "clay", two = true, solid = [], grips = []},
	fire_wood = {called = "Wood and dry leaves", own = LOAD, mass = 3.0, sound = "wood", solid = [], grips = []},
	roof_hoop = {called = "Hoop", own = ROOF, mass = 2.2, sound = "wood", two = true, solid = [], grips = [], lay = Vector3(0, 0, 90)},
	roof_shelf = {called = "Shelf", own = ROOF, mass = 6.0, sound = "wood", two = true, spot = Vector3(0.0, -0.64, -0.68), solid = [{box = Vector3(0, 0.082, 0), half = Vector3(0.54, 0.015, 0.18)}, {box = Vector3(0, 0.502, 0), half = Vector3(0.54, 0.015, 0.18)}, {box = Vector3(0, 0.026, 0), half = Vector3(0.52, 0.026, 0.15)}, {box = Vector3(0, 0.28, 0.15), half = Vector3(0.54, 0.21, 0.02)}], grips = []},
	roof_cloth = {called = "Roll of cloth", own = ROOF, mass = 3.0, sound = "soft", two = true, spot = Vector3(0.0, -0.50, -0.60), solid = [{bar = Vector3(-0.50, 0.105, 0), to = Vector3(0.50, 0.105, 0), r = 0.105}], grips = []},
}
