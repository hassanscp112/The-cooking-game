extends "res://tests/moving.gd"
## The barbecue by hand: laying on, turning, brushing, rubbing, taking off.    godot --headless --fixed-fps 60 res://grill/tests/hand.tscn [-- _brush ...]
## (the hands and the walking come from tests/moving.gd)


func tests() -> Array[Callable]:
	return [_lay, _turn, _brush, _brush_limb, _on_a_board, _words, _rub]


func grill() -> Grill:
	return k.get_node("Grill")


func aim(p: Vector3) -> void:
	for i in 4:
		f.look_to(p)
		await wait(0.1)


func at_grill(look: Vector3, aside := 0.0) -> void:
	var cook: Vector2 = Places.GROUND.grill.cook
	var x := grill().global_basis.x * aside
	await stand(cook.x + x.x, cook.y + x.z, look)
	await aim(look)


func hold(secs: float) -> void:
	f.grip = true
	await wait(secs)
	f.grip = false
	await wait(0.5)


## a slice of this, flat, in the hand or on the grate
func steak(kind: String, thick := 0.022) -> Food:
	var o := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0))) as Food
	var c_ := InPan.cut(k, o, thick)
	var one := c_[c_.size() / 2]
	for p in c_:
		if p != one:
			k.vanish(p, false)
	return one


func flat(o: Food) -> void:
	var box := o.box()
	var thin: int = (box[0] as Vector3).min_axis_index()
	var up := o.global_basis * (box[1] as Basis)[thin]
	o.global_basis = Basis(Quaternion(up.normalized(), Vector3.UP)) * o.global_basis


func lies(o: Food, p: Vector3) -> void:
	flat(o)
	o.let_fall(Vector3.ZERO) if o.has_method("let_fall") else null
	o.global_position = p
	o.freeze = false
	await wait(1.2)


func mid() -> Vector3:
	return grill().grate.global_position + Vector3.UP * 0.02


func _lay() -> void:
	var o := steak("meat")
	await at_grill(mid())
	k.grab(f.hand(), o, o.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.4)
	await aim(mid())
	print("  says: '", f.job, "'")
	await click()
	await wait(1.6)
	check("a click lays it on the grate", o.inside == grill().grate and f.hand().held == null, [o.inside, f.hand().held, o.global_position - mid()])
	var b := grill().iron().t.find(o.id)
	check("and it lies flat", b != null and b.half[b.half.min_axis_index()] < 0.02 and b.at.basis.inverse().y.abs().max_axis_index() == b.half.min_axis_index(), b.half if b else null)
	await aim(o.global_position)
	print("  an empty hand over it says: '", f.job, "' over ", f.over)
	await click()
	await wait(0.8)
	check("an empty hand takes it off again", f.hand().held == o, f.hand().held)
	k.release(f.hand())
	k.vanish(o)


func _turn() -> void:
	var o := steak("meat")
	await at_grill(mid())
	await lies(o, mid() + Vector3.UP * 0.03)
	check("it lies on the grate", o.inside == grill().grate, o.inside)
	var t := thing("grill_turner")
	await aim(t.global_transform * Vector3(0, 0.13, 0.34))
	print("  over the turner: ", f.over, " '", f.job, "'")
	await click()
	await wait(0.8)
	check("takes the turner", f.hand().held == t, f.hand().held)
	await aim(o.global_position)
	print("  with the turner over the meat: '", f.job, "'")
	var b := grill().iron().t.find(o.id)
	var up := b.at.basis.y if b else Vector3.ZERO
	await click()
	await wait(1.6)
	b = grill().iron().t.find(o.id)
	check("a click turns it over", b != null and b.at.basis.y.dot(up) < -0.5, [b.at.basis.y.dot(up) if b else null])
	k.release(f.hand())
	k.vanish(o)


