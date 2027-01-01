extends "res://tests/pantry.gd"
## Many things out of the pantry in one go:   godot --headless --fixed-fps 60 res://tests/shopping.tscn

var g: Gather


func tests() -> Array[Callable]:
	pantry = k.get_node("Pantry")
	g = k.get_node("Gather")
	return [_hangs, _click, _hold, _more, _over_the_crates, _held_first, _put_back, _with_a_knife, _full, _tips, _dragged, _every_crate, _goes_home, _goes_along, _later, _old_save, _not_the_big_meat, _all_stays_up]


func mine() -> Trug:
	return g.trug_of(k.me())


func kinds(t: Trug) -> Dictionary:
	var out := {}
	for e in t.things:
		out[e.kind] = out.get(e.kind, 0) + 1
	return out


func hold(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.6)


## all baskets empty and on their hooks
func afresh() -> void:
	f.grip = false
	for h in c.hands:
		if h.held:
			k.release(h)
	g._do_start(1)
	await wait(0.7)


func _hangs() -> void:
	check("four baskets, one for each cook", g.trugs().size() == 4 and g.trugs().all(func(t: Trug) -> bool: return t.hooked))
	for i in [2, 3]:
		var t := k.thing(Gather.TRUGS[i]) as Trug
		check("one hangs at the wagon", t.global_position.distance_to(g.hung(i).origin) < 0.01 and t.global_position.distance_to(crate("tomato").global_position) < 1.5, t.global_position)


func _click() -> void:
	await in_front(crate("onion"))
	await click()
	await wait(0.6)
	check("a click is one in the hand, no basket", f.hand().held and f.hand().held.kind == "onion" and mine() == null, f.hand().held)
	await in_front(crate("tomato"))
	await click()
	await wait(0.6)
	check("and one in the other", c.hands.all(func(h: Hand) -> bool: return h.held != null) and mine() == null, [c.hands[0].held, c.hands[1].held])


func _hold() -> void:
	await afresh()
	await in_front(crate("onion"))
	var n := k.items.size()
	await hold(1.5)
	var t := mine()
	check("held, a basket is on your arm", t != null)
	if t == null:
		return
	check("with several onions in it", kinds(t).keys() == ["onion"] and t.things.size() >= 4 and t.things.size() <= 8, kinds(t))
	check("the hands are free, the crate is full, nothing is lost", f.state == FlatHands.FREE and full() and k.items.size() == n, [f.state, k.items.size() - n])
	check("all have landed", t.things.all(func(e: Dictionary) -> bool: return not e.air))


func _more() -> void:
	await afresh()
	await in_front(crate("onion"))
	await hold(0.9)
	var t := mine()
	var had := t.things.size()
	await in_front(crate("lemon"))
	await click()
	await wait(0.6)
	check("a click is still one in the hand", f.hand().held and f.hand().held.kind == "lemon" and t.things.size() == had, f.hand().held)
	k.release(f.hand())
	await wait(0.3)
	await in_front(crate("lemon"))
	await hold(0.36)
	check("a short stay is one or two", kinds(t).get("lemon", 0) in [1, 2] and mine() == t, kinds(t))


func _over_the_crates() -> void:
	await afresh()
	await in_front(crate("potato"))
	f.grip = true
	await wait(0.8)
	for i in 150:
		f.drag = Vector2(0.0065, 0)
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)
	var got := kinds(mine()) if mine() else {}
	check("moving over the row takes of each", got.has("potato") and got.has("beetroot") and got.has("tomato"), got)
	await afresh()
	await in_front(crate("lemon"))
	f.grip = true
	await wait(0.8)
	for i in 100:
		f.drag = Vector2(0, -0.0045)
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)
	got = kinds(mine()) if mine() else {}
	check("and up over the steps", got.size() >= 3, got)


func _held_first() -> void:
	await afresh()
	for kind: String in ["onion", "carrot"]:
		await in_front(crate(kind))
		await click()
		await wait(0.6)
	check("(both hands full)", c.hands.all(func(h: Hand) -> bool: return h.held != null))
	await in_front(crate("tomato"))
	await hold(0.8)
	var got := kinds(mine()) if mine() else {}
	check("what was in the hands goes in too", got.get("onion") == 1 and got.get("carrot") == 1 and got.has("tomato") and f.hand().held == null, got)


