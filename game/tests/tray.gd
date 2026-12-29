extends "res://tests/sweeping.gd"
## The tray: cut food goes onto it in one go, it is carried with all of it, and it goes into the pot in one go:
##   godot --headless --fixed-fps 60 res://tests/tray.tscn [-- _name of a check ...]
## The tray is laid beside the board on the cart for this, where the bowls and the first pot are cleared away.

var tray: Item
var pot: Item


func _all() -> Array:
	return [_push_onto_it, _click_and_carry, _by_hand, _board_onto_it, _hold_and_stop, _bowls, _end_on, _by_a_finger, _set_down_and_take, _tripod, _tripod_end_on, _knife_stays, _empty_over_a_pot, _stand, _basket]


## on the cart at the cook's left, and their hearth, where the pan and the burgers are taken away
func lay() -> void:
	tray = k.of("carry_tray")[0]
	f.at = main.view.view.size * 0.5 if f.at is Vector2 else f.at      # every check starts with the same look
	f.look = Vector2.ZERO
	k.my_cook().pitch = 0.0
	pot = thing("pot")
	for t in k.tables.slice(1):                              # the stand comes back in its own check, close to the fire
		if t is TrayStand:
			k.tables.erase(t)
			t.free()
	for it: Item in k.items.duplicate():
		var p := it.global_position
		if it != pot and it != tray and it.holders.is_empty() and p.x > 0.0 and p.x < 1.7 and absf(p.z) < 0.74 and p.y > 0.95 and p.y < 1.4:
			k.remove_item(it.id)
	for p in ["Pan", "Burger"]:
		if k.has_node(p):
			k.drop_part(p)
	for z: float in [-0.42, -0.35]:
		for i in 4:
			var q := PhysicsRayQueryParameters3D.create(Vector3(0.45, 1.4, z), Vector3(0.45, 1.01, z), 1)
			var hit := k.get_world_3d().direct_space_state.intersect_ray(q)
			if hit:
				print("  away with ", hit.collider.get_path())
				hit.collider.free()
	put(tray, Vector3(0.56, 1.002, -0.52))
	await wait(0.3)
	check("the tray lies flat", tray.global_basis.y.y > 0.9999, tray.global_position)


func put(it: Item, p: Vector3, turn := 0.0) -> void:
	k.claim(it)
	it.global_transform = Transform3D(Basis(Vector3.UP, turn), p)
	it.home = it.global_transform
	it.linear_velocity = Vector3.ZERO
	it.reset_physics_interpolation()


func on_it(what: Array) -> int:
	return what.filter(func(o: Item) -> bool: return is_instance_valid(o) and (o.inside == tray or o.inside == null and Heap.lies_on(o, tray))).size()


func _push_onto_it() -> void:
	await lay()
	k.my_cook().place = Vector2(0.0, -1.10)
	var s := await chop()
	await click(tray.global_transform * Vector3(0, 0.02, 0))
	await wait(3.0)
	check("the knife clicks on the tray: all that was cut lies on it", on_it(s) >= s.size() - 1, "%d of %d" % [on_it(s), s.size()])
	check("nothing beside it", s.filter(func(o: Item) -> bool: return o.global_position.y < 0.9).is_empty())
	await click(tray.global_transform * Vector3(0.1, 0.02, 0.1))
	await wait(1.5)
	check("a second click on them takes them up again", f.hand().held.cargo.size() + on_it(s) >= s.size() - 1 and f.hand().held.cargo.size() > 4, f.hand().held.cargo.size())


func full() -> Array:
	await lay()
	var rest := thing("knife").global_transform
	k.my_cook().place = Vector2(0.0, -1.10)
	var s := await chop()
	await click(tray.global_transform * Vector3(0, 0.02, 0))
	await wait(3.0)
	k.release(f.hand())
	thing("knife").global_transform = rest                      # it fell onto the end of the tray now and then, and the next click took the knife instead
	thing("knife").linear_velocity = Vector3.ZERO
	await wait(0.6)
	return s


