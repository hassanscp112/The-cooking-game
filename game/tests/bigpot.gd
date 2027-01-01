extends "res://tests/moving.gd"
## The big pot and its two-handed ladle:   godot --headless --fixed-fps 60 res://tests/bigpot.tscn

var l: Liquids
var pot: BigPot
var ladle: BigLadle


func tests() -> Array[Callable]:
	l = k.get_node("Liquids")
	pot = k.thing(BigPotPlace.POT)
	ladle = k.thing(BigPotPlace.LADLE)
	return [_place, _starts_slowly, _both_ways, _a_straight_pull, _hands_and_shaft, _lets_go, _dipping, _filling, _a_piece, _friends, _late, _with_a_finger, _alone, _comes_and_goes]


## only when asked for: how fast everything gets
func _numbers() -> void:
	await _probe()


func at_pot(way := Vector2.INF) -> void:
	var m := Vector2(pot.global_position.x, pot.global_position.z)
	var p: Vector2 = Places.GROUND.big_pot.cook if way == Vector2.INF else m + way.normalized() * 0.96
	await stand(p.x, p.y, pot.global_position + Vector3.UP * 0.72)


## circles with the mouse, `a_second` of them, for so long
func circles(a_second: float, secs: float, size := 0.115, each := Callable()) -> void:
	var t := 0.0
	var turn := TAU * a_second
	while t < secs:
		await get_tree().process_frame
		var dt := 1.0 / 60.0
		t += dt
		f.drag += Vector2.from_angle(turn * t) * size * turn * dt
		if each:
			each.call(t)


## it is in the hand, wherever it was
func hold(it: Item) -> void:
	k.grab(f.hand(), it, it.easy_grip(1.0, Vector3(0, 0.05, 0), Vector3.BACK))
	f._go(FlatHands.CARRY)
	await wait(0.6)


func turning() -> float:
	return l.flows[pot.id].turn


func brew() -> Brew:
	return l.brews[pot.id]


func still() -> void:
	ladle.calm()
	l.flows[pot.id].turn = 0.0


func _place() -> void:
	check("it holds a feast, and starts with plain water", Hollow.of(pot).room > 35000.0 and absf(brew().amount() - 26000.0) < 1.0 and brew().everything().keys() == ["water"], brew().everything())
	check("the ladle stands in it, leaning towards the cook", ladle.inside == pot and ladle.global_position.y < pot.global_position.y + 0.45 and _top().y > 1.0, _top())
	await at_pot()
	check("an empty hand on the pot takes the ladle", f.job == "stir big", f.job)
	await click()
	await wait(0.4)
	check("a click lifts nothing", f.hand().held == null and f.state == FlatHands.FREE, [f.hand().held, f.state])
	var fire: Fire = k.get_node("Fire")
	check("its own fire burns under it", (k.get_node("BigPot") as BigPotPlace).heat_under(pot) > 0.5 and fire.hearths.size() > 1, (k.get_node("BigPot") as BigPotPlace).heat_under(pot))


func _top() -> Vector3:
	return ladle.global_transform * (BigLadle.FROM + BigLadle.WAY * 1.35)


func _starts_slowly() -> void:
	still()
	await at_pot()
	f.grip = true
	await wait(0.5)
	await circles(1.0, 0.25)
	var first := ladle.u.length()
	await circles(1.0, 0.75)
	var soon := ladle.u.length()
	var soup := absf(turning())
	await circles(1.0, 7.0)
	check("it is slow to get going", first < 0.35 and soon > 0.4, [first, soon])
	check("the soup is slower still, and then it turns", soup < 0.6 and absf(turning()) > 1.6, [soup, turning()])
	check("nothing spills", absf(brew().amount() - 26000.0) < 60.0, brew().amount())


func _both_ways() -> void:
	var got := []
	for way: float in [1.0, -1.0]:
		still()
		await at_pot()
		f.grip = true
		await wait(0.5)
		var went := [0.0, ladle.p]
		await circles(way * 0.9, 3.0, 0.115, func(t: float) -> void:
			if t > 1.0:
				went[0] += (went[1] as Vector2).angle_to(ladle.p)
			went[1] = ladle.p)
		f.grip = false
		await wait(0.1)
		got.append(went[0])
	check("it goes round the way the hand goes", got[0] > 1.5 and got[1] < -1.5, got)


