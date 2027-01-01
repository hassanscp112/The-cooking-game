extends RefCounted
## Pages for the notebook without an evening of cooking: the same names as in evening/evening.gd

signal pages_changed
var pages := []
const SOME := [
	[{what = "soup", colour = Color(0.72, 0.33, 0.10), kinds = {carrot = 0.2, onion = 0.1, mushroom = 0.1, water = 0.5}}, "Red Sunset", "lantern", 1],
	[{what = "tea", colour = Color(0.42, 0.12, 0.03), kinds = {tea = 0.5, sugar = 0.2, cardamom = 0.05}}, "Low Sun Glass", "sleeper", 1],
	[{what = "soup", colour = Color(0.45, 0.05, 0.12), kinds = {beetroot = 0.3, potato = 0.12, cream = 0.1, dill = 0.04}, thick = 0.6}, "Rosehip Blanket", "door", 2],
	[{what = "kebab", how = "coals", colour = Color(0.40, 0.20, 0.11), kinds = {lamb = 0.8, tail_fat = 0.15}, minced = true}, "Bark Skewer", "nest", 3],
	[{what = "rice", colour = Color(0.85, 0.65, 0.25), kinds = {rice = 0.6, lamb = 0.2, walnut = 0.05, saffron = 0.03, peas = 0.1}}, "Honey Hill", "wanderer", 3],
	[{what = "fried", how = "pan", colour = Color(0.8, 0.6, 0.3), kinds = {egg_white = 0.5, egg_yolk = 0.3, tomato = 0.2, parsley = 0.03}}, "Early Sizzle", "lantern", 4],
	[{what = "bread", how = "tannour", colour = Color(0.75, 0.55, 0.30), kinds = {flatbread = 0.9}}, "Straw Pillow", "door", 4],
	[{what = "masgouf", how = "fireside", colour = Color(0.68, 0.45, 0.22), kinds = {carp = 0.8, tamarind = 0.05, lemon = 0.06, tomato = 0.05}}, "Copper Pond", "other", 5],
	[{what = "cold", colour = Color(0.85, 0.76, 0.55), kinds = {chickpeas = 0.5, tahini = 0.2, lemon = 0.05, sumac = 0.04}, thick = 0.8}, "Quilt Plate", "sleeper", 5],
	[{what = "pizza", how = "oven", colour = Color(0.75, 0.25, 0.12), kinds = {dough = 0.5, tomato = 0.2, mushroom = 0.1, spinach = 0.05, egg_yolk = 0.05, onion = 0.05, pepper = 0.05, garlic = 0.04, lemon = 0.03}}, "Last Leaf Moon", "nest", 6],
]

const ATE := [[7, 2, 1], [], [1, 0, 0], [3, 5, 4], [124, 31, 17], [1, 2, 9], [12, 1, 0], [1, 1, 0], [2, 0, 3], [1, 0, 8]]      # [] as in a save from before


func _init(many := 0) -> void:
	for i in many:
		add(i)


func add(i: int) -> void:
	var s: Array = SOME[i % SOME.size()]
	var d: Dictionary = s[0].duplicate(true)
	pages.append({key = "%s %d" % [Meal.key(d), i], name = s[1], dish = d, by = s[2], day = s[3]})
	if ATE[i % ATE.size()]:
		pages[-1].ate = ATE[i % ATE.size()].duplicate()
	pages_changed.emit()


func rename(key: String, name_: String) -> void:
	for p: Dictionary in pages:
		if p.key == key:
			p.name = name_
	pages_changed.emit()
