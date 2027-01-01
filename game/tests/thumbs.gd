extends "res://tests/moving.gd"
## What fingers mean, on the real glass with real touches (input/touch.gd, input/errand.gd):   godot --headless --fixed-fps 60 res://tests/thumbs.tscn
## Parts alone: thumbs.tscn -- _swiping _far


## the cart as it is on the first day: a phone has only the endless mode, and that begins like this
func _early() -> void:
	get_window().size = Vector2i(1600, 720)
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	Saved.everything = false
	Saved.journey = false


## a thing with nothing beside it, on the free end of the table
func alone(kind: String, x := -0.75, z := 0.05, nth := 0) -> Item:
	var it := thing(kind, nth)
	if it.holders:
		k.release(it.holders[0])
	it.home = Transform3D(Basis(), Vector3(x, Kitchen.TOP + 0.03, z))
	if it.inside:
		it.inside.cargo.erase(it)
		it.inside = null
	it.settle()
	k.go_home(it)
	await wait(0.4)
	return it


func tests() -> Array[Callable]:
	return [_swiping, _tapping, _holding, _working, _to_the_end, _far, _rests, _fills, _ground, _button, _quickly, _stick, _breaks_off, _serving, _left_handed, _hints_once]


func _on() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	main.touch.forget()


func at(p: Vector3) -> Vector2:
	return _on_glass(p)


func tap(p: Vector2, secs := 0.07) -> void:
	_finger(0, p, 1)
	await wait(secs)
	_finger(0, p, -1)
	await wait(0.03)


func swipe(from: Vector2, to: Vector2, secs := 0.25, n := 0) -> void:
	_finger(n, from, 1)
	await _drag(n, from, to, secs)
	_finger(n, to, -1)


## until the cook has walked there and the hands have nothing to do any more
func _arrives(most := 8.0) -> float:
	var t := 0.0
	await wait(0.05)
	while t < most and (main.touch.errand.on or main.touch._press > 0 or f.state not in [FlatHands.FREE, FlatHands.CARRY]):
		await get_tree().process_frame
		t += 1.0 / 60
	await wait(0.15)
	return t


func until(what: Callable, most := 8.0) -> bool:
	var t := 0.0
	while t < most and not what.call():
		await get_tree().process_frame
		t += 1.0 / 60
	return what.call()


func _hands_empty() -> void:
	for h in c.hands:
		if h.held:
			k.release(h)
	k.tidy()
	await wait(0.5)


func _swiping() -> void:
	_on()
	for kind: String in ["pot", "onion", "knife", "bowl", "jug"]:
		var it := thing(kind)
		if kind == "onion":
			it = await alone(kind)
		await stand(it.global_position.x, -1.10, it.global_position)
		var was := it.global_position
		var yaw := c.yaw
		var p := at(it.global_position + Vector3.UP * 0.03)
		await swipe(p, p + Vector2(-260, 20), 0.25)
		await wait(0.3)
		check("a swipe over %s looks around" % kind, absf(angle_difference(yaw, c.yaw)) > 0.25, rad_to_deg(angle_difference(yaw, c.yaw)))
		check("  and nothing was touched", f.hand().held == null and it.global_position.distance_to(was) < 0.01 and f.state == FlatHands.FREE, [f.hand().held, f.state])
	var one := thing("carrot")
	await stand(one.global_position.x, -1.10, one.global_position)
	var turned := []
	for secs: float in [0.15, 0.8]:
		var yaw := c.yaw
		await swipe(Vector2(900, 200), Vector2(700, 200), secs)
		await wait(0.3)
		turned.append(absf(angle_difference(yaw, c.yaw)))
	check("a quick one turns further than a slow one", turned[0] > turned[1] * 1.15, turned.map(func(r: float) -> float: return rad_to_deg(r)))


