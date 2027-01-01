extends "res://tests/moving.gd"
## What stands fast on the cart's table and players move (moves/on_cart.gd):   godot --headless --fixed-fps 60 --path . res://tests/counter_move.tscn [-- _every]

const Lifts := preload("res://input/jobs/z_station.gd")

var o: OnCart


func tests() -> Array[Callable]:
	o = Moves.at(k).cart
	return [_there, _not_in_the_fire, _by_hand, _full_ones, _every, _makes_room, _not_there, _nearest, _over_bowls, _change, _glasses, _far_away, _packed]


func _there() -> void:
	for piece: String in OnCart.ALL.slice(0, -1):            # the second rest stands only in the new kitchen, see new_camp.gd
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
				if f._job is Lifts and o.of(f._hit.collider) == piece:
					for n in 30:                             # until the head has come to rest, it may only have passed over it
						await get_tree().process_frame
					if f._job is Lifts and o.of(f._hit.collider) == piece:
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


## Hassan: "he reaches and first touches the middle of the fire, and this is not realistic". However one looks at it, both hands go straight to its rim
func _not_in_the_fire() -> void:
	for piece: String in OnCart.ALL:
		var l := o.line(piece)
		if l.is_empty():
			continue
		var t := k.table_at(Vector2(l.at.origin.x, l.at.origin.z))
		var on := t.mine(Vector2(l.at.origin.x, l.at.origin.z))
		var hull := OnCart.outline(l)
		var inv: Transform3D = (l.at as Transform3D).affine_inverse()
		for it in k.items:                                   # an empty fire, as in Hassan's picture
			if not it is Haul and not it.shelved and it.holders.is_empty() and it.global_position.distance_to(l.at.origin) < 0.7:
				it.global_position = Vector3(8.5, 0.5, 4)
		await wait(0.3)
		var worst := 0.0
		var seen := 0
		var late := 0.0
		var where := []
		var edges := []                                      # its rim too: on a knives' rest there is no other free wood
		for i in 6:
			edges.append((hull[i * hull.size() / 6] + hull[(i * hull.size() / 6 + 1) % hull.size()]) * 0.5)
		for aside: float in [0.0, 0.3, -0.3]:
			for to: Vector2 in [Vector2.ZERO, Vector2(0.07, 0.04), Vector2(-0.07, -0.05), Vector2(9, 0), Vector2(9, 0)]:
				var from := t.out(Vector2(on.x + aside, t.low().y - 0.38))
				var off: Vector2 = l.get("off", Vector2.ZERO)
				if to.x == 9.0:
					to = edges.pop_back() * 0.94 - off
				await stand(from.x, from.y, l.at * Vector3(off.x + to.x, float(l.high) * 0.6, off.y + to.y))
				await wait(0.1)
				if not f._job is Lifts or o.of(f._hit.get("collider")) != piece:
					continue
				seen += 1
				f.grip = true
				var was: Array = [Vector3.INF, Vector3.INF]
				for i in 36:
					await get_tree().process_frame
					if not o.up.has(piece):
						inv = l.at.affine_inverse()
						for n in 2:
							was[n] = c.hands[n].shown.origin
					elif was[0] != Vector3.INF:              # the moment they have it: no jump, they were there already
						for n in 2:
							late = maxf(late, was[n].distance_to(c.hands[n].shown.origin))
						was[0] = Vector3.INF
					inv = (o.up[piece].now if o.up.has(piece) else l.at).affine_inverse()
					for n in c.hands:
						var q := inv * n.shown.origin
						if q.y < 0.30:
							var g: Vector3 = n.grip.origin if o.up.has(piece) else inv * (f._job._edge[n.side] as Transform3D).origin if f._job is Lifts and f._job._edge.has(n.side) else Vector3(9, 0, 9)
							var d := Rules.depth(hull, Vector2(q.x, q.z)) - Rules.depth(hull, Vector2(g.x, g.z))      # the burger iron is rounder than its place
							if d > worst:
								worst = d
								where = [i, n.side, q.snappedf(0.01), o.up.has(piece), from.snappedf(0.01), (n.grip.origin if o.up.has(piece) else Vector3.ZERO).snappedf(0.01), inv * (f._job._edge[n.side] as Transform3D).origin if f._job and f._job._edge.has(n.side) else null]
				f.grip = false
				_free_hands()
				await wait(0.3)
		check("%s: no hand goes into the middle of it" % piece, worst < 0.035 or piece in ["eggs", "irons"] and worst < 0.10, [worst, "%d looks" % seen, where])
		check("  and both are there when it comes up", late < 0.03, late)
		k.tidy()
		await wait(0.3)


