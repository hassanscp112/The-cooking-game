extends "res://stock/tests/stock.gd"
## The list of what the camp runs out of, which comes with the orders in the village:
##   godot --headless --fixed-fps 60 res://stock/tests/list.tscn

var li: ShoppingList


func tests() -> Array[Callable]:
	super()
	return [_endless, _none_there, _sets_off, _list, _goods, _stations, _clean_up]


func _in_village() -> void:
	var at: Vector2 = k.get_node("Market").stalls.grocery.centre
	await stand(at.x, at.y, Vector3(at.x, 1.0, at.y - 4.0))
	await wait(1.2)


func _none_there() -> void:
	await _in_village()
	check("where nothing runs out there is no list", ShoppingList.needs(k).is_empty() and ShoppingList.shops(k).is_empty())


func _list() -> void:
	li = main.hud.orders.list
	p.bring(["garlic", "oil", "meat", "carrot", "onion"])
	await wait(0.5)
	st = Stock.at(k)
	check("at the cart there is none", ShoppingList.needs(k).is_empty())
	await _in_village()
	print("  on the first day: ", _words())
	p.gets("onion", 1 - p.left("onion"))
	p.gets("garlic", -p.left("garlic"))
	p.gets("meat", -p.left("meat"))
	p.gets("carrot", p.crate("carrot").room())
	l.brews[(st.place("oil") as Item).id].parts["oil"] = 30.0
	await wait(1.2)
	check("in the village it has what runs out", ["Onion", "Garlic", "Oil", "Beef"].all(func(w: String) -> bool: return w in _words()), _words())
	check("and nothing of which there is enough", not "Carrot" in _words(), _words())
	check("what the camp has no place for isn't asked for", not "Pumpkin" in _words() and not "Mortar" in _words(), _words())
	check("the butcher's comes last", _words()[-1] == "Beef", _words())
	check("a word says which key it is", main.hud._tell.any(func(w: Array) -> bool: return w[0] == "list"), main.hud._tell)
	main.hud.orders.key(true)
	await wait(0.5)
	check("Tab shows it", li.visible and li.lines.size() == _words().size() and not main.hud.orders._none.visible, li.lines)
	check("all of it in the picture", li.position.x > 0.0 and li.position.y + li.size.y < main.hud.size.y and li.position.y > 0.0, [li.position, li.size])


## bought, it is pale, until it is at home
func _goods() -> void:
	l.brews[(st.place("oil") as Item).id].parts["oil"] = 30.0      # before each check the kitchen is tidied
	var t: Trug = k.items.filter(func(it: Item) -> bool: return it is Trug)[0]
	for i in Worth.pieces("onion") - 1:
		t.things.append({kind = "ware_onion", seed = i})
	await wait(0.6)
	check("a part of a kilo isn't enough", not _line("onion").have)
	t.things.append({kind = "onion", seed = 9})
	t.things.append({kind = "bag_oil", seed = 9})
	await wait(0.6)
	check("a kilo in the basket, paid or not, and a flask", _line("onion").have and _line("oil").have and not _line("garlic").have, li.lines)
	t.things.clear()
	p.gets("onion", 9)
	await wait(0.6)
	check("at home it is off the list", not "Onion" in _words() and not "Onion" in li.lines.map(func(o: Dictionary) -> String: return o.word), _words())
	main.hud.orders.key(false)
	await wait(0.5)
	check("let go: it is away", not li.visible)
	await stand(0.0, 1.8, Vector3(0, 1.2, 0))
	main.hud.orders.key(true)
	await wait(0.5)
	check("at the cart only the orders come", main.hud.orders.visible and not li.visible)
	main.hud.orders.shut()


## what stands at the stations is on it, too, as soon as they stand in the camp
func _stations() -> void:
	const AT := {egg = "Egg", dihn = "Butter", mortar_box = "Mortar spices", charcoal = "Charcoal"}
	await _in_village()
	check("without the stations nobody needs it", not AT.values().any(func(w: String) -> bool: return w in _words()), _words())
	for id: String in ["pan", "mortar", "manqal"]:
		e.gifts.give(Worth.gift(id), PackedInt32Array())
	await wait(1.0)
	check("full at first", not AT.values().any(func(w: String) -> bool: return w in _words()), _words())
	for id: String in ["egg", "dihn"]:
		p.gets(id, 1 - int(st.has(id)))
	st._sets(k.of("charcoal")[0], 8.0)
	st._sets(k.of("spice_bowl")[2], 5.0)
	await wait(0.6)
	check("then all four are on it", AT.values().all(func(w: String) -> bool: return w in _words()), _words())


func _words() -> Array:
	return ShoppingList.needs(k).map(func(o: Dictionary) -> String: return o.word)


func _line(id: String) -> Dictionary:
	return li.lines.filter(func(o: Dictionary) -> bool: return o.id == id)[0]