func _a_straight_pull() -> void:
	still()
	await at_pot()
	f.grip = true
	await wait(0.28)                                          # longer, and it goes round by itself
	var from := ladle.p
	for i in 45:
		f.drag += Vector2(-0.006, 0)
		await get_tree().process_frame
	var way := c.facing() * Vector3.LEFT
	var went := ladle.p - from
	check("a pull to the left moves it left", went.dot(Vector2(way.x, way.z)) > 0.12 and absf(went.dot(Vector2(-way.z, way.x))) < 0.10, went)
	for i in 200:
		f.drag += Vector2(-0.02, 0)
		await get_tree().process_frame
	check("the wall stops it", ladle.p.length() <= BigLadle.ROOM + 0.001, ladle.p.length())


## all the way round, from every side: the hands are on the shaft, and the shaft goes over the rim, not through the copper
func _hands_and_shaft() -> void:
	var worst := [0.0, 9.0, 9.0]                 # hand from shaft, shaft from rim, shaft from eyes
	for side in 4:
		still()
		await at_pot(Vector2.from_angle(side * TAU / 4 + 0.4))
		f.grip = true
		var see := func(_t: float, there: bool) -> void:
			for h in c.hands:
				var o: Vector3 = ladle.global_transform.affine_inverse() * (h.shown * Vector3(0, -0.02, 0)) - BigLadle.FROM
				if there:
					worst[0] = maxf(worst[0], (o - BigLadle.WAY * o.dot(BigLadle.WAY)).length())
			for i in 135:                                    # from its middle to the rim, which goes from 0.520 to 0.554
				var p: Vector3 = ladle.global_transform * (BigLadle.FROM + BigLadle.WAY * i * 0.01) - pot.global_position
				var r := Vector2(p.x, p.z).length()
				worst[1] = minf(worst[1], Vector2(r - clampf(r, 0.520, 0.554), p.y - BigLadle.RIM).length())
				worst[2] = minf(worst[2], (p + pot.global_position).distance_to(c.head))
		await circles(0.0, 1.5, 0.115, see.bind(false))      # it comes over from where it leaned
		await circles(0.9, 3.4, 0.115, see.bind(true))
		f.grip = false
		await wait(0.2)
	check("both hands are on the shaft all the way round", worst[0] < 0.045, worst[0])
	check("the shaft never cuts the rim", worst[1] > 0.015, worst[1])
	check("and its end never comes into your face", worst[2] > 0.25, worst[2])


func _lets_go() -> void:
	still()
	await at_pot()
	f.grip = true
	await wait(0.5)
	await circles(1.0, 6.0)
	var was := absf(turning())
	f.grip = false
	await wait(1.5)
	check("let go, and the soup turns on", absf(turning()) > was * 0.6 and was > 1.4, [was, turning()])
	check("the hands are free again", c.hands.all(func(h: Hand) -> bool: return h.held == null and h.mood == "rest") and ladle.pulls.is_empty())
	await wait(1.0)
	check("the ladle has come to rest beside the cook", ladle.u.length() < 0.25 and ladle.p.dot(ladle._over) < 0.05, [ladle.u, ladle.p])
	await wait(14.0)
	check("and after a while all of it is still", absf(turning()) < 0.35 and ladle.u.length() < 0.05, [turning(), ladle.u.length()])


## bowls, a jug and the small ladle fill themselves in it
func _dipping() -> void:
	for kind: String in ["bowl", "jug", "bucket", "ladle"]:
		var it: Item = k.items.filter(func(x: Item) -> bool: return x.kind == kind and x.cargo.is_empty() and (x.inside == null or kind == "ladle"))[-1]
		await hold(it)
		if f.hand().held != it:
			check("takes the " + kind, false, f.hand().held)
			continue
		if l.brews[it.id].amount() > 1.0:
			l.brews[it.id].take(9999.0)
		var had := brew().amount()
		await at_pot()
		await wait(0.4)
		var job := f.job
		if kind == "ladle":
			f.grip = true
			await wait(0.8)
			f.grip = false
		else:
			await click()
		await wait(3.2)
		var got: float = l.brews[it.id].amount()
		check("the %s comes up full" % kind, got > Hollow.of(it).room * 0.6 and absf(had - brew().amount() - got) < maxf(60.0, got * 0.2), [job, got, Hollow.of(it).room, had - brew().amount()])
		k.release(f.hand())
		k.tidy()
		await wait(0.5)


