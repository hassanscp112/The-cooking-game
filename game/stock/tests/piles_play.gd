extends "res://stock/tests/friends_play.gd"
## One of the cooks in the check piles.sh in this folder: what stations hand out piece by piece. More commands than in friends_play.gd:
##   grabs KIND       my right hand takes the one that lies ready there: hen, lamb_leg, flatbread, slices 0 (the stack on that stump)
##   goes             I step three metres back, with what I have        uses     and it is used up          lays     I lay it where it came from
##   splits I N       only so many slices of the stack from that stump are left. Everybody who is there says so        lays_on I     and I lay mine on this stump
##   fills WARE       a full basket of it lies at its station. Everybody who is there says so        empties_it WARE     I take it, and press the button that puts things away
##   buys WARE N      as when somebody has paid so many of it
##   counts WORD      one line about all of it, to compare the devices


func _sees(w: PackedStringArray) -> bool:
	if w[1] in ["piles", "piles_late"]:                      # need piles: a new cart with all those stations. need piles_late: whatever is left of it
		var st := Stock.at(main.kitchen) if main.kitchen else null
		return st != null and ["leaf", "onion", "cup", "rib", "melting_cheese", "corn", "flatbread", "lamb_leg", "sheep", "hen"].all(func(what: String) -> bool: return st.piles.has(what) and is_instance_valid(st.piles[what].node)) and _shawarma() != null and _shawarma().on_stump(0) != null and (w[1] == "piles_late" or Roast.at(main.kitchen)._leg >= 0 and Animals.at(main.kitchen).all.size() == 7)
	if w[1] == "pile":                                       # need pile WHAT N
		return Stock.at(main.kitchen).piled(w[2]) == int(w[3])
	return super(w)


func _shawarma() -> Shawarma:
	return main.kitchen.get_node_or_null("Shawarma")


func _lies_ready(w: PackedStringArray) -> Item:
	var k := main.kitchen
	match w[1]:
		"lamb_leg":
			return k.thing(Roast.at(k)._leg)
		"flatbread":
			return (k.get_node("Bakery/Breads") as Breads).pile.gives(Vector3.ZERO)
		"slices":
			return _shawarma().on_stump(int(w[2]))
	return Animals.at(k).all.filter(func(a: Animal) -> bool: return a.kind == w[1] and Animals.at(k)._lies_here(a))[0]


func _stands(p: Vector3, off: float) -> void:
	var c := main.kitchen.my_cook()
	c.place = Clearing.room_for(Vector2(p.x + off * 0.7, p.z + off * 0.7), 0.0, true)
	c.stride.feet = Clearing.high(c.place)
	await get_tree().create_timer(0.3).timeout
	main.kitchen.flat.look_to(p)
	await get_tree().create_timer(0.3).timeout


var _from := Transform3D()


func _do(c: String) -> void:
	var w := c.split(" ", false)
	var k := main.kitchen
	var st := Stock.at(k)
	var h: Hand = k.my_cook().hands[0] if k and k.my_cook() else null
	match w[0] if w else "":
		"grabs":
			var it := _lies_ready(w)
			await _stands(it.global_position, 0.9)
			_from = it.global_transform
			k.grab(h, it, it.grip_for(h.side, Vector3.ZERO, Vector3.UP))
			await get_tree().create_timer(0.5).timeout
			print("GRABBED %s" % h.held)
		"goes":
			await _stands(_from.origin, 3.0)
		"uses":
			var it := h.held
			k.release(h)
			if it is Animal:
				Animals.at(k)._goes(it)
			else:
				k.vanish(it)
		"splits":
			var s := k.thing(Shawarma.FIRST + Shawarma.STACKS + int(w[1])) as Slices
			s.take(s.kinds.size() - int(w[2]))
		"lays", "lays_on":
			if w[0] == "lays_on":
				_from = _shawarma()._stump(int(w[1]))
			await _stands(_from.origin, 0.9)
			var it := h.held
			it.global_transform = _from
			if it is Slices and w[0] == "lays_on":
				it.global_transform = _shawarma().home_of(it, _from.origin)
			if it is Slices:
				_shawarma().laid(it, h)
			elif it is Animal:
				k.release(h)
				Animals.at(k).put_down(it)
			else:
				k.release(h)
				Roast.at(k).put_down(it)
			await get_tree().create_timer(0.5).timeout
			print("LAID %s, in the hand: %s" % [it, h.held])
		"fills":
			var p := (st.place(w[1]) as Node3D).global_position
			k.make("bag_" + w[1], 999800 + w[1].length(), Transform3D(Basis(), p + Vector3(0.0, 0.35, 0.0)))
		"empties_it":
			var p := (st.place(w[1]) as Node3D).global_position
			var it := k.thing(999800 + w[1].length())
			await _stands(p, 0.9)
			k.grab(h, it, it.grip_for(h.side, Vector3.ZERO, Vector3.UP))
			await get_tree().create_timer(0.6).timeout
			k.flat.look_to(p)
			await get_tree().create_timer(0.2).timeout
			k.flat.back = true
			await get_tree().create_timer(3.0).timeout
			print("POURED, in the hand: %s" % h.held)
		"buys":
			st.gets(w[1], float(w[2]))
		"there":                                             # what of all this is there
			print("THERE ", st.piles.keys(), " ", _shawarma(), " ", _shawarma()._lies if _shawarma() else [], " ", Roast.at(k), " ", Animals.at(k), " ", _evening().gifts.owned, " ", _evening().gifts.everything)
			print("THERE tables ", k.tables.map(func(o: Table) -> Array: return [o.spot, o.at, o.half, o.turn]))
			if Animals.at(k):
				for i in AnimalCart.SLOTS.size():
					var q := Animals.at(k).cart.slot(i).origin
					print("THERE slot %d %s free %s near %s unseen %.1f" % [i, AnimalCart.SLOTS[i][0], Animals.at(k)._slot_free(i), k.items.filter(func(it: Item) -> bool: return it.global_position.distance_to(q) < 0.2), Animals.at(k)._unseen])
		"counts":
			var all := st._piles_now()
			var an := {}
			for a: Animal in Animals.at(k).all:
				if is_instance_valid(a) and Animals.at(k)._lies_here(a):
					an[a.kind] = an.get(a.kind, 0) + 1
			var z := k.get_node("Pizzas") as Pizzas
			var d := k.items.filter(func(it: Item) -> bool: return it is DolmaThing and it._pile != null)
			print("COUNTS %s " % w[1], JSON.stringify({piles = all, lie = an, leg = int(Roast.at(k)._leg >= 0), stumps = range(4).map(func(i: int) -> int: return _shawarma().on_stump(i).kinds.size() if _shawarma().on_stump(i) else 0),
				stacks = k.items.filter(func(it: Item) -> bool: return it is Slices and not it.is_queued_for_deletion()).size(), bread = (k.get_node("Bakery/Breads") as Breads).under,
				tubs = z.tubs.map(func(t: Pizzas.Tub) -> float: return t.full_to), dishes = d.map(func(it: DolmaThing) -> Dictionary: return it._see), held = k.cooks.values().map(func(o: Cook) -> int: return o.hands.filter(func(q: Hand) -> bool: return q.held != null).size()).reduce(func(a: int, b: int) -> int: return a + b, 0)}, "", true))
		_:
			await super(c)
