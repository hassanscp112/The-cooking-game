extends Node
## Checks the rules of the kitchen without a screen:
##   godot --headless --fixed-fps 60 res://tests/run.tscn
## The hands are moved freely in space here, the way a VR controller would, not through mouse or touch.

var main := Main.new()
var k: Kitchen
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	k.flat.at = Vector2(320, 5)
	for t in [_grips, _two_free_hands, _full_bowl, _heavy, _dough_amount, _dough_travels, _falls_off, _hand_over, _tidy, _over_the_rim, _things_in_the_pot]:
		await t.call()
		k.tidy()
		await wait(0.6)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	if ok:
		good += 1
	else:
		bad += 1
		print("WRONG  ", what, "  ", more)


func thing(kind: String, nth := 0) -> Item:
	for it in k.items:
		if it.kind == kind:
			if nth == 0:
				return it
			nth -= 1
	return null


## a pair of hands that nobody's mouse is moving
func hands() -> Array[Hand]:
	k.flat.cook = k.my_cook()
	main.kitchen.set_process(false)
	return k.my_cook().hands


func give_back() -> void:
	main.kitchen.set_process(true)


## moves a hand smoothly from where it is, like an arm would
func glide(h: Hand, to: Transform3D, secs: float) -> void:
	var from := h.aim
	var t := 0.0
	while t < secs:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		h.aim = from.interpolate_with(to, smoothstep(0, 1, minf(1.0, t / secs)))


func take(h: Hand, it: Item, near: Vector3) -> void:
	var arm := it.global_basis.inverse() * (k.my_cook().shoulder(h.side) - it.global_position)
	h.grip = it.grip_for(h.side, near, arm)
	h.aim = it.global_transform * h.grip
	k.grab(h, it, h.grip)


# ------------------------------------------------------------

func _grips() -> void:
	for it in k.items:
		for side in [1.0, -1.0]:
			for near in [Vector3(0.1, 0.05, 0), Vector3(-0.1, 0.05, 0.02), Vector3(0, 0.05, 0.1), Vector3(0, 0.02, -0.1)]:
				var g := it.grip_for(side, near, Vector3(0.1 * side, 0.4, -0.5))
				var far := ShapeMath.distance(it.shapes(), g.origin)
				check("%s: the palm lies on it" % it.kind, far > -0.004 and far < 0.09, far)
				check("%s: a hand is not mirrored" % it.kind, absf(g.basis.determinant() - 1.0) < 0.01)


func _two_free_hands() -> void:
	var h := hands()
	var pot := thing("pot")
	take(h[0], pot, Vector3(-0.198, 0.13, 0))
	take(h[1], pot, Vector3(0.198, 0.13, 0))
	check("both hands hold the pot", pot.holders.size() == 2)
	check("each has its own handle", h[0].grip.origin.distance_to(h[1].grip.origin) > 0.3)
	var up := Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.4), Vector3(0.1, 1.45, -0.2))
	var a := h[0].aim
	var b := h[1].aim
	var t := 0.0
	var at := pot.global_transform
	while t < 1.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var now := at.interpolate_with(up, smoothstep(0, 1, t))
		h[0].aim = now * at.affine_inverse() * a
		h[1].aim = now * at.affine_inverse() * b
	await wait(0.4)
	check("the pot goes where two hands carry it", pot.global_position.distance_to(up.origin) < 0.02, pot.global_position)
	check("and turns with them", pot.global_basis.y.angle_to(up.basis.y) < 0.06, pot.global_basis.y)
	k.release(h[0])
	check("one hand still holds it", pot.holders.size() == 1 and pot.mine())
	k.release(h[1])
	await wait(1.2)
	check("let go, it lands on the table", absf(pot.global_position.y - 1.0) < 0.35 and pot.linear_velocity.length() < 0.3, pot.global_position)
	give_back()


