extends "res://tests/wood.gd"
## Bringing wood home: sticks, the saws and the barrow:   godot --headless --fixed-fps 60 res://tests/bringing.tscn


func _tests() -> Array[Callable]:
	return [_sticks, _saws_home, _saw, _saw_by_hand, _long_saw, _barrow, _barrow_load, _barrow_ways, _barrow_calm, _barrow_wrists, _barrow_friend, _morning, _late]


func _sticks() -> void:
	var tw := w.twigs
	check("sticks lie in the whole forest", tw.at.size() > 200, tw.at.size())
	var low := 0
	for t in tw.at:
		var y := t.origin.y - Clearing.high(Vector2(t.origin.x, t.origin.z))
		low += int(y < -0.01 or y > 0.09)
	check("on the ground, not in it or over it", low < 8, low)
	var p := Vector3.ZERO
	var first := 0
	for i in 5:                                              # a mushroom may stand in the first ones
		p = tw.at[i * Twigs.EACH + 1].origin
		first = i
		await go(Vector2(p.x, p.z + 0.7))
		await look(p)
		if f.over == tw.knob:
			break
	check("a stick can be taken", f.job == "take" and f.over == tw.knob, [f.job, f.over])
	await press()
	await calm()
	await wait(0.6)
	var a := f.hand().held as Armful
	check("one click takes all that lie together", a != null and a.parts.size() == Twigs.EACH, a.parts.size() if a else -1)
	check("and they are gone from the ground", tw.there.count(0) == Twigs.EACH, tw.there.count(0))
	for i in [1, 2, 3]:
		p = tw.at[(first + i) * Twigs.EACH + 1].origin
		await go(Vector2(p.x, p.z + 0.7))
		await look(p)
		await press(0.7)
		await calm()
		await wait(0.4)
	a = f.hand().held as Armful
	check("three places are an armful", a != null and a.parts.size() == Armful.MOST, a.parts.size() if a else -1)
	await go(Vector2(0.66, 1.2))
	await wait(0.3)
	var fire := k.get_node("Fire") as Fire
	fire.camp.wood.clear()
	fire.camp.flame = 0.3
	k.my_cook().place = OnTable.by("fire", Vector2(-1.2, 3.2))
	await look(Clearing.FIRE + Vector3.UP * 0.2)
	check("they feed the fire", f.job == "feed", f.job)
	await press(2.4)
	await calm()
	await wait(0.5)
	check("a whole fire of sticks", fire.camp.wood.size() >= 9, fire.camp.wood.size())
	for i in 40:
		fire.camp.burn(1.0)
	check("burns high soon", fire.camp.flame > 0.9, fire.camp.flame)
	await drop_all()
	k.tidy()
	await wait(0.3)


func stand_at(t: Trunk, e: int) -> void:
	var p := t.global_transform * Vector3(t.cut_at(e), 0, 0) + t.global_basis.z * 1.0
	await go(Vector2(p.x, p.z))
	await look(t.global_transform * Vector3(t.cut_at(e), 0.05, 0))


func take(id: int) -> Item:
	var it := k.thing(id)
	k.grab(f.hand(), it, Grips.best(it.card, 1.0, Vector3.ZERO, Vector3(0, 0, 1)))
	f._go(FlatHands.CARRY)
	await wait(0.4)
	return it