func _tapping() -> void:
	_on()
	var o := await alone("carrot")
	await stand(o.global_position.x, -1.10, o.global_position)
	var yaw := c.yaw
	await tap(at(o.global_position))
	await _arrives()
	check("a tap takes a carrot", f.hand().held == o, f.hand().held)
	check("and the view stays", absf(angle_difference(yaw, c.yaw)) < 0.02, rad_to_deg(angle_difference(yaw, c.yaw)))
	var to := Vector3(-1.05, Kitchen.TOP, 0.05)
	await stand(-1.05, -1.10, to)
	await tap(at(to))
	await _arrives()
	check("a tap on the table puts it there", f.hand().held == null and Vector2(o.global_position.x - to.x, o.global_position.z - to.z).length() < 0.25, [f.hand().held, o.global_position])


func _holding() -> void:
	_on()
	var o := await alone("onion", 0.25, 0.10)
	await stand(o.global_position.x, -1.10, o.global_position)
	var p := at(o.global_position + Vector3.UP * 0.03)
	_finger(0, p, 1)
	await wait(0.35)
	check("held for a moment it is in the hand", f.hand().held == o or f.state == FlatHands.TAKING, [f.hand().held, f.state])
	await wait(0.3)
	var to := Vector3(o.global_position.x + 0.05, Kitchen.TOP, 0.30)
	await _drag(0, p, at(to), 0.5)
	await wait(0.2)
	_finger(0, at(to), -1)
	await _arrives()
	check("and it goes where the finger drags it", f.hand().held == null and Vector2(o.global_position.x - to.x, o.global_position.z - to.z).length() < 0.22, [f.hand().held, o.global_position - to])
	o = await alone("carrot")
	await stand(o.global_position.x, -1.10, o.global_position)
	await tap(at(o.global_position), 0.45)
	await _arrives()
	check("held and let go on the spot: it stays in the hand", f.hand().held == o, f.hand().held)


func _working() -> void:
	_on()
	var knife := thing("knife")
	await stand(knife.global_position.x, -1.10, knife.global_position)
	f.cook.kitchen.grab(f.hand(), knife, knife.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.4, -0.5), knife.global_transform))
	await wait(0.4)
	check("the knife is in the hand", f.hand().held == knife, f.hand().held)
	var board := thing("board")
	var o := thing("carrot")
	for it in k.items:                                       # the one that lies on the board already
		if it.kind == "carrot" and it.global_position.distance_to(board.global_position) < o.global_position.distance_to(board.global_position):
			o = it
	await stand(board.global_position.x, -1.10, o.global_position)
	await wait(0.3)
	var n := k.items.size()
	var yaw := c.yaw
	var p := at(o.global_position)
	_finger(0, p, 1)
	await wait(0.03)
	for i in 6:
		await _drag(0, p, p + Vector2(0, -110), 0.16)
		await _drag(0, p + Vector2(0, -110), p, 0.16)
	check("a swipe with the knife on a carrot is at work from its first moment", f.working(), [f.state, f.job, f._job.title() if f._job else ""])
	_finger(0, p, -1)
	await wait(0.8)
	check("and every stroke is a slice", k.items.size() >= n + 5, [n, k.items.size()])
	check("  that stays on the board", k.items.filter(func(i: Item) -> bool: return i is Food and i.root == o.root and i.global_position.distance_to(board.global_position) < 0.3).size() >= 6)
	check("without turning the head away", absf(angle_difference(yaw, c.yaw)) < 0.5, rad_to_deg(angle_difference(yaw, c.yaw)))


## up and down without looking how much is left: nothing may fly off into a bowl
func _to_the_end() -> void:
	_on()
	var board := thing("board")
	var o: Item
	for it in k.items:
		if it.kind == "carrot" and it.global_position.distance_to(board.global_position) < 0.25:
			o = it
	await stand(0.0, -1.06, board.global_position)
	var p := at(o.global_position + Vector3(-0.05, 0.01, 0.0))
	var away := false
	_finger(0, p, 1)
	await wait(1.1)
	check("a finger that rests on the carrot has the knife", f.hand().held != null and f.hand().held.kind == "knife", f.hand().held)
	var now := p
	for i in 20:
		for y: float in [62.0, -52.0]:
			var next := p + Vector2(4 * mini(i, 10), y)
			await _drag(0, now, next, 0.17)
			now = next
		away = away or f._job == null or f._job.title() == "sweep"
	_finger(0, p, -1)
	await wait(0.8)
	var all := k.items.filter(func(i: Item) -> bool: return i is Food and i.root == o.root)
	var gone := all.filter(func(i: Item) -> bool: return i.inside != null or absf(board.to_local(i.global_position).x) > 0.32 or absf(board.to_local(i.global_position).z) > 0.22)
	check("whoever goes on up and down past its end pushes nothing away", gone.is_empty() and not away and all.size() > 8, [all.size(), gone, away])


