extends "res://tests/sweeping.gd"
## The tray: cut food goes onto it in one go, the left hand carries it, and the right one takes things off it one by one:
##   godot --headless --fixed-fps 60 res://tests/tray.tscn [-- _name of a check ...]
## The tray is laid beside the board on the cart for this, where the bowls and the first pot are cleared away.

var tray: Item
var pot: Item
var _carrot := Transform3D()        # where the one that gets cut lies, on the board


func _all() -> Array:
	return [_push_onto_it, _one_hand, _one_by_one, _keep_pressing, _take_one, _taste, _fill_it, _gather_more, _by_hand, _board_onto_it, _bowls, _any_side, _by_a_finger, _finger_adds, _set_down_and_take, _salt_and_stir, _tripod, _tripod_right, _tripod_left, _tools_ride, _empty_over_a_pot, _stand, _basket]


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
	var carrot := thing("carrot")                              # with the bowls it goes onto the tray now and then, and belongs there from then on
	if _carrot == Transform3D():
		_carrot = carrot.home
	put(carrot, _carrot.origin)
	carrot.global_transform = _carrot
	carrot.home = _carrot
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
	return what.filter(func(o: Item) -> bool: return is_instance_valid(o) and o.holders.is_empty() and (o.inside == tray or o.inside == null and Heap.lies_on(o, tray))).size()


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
	for o in k.items:                                           # what is left of the carrot itself may be thin enough to come along
		if o is Food and not o in s and on_it([o]) == 1:
			s.append(o)
	return s


func _by_hand() -> void:
	await lay()
	var rest := thing("knife").global_transform
	var s := await chop()
	k.release(f.hand())
	thing("knife").global_transform = rest                      # else it falls onto the slices now and then, and the click takes the knife
	thing("knife").linear_velocity = Vector3.ZERO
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


## takes hold of the tray at the end that is nearer
func lift() -> void:
	var c := Vector3(k.my_cook().place.x, 0, k.my_cook().place.y)
	var a := tray.global_transform * Vector3(0.236, 0.05, 0)
	var b := tray.global_transform * Vector3(-0.236, 0.05, 0)
	await click(a if Vector2(a.x - c.x, a.z - c.z).length() < Vector2(b.x - c.x, b.z - c.z).length() else b)
	await wait(0.7)


## the cook's right hand
func right() -> Hand:
	return k.my_cook().hands[0]


func in_left(when: String) -> void:
	check("the left hand has it alone, " + when, k.my_cook().hands[1].held == tray and right().held != tray and tray.holders.size() == 1 and tray.global_basis.y.y > 0.97, [k.my_cook().hands[1].held, right().held, tray.global_basis.y.y])


## a click on something that lies on the tray in the left hand
func click_on(o: Item) -> void:
	for i in 24:
		f.look_to(o.global_position)
		await get_tree().process_frame
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.02)


## with a full tray before the first pot. Its pieces
func up() -> Array:
	var s := await full()
	await lift()
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.6)
	return s


func over_pot(v: Item = pot) -> Vector3:
	return Vector3(v.global_position.x, k.rim_of(v) - 0.05, v.global_position.z)


func _one_hand() -> void:
	var s := await full()
	var n := on_it(s)
	k.my_cook().place = Vector2(0.56, -1.15)                 # whichever hand is nearer
	await wait(0.2)
	await lift()
	in_left("taken")
	check("with all of it", tray.cargo.size() >= n and n > 5, "%d of %d" % [tray.cargo.size(), n])
	k.my_cook().place = Vector2(0.1, -1.5)
	for i in 2:
		f.walk = Vector2(1, -0.4) * (1 if i else -1)
		f.sprint = true
		await wait(0.7)
	f.walk = Vector2.ZERO
	f.sprint = false
	check("nothing falls off when one runs", tray.cargo.size() >= n, tray.cargo.size())
	in_left("after running")
	wrists("carrying and running")
	f.swap = true
	await wait(0.6)
	in_left("after the key that changes hands")
	k.my_cook().place = Vector2(0.56, -1.15)
	await wait(0.6)
	await click(Vector3(0.50, 1.0, -0.50))
	await wait(1.0)
	wrists("putting it down")
	check("and is put down", tray.holders.is_empty() and tray.global_position.y > 0.95 and tray.global_position.y < 1.2, tray.global_position)
	check("with all of it", on_it(s) >= n, "%d of %d" % [on_it(s), n])


