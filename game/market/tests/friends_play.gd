extends "res://evening/tests/friends_play.gd"
## One of up to four cooks in the check friends.sh in this folder. More commands than in evening/tests/friends_play.gd:
##   shop NAME        from now on it is about this shop of the village                basket N       the basket with this number is on my back
##   aim WHAT [ID]    looks at it: ware ID, tray, purse, trug (its handle)            near WHAT [ID] stands where a hand gets at it and nobody else stands, and looks at it
##   door             stands in the street in front of the shop
##   need WHAT [ID]   ware ID (it lies on the shelf), tray N (so many are weighed), has ID, inside N, mine N (coins)
##   market WORD      one line about the shop, to compare the devices

var _shop := ""


func _stall() -> Stall:
	return (main.kitchen.get_node("Market") as Market).stalls.get(_shop)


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


## a click would mean this
func _means(w: PackedStringArray) -> bool:
	var f := main.kitchen.flat
	var s := _stall()
	match w[1]:
		"ware":
			return f.over != null and f.over.id == s.stock.get(w[2], -1)
		"tray":
			return f._hit and s.over_tray(f._hit.position)
		"purse":
			return f.job == "pay"
	return f.over != null and f.over == s.basket()


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	match w[0] if w else "":
		"shop":
			_shop = w[1]
		"basket":
			k.get_node("Gather").act("wear", [int(w[1])])
		"door":
			var d: Node3D = _stall().root.find_child("door", true, false)
			var to := Vector2(d.global_position.x, d.global_position.z)
			to += (to - _stall().centre).normalized() * 3.5 + Vector2(randf_range(-0.5, 0.5), 0)
			k.my_cook().place = to
			k.my_cook().stride.feet = Clearing.high(to)
		"near":
			var s := _stall()
			for ring: float in [0.75, 0.95, 1.15, 0.85, 1.05]:
				for i in 16:
					var p := _place(w)
					var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 16.0) * ring
					var me := k.my_cook()
					if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) > 0.03 or q.distance_to(s.centre) > minf(s.wide, Vector2(p.x, p.z).distance_to(s.centre) + 0.3) \
							or k.cooks.values().any(func(c: Cook) -> bool: return c != me and c.place.distance_to(q) < 0.6):
						continue
					me.place = q
					me.stride.feet = Clearing.high(q)
					await _look(_place.bind(w), 0.15)
					if _means(w):
						print("NEAR %s from %s" % [" ".join(w.slice(1)), q])
						return
			print("NEVER SEEN: ", c)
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
