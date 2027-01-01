extends "res://grill/tests/hand.gd"
## The charcoal grill, and the iron in the embers of spit and tower, with a controller alone:
##   godot --headless --fixed-fps 60 res://grill/tests/pad.tscn [-- _steak _paints _fires]

var h := Thumb.new()


func _early() -> void:
	add_child(h)


func tests() -> Array[Callable]:
	return [_steak, _paints, _fires]


func _finds(p: Callable, there: Callable) -> bool:
	h.c = c
	var t := await h.human(p, there, 5.0)
	if t < 0.0:
		print("       can't find it: '%s', %s" % [f.job, f.over])
	return t >= 0.0


func _steak() -> void:
	var o := steak("meat")
	await at_grill(mid() + Vector3(0.2, 0.1, 0.1))
	k.grab(f.hand(), o, o.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.4)
	check("the thumb finds the grate", await _finds(mid, func() -> bool: return h.off(mid()).length() < 0.05))
	await h.squeeze(0)
	await wait(1.6)
	check("the right trigger lays it on", o.inside == grill().grate and f.hand().held == null, [o.inside, f.hand().held])
	var t := thing("grill_turner")
	check("the turner", await _finds(func() -> Vector3: return t.global_transform * Vector3(0, 0.13, 0.34), func() -> bool: return f.over == t))
	await h.squeeze(0)
	await wait(0.8)
	check("is taken", c.hands[0].held == t, c.hands[0].held)
	await _finds(func() -> Vector3: return o.global_position, func() -> bool: return f.over == o or h.off(o.global_position).length() < 0.03)
	var b := grill().iron().t.find(o.id)
	var up := b.at.basis.y if b else Vector3.ZERO
	await h.squeeze(0)
	await wait(1.6)
	b = grill().iron().t.find(o.id)
	check("and turns it over", b != null and b.at.basis.y.dot(up) < -0.5, [b.at.basis.y.dot(up) if b else null, f.job])
	await h.tap(JOY_BUTTON_B)
	await wait(1.8)
	check("B puts the turner back", f.hand().held == null, f.hand().held)
	await _finds(func() -> Vector3: return o.global_position, func() -> bool: return f.over == o)
	await h.squeeze(1)
	await wait(1.0)
	check("the left trigger takes the steak off", c.hands[1].held == o, [c.hands[0].held, c.hands[1].held])
	for a in c.hands:
		k.release(a) if a.held else null
	k.vanish(o)


func _paints() -> void:
	var o := steak("meat")
	await at_grill(mid())
	await lies(o, mid() + Vector3.UP * 0.03)
	var t: Item
	for it in k.items:
		if it is SauceTool and it.id >= Grill.FIRST and it.id < Grill.FIRST + 10:
			t = it
	await at_grill(t.global_position + Vector3(0.1, 0.05, 0.1), -0.2)
	check("the brush", await _finds(func() -> Vector3: return t.global_transform * Vector3(0, 0, 0.06), func() -> bool: return f.over == t))
	await h.squeeze(0)
	await wait(0.8)
	check("is taken", c.hands[0].held == t, c.hands[0].held)
	await at_grill(o.global_position + Vector3(0.1, 0.05, 0.1))
	check("over the meat it says brush", await _finds(func() -> Vector3: return o.global_position, func() -> bool: return f.job == "brush"), f.job)
	h.pull(0, true)
	for i in 50:
		h.right(Vector2(0.5, 0).rotated(i * 0.5))
		await wait(0.07)
	h.right(Vector2.ZERO)
	h.pull(0, false)
	await wait(0.5)
	check("held and stirred about, it paints", o.glazed.size() > 0 and Array(o.glazed[1]).max() > 0.3, o.glazed)
	k.release(f.hand()) if f.hand().held else null
	k.vanish(o)


func _fires() -> void:
	var all := k.items.filter(func(it: Item) -> bool: return it is FireIron)
	check("there are irons", all.size() > 0, all.size())
	for i: FireIron in all:
		var n := "%s %d" % [i.kind, i.id]
		var p := i.global_position + i.global_basis.z.normalized() * Vector3(1, 0, 1) * 0.9
		await stand(p.x, p.z, i.global_position + Vector3(0.15, 0.1, 0.1))
		if not await _finds(func() -> Vector3: return i.global_position, func() -> bool: return f.job == "fire"):
			check("the iron of " + n, false)
			continue
		var was := i.skin.position.z
		await h.squeeze(0)
		await wait(1.5)
		var one := i.skin.position.z
		check("a pull goes one notch on, " + n, absf(one - was) > 0.005, [was, one, Names.of(i)])
		h.pull(0, true)
		await wait(1.2)
		h.right(Vector2(0, 0.7))
		await wait(1.0)
		h.right(Vector2.ZERO)
		h.pull(0, false)
		await wait(0.6)
		check("held, the stick draws it out, " + n, absf(i.skin.position.z - one) > 0.005, [one, i.skin.position.z, Names.of(i)])