## put away with one key they wait at their trunks again, and the small one slides off when somebody saws where it lies
func _saws_home() -> void:
	var t := w.trunks[0]
	for far: float in [4.0, 1.0]:                             # from afar it flies, from near a hand lays it there
		for id: int in [Woods.SAW, Woods.LONG_SAW]:
			var it := k.thing(id) as WoodTool
			await go(Vector2(it.home.origin.x - 0.6 * far, it.home.origin.z + 0.8 * far))
			await look(it.home.origin)
			take(id)
			await wait(0.9)
			check("in the hand it is free: %s from %s m" % [it.kind, far], it.holders.size() > 0 and not it.stuck)
			f._put_away()
			await wait(3.0)
			check("and home again at its trunk", it.stuck and it.holders.is_empty() and it.global_position.distance_to(it.home.origin) < 0.01, [it.stuck, it.holders.size(), it.global_position.distance_to(it.home.origin)])
	var s := k.thing(Woods.SAW) as WoodTool
	w.act("sawn", [0, 1, 0, k.new_id()])
	w.act("kerf", [0, 1, 0.02])
	await wait(0.5)
	check("the second round leaves it in peace", s.stuck and s.global_position.distance_to(s.home.origin) < 0.01)
	w.act("sawn", [0, 1, 1, k.new_id()])
	await wait(0.5)
	check("and it doesn't mind the end of the log being near", s.stuck and t.off[1] == 2)
	w.act("kerf", [0, 1, 0.02])
	await wait(2.5)
	var up := s.global_position.y - Clearing.high(Vector2(s.global_position.x, s.global_position.z))
	check("for the third it slides off the log to the ground", not s.stuck and up < 0.12 and s.global_position.distance_to(s.home.origin) < 1.6, [s.stuck, up, s.global_position.distance_to(s.home.origin)])
	t.fresh(1)
	take(Woods.SAW)
	await wait(0.6)
	f._put_away()
	await wait(3.0)
	check("on a new morning's tree it can lie again", s.stuck)
	k.tidy()
	await wait(0.3)


func _saw() -> void:
	var t := w.trunks[0]
	var s := k.thing(Woods.SAW) as WoodTool
	check("the small saw waits on a trunk", s.stuck and s.global_position.distance_to(t.global_transform * Vector3(1.0, 0, 0)) < 0.5, s.global_position)
	check("along it, never across", absf(s.global_basis.z.dot(t.global_basis.x)) > 0.98 and absf(k.thing(Woods.LONG_SAW).global_basis.z.dot(w.trunks[1].global_basis.x)) > 0.98)
	var long: Item = k.thing(Woods.LONG_SAW)
	var ends := [Vector3(0, 0.24, 0.675), Vector3(0, 0.24, -0.675)].map(func(p: Vector3) -> float: return (w.trunks[1].global_transform.affine_inverse() * (long.global_transform * p)).y)
	check("no handle stands up over the log, from afar that was a rifle", ends.max() < 0.0 and absf(s.global_basis.y.y) < 0.35, [ends, s.global_basis.y.y])
	var beside := s.global_position + t.global_basis.z * 0.9
	await go(Vector2(beside.x, beside.z))
	await look(s.global_transform * Vector3(0, 0, -0.1))
	await press()
	await calm()
	check("a click takes it", f.hand().held == s, f.hand().held)
	await stand_at(t, 1)
	check("over the trunk it saws", f.job == "saw", f.job)
	var was := t.to()
	var logs := w.pieces().size()
	f.grip = true
	await wait(2.0)
	check("holding saws by itself", t.deep[1] > 0.05, t.deep[1])
	for i in 60 * 8:
		if t.off[1]:
			break
		await get_tree().process_frame
	check("the round drops", t.off[1] == 1 and w.pieces().size() == logs + 1 and absf(t.to() - was + Trunk.PIECE) < 0.001, [t.off, w.pieces().size() - logs])
	await wait(1.6)
	check("and the saw goes on to the next", t.deep[1] > 0.01, t.deep)
	f.grip = false
	await calm()
	await wait(0.5)
	check("let go: the saw is in your hand", f.hand().held == s and not f.working())
	var r: WoodPiece = w.pieces()[-1]
	check("the round lies on the ground", r.global_position.y - Clearing.high(Vector2(r.global_position.x, r.global_position.z)) < 0.2, r.global_position)
	check("it is right for the block", r.shape.slim() > 0.15 and w.stacks[0].takes(r.shape), r.shape.slim())


func _saw_by_hand() -> void:
	var t := w.trunks[0]
	await stand_at(t, 1)
	var n: int = t.off[1]
	f.grip = true
	var secs := 0.0
	while t.off[1] == n and secs < 9.0:
		f.drag = Vector2(0, 0.030 if int(secs / 0.25) % 2 else -0.030)
		await get_tree().process_frame
		secs += 1.0 / 60.0
	f.grip = false
	await calm()
	check("moving away and back saws a round in a few seconds", t.off[1] == n + 1 and secs > 1.0 and secs < 4.5, secs)
	for i in 2:
		await stand_at(t, 1)
		f.grip = true
		for j in 60 * 12:
			if t.off[1] == n + 2 + i:
				break
			await get_tree().process_frame
		f.grip = false
		await calm()
	check("this end is done", t.off[1] == Trunk.EACH and t.end_at(t.global_transform * Vector3(1, 0, 0)) == 0, t.off)
	await drop_all()


