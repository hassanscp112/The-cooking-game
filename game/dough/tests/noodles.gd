extends "res://dough/tests/run.gd"
## Noodles from the knife: a sheet folded in layers, slicing it, shaking the strips up, and the bundle they become. No screen needed.


func tests() -> Array[Callable]:
	return [_layers, _sticks, _slices, _in_two, _leaves_some, _by_finger, _late, _cost]


const Play := preload("res://tests/play.gd")
static var HERE := Places.on_table("end_left", 0.00, -0.06)


func clear() -> void:
	for id: int in [39001, 39002, 39008]:
		k.thing(id).global_position = Vector3(6, 0.1, -3)
	for it: Item in k.items.duplicate():
		if it is Ribbons or it is NoodleBundle or it is Dough and it.id != Bakery.PIN + 1:
			k.vanish(it)


## the fold a player makes: both hands take the far edge and lay it over
func fold_over(d: Dough) -> void:
	await look(d.global_position)
	f.grip = true
	await wait(0.4)
	await drag(Vector2(0, -0.30), 0.5)
	await drag(Vector2(0, 0.20), 0.3)
	await drag(Vector2(0, 0.30), 0.35)
	f.grip = false
	await wait(1.0)


## a sheet that was folded twice, and a knife in the hand
func pack_of(g := 400.0, r := 0.16, flour := 0.5) -> Dough:
	clear()
	await stand()
	var d := Play.sheet(k, HERE, g, r)
	d.floury = flour
	await wait(0.4)
	for i in 2:
		await fold_over(d)
	return d


func takes_knife() -> void:
	f._start_take(thing("knife"))
	await wait(1.2)
	k.my_cook().yaw = k.my_cook().table_yaw()
	await wait(0.2)


func _layers() -> void:
	clear()
	await stand()
	var d := Play.sheet(k, HERE, 400.0, 0.16)
	await wait(0.4)
	var ground := d._ground_area()
	var much := d.amount()
	var thin := d.ply()
	check("a sheet is one layer", d.plies == 1.0 and not d.folded())
	await fold_over(d)
	check("folded over it is about two", d.plies > 1.6 and d.plies < 2.2 and d.folded(), d.plies)
	check("and covers half of the table it did", d._ground_area() < ground * 0.62, d._ground_area() / ground)
	await fold_over(d)
	check("and once more, about four", d.plies > 2.9 and d.plies < 4.4, d.plies)
	check("each of them is as thin as before", absf(d.ply() / thin - 1.0) < 0.22, [thin, d.ply()])
	check("nothing of it is lost", absf(d.amount() / much - 1.0) < 0.02, d.amount() / much)
	check("floured layers don't stick", d.glued < 0.1, d.glued)
	d.roll(Vector2(-0.05, 0), Vector2(0.05, 0), 0.006, Vector2(0, 0.03), 0.021)
	check("rolled again it is one dough", d.plies == 1.0 and not d.folded(), d.plies)
	k.vanish(d)


func _sticks() -> void:
	var d := await pack_of(400.0, 0.16, 0.0)
	check("without flour the layers stick to each other", d.glued > 0.6, d.glued)
	k.vanish(d)


func _slices() -> void:
	var d := await pack_of()
	var g := d.grams()
	var wide := 0.0
	await takes_knife()
	await look(d.global_position + Vector3.UP * 0.01)
	check("over a folded sheet the knife says slice", f.job == "slice", f.job)
	f.grip = true
	await wait(0.15)
	var s: Ribbons
	var last := 0
	var most := 0
	var secs := 0.0
	while secs < 14.0:
		var way := 1.0 if fmod(secs, 1.0) < 0.5 else -1.0
		f.drag += Vector2(way * 0.30 / 60.0, 0)
		await get_tree().process_frame
		secs += 1.0 / 60.0
		if s == null:
			s = thing("ribbons") as Ribbons
		if not is_instance_valid(s):
			continue
		most = maxi(most, s.cuts.size() - last)
		last = s.cuts.size()
		if s.left_over() < 0.002:
			break
	check("strips lie there", s != null and s.cuts.size() > 20, last)
	if s == null:
		return
	print("  %d noodles in %.1f s" % [s.cuts.size(), secs])
	check("one after the other", most == 1, most)
	check("in a time one doesn't yawn", secs < 12.0, secs)
	f.grip = false
	await wait(0.8)
	check("the sheet is used up", not is_instance_valid(d) or k.thing(d.id) == null)
	check("what it weighed they weigh", absf(s.grams() / g - 1.0) < 0.02, [g, s.grams()])
	check("the knife is still in the hand", f.hand().held and f.hand().held.kind == "knife")
	var what := s.what()
	print("  ", what)
	var a := s.start()
	for x in s.cuts:
		wide = maxf(wide, absf(x - a))
		a = x
	check("none as wide as a belt", wide < 0.014, wide)
	check("longer than the pack is deep", what.length_m > 0.15 and what.length_m < 0.6, what.length_m)
	await _shakes(s, what)