## a jug pours in, a carrot flies in
func _filling() -> void:
	var jug := thing("jug")
	await hold(jug)
	l.brews[jug.id].take(9999.0)
	l.brews[jug.id].add({water = 2000.0}, 20.0)
	var had := brew().amount()
	await at_pot()
	await wait(0.3)
	var job := f.job
	f.grip = true
	await wait(0.3)
	for i in 40:
		f.drag += Vector2(0, 0.012)
		await get_tree().process_frame
	await wait(3.0)
	f.grip = false
	await wait(0.8)
	check("a jug pours into it", brew().amount() > had + 500.0, [job, had, brew().amount()])
	k.release(f.hand())
	k.tidy()
	await wait(0.5)
	var o := thing("carrot", 1)
	await hold(o)
	await stand(pot.global_position.x + 1.6, pot.global_position.z + 2.0, pot.global_position + Vector3.UP * 0.5)
	await wait(0.2)
	job = f.job
	await click()
	await wait(2.0)
	check("a carrot thrown at it swims in it", o.inside == pot, [job, o.inside, o.global_position - pot.global_position])


## a piece swims right where you press: held it is stirred with the rest, only a click fishes it out
func _a_piece() -> void:
	still()
	k.release(f.hand())
	var o := thing("carrot", 1)
	if o.inside != pot:
		await hold(o)
		await stand(pot.global_position.x + 1.6, pot.global_position.z + 2.0, pot.global_position + Vector3.UP * 0.5)
		await click()
	await wait(3.0)
	for held: bool in [true, false]:
		var m := Vector2(pot.global_position.x, pot.global_position.z)
		for i in 8:                                      # it drifts a little, and the ladle may hide it from one side
			var from := m + (Places.GROUND.big_pot.cook - m).normalized().rotated((i / 2) * (0.4 if i % 2 else -0.4)) * 0.96
			await stand(from.x, from.y, o.global_position)
			if f._hit and f._hit.collider == o:
				break
		check("the pointer is on the carrot, and that means the ladle", f._hit and f._hit.collider == o and f.job == "stir big", [f._hit.get("collider"), f.job, o.by_spoon])
		if held:
			f.grip = true
			await wait(0.5)
			await circles(1.0, 1.5)
			check("pressing on a swimming piece stirs", f.hand().held == null and ladle.pulls.size() == 1 and ladle.u.length() > 0.3, [f.hand().held, ladle.u.length()])
			f.grip = false
			await wait(4.0)
		else:
			await click()
			await wait(1.2)
			check("a click on it fishes it out", f.hand().held == o, f.hand().held)
	k.release(f.hand())
	k.tidy()
	await wait(0.5)


## friends pull at the same shaft: stronger together, against each other nothing much happens
func _friends() -> void:
	var fast := []
	for n: int in [1, 2, 4]:
		still()
		for i in n:
			var mate: Cook = k.cooks.get(70 + i)
			if mate == null:
				mate = k.add_cook(70 + i, 1, "")
			mate.place = Vector2(pot.global_position.x, pot.global_position.z) + Vector2.from_angle(i * 1.5) * 0.96
			mate.head = Vector3(mate.place.x, 1.6, mate.place.y)
		for t in 60:
			for i in n:
				ladle._pulled(70 + i, ladle.p, 1.0)
			await get_tree().process_frame
		fast.append(ladle.u.length())
	check("two are faster than one, four faster still", fast[1] > fast[0] * 1.2 and fast[2] > fast[1] * 1.2, fast)
	var at := range(4).map(func(i: int) -> Array: return range(2).map(func(s: int) -> float: return ladle._along(70 + i, 1.0 - 2.0 * s)))
	var all := []
	for a: Array in at:
		all.append_array(a)
	all.sort()
	var least := INF
	for i in all.size() - 1:
		least = minf(least, all[i + 1] - all[i])
	check("eight hands find room on it", least > 0.085 and all[-1] < 1.36, all)
	var mate: Cook = k.cooks[70]
	var o: Vector3 = ladle.global_transform.affine_inverse() * (mate.hands[0].shown * Vector3(0, -0.02, 0)) - BigLadle.FROM
	check("a friend's hand is on the shaft too", (o - BigLadle.WAY * o.dot(BigLadle.WAY)).length() < 0.045, o)
	for i in 4:
		if i % 2:
			ladle._pulled(70 + i, ladle.p, -1.0)
	for i in 4:
		k.drop_cook(70 + i)
	await wait(1.2)
	check("somebody who leaves the game lets go", ladle.pulls.is_empty(), ladle.pulls.keys())