func _long_saw() -> void:
	var t := w.trunks[1]
	var s := k.thing(Woods.LONG_SAW)                         # by its far handle, as it may lie before you
	k.grab(f.hand(), s, Grips.best({grips = [s.card.grips[1]]}, f.hand().side, Vector3(0, 0.1, -0.675), Vector3(0, 0, -1)))
	f._go(FlatHands.CARRY)
	await wait(0.4)
	await stand_at(t, 0)
	check("the long saw works alone", f.job == "saw", f.job)
	await wait(0.4)
	check("and the hand is at the handle on your side", f.hand().use.origin.z > 0.5, f.hand().use.origin)
	check("with both hands", f.other().held == s, f.other().held)
	f.grip = true
	var secs := 0.0
	while t.off[0] == 0 and secs < 12.0:
		await get_tree().process_frame
		secs += 1.0 / 60.0
	var alone := secs
	await wait(0.6)
	secs = 0.0
	while t.off[0] == 1 and secs < 12.0:
		w.tugs[s.id] = 1.0
		await get_tree().process_frame
		secs += 1.0 / 60.0
	f.grip = false
	await calm()
	check("with a friend at the other end it goes much faster", secs < alone * 0.62, [alone, secs])
	await drop_all()


func _morning() -> void:
	var old := w.twigs.at[0].origin
	w.dawned(2)
	check("every morning new trees and new sticks", w.trunks.all(func(t: Trunk) -> bool: return t.off == [0, 0]) and w.twigs.there.count(0) == 0 and w.twigs.at[0].origin != old)


func _late() -> void:
	w.act("kerf", [1, 0, 0.05])
	w.act("sawn", [2, 1, 0, k.new_id()])
	w.twigs.take(7)
	var data: Dictionary = bytes_to_var(var_to_bytes(w.pack()))
	w.dawned(3)
	w.unpack(data)
	check("late friends see the same", w.trunks[2].off == [0, 1] and is_equal_approx(w.trunks[1].deep[0], 0.05) and w.twigs.there[7] == 0 and w.twigs.day == 2)
	await wait(0.2)


func bw() -> Barrow:
	return k.thing(Woods.BARROW) as Barrow


func to_barrow() -> void:
	var b := bw()
	var c := k.my_cook()
	var p := b.global_position + b.global_basis.x * 0.8
	c.place = Vector2(p.x, p.z)
	await wait(0.1)
	await look(b.global_transform * Vector3(0.2, -0.03, -0.3))
	print("   to it: ", f.job, " ", f.over, " ", f._hit.get("collider"), " ", b.to_local(f._hit.get("position", Vector3.ZERO)) + Barrow.HANDS, " state ", f.state)
	await press()
	await calm()
	await wait(0.4)


func wheel(b: Barrow) -> Vector3:
	return b.global_transform * -Barrow.HANDS