## "i just want to put stuff one by one"
func _one_by_one() -> void:
	var s := await up()
	var n := on_it(s)
	for i in 3:
		await click(over_pot())
		await wait(1.2)
		check("click %d on the pot: %d in it, and no more" % [i + 1, i + 1], inside(s, pot) == i + 1 and on_it(s) == n - i - 1, "%d in the pot, %d on the tray, %s" % [inside(s, pot), on_it(s), f.job])
		in_left("after click %d" % (i + 1))
	wrists("adding")


## as long as the button is down one after the other goes in, and it stops when you let go
func _keep_pressing() -> void:
	var s := await up()
	var n := on_it(s)
	await look(over_pot())
	f.grip = true
	await wait(2.6)
	f.grip = false
	await wait(1.0)
	var m := inside(s, pot)
	check("holding the button: one after the other", m >= 3 and m < n, "%d of %d in %.1f seconds" % [m, n, 2.6])
	await wait(1.2)
	check("let go, and it stops", inside(s, pot) == m and on_it(s) == n - m, "%d, %d on the tray" % [inside(s, pot), on_it(s)])
	in_left("then")
	await look(over_pot())
	f.grip = true
	await wait(8.0)
	check("to the last one", on_it(s) == 0, on_it(s))
	await wait(1.0)
	f.grip = false
	await wait(0.6)
	in_left("empty, with the button still down")


## a piece you point at, wherever you want it
func _take_one() -> void:
	var s := await up()
	var n := on_it(s)
	var o: Item = tray.cargo[tray.cargo.size() / 2]
	await click_on(o)
	await wait(0.8)
	var got := right().held
	check("the right hand has a piece off the tray", got in s and on_it(s) == n - 1 and got.cargo.is_empty(), [got, on_it(s), f.job])
	in_left("with a piece in the right one")
	await click(over_pot())
	await wait(1.2)
	check("into the pot with it", right().held == null and inside(s, pot) == 1, [right().held, inside(s, pot)])
	await click_on(tray.cargo[0])
	await wait(0.8)
	got = right().held
	var board := thing("board")
	await click(board.global_transform * Vector3(0.02, 0.02, -0.1))
	await wait(1.0)
	check("onto the board with the next one", got != null and got.holders.is_empty() and got.global_position.distance_to(board.global_position) < 0.35 and got.global_position.y > 1.0, [got, got.global_position if got else 0])
	in_left("then")
	await click(got.global_position)
	await wait(0.8)
	check("taken up again", right().held == got, right().held)
	await click_on(tray)
	await wait(1.0)
	check("and laid back onto the tray", right().held == null and got.inside == tray and tray.cargo.size() == n - 1, [right().held, got.inside, tray.cargo.size()])
	check("beside the others, not in them", (got.seat.origin.y) < 0.06, got.seat.origin)
	wrists("taking and laying back")