func _take_brush() -> SauceTool:
	var t: Item
	for it in k.items:
		if it is SauceTool and it.id >= Grill.FIRST and it.id < Grill.FIRST + 10:
			t = it
	await at_grill(t.global_position, -0.2)
	await aim(t.global_transform * Vector3(0, 0, 0.06))
	print("  over the brush: ", f.over, " '", f.job, "'")
	await click()
	await wait(0.8)
	check("takes the brush", f.hand().held == t, f.hand().held)
	return t as SauceTool


func _brush() -> void:
	var o := steak("meat")
	await at_grill(mid())
	await lies(o, mid() + Vector3.UP * 0.03)
	var t := await _take_brush()
	check("it is dry", t.ml < 0.1, t.ml)
	await at_grill(o.global_position)
	check("over the meat it says brush", f.job == "brush", f.job)
	var pot := thing("bbq_pot")
	var l_ := k.get_node("Liquids") as Liquids
	print("   takes ", Glaze.takes(o), " wet ", l_.wet(pot), " tops ", l_.tops.has(pot.id), " far ", pot.global_position.distance_to(c.head), " brews ", l_.brews.get(pot.id), " hit ", f.cook.camera.global_position)
	f.grip = true
	for n in 16:
		await wait(0.25)
		print("   %.2f  on it %.1f ml  glaze %s" % [n * 0.25 + 0.25, t.ml, Array(o.glazed[1]).map(func(x: float) -> float: return snappedf(x, 0.01)) if o.glazed else []])
	f.grip = false
	await wait(0.5)
	check("held, it fetches sauce and paints the meat by itself", o.glazed.size() > 0 and Array(o.glazed[1]).max() > 0.4, o.glazed)
	check("only the side one sees", o.glazed.size() > 0 and Array(o.glazed[1]).min() < 0.1)
	check("and it counts", float(Morsels.at(k).of(o).soaked.get("bbq_sauce", 0.0)) > 1.0, Morsels.at(k).of(o).soaked)
	k.release(f.hand())
	k.vanish(o)


func _brush_limb() -> void:
	var o := k.make("lamb_ribs", k.new_id(), Transform3D(Basis(), Vector3(0, 3, 0))) as Food
	await at_grill(mid())
	await lies(o, mid() + Vector3.UP * 0.05)
	var t := await _take_brush()
	await at_grill(o.global_transform * o.heart())
	check("over the ribs it says brush", f.job == "brush", f.job)
	f.grip = true
	var w := 0.0
	for n in 16:
		await wait(0.25)
	f.grip = false
	await wait(0.5)
	var l := o as Limb
	print("   sauce on its skin ", l.crust.pack().size(), " soaked ", Morsels.at(k).of(o).soaked, " left ", t.ml)
	check("it counts on ribs too", float(Morsels.at(k).of(o).soaked.get("bbq_sauce", 0.0)) > 1.0, Morsels.at(k).of(o).soaked)
	k.release(f.hand())
	k.vanish(o)


func _on_a_board() -> void:
	var o := steak("meat")
	var board := thing("serving_board", 1)
	await at_grill(board.global_position, -0.35)
	k.grab(f.hand(), o, o.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.4)
	await aim(board.global_position + Vector3.UP * 0.015)
	print("  over the board: '", f.job, "' ", f.over)
	await click()
	for n in 12:
		await wait(0.1)
		print("     ", grill().to_local(o.global_position), " ", f.hand().held)
	print("  in the grill's space ", grill().to_local(o.global_position), " board ", grill().to_local(board.global_position), " pot ", grill().to_local(thing("bbq_pot").global_position))
	check("it lies on the board", o.holders.is_empty() and Vector2(o.global_position.x - board.global_position.x, o.global_position.z - board.global_position.z).length() < 0.12, o.global_position - board.global_position)
	await aim(board.global_transform * Vector3(0, 0.012, 0.21))
	print("  over its handle: '", f.job, "' ", f.over)
	await click()
	await wait(1.0)
	check("the board is taken with it", f.hand().held == board, f.hand().held)
	await at_grill(mid() + grill().global_basis.z * -1.2 + Vector3.DOWN * 0.3)
	await wait(0.6)
	check("and the steak rides on it", o.global_position.distance_to(board.global_position) < 0.14, o.global_position - board.global_position)
	k.release(f.hand())
	k.vanish(o)