func _put_back() -> void:
	await afresh()
	var it: Item = await from_crate("onion")
	await wait(0.8)
	var b := crate("onion")
	await in_front(b)
	f.look_to(b.global_transform * Vector3(0, 0.05, -b.half.z))
	await wait(0.1)
	if f._hit.collider is Pantry.Crate:
		check("on the wood of its crate one goes back as always", f.job == "put", [f.job])


func _with_a_knife() -> void:
	await afresh()
	k.grab(c.hands[0], thing("knife"), thing("knife").easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.4)
	await in_front(crate("onion"))
	await click()
	await wait(0.8)
	check("with a knife in one hand it is one onion for the other", mine() == null and c.hands.any(func(h: Hand) -> bool: return h.held is Food), [mine(), c.hands[0].held, c.hands[1].held])


func _full() -> void:
	await afresh()
	await in_front(crate("beetroot"))
	await hold(9.0)
	var t := mine()
	var n := t.things.size()
	print("      a full basket: ", n, " beetroots")
	check("a full one stops by itself", n >= 8 and not t.room("beetroot") and f.state == FlatHands.FREE, [n, f.state])
	await in_front(crate("beetroot"))
	await hold(0.9)
	check("then the next basket comes, the full one takes its hook", mine() != t and mine() and mine().things.size() > 0 and t.hooked and t.things.size() == n, [mine(), t.hooked])


func _tips() -> void:
	await afresh()
	for kind: String in ["onion", "carrot", "tomato"]:
		await in_front(crate(kind))
		await hold(0.75)
	var t := mine()
	var n := t.things.size()
	var were := k.items.size()
	await stand(0.35, -0.95, Vector3(0.35, Kitchen.TOP, -0.25))
	for x in 26:
		f.look_to(Vector3(-1.2 + x * 0.1, Kitchen.TOP, -0.25))
		c.place.x = -1.2 + x * 0.1
		await wait(0.12)
		if f.job == "pour":
			break
	check("(over free wood)", f.job == "pour", [f.job, f.over])
	await click()
	await wait(3.0)
	check("one click at the counter and all of it lies there", t.things.is_empty() and k.items.size() == were + n, [n, k.items.size() - were])
	var fell := k.items.slice(were).filter(func(it: Item) -> bool: return it.global_position.y < Kitchen.TOP - 0.05)
	check("nothing rolls off", fell.is_empty(), fell)


func _dragged() -> void:
	await afresh()
	await in_front(crate("carrot"))
	f.grip = true
	for i in 8:
		f.drag = Vector2(0.01, 0)
		await get_tree().process_frame
	await wait(0.6)
	check("pressed and moved at once, that one comes along", f.hand().held and f.hand().held.kind == "carrot" and mine() == null, f.hand().held)
	f.grip = false
	await wait(0.5)


func _every_crate() -> void:
	var bad_ones := []
	var one := []
	for b in pantry.crates:
		if Cards.all[b.kind].has("two"):                     # that takes both arms and goes by itself
			continue
		if b.by != Pantry.SPOT and b.kind not in ["cucumber", "sujuk", "bun_bottom"]:
			continue
		await afresh()
		c._bend = Vector3.ZERO
		if b.by == Pantry.SPOT:
			await in_front(b)
		else:
			(k.thing(Gather.TRUGS[2]) as Trug).wear(1)
			for i in 12:                                     # from wherever one can stand and see it
				c.place = k.room_for(c.place, Vector2(b.global_position.x, b.global_position.z) + Vector2.from_angle(i * TAU / 12.0) * 0.8)
				f.look_to(b.places[0].origin + Vector3.UP * (0.12 if b.kind == "pumpkin" else 0.01))
				await wait(0.15)
				if f._hit and pantry.crate_of(f._hit.collider) == b:
					break
		f.look_to(b.places[0].origin + Vector3.UP * (0.12 if b.kind == "pumpkin" else 0.03))
		await wait(0.2)
		var what := [b.kind, f.job, f._job.get_script().resource_path.get_file() if f._job else "", f._hit.get("collider"), b.gives(b.global_position)]
		await hold(1.0)
		var got := kinds(mine()) if mine() else {}
		if not got.has(b.kind):
			(one if f.hand().held else bad_ones).append(what)
	print("      never into a basket, one in the hand: ", one)
	check("it works at every crate", bad_ones.is_empty(), bad_ones)