## "its like a chef add stuff then tasting then adding whats needed"
func _taste() -> void:
	var s := await up()
	var spoon: Item = k.of("tasting_spoon")[0] if k.of("tasting_spoon") else k.make("tasting_spoon", k.new_id(), Transform3D(Basis(), Vector3(-0.12, 1.01, -0.64)))
	put(spoon, Vector3(-0.12, 1.01, -0.64))
	for i in 2:
		await click(over_pot())
		await wait(1.2)
		f.done.erase("taste")
		await click_on(spoon)
		await wait(0.9)
		check("round %d: the spoon is in the right hand" % (i + 1), right().held == spoon and right().shown.origin.distance_to(spoon.drawn().origin) < 0.25 and right().shown.origin.distance_to(tray.global_position) > 0.2, [right().held, f.job, right().shown.origin, spoon.drawn().origin, tray.global_position])
		in_left("with the spoon")
		await click(over_pot())
		await wait(3.6)
		check("tasted", f.done.has("taste"), f.job)
		if i == 0:
			await click_on(tray)
			await wait(1.0)
			check("the spoon lies on the tray", spoon.inside == tray and right().held == null, [spoon.inside, right().held, f.job])
		else:
			await click(Vector3(-0.12, 1.01, -0.64))        # you have seen enough of what it tastes of
			await wait(0.3)
			await click(Vector3(-0.12, 1.01, -0.64))
			await wait(1.0)
			check("the spoon is put down", spoon.holders.is_empty() and right().held == null, [f.job])
		in_left("after tasting")
	await click(over_pot())
	await wait(1.2)
	check("three pieces in, one at a time", inside(s, pot) == 3, inside(s, pot))


## the right hand has a ladle and a salt cellar while the left one keeps the tray
func _salt_and_stir() -> void:
	var s := await up()
	var ladle: Item = k.of("ladle")[0]
	OnTable.ladle(k)
	await wait(0.3)
	put(ladle, ladle.global_position + Vector3(0.10, 0.01, -1.22))        # it lies at the far edge: to this one
	await wait(0.4)
	await click(ladle.global_transform * (ladle.card.grips[0].bar as Vector3).lerp(ladle.card.grips[0].to, 0.5))
	await wait(0.8)
	check("the ladle is in the right hand", right().held == ladle, [right().held, f.job])
	in_left("with the ladle")
	await look(over_pot())
	f.grip = true
	for i in 90:
		f.drag = Vector2(cos(i * 0.12), sin(i * 0.12)) * 0.02
		await get_tree().process_frame
	check("it stirs", f.state == f.STIR, [f.state, f.job])
	f.grip = false
	await wait(0.8)
	in_left("stirring")
	await click(Vector3(-0.12, 1.0, -0.64))
	await wait(1.0)
	check("the ladle lies on the table", ladle.holders.is_empty(), [f.job])
	var salt: Item = k.of("salt_cellar")[0]
	put(salt, Vector3(-0.12, 1.01, -0.40))
	await wait(0.3)
	await click(salt.global_position + Vector3.UP * 0.02)
	await wait(0.8)
	check("the salt is in the right hand", right().held == salt, [right().held, f.job])
	await look(over_pot())
	check("it can be strewn into the pot", f.job == "strew", f.job)
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(0.5)
	in_left("strewing")
	await click(Vector3(-0.12, 1.0, -0.64))
	await wait(1.0)
	check("the salt is put down", salt.holders.is_empty(), [f.job])
	await click(over_pot())
	await wait(1.2)
	check("and the next slice goes in", inside(s, pot) == 1, [inside(s, pot), f.job])
	wrists("salting and stirring")


## cut while the tray is in the left hand, and sweep it onto that
func _fill_it() -> void:
	await lay()
	await lift()
	in_left("empty")
	k.my_cook().place = Vector2(-0.2, -1.10)
	await wait(0.5)
	var s := await chop()
	in_left("with the knife at work")
	await click_on(tray)
	await wait(3.5)
	check("the knife clicks on the tray in your hand: all that was cut lies on it", on_it(s) >= s.size() - 1 and s.size() > 5, "%d of %d, %s" % [on_it(s), s.size(), f.job])
	check("nothing beside it", s.filter(func(o: Item) -> bool: return o.global_position.y < 0.5).is_empty())
	in_left("filled")
	wrists("filling it")
	for o: Item in tray.cargo:
		if (tray.global_transform.affine_inverse() * o.global_position).y > 0.10 or absf(o.seat.origin.x) > 0.24 or absf(o.seat.origin.z) > 0.19:
			check("flat on the wood", false, o.seat.origin)