func _barrow() -> void:
	var b := bw()
	var c := k.my_cook()
	check("the barrow stands by the block", b != null and b.shelved and absf(wheel(b).y - Clearing.high(Vector2(wheel(b).x, wheel(b).z))) < 0.02, wheel(b))
	var p := b.global_position + b.global_basis.x * 0.8
	await go(Vector2(p.x, p.z))
	await look(b.global_transform * Vector3(0.2, -0.03, -0.3))
	check("a hand on it takes it", f.job == "take", f.job)
	await press()
	await calm()
	await wait(0.4)
	check("with both hands", f.hand().held == b and f.other().held == b, [f.hand().held, f.other().held])
	check("you stand between its handles", Vector2(b.global_position.x, b.global_position.z).distance_to(c.place) < 0.5, c.place)
	for h in c.hands:
		check("the hand is on its handle", ShapeMath.one(b.card.solid[2 if h.side > 0 else 3], b.global_transform.affine_inverse() * (h.shown * Vector3(0, -0.020, -0.03))) < 0.03, ShapeMath.one(b.card.solid[2 if h.side > 0 else 3], b.global_transform.affine_inverse() * (h.shown * Vector3(0, -0.020, -0.03))))
	c.place = Vector2(-4.2, 8.6)
	c.yaw = -PI * 0.5
	await wait(1.0)
	var from := wheel(b)
	f.walk = Vector2(0, -1)
	var worst := 0.0
	var far := 0.0
	var turned := b.rolled
	var last := from
	for i in 60:
		await get_tree().process_frame
		var w := wheel(b)
		far += w.distance_to(last)
		last = w
		worst = maxf(worst, absf(w.y - Clearing.high(Vector2(w.x, w.z))))
	f.walk = Vector2.ZERO
	check("it rolls before you", wheel(b).distance_to(from) > 2.0 and wheel(b).x > c.place.x + 1.5, [from, wheel(b), c.place])
	check("on the ground, or just over it", worst < 0.25, worst)
	check("its wheel turned as far", absf(b.rolled - turned - far) < 0.5, [b.rolled - turned, far, wheel(b).distance_to(from)])
	await wait(0.4)
	await press()
	await calm()
	await wait(0.5)
	check("a press lets it down", f.hand().held == null and f.other().held == null and b.shelved and b.holders.is_empty())
	check("on wheel and legs", absf(wheel(b).y - Clearing.high(Vector2(wheel(b).x, wheel(b).z))) < 0.02 and b.global_basis.y.y > 0.95, wheel(b))
	var q := Vector2(b.global_position.x, b.global_position.z) + Vector2(b.global_basis.x.x, b.global_basis.x.z) * 0.0 + Vector2(-b.global_basis.z.x, -b.global_basis.z.z) * 0.8
	check("nobody walks through it", k.room_for(q, q, 0.0).distance_to(q) > 0.2, k.room_for(q, q, 0.0).distance_to(q))


## a place so far from there with nothing in between: the kitchen gets fuller and fuller
func free_way(to: Vector2, far: float) -> Vector2:
	for i in 32:
		var way := Vector2.from_angle(i * TAU / 32.0)
		if range(8, int(far * 10.0) + 4).all(func(n: int) -> bool: return k.room_for(to + way * n * 0.1, to + way * n * 0.1).distance_to(to + way * n * 0.1) < 0.01):
			return to + way * far
	return to + Vector2(far, 0)


func _barrow_load() -> void:
	var b := bw()
	w._do_clear(1)
	while w.stacks[0].parts.size() > w.stacks[0].most - 2:      # the saws have laid some on it
		w.stacks[0].take_last()
	await wait(0.3)
	var rounds := w.stacks[0].parts.size()
	for i in 3:
		var side := b.global_position + b.global_basis.x * 0.95 - b.global_basis.z * 0.8
		await go(Vector2(side.x, side.z))
		var a := k.make("armful", k.new_id(), Transform3D(Basis(), side + Vector3.UP * 0.8)) as Armful
		for n in 2:
			a.add(Timber.whole(700 + i * 2 + n, 0.095, 0.32))
		for h in k.my_cook().hands:
			k.grab(h, a, a.under(h.side))
		f._go(FlatHands.CARRY)
		await look(b.global_transform * Vector3(0, -0.10, -0.7))
		check("wood on your arms goes into it", f.job == "put" and f._job != null, [f.job, f._job])
		await press()
		await calm()
		await wait(0.6)
	check("six round logs fit", b.parts.size() == 6, b.parts.size())
	var out := 0
	for i in 6:
		var p := Transform3D(Basis(), Barrow.HANDS) * b.place(i)
		out += int(absf(p.origin.x) > 0.20 or p.origin.z < 0.40 or p.origin.z > 0.83 or p.origin.y > 0.80)
	check("and lie in it", out == 0, range(6).map(func(i: int) -> Vector3: return Barrow.HANDS + b.place(i).origin))
	await look(b.top())
	check("wood can be taken out again", f.job == "take" and f.over == b.knob, [f.job, f.over])
	await to_barrow()
	check("its handles still take the barrow", f.hand().held == b, f.hand().held)
	var c := k.my_cook()
	var s := w.stacks[0]
	c.place = free_way(Vector2(s.global_position.x, s.global_position.z), 2.9)
	c.yaw = atan2(c.place.x - s.global_position.x, c.place.y - s.global_position.z)
	b.dir = c.yaw
	await wait(0.8)
	check("beside the pile it pours out", f.job == "tip", [f.job, wheel(b), s.global_position])
	await press()
	await wait(2.0)
	check("the pile takes what it has room for", b.parts.size() + s.parts.size() == rounds + 6 and s.full(), [b.parts.size(), s.parts.size()])
	check("and you still have the barrow", f.hand().held == b and not f.working() and b.tipping == 0.0, [f.hand().held, f.state])
	await press()
	await calm()