func _full_bowl() -> void:
	var h := hands()
	var bowl := thing("bowl", 1)
	take(h[0], bowl, Vector3(-0.08, 0.06, 0))
	var full := k.riders(bowl).size()
	check("eight walnuts in the bowl", full == 8, full)
	var start := h[0].aim
	await glide(h[0], start.translated(Vector3(-0.35, 0.22, 0.1)), 0.45)
	await glide(h[0], start.translated(Vector3(0.1, 0.10, 0.0)), 0.45)
	await wait(0.2)
	var lost := k.items.filter(func(i: Item) -> bool: return i.kind == "walnut" and i not in k.riders(bowl)).map(func(i: Item) -> Vector3: return i.global_position - bowl.global_position)
	check("a quick walk with a level bowl spills nothing", lost.is_empty(), lost)
	var over := bowl.global_transform
	over.origin += Vector3(0, 0.15, 0)
	over.basis = Basis(Vector3.BACK, 2.2) * over.basis
	await glide(h[0], over * h[0].grip, 0.5)
	await wait(0.6)
	check("tipped over, it empties", k.riders(bowl).size() == 0, k.riders(bowl).size())
	k.release(h[0])
	give_back()


func _heavy() -> void:
	var h := hands()
	var late := {}
	for n in ["pot", "carrot"]:
		var it := thing(n)
		take(h[0], it, Vector3(-0.198, 0.13, 0) if n == "pot" else Vector3(0, 0.02, 0.03))
		h[0].aim = h[0].aim.translated(Vector3(0, 0.25, 0))
		await wait(0.12)
		late[n] = it.wanted().origin.distance_to(it.global_position)
		await wait(0.6)
		check("%s arrives" % n, it.wanted().origin.distance_to(it.global_position) < 0.015, it.wanted().origin.distance_to(it.global_position))
		k.release(h[0])
		await wait(0.5)
	check("a heavy pot follows later than a carrot", late.pot > late.carrot + 0.03, late)
	give_back()


func _dough_amount() -> void:
	var d := thing("dough") as Dough
	var before := d.amount()
	var wide := d.radius
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 120:
		d.press([[rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.05), rng.randf_range(0.004, 0.03), 0.033], [rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08), 0.01, 0.0125]])
	d._new_body()
	check("pressing never makes or loses dough", absf(d.amount() / before - 1.0) < 0.002, d.amount() / before)
	check("pressed dough gets wider", d.radius > wide * 1.15, d.radius)
	check("but not endlessly", d.radius < 0.22, d.radius)
	var low := 9.0
	for y in d.h:
		low = minf(low, y)
	check("no holes, no broken numbers", low > 0.0005 and is_finite(d.amount()), low)


func _dough_travels() -> void:
	var d := thing("dough") as Dough
	d.press([[0.01, 0.0, 0.02, 0.036], [0.03, 0.03, 0.02, 0.0125]])
	var other := Dough.new()
	other.setup("dough", 1, d.home, k)
	other.unpack(d.pack())
	var far := 0.0
	for i in Dough.N:
		far = maxf(far, absf(other.h[i] - d.h[i]))
	check("a late friend gets the same lump", far < 0.0015, far)
	check("the message is small", d.pack().size() < 6000, d.pack().size())
	other.free()


func _falls_off() -> void:
	var o := thing("onion")
	o.global_position = Vector3(0.0, 1.2, -1.5)
	o.reset_physics_interpolation()
	await wait(1.2)
	check("what misses the table falls", o.global_position.y < 0.5, o.global_position)
	await wait(2.6)
	check("and comes back by itself", o.global_position.y > 0.95, o.global_position)


func _hand_over() -> void:
	var friend := k.add_cook(77, 1, "Friend")
	var bowl := thing("bowl")
	var h := hands()
	take(h[0], bowl, Vector3(-0.08, 0.05, 0))
	k._hold(77, 0, bowl.id, bowl.grip_for(1.0, Vector3(0.08, 0.05, 0), Vector3(0, 0.4, 0.5)))
	friend.hands[0].aim = bowl.global_transform * friend.hands[0].grip
	check("two cooks on one bowl, the first one moves it", bowl.holders.size() == 2 and bowl.mine())
	k.release(h[0])
	check("let go, and it belongs to the friend", bowl.holders.size() == 1 and bowl.boss == 77 and not bowl.mine())
	bowl.hear(Transform3D(Basis(), Vector3(0, 1.3, 0.3)), Vector3.ZERO)
	await wait(0.6)
	check("who only watches it sees it move", bowl.global_position.distance_to(Vector3(0, 1.3, 0.3)) < 0.01, bowl.global_position)
	k.drop_cook(77)
	check("a friend who leaves drops it, and the host looks after it", bowl.holders.is_empty() and bowl.mine())
	give_back()