## a handful at once, for who wants that
func _gather_more() -> void:
	var s := await up()
	var n := on_it(s)
	var o: Item = tray.cargo[tray.cargo.size() / 2]
	for i in 24:
		f.look_to(o.global_position)
		await get_tree().process_frame
	f.grip = true
	await wait(2.0)
	f.grip = false
	await wait(0.8)
	var h := right().held
	check("keep pressing on the tray: a handful", h != null and h.cargo.size() >= 2 and h.cargo.size() < n - 1, h.cargo.size() if h else -1)
	in_left("with a handful in the right one")
	if h == null:
		return
	var m := h.cargo.size() + 1
	await click(over_pot())
	await wait(2.0)
	check("and that goes in at once", inside(s, pot) == m and right().held == null, "%d of %d" % [inside(s, pot), m])


func _bowls() -> void:
	await lay()
	var b: Array[Item] = []
	for i in 4:
		var w: Item = k.make("bowl", k.new_id(), tray.global_transform * Transform3D(Basis(), Vector3(-0.089 + 0.178 * (i % 2), 0.018, -0.087 + 0.174 * (i / 2))))
		b.append(w)
	var c := thing("carrot")
	put(c, b[0].global_transform * Vector3(0, 0.02, 0))
	await wait(0.8)
	k.my_cook().place = Vector2(0.56, -1.15)                 # from the side the handle hides behind a bowl
	await wait(0.3)
	await lift()
	check("four bowls ride on it", b.all(func(o: Item) -> bool: return o.inside == tray), tray.cargo.size())
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.5)
	await click(over_pot())
	await wait(1.2)
	check("and no click pours bowls into a pot: the tray is put down beside it", tray.holders.is_empty() and b.all(func(o: Item) -> bool: return Heap.lies_on(o, tray)), f.job)
	await lift()
	in_left("taken up again")
	f.look = Vector2.ZERO
	for i in 24:                                              # its rim: in its middle lies the carrot
		f.look_to(b[0].global_transform * Vector3(-0.055, 0.045, 0))
		await get_tree().process_frame
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(0.9)
	check("one bowl is taken off it, with what is in it", right().held == b[0] and c.inside == b[0] and tray.cargo.size() == 3, [right().held, c.inside, tray.cargo.size()])
	await click(Vector3(-0.20, 1.0, -0.66))
	await wait(1.0)
	check("and served", b[0].holders.is_empty() and b[0].inside == null and b[0].global_position.y > 0.95, b[0].global_position)
	in_left("then")
	for o in b:
		if o.holders.is_empty():
			k.remove_item(o.id)


## however it lies there and wherever you stand, the arm comes from your side
func _any_side() -> void:
	for turn: float in [0.0, PI / 2, PI, -PI / 2]:
		await lay()
		put(tray, Vector3(0.56, 1.002, -0.46), turn)
		k.my_cook().place = Vector2(0.45, -1.15)
		k.my_cook().yaw = k.my_cook().table_yaw()
		await wait(0.4)
		await click(tray.global_position + Vector3(0, 0.02, -0.14))
		await wait(0.7)
		in_left("turned %d" % roundi(rad_to_deg(turn)))
		var h := k.my_cook().hands[1]
		var arm := k.my_cook().facing().inverse() * (h.shown * Hand.WRIST - tray.global_position)
		check("the arm comes from your side", arm.z > 0.05 and absf(arm.x) < 0.15, arm)
		wrists("turned %d" % roundi(rad_to_deg(turn)))
		k.release(h)
		await wait(0.3)


func _finger_adds() -> void:
	var s := await up()
	var n := on_it(s)
	await look(over_pot())
	for i in 2:
		await tap(over_pot())
		await wait(1.3)
		check("tap %d on the pot: one more in it" % (i + 1), inside(s, pot) == i + 1, "%d, %s" % [inside(s, pot), f.job])
	var o: Item = tray.cargo[0]
	for i in 24:
		f.look_to(o.global_position)
		await get_tree().process_frame
	await tap(o.global_position)
	await wait(0.9)
	check("a tap on a piece takes it", right().held in s and on_it(s) == n - 3, [right().held, on_it(s), f.job])
	in_left("with a finger")


## the big pot over the fire, where all of this is for
func _tripod() -> void:
	await _over_the_fire(0.0)


