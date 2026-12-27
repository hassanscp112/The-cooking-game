extends "res://evening/tests/friends_play.gd"
## One of up to four cooks in the check friends.sh in this folder. More commands than in evening/tests/friends_play.gd:
##   shop NAME        the shop of boards stands there, on this device                 basket N       the basket with this number is on my back
##   aim WHAT [ID]    looks at it: ware ID, tray, purse, trug (its handle)            in WHERE       stands in the shop: left, right, middle
##   need WHAT [ID]   ware ID (it lies on the shelf), tray N (so many are weighed), has ID, inside N, mine N (coins)
##   market WORD      one line about the shop, to compare the devices

const AT := Vector2(0, -20)


func _stall() -> Stall:
	var m: Market = main.kitchen.get_node("Market")
	return m.stalls.values()[0] if m.stalls else null


func _sees(w: PackedStringArray) -> bool:
	var s := _stall()
	var m: Market = main.kitchen.get_node("Market")
	match w[1]:
		"ware":
			return s.stock.has(w[2]) and main.kitchen.thing(s.stock[w[2]]) != null and main.kitchen.thing(s.stock[w[2]]).shelved
		"tray":
			return s.on_tray.size() == int(w[2])
		"has":
			return m.has(w[2])
		"inside":
			return s.inside == int(w[2])
		"mine":
			return _evening().coins == int(w[2])
	return super(w)


func _place(w: PackedStringArray) -> Vector3:
	var s := _stall()
	match w[1]:
		"ware":
			return s.wares[w[2]].origin + Vector3.UP * 0.02
		"tray":
			return s.table.spot_on() + Vector3(0.0, 0.01, 0.0)
		"purse":
			return s._pouch.global_position + Vector3.UP * 0.05
		"trug":
			return s.basket().global_position + Vector3.UP * (0.33 if w.size() < 3 else 0.08) if s.basket() else s.table.spot_on()
	return super(w)


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	match w[0] if w else "":
		"shop":
			var r := StandInShop.build(k, w[1], Vector3(AT.x, Clearing.high(AT), AT.y), 0.0)
			(k.get_node("Market") as Market).open_stall(w[1], r)
		"basket":
			k.get_node("Gather").act("wear", [int(w[1])])
		"in":
			var at: Vector2 = {left = Vector2(-0.45, 0.35), right = Vector2(0.45, 0.35), middle = Vector2(0.1, 0.05), back = Vector2(0.75, 0.1), side = Vector2(-0.65, 0.05)}[w[1]]
			await super("go %f %f" % [AT.x + at.x, AT.y + at.y])
		"market":
			var s := _stall()
			var stock := s.stock.duplicate()
			stock.sort()
			var trug := s.basket()
			var in_it: Array = trug.things.map(func(o: Dictionary) -> String: return o.kind) if trug else []
			in_it.sort()
			var loose := k.items.filter(func(i: Item) -> bool: return i.id >= Market.FIRST and i.id <= Market.LAST).map(func(i: Item) -> String: return "%d %s %s" % [i.id, i.kind, "shelf" if i.shelved else "hand" if i.holders else "lies"])
			loose.sort()
			var owned := _evening().gifts.owned.duplicate()
			owned.sort()
			print("MARKET %s " % w[1], JSON.stringify({coins = _evening().coins, inside = s.inside, tray = s.on_tray, stock = stock, basket = in_it, things = loose, owned = owned, payer = s.payer, open = s.open, slots = _evening().gifts.slots.map(func(o: Dictionary) -> String: return "%s %s" % [o.id, o.how] if o else "-"),
				crates = Array((k.get_node("Pantry") as Pantry)._here), slate = s._slates[""][2]}, "", true))
		_:
			await super(c)