## where no part before this one left anything on the table
func _bare(z: float) -> float:
	for x: float in [0.25, 0.05, -0.15, -0.35, 0.45]:
		if k.items.all(func(i: Item) -> bool: return Vector2(i.global_position.x - x, i.global_position.z - z).length() > 0.18):
			return x
	return 0.25


func _far() -> void:
	_on()
	var o := await alone("carrot")
	for from: Array in [[Vector2(1.0, 6.0), "from the camp fire, round the cart"], [Vector2(0.3, -5.0), "from behind"], [Vector2(-3.4, -0.8), "from the side"]]:
		await _hands_empty()
		o = await alone("carrot")
		var was := o.global_position
		await stand(from[0].x, from[0].y, was)
		await wait(0.2)
		var us := Time.get_ticks_usec()
		await tap(at(o.global_position))
		us = Time.get_ticks_usec() - us
		var meant := main.touch.errand._thing                # from there something else may stand before it: then it is that
		check("a tap on something far away sends you there, " + from[1], main.touch.errand.on, [main.touch.errand._path, meant])
		var secs := await _arrives(10.0)
		check("  you have it in the hand", f.hand().held == meant and meant, [f.hand().held, meant, f.job, c.place, secs])
		check("  and it took no longer than the way", secs < 5.0, secs)
	# and it goes somewhere else the same way
	var goal := Vector3(_bare(0.15), Kitchen.TOP, 0.15)
	await stand(-2.5, 4.5, goal)
	var held := f.hand().held
	await tap(at(goal))
	await _arrives(10.0)
	check("a tap on a table far away: you put it there", f.hand().held == null and held and held.global_position.distance_to(goal) < 0.45, [f.hand().held, held.global_position if held else null, goal, c.place])
	# into a pot
	if held and held.holders.is_empty():
		k.go_home(held)                                     # else it may stand before the pot, and then the tap means it
	var on := thing("onion")
	for x: float in [_bare(0.10), -0.35, 0.45]:
		await _hands_empty()
		on = await alone("onion", x, 0.10)
		await stand(on.global_position.x, -1.10, on.global_position)
		await tap(at(on.global_position + Vector3.UP * 0.03))
		await _arrives()
		if f.hand().held == on:                               # a long ladle may lie across it
			break
	var pot := thing("pot")
	await stand(pot.global_position.x + 1.5, pot.global_position.z + 4.0, pot.global_position + Vector3.UP * 0.2)
	await tap(at(pot.global_position + Vector3.UP * 0.20))
	check("  (on the way to it)", main.touch.errand.on, [f.job, f._spot, f._hit.get("collider"), main.touch.errand._thing])
	await _arrives(10.0)
	await wait(0.6)
	var by := Vector2(on.global_position.x - pot.global_position.x, on.global_position.z - pot.global_position.z).length()
	check("a tap on a pot far away: you go and drop it in", f.hand().held == null and by < pot.round_part(), [f.hand().held, by, c.place])


