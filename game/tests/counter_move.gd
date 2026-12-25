extends "res://tests/moving.gd"
## What stands fast on the cart's table and players move (moves/on_cart.gd):   godot --headless --fixed-fps 60 --path . res://tests/counter_move.tscn [-- _every]

var o: OnCart


func tests() -> Array[Callable]:
	o = Moves.at(k).cart
	return [_there, _by_hand, _every, _makes_room, _not_there, _far_away, _packed]


func _there() -> void:
	for piece: String in OnCart.ALL:
		var l := o.line(piece)
		check("%s is there" % piece, not l.is_empty() and l.body is StaticBody3D)
		if l:
			o.lift(piece)
			var no := o.may_stand(piece, l.at)
			o.put(piece, l.at)
			check("  and may stand where it stands", no == "", no)


## the last look must not leave anything in the hands
func _free_hands() -> void:
	for n in c.hands:
		if n.held:
			k.release(n)


## looks at a side of it that one can lift. Which way: from the cook
func side_of(piece: String) -> bool:
	var l := o.line(piece)
	var at: Transform3D = l.at
	_free_hands()
	await stand(clampf(at.origin.x, -1.3, 1.3), -1.12, at.origin)
	var all := OnCart.outline(l)
	if not l.has("round"):                                   # the middle of each side first
		for i in 4:
			all.insert(0, (OnCart.outline(l)[i] + OnCart.outline(l)[(i + 1) % 4]) * 0.5)
	for ring in all:
		for h: float in [0.6, 0.9, 0.3]:
			for back: float in [0.0, 0.012, 0.03]:
				var p := at * Vector3(ring.x, 0, ring.y).move_toward(Vector3.ZERO, back)
				f.look_to(Vector3(p.x, at.origin.y + l.high * h, p.z))
				for n in 2:
					await get_tree().process_frame
				if f.job == "lift" and o.of(f._hit.collider) == piece:
					return true
	return false


func hold(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.05)


func about(piece: String) -> Dictionary:
	var l := o.line(piece)
	var inv: Transform3D = l.at.affine_inverse()
	var out := {}
	for it in k.items:
		if not it is Haul and it.holders.is_empty() and OnCart.on(l, l.at, it.global_position):
			out[it] = inv * it.global_transform
	return out


func off_by(piece: String, was: Dictionary) -> Array:
	var inv: Transform3D = o.line(piece).at.affine_inverse()
	var worst := [0.0, "", was.size()]
	for it: Item in was:
		if is_instance_valid(it) and it.kind != "ladle":     # it sways in its pot
			var d: float = (inv * it.global_transform).origin.distance_to(was[it].origin)
			if d > worst[0]:
				worst = [d, "%s %d" % [it.kind, it.id], was.size()]
	return worst


func look_at_table(p: Vector2) -> void:
	for i in 40:
		f.look_to(Vector3(p.x, Kitchen.TOP + 0.04, p.y))
		await get_tree().process_frame


