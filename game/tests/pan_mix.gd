extends Node
## Stands in for the mortar while that part is not in the game: a vessel full of falafel mix.

var left := {}                   # number of a vessel -> grams
var holds := 0.9
var colour := Color(0.60, 0.63, 0.35)


func bed(_v: Item) -> Object:
	return null


func mix_of(v: Item) -> Dictionary:
	var g: float = left.get(v.id, 0.0)
	return _what(g) if g > 0.0 else {}


func take(v: Item, grams: float, _at := Vector2.ZERO) -> Dictionary:
	var g := minf(grams, left.get(v.id, 0.0))
	left[v.id] = left.get(v.id, 0.0) - g
	return _what(g) if g > 0.0 else {}


func _what(g: float) -> Dictionary:
	return {mix = {chickpeas = g * 0.70, onion = g * 0.12, parsley = g * 0.12, garlic = g * 0.03, salt = g * 0.012}, grams = g, salt = g * 0.012, done = {chickpeas = 0.0}, tastes = {}, fine = 0.7, wet = 0.3, colour = colour, holds = holds}
