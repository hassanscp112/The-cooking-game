extends RefCounted
## One day at the cart: slips with wishes, coins, the clay jar, what travelers bring, the notebook, the save. See README.md here
var title := "Evening"
var node := "res://evening/evening.gd"
var sounds := "res://evening/sound/"

const MODEL := "res://evening/art/evening.glb"
var cards := {
	jar = {model = "Jar", file = MODEL, paint = "res://evening/art/jar.png", mass = 1.1, sound = "clay", solid = [{can = 0.0, to_y = 0.05, r = 0.076}, {can = 0.05, to_y = 0.145, r = 0.086}, {can = 0.145, to_y = 0.214, r = 0.064}],
		grips = [{rim = 0.088, y = 0.100}]},
}


## and every bundle, see gifts.gd. Nothing in here may name a class of the game: they would be loaded before all folders are asked, and
## ask themselves (liquid/brew.gd does)
const GIFTS := "res://evening/art/gifts"


func _init() -> void:
	var all: Dictionary = (load(GIFTS + ".json") as JSON).data
	for k: String in all:
		var s: Dictionary = all[k]
		cards["bundle_" + k.to_lower()] = {model = k, file = GIFTS + ".glb", paint = GIFTS + ".png", mass = 4.0, sound = "soft", two = true,
			solid = [{box = Vector3(0, minf(0.12, s.high * 0.5), 0), half = Vector3(s.half[0] * 0.92, minf(0.12, s.high * 0.5), s.half[1] * 0.92)}],
			grips = [{edge = Vector2(s.half[0] * 0.95, s.half[1] * 0.95), y = 0.10}]}
