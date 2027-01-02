extends "res://stock/tests/unload.gd"
## What stations hand out piece by piece runs out too, and comes again, all of it by hand, see Stock.pile():
##   godot --headless --fixed-fps 60 res://stock/tests/piles.tscn -- [_dolma _pizza _breads _leg _animals _a_tag _stacks _saved _no_journey]


func tests() -> Array[Callable]:
	super()
	return [_dolma, _pizza, _breads, _leg, _animals, _a_tag, _stacks, _saved, _no_journey]


func has_(what: String, n: float) -> void:
	st.gives_out(what, st.piles[what].left - n)


## a station that somebody brought
func _comes(gift: String) -> void:
	y().give(Worth.gift(gift), PackedInt32Array())
	await wait(1.5)


func near(t: Table, x: float, z: float, at: Vector3) -> void:
	var p := t.out(Vector2(x, z))
	await stand(p.x, p.y, at)
	f.look_to(at)
	await wait(0.3)


## with the basket on the arm, and R
func _pours(ware: String, t: Table, x: float, z: float) -> void:
	var was: Dictionary = {}
	for p in st.piles_of(ware):
		was[st.piles.find_key(p)] = p.left
	check("   it has run out, nobody asks for it, and the trader has it", not st.enough(ware) and ware in Worth.for_sale("trader") and m.has(ware), [st.has(ware), ware in Worth.for_sale("trader"), m.has(ware)])
	_fill({"bag_" + ware: 1})
	await near(t, x, z, (st.place(ware) as Node3D).global_position)
	check("   it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	await _presses()
	await wait(1.2)
	check("   and it is full again", in_b().is_empty() and st.piles_of(ware).all(func(p: Stock.Pile) -> bool: return p.left >= minf(p.full, was[st.piles.find_key(p)] + (Worth.ware(ware).lot if not Stock.is_set(ware) else p.full)) - 0.01), [in_b(), st._piles_now()])
	check("   nothing stays in the air, nothing in the hands", k.get_node("Toss").get_child_count() == 0 and c.hands[0].held == null and c.hands[1].held == null and st._open.is_empty(), [k.get_node("Toss").get_child_count(), c.hands[0].held, st._open])


func _dolma() -> void:
	await _begins()
	check("nobody sells leaves before there is a table for them", not m.has("dolma_basket"))
	await _comes("rice")
	var d := DolmaStation.at(k)
	var on := k.items.filter(func(it: Item) -> bool: return it is RollBoard)[0] as RollBoard
	var of := func(kind: String) -> DolmaThing: return k.items.filter(func(it: Item) -> bool: return it.kind == kind)[0]
	check("all of it is there at first", st.piled("leaf") == 60 and st.piled("onion") == 20 and st.piled("cup") == 24 and st.piled("rib") == 16, st._piles_now())
	var dish: DolmaThing = of.call("leaf_dish")
	var full_ := dish.next_one("leaf", c.facing()).origin.y
	check("nine leaves are seen in a full dish", dish._pile.leaves.multimesh.visible_instance_count == 9)
	has_("leaf", 2.0)
	await wait(0.2)
	check("and one where two are left, lower", dish._pile.leaves.multimesh.visible_instance_count == 1 and dish.next_one("leaf", c.facing()).origin.y < full_ - 0.02, dish.next_one("leaf", c.facing()).origin.y - full_)
	await near(d.table, 0.046, -0.81, on.global_position)
	check("the board wants a leaf", f.job == "lay", f.job)
	await click()
	await wait(1.4)
	check("a leaf lies there, and one is left", on.wraps.any(func(w: Wrap) -> bool: return w != null and w.kind == "leaf") and st.piled("leaf") == 1, st._piles_now())
	on.wraps[0] = null
	on.wraps[1] = null
	on.wraps[2] = null
	await near(d.table, 0.046, -0.81, on.global_position)      # taken, and then one walks away
	await click()
	await wait(0.45)
	var in_hand := d.carry.what(c.peer, 0) + d.carry.what(c.peer, 1)
	var then := st.piled("leaf")
	c.place += Vector2(1.6, 0)
	for h: HandJob in [f._job]:
		if h and h.has_method("undo"):
			h.call("undo")
	await wait(0.4)
	check("what one doesn't lay down is in the dish again", in_hand == "leaf" and then == 0 and st.piled("leaf") == 1, [in_hand, then, st.piled("leaf")])
	has_("leaf", 0.0)
	await wait(0.2)
	check("an empty dish", dish._pile.leaves.multimesh.visible_instance_count == 0 and dish.gives(dish.global_position) == "")
	await near(d.table, 0.430, -0.81, dish.global_position + Vector3.UP * 0.02)
	check("   and it gives nothing", f.job != "lay", f.job)
	await near(d.table, 0.046, -0.81, on.global_position)
	check("   on the board it goes on with what is left", f.job == "lay", f.job)
	await click()
	await wait(1.6)
	check("   a vegetable", on.wraps.any(func(w: Wrap) -> bool: return w != null and w.cup()) and st.piled("cup") == 23, [on.wraps, st._piles_now()])
	for i in 3:
		on.wraps[i] = null
	has_("onion", 0.0)
	has_("cup", 0.0)
	await near(d.table, 0.046, -0.81, on.global_position)
	check("   and with nothing at all it wants nothing", f.job != "lay", f.job)
	var ribs: DolmaThing = of.call("rib_dish")
	has_("rib", 1.0)
	await near(d.table, -0.60, -0.81, ribs.global_position + Vector3.UP * 0.03)
	check("one chop left", ribs._pile.pieces.multimesh.visible_instance_count == 1 and f.job in ["pack", "take"], f.job)
	await click()
	await wait(1.8)
	check("   it is in the pot, and the dish is empty", st.piled("rib") == 0 and ribs._pile.pieces.multimesh.visible_instance_count == 0, st._piles_now())
	await near(d.table, -0.60, -0.81, ribs.global_position + Vector3.UP * 0.03)
	check("   and it gives nothing", not f.job in ["pack", "take"] or f._job == null or f._job.get("_dish") != ribs, f.job)
	await _pours("dolma_basket", d.table, 0.3, -0.85)
	check("   all four of them, as one sees", dish._pile.leaves.multimesh.visible_instance_count == 9 and ribs._pile.pieces.multimesh.visible_instance_count == 8 and (of.call("veg_basket") as DolmaThing)._pile.pieces.multimesh.visible_instance_count == 14)
	has_("rib", 1.0)
	_fill({bag_dolma_basket = 1})
	await near(d.table, 0.8, -0.85, (of.call("veg_basket") as DolmaThing).global_position)
	check("only the chops are low, and their dish is not where I look: R does it all the same", main.hud._backs == "Unload the basket", main.hud._backs)
	await _presses()
	await wait(1.2)
	check("   and they are there", st.piled("rib") == 16 and in_b().is_empty(), st._piles_now())


func _pizza() -> void:
	await _begins()
	check("nobody sells cheese before there is an oven", not m.has("pizza_basket"))
	await _comes("flour")
	await _comes("oven")
	var z := k.get_node("Pizzas") as Pizzas
	var t := z.shelf.behind
	for which: int in [0, 1, z.tubs.size() - 1]:
		var tub: Pizzas.Tub = z.tubs[which]
		var x := -t.half.x + 0.2
		x = (tub.global_position - Vector3(t.at.x, 0, t.at.y)).dot(Basis(Vector3.UP, t.turn).x)
		check("%s: twelve handfuls at first" % tub.kind, st.piled(tub.kind) == 12, st.piled(tub.kind))
		var high := k.thing(tub.id).global_position.y
		has_(tub.kind, 2.0)
		await wait(0.3)
		check("   the heap is lower with two", k.thing(tub.id).global_position.y < high - 0.015, k.thing(tub.id).global_position.y - high)
		for n in 2:
			await near(t, x, -0.72, tub.global_position + Vector3.UP * 0.06)
			await click()
			await wait(0.9)
			var h := f.hand().held as Handful
			check("   a handful, %d left" % (1 - n), h != null and h.kind == tub.kind and st.piled(tub.kind) == 1 - n and absf(h.left - h.full()) < 0.01, [f.hand().held, st._piles_now()])
			if h and n == 0:
				k.release(f.hand())
				k.vanish(h)
		var h := f.hand().held as Handful
		check("   and no other one lies there", k.thing(tub.id) == null or not k.thing(tub.id).shelved, k.thing(tub.id))
		if h == null:
			continue
		h.become(h.kind, h.full() * 0.5)
		f.back = true
		await wait(2.2)
		check("   half of it goes back", f.hand().held == null and absf(st.piles[tub.kind].left - 0.5) < 0.02 and k.thing(tub.id) != null and absf((k.thing(tub.id) as Handful).left / (k.thing(tub.id) as Handful).full() - 0.5) < 0.05, [st._piles_now(), f.hand().held])
		var other: Pizzas.Tub = z.tubs[2]
		await near(t, x, -0.72, tub.global_position + Vector3.UP * 0.05)
		await click()
		await wait(0.9)
		check("   that half again", f.hand().held is Handful and st.piles[tub.kind].left < 0.02, [f.hand().held, st.piles[tub.kind].left])
		var was := st.piled(other.kind)
		var ox := (other.global_position - Vector3(t.at.x, 0, t.at.y)).dot(Basis(Vector3.UP, t.turn).x)
		await near(t, ox, -0.72, other.global_position + Vector3.UP * 0.06)
		await click()
		await wait(1.2)
		h = f.hand().held as Handful
		check("   changed for %s: the half is at home" % other.kind, h != null and h.kind == other.kind and absf(h.left - h.full()) < 0.01 and absf(st.piles[tub.kind].left - 0.5) < 0.02 and st.piled(other.kind) == was - 1, [h.kind if h else "", st._piles_now()])
		f.back = true
		await wait(2.2)
	for tub in z.tubs:
		has_(tub.kind, 0.0)
	await wait(0.6)
	check("all empty: nothing to take", z.tubs.all(func(tub: Pizzas.Tub) -> bool: return tub.gives(Vector3.ZERO) == null), z.tubs.map(func(tub: Pizzas.Tub) -> Item: return tub.gives(Vector3.ZERO)))
	await _pours("pizza_basket", t, 0.0, -0.75)
	await wait(0.6)
	check("   and there are handfuls again", z.tubs.all(func(tub: Pizzas.Tub) -> bool: return tub.gives(Vector3.ZERO) != null))


func _breads() -> void:
	await _begins()
	await _comes("flour")
	var b_ := (k.get_node("Bakery") as Bakery).breads
	check("six breads at first, and one sees six", st.piled("flatbread") == 6 and b_.under == 5, [st.piled("flatbread"), b_.under])
	var took := []
	for n in 6:
		await _to_breads(b_)
		await click()
		await wait(0.9)
		var it := f.hand().held
		check("   the %dth, %d left" % [n + 1, 5 - n], it is Flatbread and st.piled("flatbread") == 5 - n and b_.under == maxi(4 - n, 0), [it, f.job, st.piled("flatbread"), b_.under])
		if it == null:
			break
		took.append(it)
		k.release(f.hand())
		k.vanish(it)
		await wait(0.2)
	await wait(1.6)
	check("then there is none", b_.pile.gives(Vector3.ZERO) == null and b_._heap == null and took.size() == 6, b_.pile.gives(Vector3.ZERO))
	var p := b_.pile.global_position
	check("   nobody asks for it, and the trader has it", not st.enough("flatbread") and m.has("flatbread"), st.has("flatbread"))
	_fill({bag_flatbread = 1})
	await _before(["flatbread"])
	check("   it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	await _presses()
	await wait(1.0)
	check("   six new ones", st.piled("flatbread") == 6 and b_.under == 5 and b_.pile.gives(p) != null and in_b().is_empty(), [st.piled("flatbread"), b_.under, in_b()])
	has_("flatbread", 12.0)
	await wait(0.4)
	check("   twelve are the most, each of them is seen", b_.under == 11 and absf(b_.pile.gives(p).global_position.y - p.y - 11 * Breads.THICK - 0.012) < 0.004 and st.room("flatbread") == 0.0, [b_.under, b_.pile.gives(p).global_position.y - p.y])


func _to_breads(b_: Breads) -> void:
	var at := b_.pile.global_position + Vector3.UP * (b_.high() + 0.01)
	var q := Clearing.room_for(Vector2(at.x, at.z - 0.8), 0.0, true)
	await stand(q.x, q.y, at)
	f.look_to(at)
	await wait(0.3)


func _leg() -> void:
	await _begins()
	check("nobody sells a leg before there is a cord for it", not m.has("lamb_leg"))
	await _comes("roast")
	var ro := Roast.at(k)
	var leg := k.thing(ro._leg)
	check("one leg hangs on the peg", st.piled("lamb_leg") == 1 and leg != null and leg.kind == "lamb_leg", [st._piles_now(), leg])
	check("and is for sale now", m.has("lamb_leg") and "lamb_leg" in Worth.for_sale("trader") and Worth.meat("lamb_leg"))
	var h := c.hands[1]
	k.grab(h, leg, leg.grip_for(h.side, Vector3.ZERO, Vector3.UP))
	await wait(12.0)
	check("taken, and nobody hangs up another one", st.piled("lamb_leg") == 0 and ro._leg < 0 and not st.enough("lamb_leg"), [st._piles_now(), ro._leg])
	leg.global_transform = ro._peg() * ro.hangs(leg)
	k.release(h)
	ro.put_down(leg)
	await wait(0.5)
	check("hung back, it counts again", st.piled("lamb_leg") == 1 and ro._leg == leg.id, [st._piles_now(), ro._leg])
	k.vanish(leg)
	await wait(0.5)
	check("used up", st.piled("lamb_leg") == 0, st._piles_now())
	_fill({lamb_leg = 2})
	var p := ro._at_peg.global_position
	var q := Clearing.room_for(Vector2(p.x, p.z) + Vector2(0.8, 0.6), 0.0, true)
	await stand(q.x, q.y, p)
	await wait(0.4)
	check("it says what R does", main.hud._backs == "Unload the basket", main.hud._backs)
	await _presses()
	await wait(0.6)
	check("one leg hangs there again, the other one stays in the basket", st.piled("lamb_leg") == 1 and ro._leg >= 0 and in_b() == {lamb_leg = 1}, [st._piles_now(), ro._leg, in_b()])


func _animals() -> void:
	await _begins()
	await _comes("sheep")
	var an := Animals.at(k)
	await stand(an.cart.global_position.x + 12.0, an.cart.global_position.z + 9.0, Vector3.ZERO)
	check("each kind lies there", st.piled("sheep") == 1 and st.piled("hen") == 2 and st.piled("turkey") == 1 and an.all.size() == 7, [st._piles_now(), an.all.size()])
	check("and is for sale now, as a tag at the butcher's", m.has("sheep") and "sheep" in Worth.for_sale("trader") and Worth.meat("sheep") and Market.paid_kind("sheep") == "")
	var hen: Animal = an.all.filter(func(a: Animal) -> bool: return a.kind == "hen")[0]
	var at_ := hen.global_transform
	var h := c.hands[1]
	k.grab(h, hen, hen.grip_for(h.side, Vector3.ZERO, Vector3.UP))
	await wait(Animals.SOON + 5.0)
	check("a hen in the hand, and nobody brings another one", st.piled("hen") == 1 and an.all.size() == 7, [st._piles_now(), an.all.size()])
	hen.global_transform = at_
	k.release(h)
	an.put_down(hen)
	await wait(1.0)
	check("laid back it counts again", st.piled("hen") == 2, st._piles_now())
	an._goes(hen)
	var sheep: Animal = an.all.filter(func(a: Animal) -> bool: return a.kind == "sheep")[0]
	an._goes(sheep)
	await wait(1.0)
	check("used up", st.piled("hen") == 1 and st.piled("sheep") == 0 and not st.enough("sheep"), st._piles_now())
	st.gets("hen", 1.0)
	await wait(1.0)
	check("a bought hen lies down beside the other one", an.all.filter(func(a: Animal) -> bool: return a.kind == "hen" and an._lies_here(a)).size() == 2, [st._piles_now(), an.all.size()])
	var w := st.keep()
	has_("calf", 0.0)
	await wait(0.6)
	check("one less, one goes", an.all.filter(func(a: Animal) -> bool: return a.kind == "calf").is_empty() or st.piled("calf") == 0, an.all.map(func(a: Animal) -> String: return a.kind))
	st.kept(w)
	await wait(1.0)
	check("a save knows how many of each", st._piles_now() == w.piles and an.all.filter(func(a: Animal) -> bool: return a.kind == "calf").size() == 1 and an.all.filter(func(a: Animal) -> bool: return a.kind == "sheep").is_empty(), [st._piles_now(), an.all.map(func(a: Animal) -> String: return a.kind)])


## by hand at the butcher's
func _a_tag() -> void:
	await _begins()
	await _comes("sheep")
	var an := Animals.at(k)
	an._goes(an.all.filter(func(a: Animal) -> bool: return a.kind == "sheep")[0])
	await wait(1.0)
	await opens("butcher")
	s.will_have({free_1 = "sheep"})
	await wait(0.3)
	check("its tag leans in the box, and only one", lie("free_1") == 1 and s.shelves.free_1.pile.size() == 1, lie("free_1"))
	await look_at_it("free_1")
	check("it says what it is", f.job == "take" and f._job.says() == "A whole sheep", [f.job, f._job.says() if f._job else ""])
	has_coins(40)
	await click()
	await wait(1.0)
	check("a press, and it is in the basket", has("sheep") == 1 and lie("free_1") == 0, [has("sheep"), lie("free_1")])
	await buys()
	await wait(0.5)
	check("paid: the keeper keeps the tag", e.coins == 25 and has("sheep") == 0 and in_b().is_empty(), [e.coins, in_b()])
	await wait(1.0)
	check("and a sheep lies on the meat cart", st.piled("sheep") == 1 and an.all.filter(func(a: Animal) -> bool: return a.kind == "sheep" and a.limbs.size() == a.plan.size()).size() == 1, [st._piles_now(), an.all.size()])


func _stacks() -> void:
	await _begins()
	await _comes("flour")
	await _comes("shawarma")
	await wait(1.0)
	var w := k.get_node("Shawarma") as Shawarma
	var on := func() -> Array: return range(4).map(func(i: int) -> int: return w.on_stump(i).kinds.size() if w.on_stump(i) else 0)
	check("a stack lies on every stump", on.call() == [16, 16, 16, 16], on.call())
	var s_ := w.on_stump(0)
	var h := c.hands[1]
	k.grab(h, s_, s_.grip_for(h.side, Vector3.ZERO, Vector3.UP))
	await wait(3.0)
	check("taken, and no other one comes", on.call() == [0, 16, 16, 16], on.call())
	s_.take(10)
	var to: Variant = w.home_of(s_, w._stump(0).origin)
	check("what is left may lie on its stump", to != null and to.origin.distance_to(w._stump(0).origin) < 0.001, to)
	s_.global_transform = to
	w.laid(s_, h)
	await wait(0.3)
	check("and lies there", on.call() == [6, 16, 16, 16] and s_.holders.is_empty() and c.hands[1].held == null, on.call())
	var more := Slices.from(k, "beef", 0.0, Transform3D(Basis(), w._stump(0).origin + Vector3.UP), k.new_id())
	more.holds(PackedByteArray([0, 0, 0, 2]))
	k.grab(h, more, more.grip_for(h.side, Vector3.ZERO, Vector3.UP))
	await wait(0.2)
	to = w.home_of(more, w._stump(0).origin)
	check("new ones lie on top of them", to != null and to.origin.distance_to(w._stump(0).origin + Vector3.UP * 6 * Roll.THICK) < 0.001, to)
	more.global_transform = to
	w.laid(more, h)
	await wait(0.3)
	check("ten now, and one stack", on.call() == [10, 16, 16, 16] and not is_instance_valid(more), on.call())
	var bird := Slices.from(k, "chicken", 0.0, Transform3D(Basis(), w._stump(0).origin + Vector3.UP), k.new_id())
	bird.holds(PackedByteArray([1, 1]))
	check("chicken doesn't go on top of red meat, and there is no free stump", w.home_of(bird, w._stump(0).origin) == null)
	k.vanish(bird)
	w.seats[0].roll.cut(0.05, 0.25, 0.0, 0.10, 0.10)
	w.seats[0].roll.clear()
	w.seats[0].roll.press(0, 5)
	w.seats[0].roll.at_once()
	check("hardly anything on the spit: nobody asks for red shawarma because of it", w.ready_foods() == ["marinated_chicken"], w.ready_foods())
	var kept_ := w.keep()
	w.fresh_roll(0, 0, 1.0)
	s_.holds(Slices.ready_made(false))
	k.vanish(w.on_stump(1))
	w.kept(kept_)
	check("a save knows the rolls and the stacks", w.seats[0].roll.kinds.size() == 5 and w.seats[1].roll.kinds.size() == Roll.SLICES and on.call()[0] == 10, [w.seats[0].roll.kinds.size(), on.call()])


func _saved() -> void:
	await _begins()
	await _comes("rice")
	await _comes("flour")
	await _comes("oven")
	has_("leaf", 31.0)
	has_("cup", 0.0)
	has_("corn", 3.5)
	has_("flatbread", 0.0)
	await wait(0.8)
	var was := st._piles_now()
	var w := st.keep()
	for what: String in st.piles:
		has_(what, 1.0)
	await wait(0.4)
	st.kept(w)
	await wait(0.8)
	check("a save knows all of it", st._piles_now() == was, [st._piles_now(), was])
	check("and nothing lies there that is used up", (k.get_node("Bakery") as Bakery).breads.pile.gives(Vector3.ZERO) == null)
	var late := st.pack()
	for what: String in st.piles:
		has_(what, 2.0)
	st.unpack(late)
	check("and so does a friend who comes later", st._piles_now() == was, st._piles_now())


func _no_journey() -> void:
	await _begins(false)
	await _comes("rice")
	await _comes("flour")
	await _comes("oven")
	var b_ := (k.get_node("Bakery") as Bakery).breads
	for what in ["leaf", "cup", "corn", "flatbread"]:
		for i in 40:
			st.gives_out(what)
	await wait(0.5)
	check("in the endless game there is always more", st.piled("leaf") == Stock.PLENTY and st.share("corn") == 1.0 and b_.under == 5 and (k.get_node("Pizzas") as Pizzas).tubs.all(func(t: Pizzas.Tub) -> bool: return t.full_to == 1.0 and t.gives(Vector3.ZERO) != null), st._piles_now())
	await _to_breads(b_)
	await click()
	await wait(2.0)
	check("and the pile stays as it is", f.hand().held is Flatbread and b_.under == 5 and b_.pile.gives(Vector3.ZERO) != null, f.hand().held)