## a finger that rests on something far away: the feet go there, and then it is the hand, for as long as it stays down
func _rests() -> void:
	_on()
	await _hands_empty()
	var pot := thing("pot")
	var l: Liquids = k.get_node("Liquids")
	var salt := func() -> float: return float(l.brews[pot.id].melted.get("~salt", 0.0))
	var from := Vector2(pot.global_position.x + 0.4, pot.global_position.z - 3.6)
	await stand(from.x, from.y, pot.global_position + Vector3.UP * 0.2)
	f._start_take(thing("salt_cellar"))
	await until(func() -> bool: return f.hand().held != null and f.state == FlatHands.CARRY, 3.0)
	await wait(0.3)
	c.place = from
	f.look_to(pot.global_position + Vector3.UP * 0.2)
	await wait(0.3)
	var was: float = salt.call()
	var p := at(pot.global_position + Vector3.UP * 0.20)
	_finger(0, p, 1)
	await wait(0.5)
	check("a finger rests on a pot far away: the feet go there", main.touch.errand.on, [f.job, f.hand().held, main.touch._f.values().map(func(n: Variant) -> Array: return [n.what, n.t, n.sent])])
	await until(func() -> bool: return f.state == FlatHands.WORK, 8.0)
	check("  and there it is the hand", f.state == FlatHands.WORK and f.job == "strew", [f.state, f.job, c.place])
	await wait(2.0)
	var some: float = salt.call()
	await wait(1.5)
	check("  for as long as it stays down", some > was + 1.0 and salt.call() > some + 0.5, [was, some, salt.call()])
	_finger(0, p, -1)
	await wait(0.8)
	some = salt.call()
	await wait(0.8)
	check("  and no longer", salt.call() - some < 0.01 and f.state == FlatHands.CARRY, [some, salt.call(), f.state])
	c.place = from
	f.look_to(pot.global_position + Vector3.UP * 0.2)
	await wait(0.4)
	var yaw := c.yaw
	_finger(0, p, 1)
	await wait(0.5)
	await _drag(0, p, p + Vector2(-260, 0), 0.3)
	check("whoever only began slowly to look around stays where they are", not main.touch.errand.on and c.place.distance_to(from) < 0.6 and absf(angle_difference(yaw, c.yaw)) > 0.15, [main.touch.errand.on, c.place.distance_to(from), rad_to_deg(angle_difference(yaw, c.yaw))])
	_finger(0, p + Vector2(-260, 0), -1)
	await _hands_empty()


## a tap on the water, and not in the middle of the picture: the bucket fills by itself after that
func _fills() -> void:
	_on()
	await _hands_empty()
	var b := thing("bucket")
	var l: Liquids = k.get_node("Liquids")
	l.brews[b.id] = Brew.new({}, 15.0)
	var t := Places.ground("trough")
	var water := Vector3(t.at.x, 0.46, t.at.y)
	await stand(t.cook.x, t.cook.y, water)
	f._start_take(b)
	await until(func() -> bool: return f.hand().held == b and f.state == FlatHands.CARRY, 3.0)
	c.place = t.cook
	f.look_to(water + Vector3(0.45, 0.25, 0.0))
	await wait(0.4)
	await tap(at(water))
	await until(func() -> bool: return main.touch._goes == null and main.touch._press == 0 and f.state == FlatHands.CARRY, 9.0)
	check("one tap on the water fills the bucket", l.brews[b.id].amount() > 3000.0, [l.brews[b.id].amount(), f.job, f.hand().held])
	await wait(0.5)
	check("and then the dot is in the middle again", f.at.distance_to(f.view_size * 0.5) < 1.0 and not f.by_finger, [f.at, f.by_finger])
	await _hands_empty()
	k.go_home(b)


func _ground() -> void:
	_on()
	var o := await alone("carrot")
	await stand(o.global_position.x, -1.10, o.global_position)
	await tap(at(o.global_position))
	await _arrives()
	await stand(-3.0, 1.0, Vector3(-2.0, 0.0, 3.5))
	for to: Vector3 in [Vector3(-2.0, 0.0, 3.5), Vector3(2.5, 0.0, 4.5), Vector3(3.5, 0.0, 1.0)]:
		f.look_to(to + Vector3.UP * 0.02)
		await wait(0.1)
		await tap(at(to))
		print("   ", [main.touch.errand.on, main.touch.errand.ground, main.touch.errand._goal, main.touch.errand._thing, f.job, f._hit.get("collider"), main.touch._tap_t])
		await _arrives(10.0)
		check("a tap on the ground walks there", c.place.distance_to(Vector2(to.x, to.z)) < 0.35, [c.place, to])
	check("and what you hold stays in the hand", f.hand().held == o, f.hand().held)


