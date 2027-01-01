extends "res://tests/run.gd"
## Every food that can be in a hand, on a plate:   godot --headless --fixed-fps 60 res://plates/tests/probe.tscn -- part=0 of=4 plate=flat_plate

var f: FlatHands
var c: Cook
var part := 0
var of := 4
var on := "dinner_plate"
var bring := false
const AT := Vector3(0.95, 0, -0.25)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = int(a.substr(5))
		elif a.begins_with("of="):
			of = int(a.substr(3))
		elif a.begins_with("plate="):
			on = a.substr(6)
		elif a == "held":                                       # the plate is in the left hand, and the food lies there
			bring = true
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	await wait(0.5)
	var g: Guests = k.get_node("Guests")
	g.coming = false
	for it: Item in k.items.duplicate():
		if absf(it.global_position.x) < 1.75 and absf(it.global_position.z) < 0.75 and it.global_position.y > 0.8 and it.global_position.y < 1.7 and not it.card.has("fixed"):
			it.set_boss(k.me())
			k.vanish(it, false)
	var kinds := Cards.all.keys().filter(func(q: String) -> bool: return Cards.all[q].get("food", false) or Cards.all[q].get("goes_in", false) or Cards.all[q].has("eaten") or Foods.has(q))
	kinds.sort()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("kinds="):
			kinds = Array(a.substr(6).split(","))
	for i in range(part, kinds.size(), of):
		if bring:
			await _bring(kinds[i], g)
		else:
			await _one(kinds[i], g)
	get_tree().quit()


func _one(kind: String, g: Guests) -> void:
	c.place = Vector2(AT.x, -1.05)
	var p := k.make(on, k.new_id(), Transform3D(Basis(), Vector3(AT.x, Kitchen.TOP + 0.004, AT.z)))
	var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(AT.x, 1.5, -0.6)))
	if it is Food and Foods.has(kind):
		Morsels.at(k).tell(it, {done = 1.0, brown = 0.3, how = "pan", heat = 80.0})
	if it.card.has("two") or it.card.has("fixed") or it.card.has("hangs"):
		print("SKIP %s needs both hands or stays" % kind)
		k.vanish(it, false)
		k.vanish(p, false)
		return
	k._hold(c.peer, 0, it.id, it.easy_grip(c.hands[0].side, Vector3.ZERO, Vector3(0, 0.3, 1)))
	await wait(0.35)
	await look_at_place(func() -> Vector3: return p.global_position + Vector3(0, 0.015, 0), 0.15)
	await wait(0.1)
	var job := f.job
	var spot := f._spot
	var over := f.over.kind if f.over else "-"
	await click()
	await wait(0.7)
	var lies := is_instance_valid(it) and it.holders.is_empty() and it in k.riders(p)
	var d := Dish.of(k, p)
	if not lies and is_instance_valid(it):
		print("  WHY plate %s, thing %s, spot %s, held %s state %s" % [p.global_position, it.global_position, spot, not it.holders.is_empty(), f.state])
	print("%s %-16s r%.3f w%.3f job=%s over=%s what=%s word=%s bad=%s good=%s" % ["OK  " if lies else "NOT ", kind, it.round_part() if is_instance_valid(it) else 0.0, it.wide() if is_instance_valid(it) else 0.0, job, over, d.get("what", "-"), d.get("word", "-"), d.get("bad", "-"), g._good(p)])
	for h in c.hands:
		k.release(h)
	for o in k.riders(p):
		k.vanish(o, false)
	if is_instance_valid(it) and k.thing(it.id):
		k.vanish(it, false)
	if k.thing(p.id):
		k.vanish(p, false)
	await wait(0.1)


## one click on it, with the plate in the other hand
func _bring(kind: String, g: Guests) -> void:
	c.place = Vector2(AT.x, -1.05)
	var p := k.make(on, k.new_id(), Transform3D(Basis(), Vector3(AT.x - 0.5, Kitchen.TOP + 0.004, AT.z)))
	var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(AT.x, Kitchen.TOP + 0.03, AT.z)))
	if it is Food and Foods.has(kind):
		Morsels.at(k).tell(it, {done = 1.0, brown = 0.3, how = "pan", heat = 80.0})
	if it.card.has("two") or it.card.has("fixed") or it.card.has("hangs"):
		print("SKIP %s needs both hands or stays" % kind)
		k.vanish(it, false)
		k.vanish(p, false)
		return
	k._hold(c.peer, 1, p.id, p.easy_grip(c.hands[1].side, Vector3.ZERO, Vector3(0, 0.3, 1)))
	await wait(0.5)
	await look_at_place(func() -> Vector3: return it.global_transform * it.shapes_middle() if is_instance_valid(it) else AT, 0.15)
	await wait(0.1)
	var job := f.job
	var over := f.over.kind if f.over else "-"
	await click()
	await wait(0.9)
	var lies := is_instance_valid(it) and it.holders.is_empty() and it in p.cargo
	if not lies and is_instance_valid(it):
		if job != "plate":
			print("  WHY fits %s own hit %s bulk %s holds %s crate %s could %s" % [Plates.fits_on(p, it), f._hit.get("collider"), it.card.has("bulk"), Ware.holds(it), f._in_crate(it), f._could_take(it)])
		print("  WHY plate %s held %s, thing %s held %s, state %s, dish %s lies %s" % [p.global_position, not p.holders.is_empty(), it.global_position, not it.holders.is_empty(), f.state, f._dish, f._lays])
	# and it stays there when the plate is put down
	if p.holders:
		await look_at_place(func() -> Vector3: return Vector3(AT.x, Kitchen.TOP, AT.z), 0.2)
		await wait(0.15)
		await click()
		await wait(0.5)
		for h in c.hands:
			if h.held:
				print("  WHY it is still in the hand, job ", f.job, " over ", f.over)
				k.release(h)
	await wait(0.6)
	var stays := is_instance_valid(it) and it in k.riders(p)
	if lies and not stays:
		print("  WHY it was at ", it.seat, " and is at ", p.global_transform.affine_inverse() * it.global_transform, " inside ", it.inside)
	var d := Dish.of(k, p)
	print("%s %-16s r%.3f w%.3f job=%s over=%s stays=%s what=%s word=%s bad=%s good=%s" % ["OK  " if lies and stays else "NOT ", kind, it.round_part() if is_instance_valid(it) else 0.0, it.wide() if is_instance_valid(it) else 0.0, job, over, stays, d.get("what", "-"), d.get("word", "-"), d.get("bad", "-"), g._good(p)])
	for o in k.riders(p):
		k.vanish(o, false)
	if is_instance_valid(it) and k.thing(it.id):
		k.vanish(it, false)
	if k.thing(p.id):
		k.vanish(p, false)
	await wait(0.1)