func _by_hand() -> void:
	check("the pan's coals can be aimed at", await side_of("pan"), [f.job, f._hit.get("collider")])
	var was := about("pan")
	var base: Transform3D = o.line("pan").at
	await click()
	await wait(0.4)
	check("a click doesn't lift them", not o.up.has("pan"))
	if f.hand().held:
		k.release(f.hand())
	await side_of("pan")
	await hold(0.7)
	await wait(0.4)
	var h := o.haul("pan")
	check("holding does, with both hands", h.holders.size() == 2 and o.up.has("pan"), h.holders.size())
	check("and the pan comes along", was.size() >= 1 and off_by("pan", was)[0] < 0.01, off_by("pan", was))
	check("they are in the air", h.global_position.y > Kitchen.TOP + 0.02, h.global_position)
	for n in c.hands:
		check("a hand on its side", absf(OnCart.gap(o.line("pan"), h.global_transform, n.aim.origin) - 0.02) < 0.05, OnCart.gap(o.line("pan"), h.global_transform, n.aim.origin))
	await stand(0.2, -1.12, Vector3(0.3, 1.0, 0.2))
	await look_at_table(Vector2(0.40, 0.10))
	await wait(0.6)
	print("   at ", h.global_position, " fits '", h.fits, "'")
	await look_at_table(Vector2(0.2, 2.0))
	await wait(0.8)
	check("never off the table", OnCart.TABLE.grow(0.01).encloses(Rect2(h.global_position.x - 0.2, h.global_position.z - 0.2, 0.4, 0.4)), h.global_position)
	for p: Vector2 in [Vector2(0.42, -0.24), Vector2(0.60, -0.10), Vector2(0.55, 0.12), Vector2(0.35, -0.42)]:
		await look_at_table(p)
		await wait(0.5)
		print("   looks at ", p, " it is at ", h.global_position.snappedf(0.01), " fits '", h.fits, "'")
		if h.fits == "" and h.global_position.distance_to(base.origin) > 0.10:
			break
	check("somewhere else it fits", h.fits == "", h.fits)
	var there := Vector2(h.global_position.x, h.global_position.z)
	await click()
	await wait(0.8)
	var now: Transform3D = o.line("pan").at
	check("a click sets them down", h.holders.is_empty() and not o.up.has("pan") and Vector2(now.origin.x, now.origin.z).distance_to(there) < 0.03 and absf(now.origin.y - base.origin.y) < 0.0001, [now.origin, there])
	check("with the pan on them", off_by("pan", was)[0] < 0.01, off_by("pan", was))
	check("and it belongs there now", was.keys().all(func(it: Item) -> bool: return it.home.origin.distance_to(it.global_position) < 0.02), was.keys().map(func(it: Item) -> float: return it.home.origin.distance_to(it.global_position)))
	check("it gets hot there and not where it was", k.get_node("Frying").coals.at(now.origin + Vector3.UP * 0.07) > 0.3 and k.get_node("Frying").coals.at(base.origin + Vector3.UP * 0.07) < 0.6, [k.get_node("Frying").coals.at(now.origin + Vector3.UP * 0.07), k.get_node("Frying").coals.at(base.origin + Vector3.UP * 0.07)])
	o.put("pan", base)


func _every() -> void:
	for piece: String in OnCart.ALL:
		var seen := await side_of(piece)
		check("%s: a hand can lift it" % piece, seen, [f.job, f._hit.get("collider"), f.hand().held])
		if not seen:
			continue
		var was := about(piece)
		var base: Transform3D = o.line(piece).at
		await hold(0.7)
		await wait(0.5)
		var h := o.haul(piece)
		check("  up, with both hands", h.holders.size() == 2, h.holders.size())
		if h.holders.size() < 2:
			continue
		check("  all that is on it comes along", off_by(piece, was)[0] < 0.012, off_by(piece, was))
		h.spin = PI / 2
		await wait(1.0)
		check("  it turns", absf(absf(wrapf(h.global_basis.get_euler().y - base.basis.get_euler().y, -PI, PI)) - PI / 2) < 0.05, h.global_basis.get_euler().y)
		check("  with all that is on it", off_by(piece, was)[0] < 0.012, off_by(piece, was))
		h.spin = -PI / 2
		await wait(0.8)
		for y: float in [0.03, -0.03, 0.05, 0.0]:                 # back to about there: it finds its place
			await look_at_table(Vector2(base.origin.x, base.origin.z) + Vector2(y, 0.0) - h._apart)
			await wait(0.5)
			if h.fits == "":
				break
		check("  back where it was it fits", h.fits == "", [h.fits, h.global_position, base.origin])
		await click()
		await wait(0.8)
		check("  and stands", h.holders.is_empty(), [piece, h.fits, h.global_position, base.origin])
		check("  exactly there", o.line(piece).at.origin.distance_to(base.origin) < 0.06, [o.line(piece).at.origin, base.origin])
		check("  with everything", off_by(piece, was)[0] < 0.012, [off_by(piece, was), c.hands[0].held, c.hands[1].held, was.keys().map(func(i: Item) -> Array: return [i.global_position, i.shelved])])
		if h.holders:
			k.release(c.hands[1])
			k.release(c.hands[0])
		o.put(piece, base)


