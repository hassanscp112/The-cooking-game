extends RefCounted
## The cats' dish: leftovers, peels and bones go in, and the six cats of the camp eat it clean. Nothing of a good meal is wasted.
## Hassan, 2027-01-01: "Add a cat feeding place that is used to put the extra food and الفضلات so it doesn't go to waste."
## Shapes and sizes come from tools/art/catdish.py, the same numbers stand there.

var title := "CatDish"
var sounds := "res://catdish/sound/"
var node := "res://catdish/catdish.gd"

## one of the first small things a traveler brings: leftovers begin on the first day
var gift := {id = "catdish", station = "cat_dish", price = 3, look = "Crate", makes = [], after = "blades", say = "A dish. It is not for you. It is for the six who stare at you."}

var cards := {
	catdish = {model = "Dish", file = "res://catdish/dish.glb", paint = "res://catdish/dish.png", own = "res://catdish/bowl.gd", called = "cats' dish", mass = 40.0, sound = "clay", hangs = true,
		solid = [{wall = [[0.150, 0.034], [0.185, 0.046], [0.215, 0.070], [0.236, 0.105], [0.246, 0.128]], thick = 0.016, floor = 0.030, base = 0.004}],
		holds = [[0.150, 0.032], [0.185, 0.046], [0.215, 0.070], [0.236, 0.105], [0.246, 0.124]], look = Color(0.42, 0.31, 0.17), most = 400.0,
		grips = [{rim = 0.262, y = 0.122, near = 2.2}]},
}