func _shakes(s: Ribbons, what: Dictionary) -> void:
	var knife := f.hand().held
	if knife:
		k.release(f.hand())
		knife.global_position = Places.on_table("end_left", -0.84, -0.55, 1)
		await wait(0.4)
	await look(s.global_transform * s.shapes_middle())
	check("empty hands over the strips say shake up", f.job == "shake up", f.job)
	f.grip = true
	var secs := 0.0
	var both := false
	var jump := 0.0
	var were := s._shown.duplicate()
	while secs < 12.0 and is_instance_valid(s) and k.thing(s.id) == s:
		var way := 1.0 if fmod(secs, 0.6) < 0.3 else -1.0
		f.drag += Vector2(way * 0.4 * 0.2, way * 0.4) / 60.0
		await get_tree().process_frame
		secs += 1.0 / 60.0
		both = both or f.other().mood == "reach"
		if is_instance_valid(s):
			for i in s.cuts.size():
				jump = maxf(jump, s._shown[i] - were[i])
			were = s._shown.duplicate()
	f.grip = false
	check("both hands do it", both)
	check("they come loose within a few seconds", secs > 1.0 and secs < 6.0, secs)
	check("none jumps", jump < 0.15, jump)
	await wait(0.8)
	var n := thing("noodles") as NoodleBundle
	check("they are a bundle of noodles now", n != null and thing("ribbons") == null, n)
	if n == null:
		return
	check("the same ones", n.count == what.count and absf(n.long - what.length_m) < 0.002 and absf(n.grams - what.grams) < 0.5, [n.count, n.long, n.grams])
	check("with the salt of the dough", absf(n.salt - what.salt) < 0.02 and n.salt > 1.0, n.salt)
	check("on the board, not in it", n.global_position.y > 0.87 and n.global_position.y < 0.90, n.global_position)
	await look(n.global_position + Vector3.UP * 0.01)
	await click()
	await wait(0.8)
	check("and one takes them in the hand", f.hand().held == n, f.hand().held)
	if f.hand().held:
		k.release(f.hand())
	k.vanish(n)


func _in_two() -> void:
	var d := await pack_of()
	await takes_knife()
	await look(d.global_position + Vector3.UP * 0.01)
	var many := k.items.filter(func(i: Item) -> bool: return i is Dough).size()
	await click()
	await wait(1.0)
	check("a click only cuts the pack in two", k.items.filter(func(i: Item) -> bool: return i is Dough).size() == many + 1 and thing("ribbons") == null, many)
	check("both are still folded", d.plies > 2.5, d.plies)
	clear()


## the cook stops half way: the rest is dough and stays folded, and can be sliced on
func _leaves_some() -> void:
	var d := await pack_of()
	var g := d.grams()
	await takes_knife()
	await look(d.global_position + Vector3.UP * 0.01)
	f.grip = true
	await wait(0.15)
	for n in 150:
		f.drag += Vector2((1.0 if n % 60 < 30 else -1.0) * 0.30 / 60.0, 0)
		await get_tree().process_frame
	var s := thing("ribbons") as Ribbons
	check("while the knife is in it the sheet ends at the blade", s and s.dough_id == d.id and d._mat.get_shader_parameter("crop").w == 1.0)
	f.grip = false
	await wait(0.8)
	check("strips and a rest", s and s.cuts.size() > 4 and s.dough_id == 0 and k.thing(d.id) == d, s)
	if s == null:
		return
	check("together what it was", absf((s.grams() + d.grams()) / g - 1.0) < 0.02, [g, s.grams(), d.grams()])
	check("the rest is still folded and sound", d.plies > 2.5 and sound(d) and d.folded(), d.plies)
	var gap := INF
	for p in d._rim():
		var q := s.global_transform.affine_inverse() * (d.global_transform * Vector3(p.x, 0, p.y))
		gap = minf(gap, (q.x - s.now_at()) * s.way)
	check("and begins where they end", gap > -0.006 and gap < 0.012, gap)
	await look(d.global_position + Vector3.UP * 0.01)
	check("and can be sliced on", f.job == "slice", f.job)
	clear()


