extends "res://tests/moving.gd"
## A meal from the first cut to the traveler's side of the counter, in the camp as it is laid out now, every way on foot:
##   godot --headless --fixed-fps 60 res://tests/new_camp.tscn [-- _meal _water ...]


func tests() -> Array[Callable]:
	return [_basics, _meal, _water, _ways]


## on foot, as with the keys; gives back the seconds. It stops where something is in the way
func walk_to(p: Vector2, secs := 8.0) -> float:
	var t := 0.0
	var near := INF
	var stuck := 0.0
	while t < secs and c.place.distance_to(p) > 0.12:
		c.yaw = atan2(c.place.x - p.x, c.place.y - p.y)
		c.pitch = -0.2
		f.walk = Vector2(0, -clampf(c.place.distance_to(p) * 1.6, 0.25, 1.0))
		await get_tree().process_frame
		t += 1.0 / 60
		stuck = 0.0 if c.place.distance_to(p) < near - 0.002 else stuck + 1.0 / 60
		near = minf(near, c.place.distance_to(p))
		if stuck > 2.0:                                     # going round something it gets no nearer for a while
			break
	f.walk = Vector2.ZERO
	await wait(0.35)
	return t


func look(p: Vector3) -> void:
	f.look_to(p)
	await wait(0.15)


func press(p: Vector3, after := 1.0) -> void:
	await look(p)
	await click()
	await wait(after)


func _slice(carrot: Item) -> void:
	await look(carrot.global_transform * Vector3(0, 0.02, -0.09))
	f.grip = true
	await wait(0.3)
	var s := 0.0
	while s < 2.2:
		var dt := get_process_delta_time()
		f.drag += Vector2(-0.45 * dt / 2.2, 0)
		s += dt
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)


## Hassan, 2026-12-29: "i want the basic stuff to be in it, i was looking for the knife and it was elsewhere"
func _basics() -> void:
	for kind: String in ["knife", "long_knife", "cleaver", "board", "salt_cellar", "ladle", "bowl", "tasting_spoon", "pot", "carrot"]:
		var here: Array = k.of(kind).filter(func(o: Item) -> bool: return k.table_at(Vector2(o.global_position.x, o.global_position.z)).spot == "" and o.global_position.y > 0.99 and o.global_position.y < 1.4)
		check("on the cart: " + kind, here.size() > 0, here.size())
	var carrot: Item = k.of("carrot").filter(func(o: Item) -> bool: return absf(o.global_position.z) < Kitchen.TABLE.y)[0]
	c.place = Vector2(0.45, -Kitchen.TABLE.y - 0.40)
	await wait(0.3)
	await press((k.get_node("Tools") as ToolRest).tool_of("knife", carrot.global_position).global_position, 0.9)
	check("the cart's knife is in the hand", f.hand().held != null and f.hand().held.kind == "knife", f.hand().held)
	await _slice(carrot)
	var cut := k.items.filter(func(o: Item) -> bool: return o is Food and o.id >= 7000 and o.kind == "carrot" and absf(o.global_position.z) < Kitchen.TABLE.y).size()
	check("it cuts on the cart's board", cut >= 5, cut)
	await press(ToolRest.stand * Vector3(-0.10, 0.04, -0.08), 1.0)
	check("and goes back beside it", f.hand().held == null and k.of("knife").filter(func(o: Item) -> bool: return ToolRest.belongs(o)).all(func(o: Item) -> bool: return o.shelved), f.hand().held)

	var o: OnCart = Moves.at(k).cart
	for piece: String in ["rest", "rest_2"]:                  # either rest can be moved, and its own tools go along
		var was: Transform3D = o.line(piece).at
		var to := was.translated(Vector3(0.015, 0, 0.015))
		o.lift(piece)
		o.put(piece, to)
		await wait(0.6)
		var on: Array = k.items.filter(func(q: Item) -> bool: return ToolRest.belongs(q) and q.global_position.distance_to(to.origin) < 0.4)
		check("%s moves with its four tools" % piece, on.size() == 4 and on.all(func(q: Item) -> bool: return q.shelved and q.global_position.distance_to(ToolRest.home_of(q).origin) < 0.004) and o.line(piece).at.origin.distance_to(to.origin) < 0.001, on.size())
		o.lift(piece)
		o.put(piece, was)
		await wait(0.4)