func _button() -> void:
	_on()
	var o := await alone("onion", 0.25, 0.10)
	await stand(o.global_position.x, -1.10, o.global_position + Vector3.UP * 0.03)
	await wait(0.2)
	await tap(main.hud.hand_at())
	await _arrives()
	check("the big button takes what the dot is on", f.hand().held == o, f.hand().held)
	var pot := thing("pot")
	await stand(pot.global_position.x, -1.10, pot.global_position + Vector3.UP * 0.2)
	await wait(0.2)
	await tap(main.hud.hand_at())
	await _arrives()
	await wait(0.5)
	check("and drops it into the pot", f.hand().held == null, f.hand().held)
	await stand(-3.0, 1.0, Vector3(-6.0, 1.5, 3.5))
	var yaw := c.yaw
	await swipe(main.hud.hand_at(), main.hud.hand_at() + Vector2(-200, -80), 0.3)
	await _arrives()
	check("a swipe that begins on it looks around", absf(angle_difference(yaw, c.yaw)) > 0.2, rad_to_deg(angle_difference(yaw, c.yaw)))


func _quickly() -> void:
	_on()
	var o := await alone("carrot")
	var to := Vector3(o.global_position.x - 0.22, Kitchen.TOP, 0.05)
	await stand(o.global_position.x + 0.1, -1.10, o.global_position)
	var a := at(o.global_position)
	var b := at(to)
	await tap(a, 0.05)
	await wait(0.02)
	await tap(b, 0.05)
	await _arrives()
	await wait(0.3)
	check("two quick taps: take it, and there it stands already", f.hand().held == null and Vector2(o.global_position.x - to.x, o.global_position.z - to.z).length() < 0.25, [f.hand().held, o.global_position - to])


func _stick() -> void:
	_on()
	await stand(-1.6, 2.5, Vector3(4.0, 1.6, 2.5))
	var from := Vector2(360, 420)
	_finger(0, from, 1)
	await _drag(0, from, from + Vector2(0, -main.hud.STICK), 0.1)
	await wait(0.4)
	check("the stick comes up where the thumb is, and runs", c.stride.v.length() > Stride.RUN - 0.3, c.stride.v.length())
	check("  it is there", main.hud.stick_at().distance_to(from) < 5.0, main.hud.stick_at())
	var yaw := c.yaw
	await swipe(Vector2(900, 250), Vector2(700, 250), 0.25, 1)
	check("  and the other thumb looks around meanwhile", absf(angle_difference(yaw, c.yaw)) > 0.25 and c.stride.v.length() > 2.0, [rad_to_deg(angle_difference(yaw, c.yaw)), c.stride.v.length()])
	await _drag(0, from + Vector2(0, -main.hud.STICK), from + Vector2(0, -main.hud.STICK * 4.0), 0.2)
	await wait(0.1)
	check("  far out it sprints, and comes along", f.sprint and main.hud.stick_at().y < from.y - main.hud.STICK, main.hud.stick_at())
	_finger(0, from, -1)
	await wait(0.6)
	check("  let go: you stand, and it is back in its corner", c.stride.v == Vector2.ZERO and main.hud.stick_at().x < 220.0, [c.stride.v, main.hud.stick_at()])


## the first time: look, take, walk, each until it is done once
func _hints_once() -> void:
	_on()
	Settings.now.seen = ""
	var o := await alone("carrot")
	await stand(o.global_position.x, -1.10, o.global_position)
	main.touch.used = true
	await wait(1.2)
	check("first a finger shows how to look around", main.hud._lesson == "look", main.hud._lesson)
	await swipe(Vector2(900, 200), Vector2(700, 200), 0.3)
	check("  it is gone while a finger is on the glass", main.hud._lesson == "", main.hud._lesson)
	await swipe(Vector2(700, 200), Vector2(900, 200), 0.3)
	await wait(1.4)
	check("then how to take something", main.hud._lesson == "tap" and main.hud._lesson_at.distance_to(at(o.global_position)) < 200.0, [main.hud._lesson, main.hud._lesson_at, at(o.global_position)])
	await tap(main.hud._lesson_at)
	await wait(0.9)
	check("  a tap where it points takes it", f.hand().held != null, f.hand().held)
	await wait(1.2)
	check("then how to walk", main.hud._lesson == "walk", main.hud._lesson)
	var s := main.hud.stick_at()
	_finger(0, s, 1)
	await _drag(0, s, s + Vector2(0, 60), 0.1)
	await wait(0.8)
	_finger(0, s + Vector2(0, 60), -1)
	await wait(1.4)
	check("and never again", main.hud._lesson == "" and Settings.now.seen == "look,tap,walk", Settings.now.seen)


