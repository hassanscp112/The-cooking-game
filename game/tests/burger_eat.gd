extends "res://travelers/tests/film.gd"
## film.gd with a word more: burger X Z KIND KIND ...: a pile on the counter, as in burger_play.gd

class Pile extends "res://tests/burger_play.gd":
	func _ready() -> void:
		pass
	func _process(_dt: float) -> void:
		pass

var _more: Node


func _do(c: String) -> void:
	var w := c.split(" ", false)
	if w and w[0] == "burger":
		if _more == null:
			_more = Pile.new()
			_more.main = main
			add_child(_more)
		await _more._do("pile " + " ".join(w.slice(1)))
	elif w and w[0] == "what":
		var t: Traveler = first()
		print("WHAT ", t.state if t else "nobody", "  ", t.bowl if t else null, " eaten ", Ware.eaten(t.bowl) if t and is_instance_valid(t.bowl) else -1.0, "  ", main.kitchen.get_node("Burger").towers.all.values().map(func(x: Tower) -> int: return x.layers.size()), "  patties ", main.kitchen.items.filter(func(i: Item) -> bool: return i is Patty).size(), " ", Dish.of(main.kitchen, t.bowl).get("what") if t and is_instance_valid(t.bowl) else "")
	else:
		await super._do(c)
