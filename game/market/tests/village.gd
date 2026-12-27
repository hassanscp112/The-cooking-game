extends "res://market/tests/buy.gd"
## Buys one of everything by hand in the three real shops, and says from how many places in the shop a hand gets at each thing:
##   godot --headless --fixed-fps 60 res://market/tests/village.tscn    (SHOPS="butcher gear": only these)

var v: Village
var ways := {}


func tests() -> Array[Callable]:
	super()
	v = get_tree().root.find_child("Village", true, false)
	var a := OS.get_environment("SHOPS").split(" ", false)
	var out: Array[Callable] = [_starts, _shops_are_open]
	for shop: String in names():
		if a.is_empty() or shop in a:
			out.append(_buys.bind(shop))
	out.append(_new_cart)
	return out


static func names() -> Array:
	return ["grocery", "butcher", "gear"]


func hangs(id: String) -> Array:
	var st: Stall = m.stalls.gear
	return [(st.root.hung[id] as Node3D).visible, (st.root.get_node("Mini_" + id) as Node3D).visible]


func _starts() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(false)
	await start_again()
	g.crowd.on = false


func _shops_are_open() -> void:
	check("all three shops are there", m.stalls.size() == 3, m.stalls.keys())
	for shop: String in m.stalls:
		var st: Stall = m.stalls[shop]
		var mine := Worth.WARES.keys().filter(func(id: String) -> bool: return Worth.WARES[id].shop == shop)
		check("the %s has a place for each of its %d wares" % [shop, mine.size()], mine.all(func(id: String) -> bool: return st.wares.has(id)), mine.filter(func(id: String) -> bool: return not st.wares.has(id)))
		check("and a slate for each", mine.all(func(id: String) -> bool: return st._slates.has(id)), mine.filter(func(id: String) -> bool: return not st._slates.has(id)))
		check("somebody stands behind the counter", is_instance_valid(st.keeper) and st.keeper is Keeper)
		check("a balance, a bowl and a purse", st._tray != null and st._bowl != null and st.root.find_child("purse", true, false) != null)
	check("the butcher has a best place", (m.stalls.butcher as Stall)._cut != "", (m.stalls.butcher as Stall)._cut)


## where in the shop a cook can stand so that a click means this. Nearest to the middle first
func places(p: Vector3, on: Callable) -> Array:
	var all := []
	for ring: float in [0.75, 0.95, 1.15, 1.4]:
		for i in 16:
			var q := Vector2(p.x, p.z) + Vector2.from_angle(TAU * i / 16.0) * ring
			if Clearing.room_for(q, Clearing.high(q), true).distance_to(q) > 0.03 or q.distance_to(s.centre) > s.wide:
				continue
			if q.distance_to(s.centre) > Vector2(p.x, p.z).distance_to(s.centre) + 0.3:
				continue
			all.append(q)
	all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(s.centre) < b.distance_to(s.centre))
	var good := []
	for q: Vector2 in all:
		await stand(q.x, q.y, p)
		if on.call():
			good.append(q)
	return [good, all.size()]


func grab_here(id: String) -> Item:
	var it := on_shelf(id)
	if it == null:
		check("%s lies there" % id, false, s.stock)
		return null
	var p := it.skin.global_transform * it.skin.mesh.get_aabb().get_center() if it.skin and it.skin.mesh else it.global_position
	var w: Array = await places(p, func() -> bool: return f.over == it)
	ways[id] = "%d of %d" % [w[0].size(), w[1]]
	if w[0].is_empty():
		check("%s: a hand gets at it" % id, false, [p, w[1], f.over])
		return null
	await stand(w[0][0].x, w[0][0].y, p)
	await click()
	await wait(0.6)
	check("%s: in the hand" % id, f.hand().held == it, [f.hand().held, ways[id]])
	return it


func _tray_here() -> bool:
	var p := s.table.spot_on() + Vector3.UP * 0.01
	var w: Array = await places(p, func() -> bool: return f._hit and s.over_tray(f._hit.position))
	if w[0].is_empty():
		check("a hand gets at the tray", false, [p, w[1]])
		return false
	await stand(w[0][0].x, w[0][0].y, p)
	await click()
	await wait(0.9)
	ways["tray"] = "%d of %d" % [w[0].size(), w[1]]
	return true


func _purse_here() -> bool:
	var p := s._pouch.global_position + Vector3.UP * 0.05
	var w: Array = await places(p, func() -> bool: return f.job == "pay")
	ways["purse"] = "%d of %d" % [w[0].size(), w[1]]
	if w[0].is_empty():
		check("a hand gets at the purse", false, [p, w[1], f.job])
		return false
	await stand(w[0][0].x, w[0][0].y, p)
	return true


func _buys(shop: String) -> void:
	s = m.stalls[shop]
	has_coins(400)
	(k.get_node("Day") as Day).set_to(10.0, 1)
	var mid := s.centre
	await stand(mid.x, mid.y, s.table.spot_on())
	await wait(2.0)
	check("%s: open, and everything lies there" % shop, s.open > 0.9 and s.stock.size() == s.wares.size(), [s.open, s.stock.size(), s.wares.size(), s.wares.keys().filter(func(id: String) -> bool: return not s.stock.has(id))])
	var wrong := []
	for id: String in s.stock:
		var it := on_shelf(id)
		if it and it.global_position.distance_to(s.wares[id].origin) > 0.01:
			wrong.append(id)
	check("right where it belongs", wrong.is_empty(), wrong)
	for id: String in s.wares.keys():
		var had := e.coins
		var it := await grab_here(id)
		if it == null or not await _tray_here():
			if f.hand().held:
				k.vanish(f.hand().held)
				await wait(0.1)
			k.tidy()
			await wait(0.4)
			continue
		check("%s: on the tray, and it costs %d" % [id, Market.price(id)], s.on_tray == [id], [s.on_tray, it.global_position - s.table.spot_on() if is_instance_valid(it) else null, f.hand().held])
		if not await _purse_here():
			if f.hand().held:
				k.vanish(f.hand().held)
			k.tidy()
			await wait(0.4)
			continue
		await click()
		var paid := await until(func() -> bool: return s.on_tray.is_empty() and s.inside == 0, 1.5 + Market.price(id) * 0.12)
		await wait(0.8)
		check("%s: paid, %d coins less" % [id, Market.price(id)], paid and e.coins == had - Market.price(id), [had, e.coins])
		check("%s: it is yours" % id, m.has(id) or Worth.ware(id).has("cut"))
		k.tidy()
		await wait(0.3)
	print("       a hand gets at them from so many places: ", ways)
	for id: String in ["tea", "manqal", "mortar", "pan", "flour_table"] if shop == "gear" else []:
		check("%s is gone from its rope and stands on the carved camp" % id, hangs(id) == [false, true], hangs(id))
	ways = {}


func _new_cart() -> void:
	main.to_front()
	await wait(0.2)
	Saved.start_new(false)
	await start_again()
	await wait(0.2)
	for id: String in ["tea", "manqal", "mortar", "pan", "flour_table"]:
		check("%s hangs there again" % id, hangs(id) == [true, false], hangs(id))
	check("a new cart: nothing is bought", not Worth.WARES.keys().any(func(id: String) -> bool: return m.has(id)), y().owned)
	check("the shops are still there", m.stalls.size() == 3 and m.stalls.values().all(func(st: Stall) -> bool: return is_instance_valid(st.keeper)))
