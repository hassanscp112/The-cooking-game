extends Node
## What real soups look like to the judge: colour, thickness, clearness.

func _ready() -> void:
	var mass := {carrot = 0.25, onion = 0.38, mushroom = 0.11, meat = 1.2, walnut = 0.03, bread = 0.45}
	var soups := {carrot2 = {carrot = 2}, carrot4 = {carrot = 4}, onion3 = {onion = 3}, mush4 = {mushroom = 4}, mush8 = {mushroom = 8}, meat1 = {meat = 1}, meat_carrot_onion = {meat = 1, carrot = 2, onion = 2}, walnut6 = {walnut = 6}, bread1 = {bread = 1, onion = 2}, bread2 = {bread = 2, onion = 2}, bread4 = {bread = 4},
		beet = {carrot = 1, _beet = 500}, beet_little = {meat = 1, carrot = 2, _beet = 200}, cream = {mushroom = 4, _cream = 500}, cream2 = {mushroom = 2, _cream = 1500}, beet_cream = {onion = 1, _beet = 400, _cream = 400}, all = {carrot = 1, onion = 1, mushroom = 2, meat = 1, bread = 1}}
	for name_: String in soups:
		for water: float in [6400.0, 3000.0]:
			var b := Brew.new({water = water}, 80.0)
			for k: String in soups[name_]:
				if k.begins_with("_"):
					b.add({k.substr(1): float(soups[name_][k])}, 80.0)
				else:
					var ml: float = soups[name_][k] * mass[k] * 260.0
					b.add({k: ml}, 80.0)
					b.enrich(ml * 25.0)
			var c := b.colour()
			print("%-18s %5d ml  %-7s h%3d s%.2f v%.2f  thick %.2f  cloud %.2f  fat %.2f" % [name_, water, Judge.shade(c), c.h * 360, c.s, c.v, b.thick(), b.cloud(), b.fat()])
	for kind: String in ["bowl", "ladle", "pot", "cauldron"]:
		var it := Item.new()
		it.kind = kind
		it.card = Cards.all[kind]
		print(kind, " holds ", roundi(Hollow.of(it).room), " ml")
		it.free()
	get_tree().quit()
