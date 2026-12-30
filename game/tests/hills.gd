extends "res://tests/soup.gd"
## The ground outside the camp is up to a few metres higher. Whatever works on the camp's ground has to work there too:
##   godot --headless --fixed-fps 60 res://tests/hills.tscn

const HILLS: Array[Vector2] = [Vector2(20.5, 4.5), Vector2(4.5, -20.5), Vector2(104.0, 32.0), Vector2(118.0, 46.0), Vector2(2.0, 8.2)]      # the last one is level ground, for comparison


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	l = k.get_node("Liquids")
	l.stew.steams = false
	await wait(0.4)
	if not "_thrown" in OS.get_cmdline_user_args():
		for p in HILLS:
			await _on(p)
	await _thrown()
	_far_away()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## thrown at the ground as hard as anybody can: nothing goes through it
func _thrown() -> void:
	give_back()
	var through := []
	var n := 0
	for p in HILLS + ([Vector2(-3.1, -7.8), Vector2(6.0, 6.5), Vector2(-5.0, 6.0)] as Array[Vector2]):
		var them := []
		var i := 0
		for kind: String in ["onion", "mushroom", "carrot", "bowl", "knife", "ladle", "salt_cellar", "board", "loaf_1", "pot"]:
			var a := p + Vector2.from_angle(i * TAU / 10.0) * (0.5 + 0.4 * (i % 3))
			var it := k.make(kind, k.new_id(), Transform3D(Basis(Vector3(1, 2, 3).normalized(), i * 0.7), Vector3(a.x, Clearing.high(a) + 1.5, a.y)))
			it.set_boss(k.me())
			it.linear_velocity = Vector3(1.5 * sin(i), -6.0 - (i % 4) * 2.5, 1.5 * cos(i))
			them.append(it)
			i += 1
		await wait(1.6)
		for it: Variant in them:
			n += 1
			if not is_instance_valid(it):
				continue
			if ground(it.global_position) < -0.15:
				through.append("%s at %.1f %.1f, %.1f under" % [it.kind, it.global_position.x, it.global_position.z, -ground(it.global_position)])
			k.remove_item(it.id)
	check("nothing falls through the ground", through.is_empty(), "%d thrown, %s" % [n, through])


func ground(p: Vector3) -> float:
	return p.y - Clearing.high(Vector2(p.x, p.z))


## stands on the hill and looks at the ground a step ahead, with that thing in the hand
func _go(p: Vector2, it: Item) -> Vector3:
	var c := k.my_cook()
	give_back()
	c.stride = Stride.new()
	c.place = p
	c.stride.feet = Clearing.high(p)
	await wait(0.2)
	it.shelve(false)
	it.global_position = c.head + c.facing() * Vector3(0.1, -0.5, -0.5)
	var g := it.easy_grip(1.0, Vector3.ZERO, Vector3.BACK)
	k.grab(k.flat.hand(), it, g)
	await wait(0.6)
	var best := Vector3.INF                                  # the most level bit of ground around
	var least := 9.0
	for i in 12:
		var a := p + Vector2.from_angle(i * TAU / 12.0) * 0.85
		var tilt := 0.0
		for j in 6:
			tilt = maxf(tilt, absf(Clearing.high(a + Vector2.from_angle(j * TAU / 6.0) * 0.2) - Clearing.high(a)))
		if tilt < least:
			least = tilt
			best = Vector3(a.x, Clearing.high(a), a.y)
	await look_at_place(func() -> Vector3: return best)
	return best


func _on(p: Vector2) -> void:
	var say := "%.1f %.1f, %.2f high: " % [p.x, p.y, Clearing.high(p)]
	var knife := thing("knife")
	var home := knife.home.origin
	await _go(p, knife)
	k.release(k.flat.hand())
	await wait(1.5)
	check(say + "a dropped knife lies on the ground", ground(knife.global_position) < 0.3 and knife.global_position.distance_to(home) > 3.0, knife.global_position)
	check(say + "it counts the seconds until it goes home", knife._lost > 0.5, knife._lost)
	knife._lost = knife.stays() - 0.2
	await wait(1.2)
	check(say + "and then it is back at its place", knife.global_position.distance_to(home) < 0.35, [knife.global_position, home])

	var onion := thing("onion", 1)
	var at := await _go(p, onion)
	check(say + "a click puts an onion down", k.flat.job in ["put", "eat"], k.flat.job)
	await click()
	await wait(1.0)
	check(say + "right there", held() == null and Vector2(onion.global_position.x - at.x, onion.global_position.z - at.z).length() < 0.3, [onion.global_position, at])
	onion._lost = 500.0
	await wait(0.5)
	check(say + "what one put down stays", ground(onion.global_position) < 0.2 and onion.global_position.distance_to(at) < 1.0, onion.global_position)

	k.go_home(onion)                                         # else the next click takes it up again
	await wait(0.3)

	var b := thing("bucket")
	l.brews[b.id] = Brew.new({water = Hollow.of(b).room * 0.8}, 20.0)
	at = await _go(p, b)
	await click()
	await wait(1.0)
	check(say + "a full bucket stands where one puts it", held() == null and ground(b.global_position) < 0.2 and b.global_position.distance_to(at) < 0.5, [held(), b.global_position, at])
	check(say + "and nothing runs out", b.global_basis.y.y > 0.95 and ml(b) > Hollow.of(b).room * 0.7, [b.global_basis.y.y, ml(b)])
	await wait(3.0)
	check(say + "it stays there", b.global_position.distance_to(at) < 0.5, b.global_position)
	var puddles := l.drops._puddles.filter(func(q: Array) -> bool: return q[4] > 0.0).size()
	at = await _go(p, b)
	check(say + "one can pour it out", k.flat.job in ["empty", "put"], k.flat.job)
	k.flat.grip = true
	await wait(5.0)
	k.flat.grip = false
	await wait(0.6)
	check(say + "it is empty", ml(b) < 60.0, ml(b))
	var wet := l.drops._puddles.filter(func(q: Array) -> bool: return q[4] > 0.0 and Vector2(q[1].x - at.x, q[1].z - at.z).length() < 1.2)
	check(say + "and there is a puddle", wet.size() > 0, [puddles, l.drops._puddles.map(func(q: Array) -> Array: return [q[1], q[2], q[4]])])
	if held():
		k.release(k.flat.hand())
	k.tidy()
	await wait(0.8)


## What friends hear about a cook in the village is as exact as beside the cart
func _far_away() -> void:
	var c := k.my_cook()
	c.head = Vector3(66.123, 3.217, 49.876)
	c.yaw = PI + 40.0 * TAU + 0.123                          # who turns round and round
	var said := []
	var b := k.hands_news(c)
	var n := Kitchen.read_hands(b)
	said = [n.head.distance_to(c.head), absf(angle_difference(n.yaw, c.yaw))]
	check("a friend's head is within a millimetre far away", said[0] < 0.001, said)
	check("and looks where it looks", said[1] < 0.002, said)