## against the cart, trees and all: it never goes through
func _barrow_ways() -> void:
	var b := bw()
	await to_barrow()
	var c := k.my_cook()
	check("taken", f.hand().held == b)
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") else 5)
	var bad := 0
	var stuck := 0
	for i in 14:                                             # put down there from afar, its wheel may stand in a log at first: half a second to come out
		c.place = [Vector2(0, 7.0), Vector2(-8.5, 8.8), Vector2(0.9, -2.6), Vector2(19, -5), Vector2(-3, -5)][i % 5]
		c.yaw = randf_range(-PI, PI)
		await wait(0.3)
		f.walk = Vector2(randf_range(-0.4, 0.4), -1)
		f.sprint = i % 2 == 0
		var was := c.place
		for j in 90:
			c.yaw += randf_range(-0.02, 0.05)
			await get_tree().process_frame
			var w2 := Vector2(wheel(b).x, wheel(b).z)
			if j > 25 and k.room_for(w2, w2, c.stride.feet).distance_to(w2) > 0.13 or not b.global_transform.is_finite():
				bad += 1
				if OS.get_environment("SEED"):
					print("in there: ", i, " ", j, " wheel ", w2, " free ", k.room_for(w2, w2, c.stride.feet), " cook ", c.place)
		stuck += int(c.place.distance_to(was) < 0.05)
		f.walk = Vector2.ZERO
		f.sprint = false
	check("its wheel never goes through things", bad < 3, bad)
	check("and one gets on with it", stuck < 5, stuck)
	await press()
	await calm()
	await wait(0.3)


## full, at a run, sharp turns, roots and all: it goes where you look and nothing falls out
func _barrow_calm() -> void:
	var b := bw()
	while b.takes(Timber.whole(800 + b.parts.size(), 0.095, 0.32)):
		b.add(Timber.whole(800 + b.parts.size(), 0.095, 0.32))
	var much := b.parts.size()
	check("ten round logs fit", much >= 10, much)
	check("they stay under your eyes", (b.top() - wheel(b)).y < 1.05, b.top() - wheel(b))
	await wait(0.2)
	await to_barrow()
	var c := k.my_cook()
	c.place = Vector2(3.0, 9.6)
	c.yaw = PI * 0.5
	await wait(0.6)
	c.yaw = PI * 0.5 + 0.8                                    # a quick look aside: it comes along at once, and stops there
	var past := 0.0
	var late := 0
	for i in 40:
		await get_tree().process_frame
		past = maxf(past, wrapf(b.dir - c.yaw, -PI, PI))
		late += int(absf(wrapf(b.dir - c.yaw, -PI, PI)) > 0.05)
	check("it is round with you in a quarter of a second", late < 18, late)
	check("and doesn't swing on", past < 0.01, past)
	c.place = Vector2(-1.0, 9.6)
	c.yaw = PI * 0.5
	await wait(0.6)
	f.walk = Vector2(0, -1)
	f.sprint = true
	var most := 0.0
	var jerk := 0.0
	var hop := 0.0
	var lean := b.lean
	for i in 120:
		c.yaw += 0.075 * (1.0 if i % 60 < 30 else -1.0)
		await get_tree().process_frame
		most = maxf(most, absf(b.lean))
		jerk = maxf(jerk, absf(b.lean - lean))
		lean = b.lean
		var w2 := wheel(b)
		hop = maxf(hop, absf(w2.y - Clearing.high(Vector2(w2.x, w2.z))))
	f.walk = Vector2.ZERO
	f.sprint = false
	check("the sharpest turns at full speed leave it level", most <= Barrow.LEANS + 0.001 and jerk < 0.01, [most, jerk])
	check("its wheel stays on the ground", hop < 0.06, hop)
	check("nothing falls out", b.parts.size() == much and f.hand().held == b, b.parts.size())
	await press()
	await calm()
	await wait(0.4)
	while not b.parts.is_empty():
		b.take_last()