## how done it is inside is a word under the dot, on the grate and on a whole animal by the fire
func _words() -> void:
	var hud := main.hud as Hud
	var m := Morsels.at(k)
	var o := steak("meat", 0.024)
	var board := k.items.filter(func(i: Item) -> bool: return i.kind == "serving_board" and i.id == Grill.FIRST + 6)[0] as Item      # away from the fire, or that decides
	await lies(o, board.global_position + Vector3.UP * 0.05)
	await at_grill(o.global_position)
	await wait(0.6)
	print("  raw: '", hud._word, "'")
	check("raw meat that no fire has seen needs no word", not hud._word.contains(","), hud._word)
	for a: Array in [[0.10, 0.20, 0.0, "raw inside"], [0.30, 0.30, 0.0, "rare"], [0.65, 0.4, 0.0, "pink inside"], [1.0, 0.5, 0.0, "done"], [1.7, 0.8, 0.1, "dry"], [1.0, 1.0, 0.6, "burnt"]]:
		m.tell(o, {done = a[0], brown = a[1], black = a[2], how = "grill", heat = 60.0})
		await wait(0.4)
		check("the word for %s" % a[3], hud._word.ends_with(", " + str(a[3])), hud._word)
	k.vanish(o, false)
	var whole: Animal = null
	for it in k.items:
		if it is Animal and it.kind == "sheep":
			whole = it
	if whole == null:
		whole = k.make("sheep", k.new_id(), Transform3D(Basis(), Vector3(0, 1.0, 5.0))) as Animal
	await wait(0.5)
	check("a whole lamb as it came: no word", Names.inside(whole) == "", Names.inside(whole))
	for l in whole.here():
		m.tell(l, {done = 0.9, brown = 0.5, black = 0.0, how = "spit", heat = 60.0})
	check("all done: done", Names.inside(whole) == "done", Names.inside(whole))
	var leg := whole.here()[2]
	m.tell(leg, {done = 0.3, brown = 0.5, black = 0.0, how = "spit", heat = 60.0})
	check("one leg still raw: the whole lamb says so", Names.inside(whole) == "raw inside" and Names.inside(leg) == "raw inside", [leg.kind, Names.inside(whole), Names.inside(leg)])
	check("bread and carrots have no such word", not Steaks.has_inside("carrot") and not Steaks.has_inside("bread") and Steaks.has_inside("carp_open") and Steaks.has_inside("lamb_rack"), "")


## spices out of their bowl, by hand: take it, hold it over the meat, and they lie on it and count
func _rub() -> void:
	var o := steak("short_ribs", 0.06)
	await at_grill(mid())
	await lies(o, mid() + Vector3.UP * 0.05)
	var bowl := thing("rub_bowl")
	await at_grill(bowl.global_position, -0.2)
	await aim(bowl.global_position + Vector3.UP * 0.035)
	print("  over the bowl: ", f.over, " '", f.job, "' ", main.hud._word)
	await click()
	await wait(0.8)
	check("takes the spices", f.hand().held == bowl, f.hand().held)
	await at_grill(o.global_transform * o.heart() + Vector3.UP * 0.02)
	check("over the meat they can be strewn", f.job == "strew", [f.job, main.hud._word])
	await hold(3.0)
	var m := Morsels.at(k).of(o)
	var grams := float(m.rubbed.get("meat_rub", 0.0))
	print("   rubbed ", m.rubbed, " of ", o.mass * 1000.0, " g, seen ", o.dusted)
	check("held, they fall on it and lie there", grams > 1.0 and o.dusted.a > 0.1, [grams, o.dusted])
	k.release(f.hand())
	k.vanish(o)