func _tripod_right() -> void:
	await _over_the_fire(0.6)


func _tripod_left() -> void:
	await _over_the_fire(-0.6)


## the cook comes to the big pot, so many radians round it from the front, and adds three pieces. No arm and no tray in poles, handle or pot
func _over_the_fire(round: float) -> void:
	var s := await full()
	var n := on_it(s)
	await lift()
	_bent.clear()                                             # what came before is another check
	var big: Item = k.of("cauldron")[0]
	before(big, Vector2(-0.15, -0.80).rotated(round))
	var c := k.my_cook()
	c.yaw = atan2(c.place.x - big.global_position.x, c.place.y - big.global_position.z)
	await wait(0.8)
	await look(over_pot(big))
	check("nothing falls in before the click", on_it(s) == n and inside(s, big) == 0, [on_it(s), inside(s, big), f.job])
	wrists("on the way")
	var poles := {}
	var bow := [-1.0, ""]
	for i in 330:
		if i % 80 in [20, 24] and i < 240:
			f.grip = i % 80 == 20
		await get_tree().physics_frame
		for what in _in_a_pole():
			poles[what] = poles.get(what, []) + [i]
		var now := _in_the_bow(big)
		if now[0] > bow[0]:
			bow = [now[0], "%s, picture %d, %s" % [now[1], i, f.job]]
	var at := "at %d degrees" % roundi(rad_to_deg(round))
	check("three clicks, three pieces in the pot on the tripod, " + at, inside(s, big) == 3 and on_it(s) == n - 3, [inside(s, big), on_it(s), f.job])
	check("nothing in the tripod's poles", poles.is_empty(), poles)
	check("nor in the pot's handle, its chain or its rim", bow[0] < 0.010, bow)
	wrists("over the fire")
	in_left("over the fire")


## what is in something that stands there, more than a finger deep: [names]
func _in_a_pole() -> Array:
	var out := []
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 1
	var world := tray.get_world_3d().direct_space_state
	for h in k.my_cook().hands:
		if h.held == null and h.mood == "":
			continue
		var w: Vector3 = h.shown * Hand.WRIST
		for part: Array in [["forearm", w.lerp(h.elbow, 0.15), h.elbow], ["upper arm", h.elbow, h.elbow.lerp(k.my_cook().shoulder(h.side), 0.8)]]:
			var c := CapsuleShape3D.new()
			c.radius = 0.035
			c.height = (part[1] as Vector3).distance_to(part[2]) + 0.07
			var y := (part[2] - part[1] as Vector3).normalized()
			var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
			q.shape = c
			q.transform = Transform3D(Basis(x, y, x.cross(y)), (part[1] + part[2] as Vector3) * 0.5)
			if not world.intersect_shape(q, 1).is_empty():
				out.append("%s %s" % [h.name, part[0]])
	var b := BoxShape3D.new()
	b.size = Vector3(0.44, 0.03, 0.34)
	q.shape = b
	q.transform = tray.global_transform.orthonormalized() * Transform3D(Basis(), Vector3(0, 0.02, 0))
	if not world.intersect_shape(q, 1).is_empty():
		out.append("tray")
	return out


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
	var inv := big.global_transform.affine_inverse() * tray.global_transform      # the tray's edge against the pot's round body
	for i in 40:
		var a := TAU * i / 40.0
		var p: Vector3 = inv * (Vector3(cos(a), 0, sin(a)) / maxf(absf(cos(a)) / 0.25, absf(sin(a)) / 0.19) + Vector3.UP * 0.02)
		if p.y < float(brim[1]) and p.y > 0.0:
			var d := float(brim[0]) - Vector2(p.x, p.z).length()
			if d > deep[0]:
				deep = [d, "tray in the pot"]
	return deep