const Rules := preload("res://tests/stations_move.gd")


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
	check("never off the table", Rect2(-Kitchen.TABLE, Kitchen.TABLE * 2.0).grow(0.01).encloses(Rect2(h.global_position.x - 0.2, h.global_position.z - 0.2, 0.4, 0.4)), h.global_position)
	for p: Vector2 in [Vector2(0.42, -0.24), Vector2(0.60, -0.10), Vector2(0.55, 0.12), Vector2(0.35, -0.42)]:
		await look_at_table(p)
		await wait(0.5)
		print("   looks at ", p, " it is at ", h.global_position.snappedf(0.01), " fits '", h.fits, "'")
		if h.fits == "" and h.other == "" and h.on_ground(h.global_transform).origin.distance_to(base.origin) > 0.10:      # a free place, not the pot's
			break
	check("somewhere else it fits", h.fits == "", h.fits)
	var on := h.on_ground(h.global_transform).origin
	var there := Vector2(on.x, on.z)
	await click()
	await wait(0.8)
	var now: Transform3D = o.line("pan").at
	check("a click sets them down", h.holders.is_empty() and not o.up.has("pan") and Vector2(now.origin.x, now.origin.z).distance_to(there) < 0.03 and absf(now.origin.y - base.origin.y) < 0.0001, [now.origin, there])
	check("with the pan on them", off_by("pan", was)[0] < 0.01, off_by("pan", was))
	check("and it belongs there now", was.keys().all(func(it: Item) -> bool: return it.home.origin.distance_to(it.global_position) < 0.02), was.keys().map(func(it: Item) -> float: return it.home.origin.distance_to(it.global_position)))
	check("it gets hot there and not where it was", k.get_node("Frying").coals.at(now.origin + Vector3.UP * 0.07) > 0.3 and k.get_node("Frying").coals.at(base.origin + Vector3.UP * 0.07) < k.get_node("Frying").coals.at(now.origin + Vector3.UP * 0.07) - 0.25, [k.get_node("Frying").coals.at(now.origin + Vector3.UP * 0.07), k.get_node("Frying").coals.at(base.origin + Vector3.UP * 0.07)])
	o.put("pan", base)


## a click on what holds something takes that out of it, as if nobody could move it
func _full_ones() -> void:
	for piece: String in ["eggs", "breads", "irons"]:
		var was: Transform3D = o.line(piece).at
		check("%s: one can aim at it" % piece, await side_of(piece), f.job)
		check("  the word says what a click does", f.job == "take" and f.over != null, [f.job, f.over])
		await click()
		await wait(0.9)
		var got := f.hand().held
		check("  and a click takes something out of it", got != null and not got is Haul, got)
		check("  it stays where it is", o.line(piece).at.origin.distance_to(was.origin) < 0.001)
		if got:
			k.go_home(got)
			await wait(0.6)
		_free_hands()


func _every() -> void:
	for piece: String in OnCart.ALL.slice(0, -1):            # the second rest stands only in the new kitchen, see new_camp.gd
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


## where something fast is, the nearest free place is taken instead, and there it really stands free
func _nearest() -> void:
	for l: Array in [["eggs", Vector2(0.97, 0.10)], ["irons", Vector2(1.0, -0.47)], ["tray", Vector2(-1.35, 0.42)]]:
		var piece: String = l[0]
		await side_of(piece)
		await hold(0.7)
		await wait(0.4)
		var h := o.haul(piece)
		c.place.x = clampf(l[1].x, -1.3, 1.3)
		await look_at_table(l[1] - h._apart)
		await wait(1.0)
		var took := Time.get_ticks_usec()
		h._ask(h._below(h.global_transform))
		while h._next >= 0:
			h._try(1)
		var to := h.on_ground(h.global_transform)
		print("   ", piece, " is at ", h.global_position.snappedf(0.01), " goes to ", to.origin.snappedf(0.01), " '", h.fits, "', the whole search took ms ", (Time.get_ticks_usec() - took) / 1000.0)
		check("%s: there is a place" % piece, h.fits == "", h.fits)
		await click()
		await wait(1.0)
		var at: Transform3D = o.line(piece).at
		check("  there it stands", h.holders.is_empty() and at.origin.distance_to(to.origin) < 0.01, [at.origin, to.origin])
		check("  and nothing is in it", o._touches(piece, at, 1, 0.01).is_empty() and o.in_the_way(piece, at, 0.02).is_empty(), [o._touches(piece, at, 1, 0.01), o.in_the_way(piece, at, 0.02)])
		if h.holders:
			k.release(c.hands[1])
			k.release(c.hands[0])
	o.unpack({})