func _tidy() -> void:
	thing("jug").global_position = Vector3(0.3, 1.2, 0.2)
	k.tidy()
	await wait(0.5)
	for it in k.items:
		check("%s stands in its place" % it.kind, it.global_position.distance_to(it.home.origin) < 0.10, it.global_position - it.home.origin)
	var all := k.whole()
	check("the whole table fits in one message", var_to_bytes(all).size() < 16000, var_to_bytes(all).size())


# ------------------------------------------------------------ these two go through the pointer, like a mouse or a finger

## moves the pointer to a spot on a thing, following it if it moves
func point(it: Item, spot: Vector3, secs: float) -> void:
	var f := k.flat
	var from := f.at
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.at = from.lerp(k.my_cook().camera.unproject_position(it.global_transform * spot), smoothstep(0, 1, minf(1.0, t / secs)))


func stand(x: float) -> void:
	give_back()
	var c := k.my_cook()
	c.place = Vector2(x, -1.14)
	c.yaw = c.table_yaw()
	c.pitch = -0.75
	k.flat.at = Vector2(320, 200)
	await wait(0.2)


func pick(it: Item, spot: Vector3) -> void:
	k.flat.grip = false
	await point(it, spot, 0.3)
	await wait(0.2)
	k.flat.grip = true
	await wait(0.4)
	check("the pointer takes the " + it.kind, k.flat.hand().held == it, "took " + (k.flat.hand().held.kind if k.flat.hand().held else "nothing"))


func let_go() -> void:
	k.flat.grip = false
	await wait(0.8)


func inside(it: Item, pot: Item) -> bool:
	var d := it.global_position - pot.global_position
	return Vector2(d.x, d.z).length() < 0.15 and d.y < 0.16 and d.y > -0.01


## a full bowl goes to the pot at three speeds: nothing spills, the pot stays, and tipping it fills the pot
func _over_the_rim() -> void:
	for secs: float in [0.2, 0.5, 1.2]:
		await stand(0.42)
		var pot := thing("pot")
		var was := pot.global_position
		await pick(thing("bowl", 1), Vector3(0.08, 0.07, 0))
		await point(pot, Vector3(0, 0.1, 0), secs)
		await wait(0.4)
		k.flat.tilting = true
		for i in 48:
			await get_tree().process_frame
			k.flat.tilt = Vector2(0, 1.9 * i / 47.0)
		await wait(0.7)
		var n := 0
		for it in k.items:
			n += 1 if it.kind == "walnut" and inside(it, pot) else 0
		check("tipping the bowl fills the pot (%.1f s)" % secs, n >= 7, n)
		check("the pot stays where it is (%.1f s)" % secs, pot.global_position.distance_to(was) < 0.02, pot.global_position - was)
		k.flat.tilting = false
		await let_go()
		k.tidy()
		await wait(0.6)


func _things_in_the_pot() -> void:
	await stand(0.42)
	var pot := thing("pot")
	var was := pot.global_position
	var out := func(what: String) -> void:
		check(what + " leaves the pot in its place", pot.global_position.distance_to(was) < 0.03, pot.global_position - was)
	await pick(thing("onion"), Vector3(0, 0.04, 0))
	await point(pot, Vector3(0, 0.16, 0), 0.4)
	await wait(0.4)
	await let_go()
	check("an onion goes into the pot", inside(thing("onion"), pot), thing("onion").global_position - pot.global_position)
	out.call("an onion")
	var ladle := thing("ladle")
	await pick(ladle, Vector3(0, 0.29, 0.26))
	k.flat.at = Vector2(330, 250)
	await wait(0.6)
	check("the ladle comes out of the pot", not inside(ladle, pot), ladle.global_position - pot.global_position)
	out.call("the ladle coming out")
	await point(pot, Vector3(0, 0.16, 0), 0.4)
	await wait(0.6)
	check("the ladle goes back in", inside(ladle, pot), ladle.global_position - pot.global_position)
	out.call("the ladle going in")
	k.flat.at = Vector2(330, 250)
	await wait(0.6)
	await let_go()
	var lid := thing("lid")
	await stand(0.62)
	await pick(lid, Vector3(0, 0.085, 0))
	await point(pot, Vector3(0, 0.16, 0), 0.5)
	await wait(0.6)
	out.call("the lid")
	await let_go()
	var d := lid.global_position - pot.global_position
	check("the lid lies on the pot", d.y > 0.14 and d.y < 0.19 and lid.global_basis.y.y > 0.97, "%s up %.2f" % [d, lid.global_basis.y.y])