## takes hold of the tray at the end that is nearer
func lift() -> void:
	await click(tray.global_transform * Vector3(0.236, 0.05, 0))
	await wait(0.7)


func _click_and_carry() -> void:
	var s := await full()
	var n := on_it(s)
	await lift()
	check("both hands have it", f.hand().held == tray and f.other().held == tray, f.job)
	square()
	check("with all of it", tray.cargo.size() >= n, "%d of %d" % [tray.cargo.size(), n])
	k.my_cook().place = Vector2(0.1, -1.5)
	for i in 2:
		f.walk = Vector2(1, -0.4) * (1 if i else -1)
		f.sprint = true
		await wait(0.7)
	f.walk = Vector2.ZERO
	f.sprint = false
	check("nothing falls off when one runs", tray.cargo.size() >= n, tray.cargo.size())
	square()
	wrists("carrying and running")
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.6)
	await click(pot.global_position + Vector3.UP * 0.1)
	await wait(4.0)
	check("one click and everything is in the pot", inside(s, pot) >= n and not tray.cargo.any(func(o: Item) -> bool: return o is Food), "%d of %d, left %d" % [inside(s, pot), n, tray.cargo.size()])
	for o: Item in s:
		if is_instance_valid(o) and k.vessel_at(o.global_position, o) != pot:
			print("  outside: %v from the pot, inside %s" % [o.global_position - pot.global_position, o.inside])
	check("the tray is still in both hands, level", f.hand().held == tray and tray.global_basis.y.y > 0.98)
	wrists("tipping into the low pot")
	await click(Vector3(0.56, 1.0, -0.50))
	await wait(1.0)
	wrists("putting it down")
	check("and is put down", tray.holders.is_empty() and tray.global_position.y > 0.95 and tray.global_position.y < 1.2, tray.global_position)


## held with both hands it lies straight before the cook, the right hand at the right
func square() -> void:
	var c := k.my_cook()
	var line := c.hands[0].shown.origin - c.hands[1].shown.origin
	var way := c.facing().inverse() * line
	check("it lies straight before the cook, each hand at its own side", absf(way.z) < 0.12 and way.x > 0.3, "%v, right at %v, left at %v" % [way, c.hands[0].use.origin, c.hands[1].use.origin])


func _by_hand() -> void:
	await lay()
	var s := await chop()
	k.release(f.hand())
	await wait(0.6)
	var pile: Array = s.filter(func(o: Item) -> bool: return heap.loose(o))
	await click(pile[pile.size() / 2].global_position)
	await wait(2.0)
	var h := f.hand().held
	var n := 1 + h.cargo.size() if h else 0
	check("a hand full of slices", n > 3, n)
	await click(tray.global_transform * Vector3(-0.08, 0.02, 0.0))
	await wait(1.8)
	check("goes onto the tray at once", on_it(s) >= n and f.hand().held == null, "%d of %d" % [on_it(s), n])


func _board_onto_it() -> void:
	await lay()
	var s := await chop()
	k.release(f.hand())
	await wait(0.6)
	var board := thing("board")
	await click(board.global_transform * Vector3(0, 0.018, 0.31))
	await wait(0.8)
	var n := board.cargo.size()
	check("the board is up with all of it", f.hand().held == board and n > 4, n)
	await click(tray.global_transform * Vector3(0, 0.02, 0))
	await wait(4.0)
	check("tipped onto the tray", board.cargo.is_empty() and on_it(s) >= n - 2, "%d of %d, left %d" % [on_it(s), n, board.cargo.size()])


func _hold_and_stop() -> void:
	var s := await full()
	await lift()
	var n := tray.cargo.size()
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.5)
	await look(pot.global_position + Vector3.UP * 0.1)
	f.grip = true
	var t := 0.0
	while tray.cargo.size() > n * 0.6 and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	f.grip = false
	await wait(1.5)
	check("let go half way: the rest stays", tray.cargo.size() > 1 and tray.cargo.size() < n and s.size() > 0, "%d of %d" % [tray.cargo.size(), n])