## a knife that lies on it comes along, never goes into the soup, and the right hand can take it from there
func _tools_ride() -> void:
	var s := await full()
	var n := on_it(s)
	var knife := thing("knife")
	var lay_ := knife.home
	put(knife, tray.global_transform * Vector3(0.0, 0.06, -0.02), -PI / 2)            # its handle at the far end, where nobody lifts the tray
	knife.home = lay_
	await wait(0.6)
	await lift()
	check("the knife comes along", knife.inside == tray)
	k.my_cook().place = Vector2(0.0, -1.10)
	await wait(0.6)
	await look(over_pot())
	f.grip = true
	await wait(9.0)
	f.grip = false
	await wait(0.8)
	check("the food is in the pot, the knife still on the tray", inside(s, pot) >= n - 1 and knife.inside == tray, "%d of %d, %s" % [inside(s, pot), n, tray.cargo.size()])
	await click_on(knife)
	await wait(0.9)
	check("the right hand takes it off the tray", right().held == knife and tray.cargo.size() <= 1, [right().held, tray.cargo.size()])
	in_left("with the knife")
	f.back = true
	await wait(1.6)
	check("and the key for putting away brings it back to its place", right().held == null and knife.global_position.distance_to(lay_.origin) < 0.1, [right().held, knife.global_position, lay_.origin])
	in_left("then")


## a click with nothing on it lays it down on this side of the pot, and it never goes through the pot
## how thick a pot is at this height over its bottom: a round one is narrow down there
func _belly(v: Item, y: float) -> float:
	for s: Dictionary in v.card.solid:
		if s.has("wall"):
			for i in range(1, s.wall.size()):
				if y <= s.wall[i][1]:
					return remap(clampf(y, s.wall[i - 1][1], s.wall[i][1]), s.wall[i - 1][1], s.wall[i][1], s.wall[i - 1][0], s.wall[i][0])
	return v.round_part()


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
				worst = minf(worst, Vector2(maxf(0.0, absf(q.x) - 0.236), maxf(0.0, absf(q.z) - 0.19)).length() - _belly(v, tray.global_position.y - c.y))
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
	for o: Item in tray.cargo.duplicate():
		k.vanish(o)
	await click(c + Vector3.UP * 0.30)
	await wait(1.2)
	p = tray.global_position
	check("empty, a click on the pot sets it down there", f.hand().held == null and absf(p.y - t.top) < 0.01, [p, f.job])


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
	check("and the rest lies on the table", out.all(func(o: Item) -> bool: return o.global_position.y > 0.95), out.map(func(o: Item) -> Array: return [o.kind, o.global_position]))


# ---------------------------------------------------------------- the hands, every frame

var _bent := {}                              # hand -> [seconds bent too far, the worst]
var trace := false


func _process(dt: float) -> void:
	if tray == null or not is_instance_valid(tray) or tray.holders.is_empty() or k == null or k.my_cook() == null:
		return
	var c := k.my_cook()
	_touching(dt, c.hands[0])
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


var _in := 0.0                              # seconds the right hand, or what it carries, has been in the tray
var _deep := 0.0                            # and how deep at the worst, once that was no passing touch


## while it only carries something, or rests, the right hand has nothing to do with the tray and stays off it
func _touching(dt: float, h: Hand) -> void:
	if h.held == tray or k.my_cook().hands[1].held != tray or not f.state in [FlatHands.FREE, FlatHands.CARRY] or f.tray.pot:
		_in = 0.0
		return
	var inv := tray.global_transform.affine_inverse()
	var gap := ShapeMath.distance(tray.card.solid, inv * (h.shown * Hand.PALM)) - 0.025
	if h.held:
		gap = minf(gap, ShapeMath.distance(tray.card.solid, inv * (h.held.global_transform * h.held.shapes_middle())) - 0.006)
	_in = _in + dt if gap < 0.0 else 0.0
	if _in > 0.35:
		_deep = maxf(_deep, -gap)


func wrists(when: String) -> void:
	check("the right hand and what it carries stay off the tray " + when, _deep == 0.0, _deep)
	_deep = 0.0
	var w := _bent.values().map(func(b: Array) -> float: return snappedf(b[1], 1.0))
	check("no wrist is bent too far " + when, w.all(func(x: float) -> bool: return x <= 70.0), w)
	_bent.clear()