func _breaks_off() -> void:
	_on()
	var o := await alone("carrot")
	await stand(1.0, 6.0, o.global_position)
	await wait(0.2)
	await tap(at(o.global_position))
	await wait(0.4)
	check("on the way", main.touch.errand.on)
	var s := main.hud.stick_at()
	_finger(0, s, 1)
	await _drag(0, s, s + Vector2(60, 0), 0.1)
	check("whoever takes the stick walks by themselves", not main.touch.errand.on and f.walk.x > 0.4, f.walk)
	_finger(0, s, -1)
	await wait(0.5)
	check("and it is not taken up again", not main.touch.errand.on and f.hand().held == null)
	await stand(1.0, 6.0, o.global_position)
	await wait(0.2)
	await tap(at(o.global_position))
	await wait(0.3)
	var yaw := c.yaw
	await swipe(Vector2(900, 300), Vector2(800, 300), 0.2)
	check("looking around on the way does not stop you", main.touch.errand.on and absf(angle_difference(yaw, c.yaw)) > 0.1, [main.touch.errand.on, angle_difference(yaw, c.yaw)])
	await _arrives(10.0)
	check("  and you still take it", f.hand().held == o, f.hand().held)
	await _hands_empty()
	o = await alone("carrot")
	await stand(1.0, 6.0, o.global_position)
	await wait(0.2)
	await tap(at(o.global_position))
	await wait(0.3)
	k.remove_item(o.id)
	await wait(0.5)
	check("it is gone: nobody walks there any more", not main.touch.errand.on)


func _serving() -> void:
	_on()
	var g: Guests = k.get_node("Guests")
	g.coming = false
	g.next_kind = "door"
	var t: Traveler = g.who[g.call_one()]
	t.new_run()
	t.skip_to(t.spot, t.yaw, true, "")
	t.wait_here()
	await wait(0.8)
	var it := thing("bowl")
	(k.get_node("Liquids") as Liquids).brews[it.id] = Brew.new({"broth": 300.0, "#carrot": 4}, 70.0)
	k.grab(c.hands[0], it, it.easy_grip(1.0, Vector3(0, 0.03, 0), Vector3.BACK))
	await wait(0.5)
	check("soup in the hand, somebody hungry by the fire", f.hand().held == it and g.wants(t, it), [f.hand().held, t.state])
	var chest := t.global_transform * t.puppet.joint("chest")
	await stand(-0.6, -1.15, chest)
	await wait(0.2)
	await tap(at(chest))
	check("a tap on them sends you there", main.touch.errand.on and main.touch.errand._who == t, [main.touch.errand.on, main.touch.errand._thing, f.job, f._hit.get("collider"), main.touch.errand._meant(main.view.to_view(at(chest)))])
	var secs := await _arrives(10.0)
	await wait(0.6)
	check("  and they have it", t.bowl == it and f.hand().held == null, [t.bowl, f.hand().held, f.job, c.place, t.global_position, secs])
	t.queue_free()
	g.who.erase(t.number)


func _left_handed() -> void:
	Settings.now.left = true
	_on()
	var h := main.hud
	check("left-handed: the big button is on the left, the stick on the right", h.hand_at().x < 200.0 and h.stick_at().x > h.size.x - 250.0 and h.throw_at().x > h.hand_at().x, [h.hand_at(), h.stick_at(), h.throw_at()])
	var from := Vector2(h.size.x - 300.0, 420)
	await stand(-1.6, 2.5, Vector3(4.0, 1.6, 2.5))
	_finger(0, from, 1)
	await _drag(0, from, from + Vector2(0, -80), 0.1)
	await wait(0.3)
	check("  and the right thumb walks", c.stride.v.length() > 2.0, c.stride.v.length())
	_finger(0, from, -1)
	Settings.now.left = false