func _bowls() -> void:
	await lay()
	var b: Array[Item] = []
	for i in 4:
		var w: Item = k.make("bowl", k.new_id(), tray.global_transform * Transform3D(Basis(), Vector3(-0.089 + 0.178 * (i % 2), 0.018, -0.087 + 0.174 * (i / 2))))
		b.append(w)
	await wait(0.5)
	k.my_cook().place = Vector2(0.56, -1.15)                 # from the side the handle hides behind a bowl
	await wait(0.3)
	await lift()
	check("four bowls ride on it", b.all(func(o: Item) -> bool: return o.inside == tray), tray.cargo.size())
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.5)
	await click(pot.global_position + Vector3.UP * 0.1)
	await wait(1.5)
	check("and no click pours bowls into a pot", b.all(func(o: Item) -> bool: return o.inside == tray or Heap.lies_on(o, tray)), f.job)
	if f.hand().held:
		k.release(f.other())
		k.release(f.hand())
	for o in b:
		k.remove_item(o.id)


## it lies with a short end to the cook: hands at both long sides, no arm goes round it
func _end_on() -> void:
	await lay()
	put(tray, Vector3(0.56, 1.002, -0.46), PI / 2)
	k.my_cook().place = Vector2(0.56, -1.15)
	k.my_cook().yaw = k.my_cook().table_yaw()
	f.look = Vector2.ZERO
	await wait(0.4)
	await click(tray.global_transform * Vector3(0.0, 0.02, 0.183))
	await wait(0.7)
	check("taken end on", f.hand().held == tray and f.other().held == tray)
	var x := k.my_cook().facing().x
	var a := f.hand().use.origin
	var o := f.other().use.origin
	var askew := absf(wrapf(k.my_cook().yaw - k.my_cook().table_yaw(), -PI, PI)) > 0.6      # it looks across the corner of the tray: then one pair of sides is as near as the other
	check("at its long sides", absf(a.z) > 0.12 and absf(o.z) > 0.12 or askew and absf(a.x) > 0.2 and absf(o.x) > 0.2, "%v %v" % [a, o])
	check("each hand on its own side", (tray.global_basis * (a - o)).dot(x) * f.hand().side > 0.2)
	square()


func _by_a_finger() -> void:
	await lay()
	var s := await chop()
	await look(tray.global_position)
	await tap(tray.global_transform * Vector3(0, 0.02, 0))
	await wait(3.0)
	check("a tap on the tray does it too", on_it(s) >= s.size() - 1, "%d of %d" % [on_it(s), s.size()])


## at the bench: the tray stands beside the pot, and the knife fetches what is on it. A hand too
func _set_down_and_take() -> void:
	var s := await full()
	var n := on_it(s)
	await click(thing("knife").global_position)
	await wait(0.8)
	await click(pot.global_position + Vector3.UP * 0.1)
	await wait(3.5)
	check("a click on the pot with the knife fetches it from the tray", inside(s, pot) >= n - 2, "%d of %d" % [inside(s, pot), n])


## the cook stands before this pot, looking at it: on the side of the big one that looks to the counter, wherever the camp has it
func before(v: Item, off: Vector2) -> void:
	var c := v.global_position
	var turned := c.z < -2.0          # behind the counter, so its near side is the other one
	k.my_cook().place = Vector2(c.x, c.z) + (-off if turned else off)
	k.my_cook().yaw = 0.0 if turned else PI


## the big pot over the fire, where all of this is for
func _tripod() -> void:
	await _over_the_fire(Vector2(0.56, -1.15))