func _by_finger() -> void:
	var d := await pack_of()
	var number := d.id
	await takes_knife()
	main.hud.touch = true
	await look(d.global_position + Vector3.UP * 0.01)
	var at := k.my_cook().camera.unproject_position(d.global_position + Vector3.UP * 0.01) / Vector2(main.view.view.size)
	await _finger(at, 420, func(n: int) -> Vector2: return Vector2((1.0 if n % 60 < 30 else -1.0) * 0.30 / 60.0, 0))
	var s := thing("ribbons") as Ribbons
	check("a finger that goes over it slices", s and s.cuts.size() > 12, s.cuts.size() if s else 0)
	if s == null:
		main.hud.touch = false
		return
	var knife := f.hand().held
	if knife:
		k.release(f.hand())
		knife.global_position = Places.on_table("end_left", -0.84, -0.55, 1)
	if k.thing(number):
		k.vanish(k.thing(number))
	await wait(0.5)
	var mid := s.global_transform * s.shapes_middle()
	await look(mid)
	at = k.my_cook().camera.unproject_position(mid) / Vector2(main.view.view.size)
	await _finger(at, 330, func(n: int) -> Vector2: return Vector2(0.1, 1.0) * (1.0 if n % 36 < 18 else -1.0) * 0.4 / 60.0)
	check("and shakes them up", thing("noodles") != null and thing("ribbons") == null)
	main.hud.touch = false
	clear()


## one finger goes down there, moves for so many pictures, and is lifted
func _finger(at: Vector2, many: int, by: Callable) -> void:
	var size := Vector2(get_window().size)
	var e := InputEventScreenTouch.new()
	e.position = at * size
	e.pressed = true
	Input.parse_input_event(e)
	await wait(0.4)
	var p := at
	for n in many:
		var b: Vector2 = by.call(n)
		var m := InputEventScreenDrag.new()
		m.relative = b * size.y
		p += Vector2(b.x * size.y / size.x, b.y)
		m.position = p * size
		Input.parse_input_event(m)
		await get_tree().process_frame
	e = InputEventScreenTouch.new()
	e.position = p * size
	Input.parse_input_event(e)
	await wait(0.8)


## what a friend is sent who joins now
func _late() -> void:
	var d := await pack_of()
	var o: Dough = k.make("dough", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.3)))
	o.unpack(d.pack())
	check("a late friend's sheet has the same layers", absf(o.plies - d.plies) < 0.001 and o.ply_way.distance_to(d.ply_way) < 0.001, [o.plies, d.plies])
	k.vanish(o)
	var all := NoodleCuts.at(k)
	var s := all.begin(d, 1.0)
	for i in 30:
		all.slice(s, s.from + 0.004 * (i + 1))
	all.finish(s)
	s.toss(0.0, 0.7)
	var t: Ribbons = k.make("ribbons", k.new_id(), Transform3D(Basis(), HERE + Vector3(0, 0, 0.3)))
	t.freeze = true
	t.unpack(s.pack())
	check("and the same strips", t.cuts == s.cuts and absf(t.looseness() - s.looseness()) < 0.001 and absf(t.grams() - s.grams()) < 0.01, [t.cuts.size(), t.looseness(), t.grams(), s.grams()])
	var size := s.pack().size()
	check("in a small letter", size < 4000, size)
	t.unpack(PackedByteArray([1, 2, 3]))                     # rubbish is not read
	t.unpack(var_to_bytes([1, NAN, 0.1, 1.0, PackedFloat32Array(), 0.1, 0.0, 1.0, {}, 0.1, 0.1, PackedFloat32Array(), PackedFloat32Array()]))
	check("rubbish changes nothing", t.cuts == s.cuts)
	clear()


func _cost() -> void:
	var d := await pack_of()
	var all := NoodleCuts.at(k)
	var t := Time.get_ticks_usec()
	var s := all.begin(d, 1.0)
	var began := Time.get_ticks_usec() - t
	var worst := 0
	var sum := 0
	for i in 60:
		t = Time.get_ticks_usec()
		all.slice(s, s.from + 0.0028 * (i + 1))
		var c := Time.get_ticks_usec() - t
		worst = maxi(worst, c)
		sum += c
		await get_tree().process_frame
	t = Time.get_ticks_usec()
	all.finish(s)
	var ended := Time.get_ticks_usec() - t
	s.toss(0.0, 0.3)
	t = Time.get_ticks_usec()
	for i in 50:
		s._moves = true
		s._process(0.001)
	print("  begin %.1f ms, a cut %.2f ms (worst %.2f), end %.1f ms, shaking %.3f ms a picture" % [began / 1000.0, sum / 60000.0, worst / 1000.0, ended / 1000.0, (Time.get_ticks_usec() - t) / 50000.0])
	check("a cut costs little", sum / 60000.0 < 4.0, sum / 60000.0)
	clear()
