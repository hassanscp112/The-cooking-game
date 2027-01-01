extends "res://evening/tests/friends_play.gd"
## One of up to four cooks in the check friends.sh in this folder. More commands than in evening/tests/friends_play.gd:
##   shop NAME        from now on it is about this shop of the village                basket N       the basket with this number is on my back
##   aim WHAT [ID]    looks at it: ware ID, counter, trug (on the tray), lent (the basket by the door)
##   near WHAT [ID]   stands where a press means it and nobody else stands, and looks at it. near counter [N]: N steps to the side
##   door             stands in the street in front of the shop
##   hold             presses and holds until it is done                               carry WORD      what I have with me and what the ring says
##   journey          before start: the new cart is one on a journey, where food runs out
##   back             presses the button that puts things away, R
##   need WHAT [ID]   ware ID (some lie on the shelf), shelf PLACE N (so many), tray N (so many kinds are weighed), home ID N (so much of it at the cart), has ID, inside N, mine N (coins), with ID (I carry it), basket (on my arm)
##   market WORD      one line about the shop, to compare the devices

var _shop := ""


func _stall() -> Stall:
	return (main.kitchen.get_node("Market") as Market).stalls.get(_shop)


func _sees(w: PackedStringArray) -> bool:
	var s := _stall()
	var m: Market = main.kitchen.get_node("Market")
	match w[1]:
		"ware":
			return s.shelves.has(w[2]) and s.shelves[w[2]].left > 0
		"shelf":
			return s.shelves[w[2]].left == int(w[3])
		"home":
			return absf(Stock.at(main.kitchen).has(w[2]) - float(w[3])) < 3.0
		"tray":
			return s.on_tray.size() == int(w[2])
		"has":
			return m.has(w[2])
		"inside":
			return s.inside == int(w[2])
		"mine":
			return _evening().coins == int(w[2])
		"with":
			return s.carries(main.kitchen.my_cook()).get(w[2], 0) >= (int(w[3]) if w.size() > 3 else 1)
		"basket":
			return (main.kitchen.get_node("Gather") as Gather).trug_of(main.kitchen.me()) != null
	return super(w)


func _place(w: PackedStringArray) -> Vector3:
	var s := _stall()
	match w[1]:
		"ware":
			return s.wares[w[2]].origin + Vector3.UP * 0.02
		"counter":
			return s._mid + Vector3.UP * 0.05
		"trug":
			return s.basket().global_position + Vector3.UP * 0.12 if s.basket() else s.table.spot_on()
		"lent":
			return s._basket.origin + Vector3.UP * 0.12
	return super(w)


## a click would mean this
func _means(w: PackedStringArray) -> bool:
	var f := main.kitchen.flat
	var s := _stall()
	match w[1]:
		"ware":
			return f.job == "take" and f._job.get("_id") == w[2]
		"counter":
			return f.job == "pay" or s.payer != 0
		"trug":
			return f.job == "pay" and f._hit.get("collider") == s.basket()
	return f.over is Trug


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	match w[0] if w else "":
		"shop":
			_shop = w[1]
		"basket":
			k.get_node("Gather").act("wear", [int(w[1])])
		"journey":
			Saved.start_new(false, true)
		"back":
			k.flat.back = true
			await get_tree().create_timer(0.8).timeout
		"door":
			var d: Node3D = _stall().root.find_child("door", true, false)
			var to := Vector2(d.global_position.x, d.global_position.z)
			to += (to - _stall().centre).normalized() * 3.5 + Vector2(randf_range(-0.5, 0.5), 0)
			k.my_cook().place = to
			k.my_cook().stride.feet = Clearing.high(to)
		"hold":
			var f := k.flat
			var from := Time.get_ticks_msec()
			f.grip = true
			for i in 6:
				await get_tree().process_frame
			while f.working() and Time.get_ticks_msec() - from < 9000:
				await get_tree().process_frame
			f.grip = false
			print("HELD %.1f s" % ((Time.get_ticks_msec() - from) * 0.001 * Engine.time_scale))
		"carry":
			var ring: Dictionary = (k.flat._job as EasyJob).ring() if k.flat._job is EasyJob else {}
			print("CARRY %s %s %s job %s: %s" % [w[1], _stall().carries(k.my_cook()), k.my_cook().hands.map(func(h: Hand) -> String: return h.held.kind if h.held else "-"), k.flat.job, ring.get("word", "")])
		"near" when w[1] == "counter":
			var s := _stall()
			var side := Vector2(s._toward.z, -s._toward.x) * (0.55 * float(w[2]) if w.size() > 2 else 0.0)
			var q := s.before() + side + Vector2(s._toward.x, s._toward.z) * (0.5 if w.size() > 2 else 0.1)
			k.my_cook().place = q
			k.my_cook().stride.feet = Clearing.high(q)
			await _look(_place.bind(w), 0.2)
			print("NEAR %s, it means %s" % [" ".join(w.slice(1)), k.flat.job])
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
			var stock: Dictionary = s.pack()[0]
			var home := {}
			for food: String in ["tomato", "lemon", "honey", "oil", "onion"]:
				home[food] = roundi(Stock.at(k).has(food) / 5.0) * 5 if food in ["honey", "oil"] else int(Stock.at(k).has(food))
			var trug := s.basket()
			var in_it: Array = trug.things.map(func(o: Dictionary) -> String: return o.kind) if trug else []
			in_it.sort()
			var loose := k.items.filter(func(i: Item) -> bool: return i.id >= Market.FIRST and i.id <= Market.LAST).map(func(i: Item) -> String: return "%d %s %s" % [i.id, i.kind, "shelf" if i.shelved else "hand" if i.holders else "lies"])
			loose.sort()
			var owned := _evening().gifts.owned.duplicate()
			owned.sort()
			print("MARKET %s " % w[1], JSON.stringify({coins = _evening().coins, inside = s.inside, tray = s.on_tray, stock = stock, basket = in_it, things = loose, owned = owned, payer = s.payer, open = s.open, slots = _evening().gifts.slots.map(func(o: Dictionary) -> String: return "%s %s" % [o.id, o.how] if o else "-"),
				crates = Array((k.get_node("Pantry") as Pantry)._here), home = home, slate = s._slates[""][2]}, "", true))
		_:
			await super(c)