## how much room there is between the ladle and the hands, the wrists and the tray's edges
func _off_the_ladle(ladle: Item) -> Array:
	var inv := ladle.global_transform.affine_inverse()
	var best := [INF, ""]
	for h in k.my_cook().hands:
		var wrist := h.shown * Hand.WRIST
		var way := h.elbow - wrist
		var points := [[h.shown * Vector3(0, 0, -0.05), 0.035, "fingers"], [h.shown.origin, 0.035, "palm"], [wrist, 0.040, "wrist"]]
		for q: float in [0.25, 0.5, 0.75, 1.0]:                   # the sleeve as it is, not as if the wrist were straight
			points.append([wrist + way * q, 0.050, "forearm %.2f" % q])
		points.append([h.elbow.lerp(k.my_cook().shoulder(h.side), 0.35), 0.050, "upper arm"])
		for p: Array in points:
			var d: float = ShapeMath.distance(ladle.card.solid, inv * (p[0] as Vector3)) - float(p[1])
			if d < best[0]:
				best = [d, "%s %s" % [h.name, p[2]]]
	for q: float in [-0.09, 0.0, 0.09]:
		for x: float in [-0.236, 0.236]:
			var d := ShapeMath.distance(ladle.card.solid, inv * (tray.global_transform * Vector3(x, 0.044, q))) - 0.0135
			if d < best[0]:
				best = [d, "tray"]
	return best


## the same, but the tray was taken at its long sides
## a sleeve or the tray, more than a finger deep
func _in_a_pole() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	for h in k.my_cook().hands:
		var w: Vector3 = h.shown * Hand.WRIST
		for part: Array in [[w.lerp(h.elbow, 0.15), h.elbow], [h.elbow, h.elbow.lerp(k.my_cook().shoulder(h.side), 0.8)]]:
			var c := CapsuleShape3D.new()
			c.radius = 0.035
			c.height = (part[0] as Vector3).distance_to(part[1]) + 0.07
			var y := (part[1] - part[0] as Vector3).normalized()
			var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
			q.shape = c
			q.transform = Transform3D(Basis(x, y, x.cross(y)), (part[0] + part[1] as Vector3) * 0.5)
			if not tray.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				return true
	var b := BoxShape3D.new()
	b.size = Vector3(0.35, 0.01, 0.35)
	q.shape = b
	q.transform = tray.global_transform.orthonormalized() * Transform3D(Basis(), Vector3(0, 0.01, 0))
	return not tray.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## how far tray, sleeves or hands are in the handle the pot hangs from, in its chain or in its rim, metres. Less than nothing: so far away
func _in_the_bow(big: Item) -> Array:
	var deep := [-1.0, ""]
	var bars: Array = big.card.solid.slice(1).map(func(b: Dictionary) -> Array: return [big.global_transform * (b.bar as Vector3), big.global_transform * (b.to as Vector3), float(b.r)])
	var over: Vector3 = big.global_transform * (big.card.solid[2].to as Vector3)
	bars.append([over, over + Vector3.UP * 0.5, 0.012])
	var brim: Array = big.card.solid[0].wall[-1]
	for h in k.my_cook().hands:                                 # palm, wrist and sleeve over its rim
		var line := [h.shown * Vector3(0, 0, -0.05), h.shown * Hand.WRIST, h.elbow]
		for i in 21:
			var on: Vector3 = (line[0] as Vector3).lerp(line[1], i / 5.0) if i < 5 else (line[1] as Vector3).lerp(line[2], (i - 5) / 15.0)
			var p: Vector3 = big.global_transform.affine_inverse() * on
			var d: float = 0.007 + (0.020 if i < 5 else 0.045) - Vector2(Vector2(p.x, p.z).length() - float(brim[0]), p.y - float(brim[1]) + 0.007).length()
			if d > deep[0]:
				deep = [d, "%s over the rim %d" % [h.name, i]]
	for b: Array in bars:
		for h in k.my_cook().hands:
			var w: Vector3 = h.shown * Hand.WRIST
			for part: Array in [["hand", h.shown * Vector3(0, 0, -0.07), h.shown * Vector3(0, 0, 0.03), 0.022], ["forearm", w, h.elbow, 0.045], ["upper arm", h.elbow, h.elbow.lerp(k.my_cook().shoulder(h.side), 0.8), 0.045]]:
				var c := Geometry3D.get_closest_points_between_segments(part[1], part[2], b[0], b[1])
				var d: float = b[2] + part[3] - c[0].distance_to(c[1])
				if d > deep[0]:
					deep = [d, "%s %s" % [h.name, part[0]]]
		var inv := tray.global_transform.affine_inverse()
		for i in 41:                                            # the board as a flat box, its handles left out
			var p: Vector3 = inv * (b[0] as Vector3).lerp(b[1], i / 40.0)
			var out := Vector3(maxf(0.0, absf(p.x) - 0.190), maxf(0.0, absf(p.y - 0.012) - 0.012), maxf(0.0, absf(p.z) - 0.190))
			var d := float(b[2]) - out.length()
			if d > deep[0]:
				deep = [d, "tray"]
	return deep


