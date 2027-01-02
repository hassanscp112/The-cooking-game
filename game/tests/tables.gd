extends "res://tests/moving.gd"
## More tables than the counter:   godot --headless --fixed-fps 60 res://tests/tables.tscn
## (the hands and the walking come from tests/moving.gd)


const TOGETHER := [["animal_bench", "animal_cart"], ["animal_cart", "animal_bench"],      # nobody walks between these, the shafts of the cart lean at the bench
	["manqal", "low"], ["low", "manqal"]]                                                 # and the fish's low table begins right behind the coals


func _enter_tree() -> void:
	OnTable.before()


func tests() -> Array[Callable]:
	for spot: String in Table.SPOTS:
		k.bring_table(spot)
	for it: Item in k.items.duplicate():                     # the baker's things would be in the way at end_left
		if k.table_at(Vector2(it.global_position.x, it.global_position.z)).spot == "end_left" and not it.card.has("fixed"):
			k.vanish(it)
	return [_there, _putting, _turned_table, _walking_round, _lifting_over, _cutting, _a_late_friend]


func _there() -> void:
	check("asked twice it is one table", k.bring_table("back_right") == k.bring_table("back_right"))
	for spot: String in Table.SPOTS:
		check("no spot has two", k.tables.filter(func(t: Table) -> bool: return t.spot == spot).size() <= 1, spot)
	check("the counter is what it was", k.top_at(Vector2(0.3, 0.2)) == Kitchen.TOP and k.table_gap(Vector2(1.72 + 0.3, 0.74 + 0.4)) - 0.5 < 0.0001)
	for t in k.tables:
		var q := t.half * Vector2(0.4, -0.5)                 # a stove is a small one, a shelf a narrow one
		var p := t.out(q)
		check("a place on it goes there and back", t.mine(p).distance_to(q) < 0.0001 and k.table_at(p) == t and is_equal_approx(k.top_at(p), t.top), t.spot)
	for a: Table in k.tables:
		for b: Table in k.tables:
			if a != b and a.spot and b.spot and minf(a.half.x, b.half.x) > 0.2 and minf(a.half.y, b.half.y) > 0.16 and not Places.side_by_side(a.spot, b.spot) and not [a.spot, b.spot] in TOGETHER:
				var near := INF
				for i in 21:
					for j in 11:
						near = minf(near, a.gap(b.out(Vector2(i / 10.0 - 1.0, j / 5.0 - 1.0) * b.half)))
				check("room for a cook between two tables", near > 0.85, "%s %s %.2f" % [a.spot, b.spot, near])


## stands at the side of a table and looks at a place on it
func at_table(t: Table, q: Vector2, side := 1.0) -> Vector3:
	var p := t.out(q)
	var s := t.out(Vector2(q.x, side * (t.half.y + 0.36)))
	var to := Vector3(p.x, t.top, p.y)
	await stand(s.x, s.y, to)
	return to


func _putting() -> void:
	for spot: String in ["back_left", "end_left"]:          # what stands on the third one would be in the way
		var t := k.bring_table(spot)
		for o: Item in k.items.duplicate():                  # whatever another part keeps there makes room
			if t.gap(Vector2(o.global_position.x, o.global_position.z)) == 0.0:
				k.vanish(o)
		for kind: String in ["mushroom", "bowl", "pot"]:
			var it := thing(kind, 1 if kind == "bowl" else 0)          # the first bowl stands behind the manqal
			await take(it)
			var to: Vector3 = await at_table(t, Vector2(-0.2, 0.05))
			await wait(0.4)
			await click()
			await wait(1.2)
			var p := it.global_position
			check("puts down on %s: %s" % [spot, kind], it.holders.is_empty() and t.gap(Vector2(p.x, p.z)) == 0.0 and absf(p.y - t.top) < 0.09 and Vector2(p.x - to.x, p.z - to.z).length() < 0.36, p)
			await wait(0.8)
			check("and it stays there", it.global_position.distance_to(p) < 0.02, it.global_position)
			k.go_home(it)
			await wait(0.4)