func _meal() -> void:
	var tray := k.get_node("Trays").near(Places.on_counter("tray_2").origin) as Item
	var big := thing("cauldron")
	OnTable.big_soup(k)
	var carrot: Item = k.of("carrot").filter(func(o: Item) -> bool: return o.global_position.x > 4.0)[0]
	var at := Places.stand("cutting")
	c.place = Vector2(0, -1.0)
	var t := await walk_to(at)
	check("from the counter to the knives", c.place.distance_to(at) < 0.25, "%.1f s, %v" % [t, c.place])
	check("a carrot lies on the board there", carrot != null and k.table_at(c.place).spot == "cutting", carrot.global_position if carrot else null)
	await press((k.get_node("Tools") as ToolRest).tool_of("knife", Vector3(at.x, 1.0, at.y)).global_position, 0.8)
	check("the knife is in the hand", f.hand().held != null and f.hand().held.kind == "knife", f.hand().held)
	await _slice(carrot)
	var cut: Array = k.items.filter(func(o: Item) -> bool: return o is Food and o.id >= 7000 and o.kind == "carrot" and o.global_position.x > 4.0)
	check("it cuts", cut.size() >= 5, cut.size())
	await press(tray.global_transform * Vector3(0, 0.02, 0), 3.0)
	var on := cut.filter(func(o: Item) -> bool: return is_instance_valid(o) and (o.inside == tray or o.inside == null and Heap.lies_on(o, tray))).size()
	check("the knife pushes it all onto the tray", on >= cut.size() - 2, "%d of %d, %s" % [on, cut.size(), f.job])
	await press(ToolRest.stand_2 * Vector3(-0.10, 0.04, -0.08), 1.0)
	check("the knife is back on its rest", f.hand().held == null, f.hand().held)
	var edge := Vector3.ZERO                                  # where no slice lies; not outside its wall, there one points through the handle at the table
	for q: Vector3 in [Vector3(0.165, 0.02, 0.13), Vector3(0.165, 0.02, -0.13), Vector3(-0.165, 0.02, 0.13), Vector3(-0.165, 0.02, -0.13), Vector3(0.165, 0.02, 0), Vector3(-0.165, 0.02, 0)]:
		var room := cut.filter(func(o: Variant) -> bool: return is_instance_valid(o)).map(func(o: Item) -> float: return o.global_position.distance_to(tray.global_transform * q)).min() as float
		if edge == Vector3.ZERO or room > edge.y:
			edge = Vector3(q.x, room, q.z)
	await look(tray.global_transform * Vector3(0, 0.02, -0.13))
	await wait(0.4)
	check("at its side by the board you still mean the tray", f.over == tray or f.over is Food, f.over)
	await press(tray.global_transform * Vector3(edge.x, 0.02, edge.z), 1.6)
	check("the tray lies on the left hand", c.hands[1].held == tray and tray.holders.size() == 1, [c.hands[0].held, c.hands[1].held])
	t = await walk_to(Vector2(1.6, -4.4)) + await walk_to(Vector2(0.05, -4.72))
	check("to the tripod with it", c.place.distance_to(Vector2(0.05, -4.72)) < 0.30, "%.1f s, %v" % [t, c.place])
	await look(big.global_position + Vector3.UP * 0.30)
	f.grip = true                                            # held: one piece after the other
	await wait(1.2 + 0.75 * cut.size())
	f.grip = false
	await wait(1.0)
	var into := cut.filter(func(o: Item) -> bool: return not is_instance_valid(o) or o.inside == big or Vector2(o.global_position.x - big.global_position.x, o.global_position.z - big.global_position.z).length() < 0.24).size()
	check("and into the pot, one after the other", into >= cut.size() - 2, "%d of %d, %s" % [into, cut.size(), f.job])
	var stand_ := Places.on_table("tray_stand", 0, 0, 0.77)
	await press(stand_, 1.4)
	check("the tray is down on the stand beside it", tray.holders.is_empty() and tray.global_position.distance_to(stand_) < 0.20, [tray.holders.size(), tray.global_position])
	t = await walk_to(Vector2(0.9, -1.0))
	var bowl: Item = null                                    # the nearest empty one on the counter
	for o: Item in k.of("bowl"):
		if absf(o.global_position.x) < Kitchen.TABLE.x and absf(o.global_position.z) < Kitchen.TABLE.y and (k.get_node("Liquids") as Liquids).brews[o.id].amount() < 1.0 and (bowl == null or o.global_position.y > bowl.global_position.y):
			bowl = o
	check("an empty bowl waits on the counter", bowl != null, bowl.global_position if bowl else null)
	t += await walk_to(Vector2(bowl.global_position.x, -0.80))
	await press(bowl.global_position + Vector3.UP * 0.05, 1.0)
	check("a bowl from the counter", f.hand().held != null and f.hand().held.kind == "bowl", [f.hand().held.kind if f.hand().held else "", c.place, bowl.global_position])
	bowl = f.hand().held if f.hand().held else bowl
	t = await walk_to(Vector2(0.05, -4.72))
	check("back at the tripod", c.place.distance_to(Vector2(0.05, -4.72)) < 0.30, "%.1f s, %v" % [t, c.place])
	var l: Liquids = k.get_node("Liquids")
	await look(big.global_position + Vector3.UP * 0.30)
	for i in 4:
		if l.brews[bowl.id].amount() < 200.0:
			await click()
			await wait(2.6)
	check("soup in the bowl", l.brews[bowl.id].amount() > 150.0, "%.0f ml, %s" % [l.brews[bowl.id].amount(), f.job])
	t = await walk_to(Vector2(0.45, -1.1)) + await walk_to(Vector2(0.45, -0.90))
	await press(Vector3(0.45, Kitchen.TOP, Places.front("bowls")), 1.2)
	check("served: it stands on the travelers' strip", bowl.holders.is_empty() and bowl.global_position.z > Places.front("served") and bowl.global_position.y > 0.98 and l.brews[bowl.id].amount() > 120.0, "%.1f s, %v, %.0f ml" % [t, bowl.global_position, l.brews[bowl.id].amount()])


## a bucket out of the trough
func _water() -> void:
	var l: Liquids = k.get_node("Liquids")
	var b := thing("bucket")
	var at: Vector2 = Places.ground("trough").cook
	await stand(b.global_position.x, b.global_position.z + 0.62, b.global_position)
	await click()
	await wait(1.0)
	check("the bucket is in the hand", f.hand().held == b or f.other().held == b, b.global_position)
	await walk_to(at)
	await press(Places.at("trough") * Vector3(0, WaterTrough.TOP, 0), 4.5)
	check("full of water from the trough", l.brews[b.id].amount() > 2500.0, "%.0f ml, %s" % [l.brews[b.id].amount(), f.job])


## straight from the tripod to every station and back, on foot
func _ways() -> void:
	for spot: String in Places.TABLES:
		if spot in ["tray_stand", "block"]:
			continue
		c.place = Vector2(0.0, -4.72)
		c.stride = Stride.new()
		var to := Places.stand(spot)
		var t := await walk_to(to)
		check("on foot from the tripod to " + spot, c.place.distance_to(to) < 0.25, "%.1f s, %v" % [t, c.place])