func _tripod_end_on() -> void:
	await _over_the_fire(Vector2.ZERO)


func _over_the_fire(from: Vector2) -> void:
	var s := await full()
	var n := on_it(s)
	if from == Vector2.ZERO:
		k.my_cook().place = Vector2(-0.35, -0.95)
	else:
		k.my_cook().place = from
	await wait(0.3)
	await lift()
	var held_at := [f.hand().use.origin, f.other().use.origin]
	print("  held at %v and %v, %s and %s, over %s, job %s" % [f.hand().use.origin, f.other().use.origin, f.hand().held, f.other().held, f.over, f.job])
	_bent.clear()                                             # what came before is another check
	var big: Item = k.of("cauldron")[0]
	var c := big.global_position
	before(big, Vector2(-0.15, -0.80))
	await wait(0.8)
	await look(c + Vector3.UP * 0.30)
	check("nothing falls in before the click", on_it(s) == n and inside(s, big) == 0, [on_it(s), inside(s, big)])
	wrists("on the way")
	trace = OS.has_environment("TRACE")
	var ladle: Item = null
	for o: Item in k.of("ladle") + k.of("big_ladle"):
		if ladle == null or o.global_position.distance_to(c) < ladle.global_position.distance_to(c):
			ladle = o
	var room := INF
	var when := ""
	var poles := 0
	var bow := 0
	var worst := [-1.0, ""]
	var rooms := []
	var back := -INF                                          # so far behind your eyes a hand gets
	await look(c + Vector3.UP * 0.30)
	for i in 330:                                             # all the way: over to the pot, tipping, and while it is held again
		if i in [60, 64]:
			f.grip = i == 60
		await get_tree().physics_frame
		var now := _off_the_ladle(ladle)
		poles += int(_in_a_pole())
		rooms.append(now[0])
		back = maxf(back, _behind_you())
		var handle := _in_the_bow(big)
		bow += int(handle[0] > 0.0)
		if handle[0] > worst[0]:
			worst = [handle[0], "%s, frame %d, %s" % [handle[1], i, f.job]]
		if OS.has_environment("TRACE") and i % 5 == 0:
			print("T %d %.3f %s tilt %.2f at %.2v R %.2v way %.2v aside %d food %d job %s at %.1v" % [i, now[0], now[1], tray.global_basis.y.angle_to(Vector3.UP), tray.global_position, f.hand().shown.origin, f.hand().shown.basis.z, f._rests[f.hand().number].aside, on_it(s), f.job, f._hit.get("position", Vector3.ZERO)])
		if now[0] < room:
			room = now[0]
			when = "%s, frame %d, %s" % [now[1], i, f.job]
	trace = false
	wrists("over the fire")
	rooms.sort()
	check("neither a hand nor the tray is in the ladle", rooms[5] > -0.005 and room > -0.035, "%.3f %s, but for five pictures %.3f" % [room, when, rooms[5]])      # a sleeve may brush it while the tray comes level again
	check("nor in one of the tripod's poles", poles < 12, "%d of 330 pictures" % poles)      # it brushes them on its way in and out: there is hardly more room than that
	check("nor in the pot's handle, its chain or its rim", bow < 4, "%d of 330 pictures, %.3f %s" % [bow, worst[0], worst[1]])
	for i in 110:                                             # and away with it
		if i < 50:
			k.my_cook().place += Vector2(k.my_cook().facing().z.x, k.my_cook().facing().z.z) * 0.02
		await get_tree().physics_frame
		back = maxf(back, _behind_you())
	wrists("and away from there")
	check("no hand gets behind you", back < 0.32, "%.2f" % back)
	check("away from the pot it is held as before", tray.holders.size() == 2 and f.hand().use.origin.distance_to(held_at[0]) < 0.02 and f.other().use.origin.distance_to(held_at[1]) < 0.02, [f.hand().use.origin, f.other().use.origin, held_at])
	check("into the pot on the tripod with one click", inside(s, big) >= n and not tray.cargo.any(func(o: Item) -> bool: return o is Food), "%d of %d, left %d, %s" % [inside(s, big), n, tray.cargo.size(), f.job])