## small things make room, big ones don't
func _makes_room() -> void:
	var egg := func(kind: String, at: Vector2) -> Item: return k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(at.x, Kitchen.TOP + 0.01, at.y)))
	var some: Array = [egg.call("bowl", Vector2(-0.38, 0.44)), egg.call("onion", Vector2(-0.30, 0.30))]
	await wait(0.8)
	var ids := some.map(func(it: Item) -> int: return it.id)
	await side_of("tray")
	await hold(0.7)
	await wait(0.4)
	var h := o.haul("tray")
	var to := Transform3D(Basis(), Vector3(-0.34, Kitchen.TOP, 0.28))
	print("   there '", o.may_stand("tray", to), "' in the way ", o.in_the_way("tray", to).map(func(i: Item) -> String: return i.kind))
	c.place = Vector2(-0.34, 0.95)
	c.yaw = 0.0
	await look_at_table(Vector2(-0.34, 0.27) - h._apart)
	await wait(0.6)
	print("   at ", h.global_position, " '", h.fits, "'")
	await click()
	await wait(1.0)
	check("set down among small things", h.holders.is_empty(), h.fits)
	var on: Transform3D = o.line("tray").at
	for it: Item in some:
		check("%s has made room" % it.kind, OnCart.gap(o.line("tray"), on, it.global_position) > it.wide() - 0.01 and absf(it.global_position.x) < 1.7 and it.global_position.y > 0.95, [OnCart.gap(o.line("tray"), on, it.global_position), it.global_position])
	var under := k.items.filter(func(it: Item) -> bool: return not it is Haul and it.holders.is_empty() and it.global_position.y < Kitchen.TOP + 0.004 and OnCart.on(o.line("tray"), on, it.global_position))
	check("nothing lies under it", under.is_empty(), under)
	var lost := k.items.filter(func(it: Item) -> bool: return not it is Haul and it.id < 7000 and OnCart.on(o.line("tray"), on, it.home.origin) and it.home.origin.y < Kitchen.TOP + 0.006)
	check("and nothing belongs under it", lost.is_empty(), lost)
	if h.holders:
		k.release(c.hands[1])
		k.release(c.hands[0])
	for i: int in ids:
		k.vanish(k.thing(i))
	o.unpack({})
	check("from the beginning again", o.line("tray").at.origin.distance_to(o.first("tray").origin) < 0.001)


func _not_there() -> void:
	for l: Array in [["pan", Vector2(0.0, -0.22), "on the other pot"], ["pot", Vector2(1.0, -0.47), "on the burgers"], ["tray", Vector2(-0.40, -0.49), "on the board"], ["tray", Vector2(0.2, 0.6), "where the bowls are served"], ["tray", Vector2(1.60, -0.66), "in the cart's pillar"]]:
		var to := Transform3D(Basis(), Vector3(l[1].x, Kitchen.TOP, l[1].y))
		o.lift(l[0])
		check("%s doesn't fit %s" % [l[0], l[2]], o.may_stand(l[0], to) != "", o.may_stand(l[0], to))
		o.put(l[0], o.up[l[0]].base)


## whoever walks away with it hasn't got it any more: it stands on the table
func _far_away() -> void:
	await side_of("tray")
	await hold(0.7)
	await wait(0.4)
	var h := o.haul("tray")
	check("the tray is up", h.holders.size() == 2)
	await stand(0.2, -2.6, Vector3(0.2, 1.0, -4.0))
	await wait(0.5)
	check("too far away it stands on the table again", h.holders.is_empty() and o.line("tray").at.origin.y == Kitchen.TOP and c.hands[0].held == null and c.hands[1].held == null, [h.holders.size(), o.line("tray").at.origin])
	o.unpack({})


func _packed() -> void:
	var m := Moves.at(k)
	var to := Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.55, Kitchen.TOP, -0.02))
	o.put("pan", to)
	var pot2 := Transform3D(Basis(), Vector3(-0.90, Kitchen.TOP, 0.10))
	o.put("pot_2", pot2)
	o._at_home({12: Transform3D(Basis(), Vector3(-1.0, Kitchen.TOP, 0.5))})
	var w: Dictionary = bytes_to_var(var_to_bytes(m.keep()))
	print("   ", w)
	m.kept({})
	check("nothing remembered: as in a new game", o.line("pan").at.origin.distance_to(o.first("pan").origin) < 0.001 and o.line("pot_2").at.origin.distance_to(o.first("pot_2").origin) < 0.001)
	m.kept(w)
	check("the saved game knows where they are", o.line("pan").at.origin.distance_to(to.origin) < 0.001 and o.line("pot_2").at.origin.distance_to(pot2.origin) < 0.001, [o.line("pan").at.origin])
	check("and the fire is under the pot", k.get_node("Liquids").embers.under(k.thing(6012)) > 0.9, k.get_node("Liquids").embers.under(k.thing(6012)))
	check("and where a thing belongs", k.thing(12).home.origin.distance_to(Vector3(-1.0, Kitchen.TOP, 0.5)) < 0.001)
	m.kept({})