func _late() -> void:
	var place: BigPotPlace = k.get_node("BigPot")
	still()
	ladle._come_near(PackedFloat32Array([0.2, 0.1, 0.5, 0.0, 2.0]), 1.0)
	var told: Variant = bytes_to_var(var_to_bytes(place.pack()))
	still()
	place.unpack(told)
	check("a friend who comes late sees it as it is", ladle.p.distance_to(Vector2(0.22, 0.1)) < 0.05 and turning() > 1.0, [ladle.p, turning()])
	ladle._come_near(PackedFloat32Array([NAN, 0, 0, 0, 0]), 1.0)
	ladle._come_near(PackedFloat32Array([1e9, 0, 1e9, 0, 1e9]), 1.0)
	check("nonsense from outside does no harm", ladle.p.is_finite() and ladle.p.length() < 0.37 and absf(turning()) < 9.1, [ladle.p, turning()])


func _with_a_finger() -> void:
	still()
	main.hud.touch = true
	main.hud.cooking(true)
	await at_pot()
	var p := _on_glass(pot.global_position + Vector3.UP * 0.72)
	_finger(0, p, 1)
	await wait(0.6)
	check("a finger on it takes the ladle", ladle.pulls.size() == 1, f.state)
	var r := main.view.size.y * 0.13
	var at := p
	for i in 360:
		var to := p + (Vector2.from_angle(i / 60.0 * TAU) - Vector2.RIGHT) * r
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = to
		e.relative = to - at
		at = to
		main.touch._unhandled_input(e)
		await get_tree().process_frame
	check("and its circles turn the soup", absf(turning()) > 1.2, turning())
	_finger(0, at, -1)
	await wait(0.4)
	check("lifted, the ladle is free", ladle.pulls.is_empty())
	main.touch.forget()
	main.touch.used = false
	main.hud.touch = false
	main.hud.cooking(true)


## the kitchen is tidied and the pot stays what it is
func _alone() -> void:
	var at := pot.global_transform
	ladle.p = Vector2(0.3, 0)
	k.tidy()
	await wait(0.5)
	check("tidying up leaves pot and ladle in their place", pot.global_transform.is_equal_approx(at) and ladle.inside == pot and ladle.global_position.distance_to(pot.global_position) < 0.7, ladle.global_position - pot.global_position)


## a cart that hasn't bought it: it isn't there, and it can come in a running game. The kitchen learns that with the travelers' gifts
func _comes_and_goes() -> void:
	if not k.has_method("drop_part"):
		return
	await at_pot()
	f.grip = true
	await circles(1.0, 1.0)
	var had := k.items.size()
	k.call("drop_part", "BigPot")
	await wait(0.5)
	f.grip = false
	await wait(0.5)
	check("taken away, nothing of it stays", not k.has_node("BigPot") and k.thing(BigPotPlace.POT) == null and k.items.size() == had - 2 and f.state == FlatHands.FREE, [k.items.size(), had, f.state])
	k.call("bring_part", "BigPot")
	await wait(0.5)
	pot = k.thing(BigPotPlace.POT)
	ladle = k.thing(BigPotPlace.LADLE)
	await at_pot()
	f.grip = true
	await wait(0.5)
	await circles(1.0, 3.0)
	check("brought again it is as new", ladle.pulls.size() == 1 and absf(turning()) > 0.6 and absf(brew().amount() - 26000.0) < 1.0 and (k.get_node("BigPot") as BigPotPlace).heat_under(pot) > 0.3, [turning(), brew().amount()])


func _probe() -> void:
	for speed: float in [0.3, 0.6, 1.0, 1.6]:
		ladle.calm()
		l.flows[pot.id].turn = 0.0
		await at_pot()
		f.grip = true
		await wait(0.5)
		var line := []
		var said := [0.0]
		await circles(speed, 9.0, 0.115, func(t: float) -> void:
			if t > said[0]:
				said[0] += 1.0
				line.append("%.2f/%.2f" % [ladle.u.length(), turning()]))
		f.grip = false
		print("circles %.1f a second: ladle m/s / soup rad/s each second: %s" % [speed, " ".join(line)])
		line.clear()
		for i in 8:
			await wait(1.0)
			line.append("%.2f/%.2f" % [ladle.u.length(), turning()])
		print("   let go: ", " ".join(line), "  soup ", l.brews[pot.id].amount())