func _behind_you() -> float:
	var c := k.my_cook()
	return c.hands.map(func(h: Hand) -> float: return (c.facing().inverse() * (h.shown.origin - c.head)).z if h.held == tray else -INF).max()


## a knife that lies on it doesn't go into the soup with the carrots
func _knife_stays() -> void:
	var s := await full()
	var n := on_it(s)
	var knife := thing("knife")
	var lay_ := knife.home
	put(knife, tray.global_transform * Vector3(0.0, 0.06, -0.02), PI / 2)
	knife.home = lay_
	await wait(0.6)
	await lift()
	for o in s:
		if is_instance_valid(o) and o.inside != tray:
			print("  not taken along: %v" % (tray.global_transform.affine_inverse() * o.global_position))
	check("the knife comes along", knife.inside == tray)
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.6)
	await click(pot.global_position + Vector3.UP * 0.1)
	await wait(4.0)
	check("the food is in the pot, the knife still on the tray", inside(s, pot) >= n - 1 and knife.inside == tray, "%d of %d, %s" % [inside(s, pot), n, tray.cargo.size()])
	check("and lies flat on the wood", absf((tray.global_basis.y).dot(knife.global_basis * (knife.home.basis.inverse() * Vector3.UP))) > 0.99 and (tray.global_transform.affine_inverse() * knife.global_position).y < 0.05, tray.global_transform.affine_inverse() * knife.global_position)
	check("and that is over", f.job != "tip" and f.state != f.WORK, f.job)


## a click with nothing on it lays it down on this side of the pot, and it never goes through the pot
func _empty_over_a_pot() -> void:
	await lay()
	await lift()
	for v: Item in [k.of("cauldron")[0], pot]:
		if v == pot:
			await lift()
		var c := v.global_position
		before(v, Vector2(-0.15, -0.80))
		await wait(0.8)
		await look(Vector3(c.x, k.rim_of(v) - 0.05, c.z))
		f.grip = true
		var worst := INF
		for i in 60:
			if i == 6:
				f.grip = false
			await get_tree().physics_frame
			var q := tray.global_transform.affine_inverse() * Vector3(c.x, tray.global_position.y, c.z)
			if tray.global_position.y < k.rim_of(v) - 0.02 and tray.global_position.y > c.y - 0.05:
				worst = minf(worst, Vector2(maxf(0.0, absf(q.x) - 0.236), maxf(0.0, absf(q.z) - 0.19)).length() - v.round_part())
		check("an empty tray over the %s goes down beside it" % v.kind, f.hand().held == null and worst > -0.02, [f.job, worst, tray.global_position, c])


