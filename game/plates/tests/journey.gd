extends "res://journey/tests/kitchen.gd"
## The plates on a journey: nobody brings them while the first cart has no room, then they are the next gift, lie on the new counter, are filled there,
## lie in their pile after a pause, and go along on the road with what lies on them:
##   godot --headless --fixed-fps 60 res://plates/tests/journey.tscn


func tests() -> Array[Callable]:
	super()
	return [_starts, _not_yet, _next, _filled, _once_more, _on_the_road, _clean_up]


func _plates() -> Array[Item]:
	return Plates.at(k).own() if Plates.at(k) else ([] as Array[Item])


func _not_yet() -> void:
	e.gifts.slots = e.gifts.slots.map(func(_s: Dictionary) -> Dictionary: return {})
	check("none at first", _plates().is_empty() and "plates" not in e.gifts.owned, _plates().size())
	check("and nobody brings them to the first cart", j.next_gift(e.gifts) != "plates", j.next_gift(e.gifts))


func _next() -> void:
	await pulled_in()
	kc.act("stow", [0, 1.0])
	kc.act("stow", [1, 1.0])
	await heaves(3)
	await wait(1.0)
	e.gifts.slots = e.gifts.slots.map(func(_s: Dictionary) -> Dictionary: return {})
	check("with the kitchen they are what comes next", kc.stage == KitchenComes.DONE and j.next_gift(e.gifts) == "plates", [kc.stage, j.next_gift(e.gifts)])
	e.coins = 50
	e.gifts.bring(0, "plates")
	e.gifts.lay("plates")
	await wait(0.6)
	e.gifts._in_bowl(0, 50)
	await wait(0.5)
	check("paid for", e.gifts.left(0) == 0 and e.coins == 50 - int(Worth.gift("plates").price), [e.gifts.left(0), e.coins])
	e.gifts._give_away(0, "plates")
	e.gifts.give(Worth.gift("plates"), PackedInt32Array())       # (carried home, as every bundle is: evening/tests/gifts)
	await wait(2.0)
	check("they are ours", "plates" in e.gifts.owned, e.gifts.owned)
	var all := _plates()
	check("six in their pile on the new counter", all.size() == Plates.MANY and all.all(func(p_: Item) -> bool: return Plates.at(k).piled(p_) and k.table_at(Vector2(p_.global_position.x, p_.global_position.z)) != null), all.map(func(p_: Item) -> Vector3: return p_.global_position))
	check("nothing lies on or in another thing there", all.all(func(p_: Item) -> bool: return p_.linear_velocity.length() < 0.05 and p_.global_position.distance_to(p_.home.origin) < 0.02), all.map(func(p_: Item) -> float: return p_.global_position.distance_to(p_.home.origin)))
	await look(Vector3(0.9, 1.9, -1.6), Vector3(0.3, 1.0, -0.1), "p1_pile")


func _click(at_: Vector3) -> void:
	await at(at_, flat(at_) + Vector2(0, -0.95))
	await wait(0.3)
	print("   ", job(), " over ", f.over, " hit ", f._hit.get("position"), " hand ", f.hand().held)
	await press()
	await wait(1.0)


func _filled() -> void:
	var top := Plates.top(_plates()[0])
	await _click(top.global_position)
	check("a click takes the one on top", f.hand().held == top or f.other().held == top, [f.hand().held, f.other().held, job()])
	var free := Vector3(0.18, Kitchen.TOP, -0.42)
	await _click(free)
	check("and another lays it down", top.holders.is_empty() and top.global_position.distance_to(free) < 0.35, [top.holders.size(), top.global_position])
	var loaf := k.make("loaf", k.new_id(), Transform3D(Basis(), top.global_position + Vector3(-0.02, 0.06, 0.36)))
	await wait(0.8)
	await _click(loaf.global_position)
	check("bread in the hand", f.hand().held == loaf or f.other().held == loaf, [f.hand().held, job()])
	await _click(top.global_position)
	check("and onto the plate", loaf.holders.is_empty() and loaf in k.riders(top), [loaf.holders.size(), loaf.global_position - top.global_position])
	await look(Vector3(0.1, 1.8, -1.5), Vector3(-0.2, 1.0, -0.2), "p2_bread")


func _once_more() -> void:
	await again()
	check("after a pause all six are there, in their pile", _plates().size() == Plates.MANY and _plates().all(func(p_: Item) -> bool: return Plates.at(k).piled(p_)), _plates().size())
	check("nothing hangs in the air", in_the_air().is_empty(), in_the_air())


func _on_the_road() -> void:
	var p0 := Plates.top(_plates()[0])
	p0.global_transform = Transform3D(Basis(), Vector3(0.18, Kitchen.TOP + 0.01, -0.42))
	k.make("loaf", k.new_id(), Transform3D(Basis(), Vector3(0.18, Kitchen.TOP + 0.05, -0.42)))
	await wait(1.0)
	var t: Travel = k.get_node("Travel")
	var tr: Node = t.train
	tr._load_up(KitchenComes.NEW)
	var gone := _plates().filter(func(p_: Item) -> bool: return p_.on_the_road)
	var bread := k.items.filter(func(o: Item) -> bool: return o.kind == "loaf" and o.on_the_road)
	check("all six go along on the cart, and the bread on its plate", gone.size() == Plates.MANY and bread.size() >= 1, [gone.size(), bread.size()])
	tr._put_back()
	await wait(1.0)
	check("the bread is on its plate still", k.riders(p0).any(func(o: Item) -> bool: return o.kind == "loaf") and p0.global_position.distance_to(Vector3(0.18, Kitchen.TOP, -0.42)) < 0.04, [k.riders(p0), p0.global_position])
	check("and lie in the next camp as they did", _plates().all(func(p_: Item) -> bool: return not p_.on_the_road and p_.global_position.y > 0.95 and p_.global_position.y < 1.2), _plates().map(func(p_: Item) -> Vector3: return p_.global_position))