## a corner: all of it has to be on the table, also when the table stands across
func _turned_table() -> void:
	var t := k.bring_table("end_left")
	var it := thing("bowl", 1)
	await take(it)
	await at_table(t, Vector2(t.half.x - 0.01, 0.03 - t.half.y))      # the near corner: behind this one lies its step
	await wait(0.4)
	await click()
	await wait(1.2)
	var q := t.mine(Vector2(it.global_position.x, it.global_position.z))
	check("a bowl stands wholly on the corner of a turned table", it.holders.is_empty() and q.x + it.round_part() < t.half.x + 0.002 and q.y - it.round_part() > -t.half.y - 0.002 and q.x > 0.5 and q.y < -0.10, q)


func _walking_round() -> void:
	for t: Table in k.tables:
		var ok := true
		for i in 24:
			var a := TAU * i / 24
			var from := t.at + Vector2(cos(a), sin(a)) * 1.9
			if Clearing.room_for(from).distance_to(from) > 0.03:      # nobody comes from there: water or thicket
				continue
			var p := from
			for s in 60:
				p = k.room_for(p, p + (t.at - p).limit_length(0.05))
			ok = ok and t.gap(p) > (0.26 if t.spot == "stoves" else 0.29)      # the barbecue stands back to back with them: whoever squeezes through there is pushed a little closer
		check("nobody walks through it", ok, t.spot)
	# from the counter to the stream, and all the way round the back tables
	c.stride = Stride.new()
	await stand(0.65, -1.3, Vector3(0.65, 0.0, -4.0))
	f.walk = Vector2(0, -1)
	await wait(1.0)
	check("the way to the stream is free", c.place.y < -2.9, c.place)
	f.walk = Vector2.ZERO
	await stand(-0.3, -1.5, Vector3(-3.0, 1.2, -1.5))
	f.walk = Vector2(0, -1)
	await wait(1.0)
	check("and the way along between counter and table", c.place.x < -2.2, c.place)


## what is in the hand clears the edge of both, and never sinks into either
func _lifting_over() -> void:
	var it := thing("jug")
	await take(it)
	await stand(-1.40, -1.45, Vector3(-1.40, 1.0, -0.4))
	await wait(0.5)
	var low := INF
	for i in 90:
		c.yaw += TAU / 90
		await get_tree().process_frame
		var p := it.global_position
		var t := k.table_at(Vector2(p.x, p.z))
		if t.gap(Vector2(p.x, p.z)) == 0.0:
			low = minf(low, p.y - t.top)
	check("turning round between them", low > -0.02, low)


func _cutting() -> void:
	var t := k.bring_table("back_right")
	var board := thing("board")
	var carrot := thing("carrot", 1)
	var p := t.out(Vector2(0.1, 0.05))
	for o: Item in k.items.duplicate():                      # the bowl for the filling would stand right before the carrot
		if t.gap(Vector2(o.global_position.x, o.global_position.z)) == 0.0:
			k.vanish(o)
	await wait(0.5)
	for o: Array in [[board, 0.004], [carrot, 0.060]]:
		o[0].global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(p.x, t.top + o[1], p.y))
		o[0].linear_velocity = Vector3.ZERO
		o[0].reset_physics_interpolation()
		await wait(0.3)
	await take(thing("knife"))
	check("has the knife", f.hand().held and f.hand().held.kind == "knife")
	var n := k.items.size()
	var s := t.out(Vector2(0.1, 0.72))
	await stand(s.x, s.y, carrot.global_position)
	await wait(0.5)
	await click()
	await wait(1.5)
	check("cuts on another table too", k.items.size() == n + 1, k.items.size() - n)


func _a_late_friend() -> void:
	var w: Dictionary = bytes_to_var(var_to_bytes(k.whole()))
	var world := Node3D.new()
	var box := SubViewport.new()
	box.own_world_3d = true
	add_child(box)
	box.add_child(world)
	var other := Kitchen.new()
	other.view = k.view
	world.add_child(other)
	other.become(w)
	var ours := func(of: Kitchen) -> Array: return of.tables.map(func(t: Table) -> String: return t.spot).filter(func(n: String) -> bool: return not n.begins_with("shop_"))      # those of the village belong to its market, everybody builds that alone
	check("a friend who comes late has the same tables", ours.call(other) == ours.call(k), [ours.call(other), ours.call(k)])
	box.queue_free()