## the stand beside the tripod: a click on the pot with an empty tray sets it down there, and a full one goes there where one points
func _stand() -> void:
	var s := await full()
	var n := on_it(s)
	await lift()
	var big: Item = k.of("cauldron")[0]
	var c := big.global_position
	var t: TrayStand = null
	for o: Node in get_tree().root.find_children("*", "TrayStand", true, false):
		if Vector2(c.x, c.z).distance_to((o as TrayStand).at) < 1.4:          # the camp has one there
			t = o
	if t == null:
		t = k.get_node("Trays").stand(Vector2(c.x, c.z) + Vector2(0.95, -0.46) * (-1.0 if c.z < -2.0 else 1.0), PI / 2)      # at the left hand of who cooks there
	before(big, Vector2(0, -0.86))
	await wait(0.6)
	await click(Vector3(t.at.x, t.top, t.at.y))
	await wait(1.0)
	var p := tray.global_position
	check("a full tray stands on it", f.hand().held == null and absf(p.y - t.top) < 0.01 and t.gap(Vector2(p.x, p.z)) <= 0.0 and on_it(s) >= n, [p, on_it(s)])
	await click(tray.global_transform * Vector3(0, 0.02, -0.18))
	await wait(0.7)
	check("and is taken up again", f.hand().held == tray, f.job)
	await click(c + Vector3.UP * 0.30)
	await wait(4.5)
	await click(c + Vector3.UP * 0.30)
	await wait(1.2)
	p = tray.global_position
	check("tipped out, the next click on the pot sets it down there", f.hand().held == null and absf(p.y - t.top) < 0.01, [p, f.job])


## the pantry basket empties onto it, all of it with one click
func _basket() -> void:
	await lay()
	var g: Gather = k.get_node("Gather")
	k.my_cook().place = Vector2(0.40, -1.15)
	var b := g.trugs()[0]
	b.wear(k.me())
	for i in 9:
		g.act("stock", [b.id, ["onion", "carrot", "tomato"][i % 3], i, PackedByteArray()])
		await wait(0.15)
	await wait(1.0)
	var n := b.things.size()
	check("nine things in the basket", n == 9, n)
	var had := k.items.duplicate()
	await click(tray.global_transform * Vector3(0, 0.02, 0))
	await wait(3.5)
	var out := k.items.filter(func(o: Item) -> bool: return not o in had)
	check("one click empties it onto the tray", b.things.is_empty() and on_it(out) >= n - 2, "%d of %d on it" % [on_it(out), out.size()])
	check("and the rest lies on the table", out.all(func(o: Item) -> bool: return o.global_position.y > 0.95))


# ---------------------------------------------------------------- the hands, every frame

var _bent := {}                              # hand -> [seconds bent too far, the worst]
var trace := false


func _process(dt: float) -> void:
	if tray == null or not is_instance_valid(tray) or tray.holders.is_empty() or k == null or k.my_cook() == null:
		return
	var c := k.my_cook()
	for h in c.hands:
		if h.held != tray:
			continue
		var b: Array = _bent.get_or_add(h.number, [0.0, 0.0])
		var bend := rad_to_deg(h.shown.basis.z.angle_to(c.facing() * h._go))
		b[0] = b[0] + dt if bend > 70.0 else 0.0
		if b[0] > 0.3 or bend <= 70.0:                          # it may on the way from one hold to another
			b[1] = maxf(b[1], bend)
		if trace and Engine.get_process_frames() % 6 == 0:
			var i := c.facing().inverse()
			print("  %s bend %.0f grab %.2f thumb %.0f fist %s wrist %.2v arm %.2v at %.2v" % [h.name, bend, h._grab, h._thumb, not h._bar.is_empty(), i * h.shown.basis.z, h._go, i * (h.shown.origin - c.head)])


func wrists(when: String) -> void:
	var w := _bent.values().map(func(b: Array) -> float: return snappedf(b[1], 1.0))
	check("no wrist is bent too far " + when, w.all(func(x: float) -> bool: return x <= 70.0), w)
	_bent.clear()