## however one looks round with it, also with its wheel against the counter: no wrist is bent like a broken one
func _barrow_wrists() -> void:
	var b := bw()
	var c := k.my_cook()
	await to_barrow()
	var bad := 0
	var box := 0
	var long := {}
	for from in [Vector2(0.5, 1.9), Vector2(-1.5, 2.4), Vector2(-2.5, 6.0)]:
		c.place = from
		c.yaw = 0.0
		f.walk = Vector2(0, -1)
		await wait(0.5)
		for i in 160:
			c.yaw = 1.3 * sin(i * 0.063)
			await get_tree().process_frame
			for h in c.hands:
				long[h] = long.get(h, 0) + 1 if rad_to_deg(h.shown.basis.z.angle_to(c.facing() * h._go)) > 70.0 else 0
				bad += int(long[h] > 18)
			var at := c.place + Vector2(-sin(b.dir), -cos(b.dir)) * Barrow.BOX
			box += int(k.room_for(at, at, c.stride.feet).distance_to(at) > 0.14)
	f.walk = Vector2.ZERO
	check("no wrist is bent far", bad == 0, bad)
	check("its box hardly ever goes through things", box < 48, box)
	await press()
	await calm()
	await wait(0.4)


func _barrow_friend() -> void:
	var b := bw()
	var c := k.my_cook()
	var o := k.add_cook(77, 1, "Friend")
	o.place = Vector2(-3, 7)
	await to_barrow()
	w._do_ride(77, b.id)
	check("a friend gets in", b.rider == 77 and o.sits.is_valid())
	await wait(0.2)
	check("and sits in it", o.head.distance_to(b.global_transform * (Barrow.SEAT + Vector3(0, Cook.SITS, 0) - Barrow.HANDS)) < 0.12, o.head)
	c.place = Vector2(-4.2, 7.4)
	c.yaw = -PI * 0.5
	await wait(1.2)
	f.walk = Vector2(0, -1)
	await wait(0.7)
	check("they go along", o.head.distance_to(b.global_transform * (Barrow.SEAT + Vector3(0, Cook.SITS, 0) - Barrow.HANDS)) < 0.15, o.head)
	f.walk = Vector2.ZERO
	check("no wood on a friend", not b.takes(Timber.whole(1, 0.09, 0.32)))
	w._do_off(77, b.id)
	check("and out again", b.rider == 0 and not o.sits.is_valid())
	await press()
	await calm()
	await wait(0.3)
	k.drop_cook(77)
	# and now you are the one who is wheeled about
	var g := k.add_cook(78, 2, "Other")
	g.place = Vector2(b.global_position.x, b.global_position.z)
	for h in g.hands:
		k._hold(78, h.number, b.id, load("res://input/jobs/wood_barrow.gd").grip_of(h.side))
	var at := b.global_position + b.global_basis.x * 0.9 - b.global_basis.z * 0.8
	await go(Vector2(at.x, at.z))
	await look(b.global_transform * Vector3(0, -0.10, -0.7))
	check("you can get into a friend's barrow", f.job == "sit", f.job)
	await press()
	await wait(0.3)
	check("you sit", c.sits.is_valid() and b.rider == k.me() and c.head.y < 1.6, c.head)
	f.walk = Vector2(1, 0)
	await wait(0.2)
	f.walk = Vector2.ZERO
	check("a step and you are out", not c.sits.is_valid() and b.rider == 0)
	await wait(0.5)
	check("on your feet", c.stride.standing and absf(c.stride.feet - k.floor_at(c.place, c.stride.feet)) < 0.05, c.stride.feet)
	k.drop_cook(78)
	await wait(0.2)
	check("its pusher has left: it stands", b.shelved and b.holders.is_empty() and b.mine())