## Bowls step aside for the nest with the egg, and none takes the egg along that hovers over it
func _over_bowls() -> void:
	for p: Vector2 in [Vector2(0.97, 0.10), Vector2(1.01, 0.30), Vector2(1.15, 0.30), Vector2(1.05, 0.38)]:
		var was := about("eggs")
		await side_of("eggs")
		await hold(0.7)
		await wait(0.4)
		var h := o.haul("eggs")
		c.place.x = clampf(p.x, -1.3, 1.3)
		await look_at_table(p - h._apart)
		await wait(1.0)
		var to := h.on_ground(h.global_transform)
		var way := o.in_the_way("eggs", to).map(func(it: Item) -> String: return it.kind)
		await click()
		await wait(1.0)
		check("the nest at %s, in its way %s" % [to.origin.snappedf(0.01), way], h.holders.is_empty() and not was.is_empty(), h.fits)
		check("  its egg stays in it", off_by("eggs", was)[0] < 0.01, off_by("eggs", was))
		_free_hands()
		o.unpack({})
		await wait(0.3)


## the tea tray makes room with all its glasses on it
func _glasses() -> void:
	var tray := k.thing(35000)
	var with := k.riders(tray)
	var seats := with.map(func(o: Item) -> Vector3: return tray.global_transform.affine_inverse() * o.global_position)
	print("   on the tray ", with)
	await side_of("tray")
	await hold(0.7)
	await wait(0.4)
	var h := o.haul("tray")
	c.place.x = -1.3
	await look_at_table(Vector2(-1.35, 0.42) - h._apart)
	await wait(1.0)
	var to := h.on_ground(h.global_transform)
	print("   in the way ", o.in_the_way("tray", to).map(func(i: Item) -> Array: return [i.kind, i.id, i.global_position.snappedf(0.01), i.mass]))
	await click()
	await wait(1.0)
	check("the tray stands there", h.holders.is_empty(), h.fits)
	check("the tea tray has made room", o.in_the_way("tray", o.line("tray").at, 0.02).is_empty(), o.in_the_way("tray", o.line("tray").at, 0.02))
	for i in with.size():
		var p: Vector3 = tray.global_transform.affine_inverse() * with[i].global_position
		check("%s is still on it" % with[i].kind, p.distance_to(seats[i]) < 0.02, [p, seats[i], tray.global_position])
	o.unpack({})


## set down on another one they change places, with all that is on them
func _change() -> void:
	for l: Array in [["pan", "pot"], ["pot_2", "pan"], ["irons", "eggs"], ["burgers", "pot"]]:
		o.unpack({})
		await wait(0.4)
		var piece: String = l[0]
		var two: String = l[1]
		var were := about(piece)
		var others := about(two)
		var from: Transform3D = o.line(piece).at
		var there: Transform3D = o.line(two).at
		await side_of(piece)
		await hold(0.7)
		await wait(0.4)
		var h := o.haul(piece)
		c.place.x = clampf(there.origin.x, -1.3, 1.3)
		await look_at_table(Vector2(there.origin.x, there.origin.z) - h._apart)
		await wait(0.8)
		h._known.clear()
		var took := Time.get_ticks_usec()
		h._ask(h._below(h.global_transform))
		print("   ", piece, " over ", two, ": '", h.fits, "' changes with '", h.other, "' ms ", (Time.get_ticks_usec() - took) / 1000.0)
		if piece == "burgers":
			check("too big for the other's place: they don't change", h.other == "", h.other)
		else:
			check("%s and %s would change places" % l, h.other == two and h.fits == "", [h.other, h.fits])
		var goes := h.other
		await click()
		await wait(1.2)
		if goes:
			check("  this one stands about there", h.holders.is_empty() and o.line(piece).at.origin.distance_to(there.origin) < 0.13, [o.line(piece).at.origin, there.origin])
			check("  the other one where this was", o.line(two).at.origin.distance_to(from.origin) < 0.13, [o.line(two).at.origin, from.origin])
			check("  with all that was on it", off_by(two, others)[0] < 0.012 and off_by(piece, were)[0] < 0.012, [off_by(two, others), off_by(piece, were)])
			check("  neither is in anything", o._touches(piece, o.line(piece).at, 1, 0.006).is_empty() and o._touches(two, o.line(two).at, 1, 0.006).is_empty() and o.in_the_way(two, o.line(two).at, 0.02).is_empty(), [o._touches(piece, o.line(piece).at, 1, 0.006), o._touches(two, o.line(two).at, 1, 0.006), o.in_the_way(two, o.line(two).at, 0.02)])
			check("  and nothing is left up", o.up.is_empty() and o._slides.is_empty(), o.up.keys())
		if h.holders:
			k.release(c.hands[1])
			k.release(c.hands[0])
	o.unpack({})
	await wait(0.1)
	var pot := k.thing(6012)
	check("a new game: the second pot is on its own fire again", pot.global_position.distance_to(o.first("pot_2").origin) < 0.08 and pot.home.origin.distance_to(o.first("pot_2").origin) < 0.08, [pot.global_position, pot.home.origin])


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


## written for the wide counter with pan and burgers on it
func _early() -> void:
	OnTable.wide()
