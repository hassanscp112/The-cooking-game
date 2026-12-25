extends "res://tests/wood.gd"
## Bringing wood home: sticks, the saws and the barrow:   godot --headless --fixed-fps 60 res://tests/bringing.tscn


func _tests() -> Array[Callable]:
	return [_sticks, _saw, _saw_by_hand, _long_saw, _morning, _late]


func drop_all() -> void:
	f.grip = false
	for h in k.my_cook().hands:
		if h.held:
			k.release(h)
	await wait(0.3)


func go(p: Vector2) -> void:
	k.my_cook().place = p
	await wait(0.1)


func _sticks() -> void:
	var tw := w.twigs
	check("sticks lie in the whole forest", tw.at.size() > 200, tw.at.size())
	var low := 0
	for t in tw.at:
		var y := t.origin.y - Clearing.high(Vector2(t.origin.x, t.origin.z))
		low += int(y < -0.01 or y > 0.09)
	check("on the ground, not in it or over it", low < 8, low)
	var p := tw.at[1].origin
	await go(Vector2(p.x, p.z + 0.7))
	await look(p)
	check("a stick can be taken", f.job == "take" and f.over == tw.knob, [f.job, f.over])
	await press()
	await calm()
	await wait(0.6)
	var a := f.hand().held as Armful
	check("one click takes all that lie together", a != null and a.parts.size() == Twigs.EACH, a.parts.size() if a else -1)
	check("and they are gone from the ground", tw.there.count(0) == Twigs.EACH, tw.there.count(0))
	for i in [Twigs.EACH + 1, Twigs.EACH * 2 + 1, Twigs.EACH * 3 + 1]:
		p = tw.at[i].origin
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
	k.my_cook().place = Vector2(-1.2, 3.2)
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


func _saw() -> void:
	var t := w.trunks[0]
	var s := k.thing(Woods.SAW) as WoodTool
	check("the small saw waits on a trunk", s.stuck and s.global_position.distance_to(t.global_transform * Vector3(1.0, 0, 0)) < 0.5, s.global_position)
	check("along it, never across", absf(s.global_basis.z.dot(t.global_basis.x)) > 0.98 and absf(k.thing(Woods.LONG_SAW).global_basis.z.dot(w.trunks[1].global_basis.x)) > 0.98)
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
	var s := await take(Woods.LONG_SAW)
	await stand_at(t, 0)
	check("the long saw works alone", f.job == "saw", f.job)
	await wait(0.3)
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
