extends RefCounted
## What only comes to be in a soup, see core/plugs.gd

var title := "Soup things"
## who asks for a broth, see evening/wishes.gd; what kinds there are is in broths.gd
var dishes := {soup = {wishes = {
	chicken = {say = "Broth from a chicken. They say it mends hoods, too.", want = {broth = ["chicken", "duck"]}, foods = ["chicken"], no = "No chicken was ever near that."},
	bones = {say = "Broth from bones. The longer it sat on the fire, the better.", want = {broth = ["bone"], thick = [0.1, 99]}, foods = ["bone"], by = ["wanderer"], no = "I taste the water. Where are the bones?"},
	white = {say = "White broth, and nobody put cream in it.", want = {broth = ["bone", "lamb", "fish"], creamy = [0.45, 99], none = ["cream"]}, foods = ["bone", "lamb", "fish"], by = ["sleeper"], from = 2, no = "Not white. It has to boil until it gives up."},
	pond = {say = "The pond, but hot.", want = {broth = ["fish", "shrimp"]}, foods = ["fish"], no = "That was never in a pond."},
	forest = {say = "Water the forest has slept in. Brown, with mushrooms.", want = {broth = ["mushroom"]}, foods = ["mushroom"], by = ["door"], no = "The forest never slept in that."},
	garden = {say = "Broth that never had legs.", want = {broth = ["vegetable"], none = ["meat", "bone", "fish"]}, foods = ["root"], by = ["nest"], no = "It had legs. I count four."},
	sip = {say = "Only the broth. I have chewed enough today.", want = {broth = ["chicken", "duck", "beef", "lamb", "bone", "fish", "shrimp", "mushroom", "vegetable"], biggest = [0.0, 0.3]}, foods = ["meat", "bone", "root", "mushroom"], by = ["lantern"], no = "Something in there wanted to be chewed."},
	boots = {say = "Broth as dark as my boots.", want = {broth = ["beef", "bone", "lamb", "chicken", "duck", "mushroom"], colour = ["dark", "brown"]}, foods = ["meat", "bone", "mushroom"], from = 3, no = "My boots are darker. Brown the meat first."},
}}}
var cards := {
	soft_egg = {model = "Egg", own = "res://liquid/soft_egg.gd", mass = 0.054, sound = "soft", food = true, goes_in = true, palm = 14.0, solid = [{can = -0.006, to_y = 0.012, r = 0.032}],
		grips = [{edge = Vector2(0.032, 0.032), y = 0.004}]},
}