func _goes_home() -> void:
	await afresh()
	var t := k.thing(Gather.TRUGS[2]) as Trug
	t.lay(Transform3D(Basis(), Vector3(0, 0, 4.5)), false)
	await stand(3.0, 7.0, Vector3(3, 1, 9))
	await wait(1.0)
	t.left = Gather.FORGOTTEN - 0.5
	await wait(1.5)
	check("an empty one left somewhere hangs at the wagon again", t.hooked and t.hook == 2 or t.hooked and t.hook == 3, [t.hooked, t.hook])


func _goes_along() -> void:
	await afresh()
	var m := Moves.at(k)
	var t := k.thing(Gather.TRUGS[3]) as Trug
	t.add("onion")
	var was := m.stands("pantry").affine_inverse() * t.global_transform
	m.goes("pantry", Moves.flat(Vector2(-4.9, 0.6), -1.2))
	await wait(0.3)
	check("the baskets go where the wagon goes", (m.stands("pantry").affine_inverse() * t.global_transform).origin.distance_to(was.origin) < 0.01, t.global_position)
	await in_front(crate("onion"))
	await hold(0.9)
	check("and come onto your arm there", mine() != null and mine().things.size() > 0)
	m.goes("pantry", Moves.first("pantry"))
	await wait(0.3)


func _later() -> void:
	await afresh()
	var t := k.thing(Gather.TRUGS[2]) as Trug
	var data: PackedByteArray = t.pack()
	t.hook = -1
	t.hooked = false
	t.unpack(data)
	check("a late friend sees it on the same hook", t.hooked and t.hook == 2)


func _old_save() -> void:
	await afresh()
	var e := k.get_node("Evening")
	e._fresh = k.whole()
	var w: Dictionary = k.whole().duplicate(true)
	w.items = w.items.filter(func(i: Array) -> bool: return i[0] not in [Gather.TRUGS[2], Gather.TRUGS[3]])
	w.parts[str(e.name)].gifts.erase("kits")                 # that old: nobody had to be given the first things of a kitchen yet
	e._become(w)
	await wait(0.5)
	check("a game saved before there were baskets here gets them", g.trugs().size() == 4 and g.trugs().all(func(t: Trug) -> bool: return t.hooked), g.trugs().size())


func _not_the_big_meat() -> void:
	await afresh()
	await in_front(crate("pepper"))
	f.grip = true
	await wait(0.6)
	f._job._aim = crate("marinated_beef").places[0].origin
	await wait(1.0)
	f.grip = false
	await wait(0.6)
	check("what takes two arms stays out of the basket, also when the hand passes over it", mine() and kinds(mine()).has("pepper") and not kinds(mine()).has("marinated_beef"), kinds(mine()) if mine() else null)


## A full basket of round things over the board at the front, again and again: nothing rolls off the table
func _all_stays_up() -> void:
	var fell := 0
	var on: Item = null
	for b: Item in k.of("board"):
		if on == null or b.global_position.distance_to(Vector3(0.4, 1, -0.4)) < on.global_position.distance_to(Vector3(0.4, 1, -0.4)):
			on = b
	for it in k.items.duplicate():                           # the carrot that waits for the knife there
		if it.kind == "carrot" and not it.shelved and it.global_position.distance_to(on.global_position) < 0.3:
			k.remove_item(it.id)
	for i in 8:
		await afresh()
		var t := k.thing(Gather.TRUGS[2]) as Trug
		t.wear(1)
		for j in 24:
			var kind: String = ["tomato", "beetroot", "onion", "lemon"][j % 4]
			if t.room(kind):
				t.add(kind)
		var were := k.items.duplicate()
		await stand(on.global_position.x, -1.1, on.global_position)
		f.look_to(on.global_transform * Vector3(0.05 if i % 2 else -0.05, 0.035, 0.0))
		await wait(0.4)
		if f.job != "pour":
			check("(over the board)", false, [f.job, f._hit.get("collider")])
			return
		await click()
		await wait(4.5)
		for it in k.items.duplicate():
			if it not in were:
				if it.global_position.y < Kitchen.TOP - 0.1:
					fell += 1
				k.remove_item(it.id)
	print("      off the table: ", fell)
	check("eight full baskets, and nothing rolls off the table", fell == 0, fell)
