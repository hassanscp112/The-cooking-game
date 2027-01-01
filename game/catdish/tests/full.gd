extends "res://tests/moving.gd"
## Everything that can have food in it is emptied into the cats' dish: one click, and nothing is left in it.
##   godot --headless --fixed-fps 60 res://catdish/tests/full.tscn -- _each [CASE ...]        AWAY=1.5: the cook stands that far off, PAST=0.2: and points so far behind its middle
##   ... -- _beside      what is empty is put down beside it, flat on the ground, from near and from far

const CASES := ["bowl_soup", "pot_soup", "bowl_pieces", "pot_stew", "board", "knife", "pan", "roast_pan", "mash_bowl", "mash_plate", "mortar", "rice_bowl", "rice_tray", "rice_plate", "noodles", "noodle_soup",
		"shrimps", "kebab", "plate_mix", "basket", "trug", "wrap", "glass", "jug", "bucket", "ladle", "scoop", "tray_bowls", "filling", "water_bowl", "hand_heap", "board_whole", "board_two", "plate_whole", "board_bare"]
var d: CatDish
var l: Liquids
var only: Array[String] = []


func tests() -> Array[Callable]:
	return [_each, _beside]


func old_table() -> bool:
	return false


func _each() -> void:
	d = k.get_node("CatDish")
	l = k.get_node("Liquids")
	(k.get_node("Cats") as Cats).set_process(false)
	for x in (k.get_node("Cats") as Cats).cats:
		x.set_process(false)
	for a in OS.get_cmdline_user_args():
		if a != "_each":
			only.append(a)
	for w in CASES:
		if only and w not in only:
			continue
		await _one(w)


func _beside() -> void:
	d = k.get_node("CatDish")
	l = k.get_node("Liquids")
	for kind: String in ["board", "big_tray", "carry_tray", "knife", "ladle", "pan", "pot", "flat_plate", "bowl"]:
		for away: float in [0.8, 1.2, 1.5, 1.8]:
			for side: float in [-0.5, 0.4]:
				var p := Vector2(d.position.x, d.position.z) + Vector2(0, -away).rotated(side)
				await stand(p.x, p.y, d.global_position + Vector3(0, 0.05, 0))
				var v := await _hold(kind)
				f.look_to(d.global_position + Vector3(0, 0.05, 0))
				await wait(0.15)
				var job := f.job
				await click()
				await wait(1.3)
				var held := f.hand().held == v
				var leans := rad_to_deg(v.global_basis.y.angle_to(Vector3.UP))
				var off := Vector2(v.global_position.x - d.position.x, v.global_position.z - d.position.z).length()
				check("%s from %.1f m, %s: %s" % [kind, away, job, "stays in the hand" if held else "%.2f m beside it, leans %.0f degrees, %.2f m high" % [off, leans, v.global_position.y - d.global_position.y]], held or job in ["stir", "throw"] or off > 0.28 and (leans < 6.0 or kind in ["knife", "ladle"]), v.global_position - d.global_position)
				for h in c.hands:
					if h.held:
						k.release(h)
				k.remove_item(v.id)
				await wait(0.1)


func _new(kind: String) -> Item:
	return k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(2.3, 1.3, -1.9)))


func _pieces(kind: String, thick := 0.014, halves := 1) -> Array[Item]:
	var o := _new(kind) as Food
	o.freeze = true
	var out: Array[Item] = []
	for p in InPan.cut(k, o, thick, halves):
		out.append(p)
	return out


## lays them into what is in the hand, in a loose heap
func _in(v: Item, some: Array[Item]) -> void:
	var r := v.round_part() * 0.45
	var n := 0
	for o in some:
		var a := n * 2.4
		var q := r * sqrt(float(n % 9) / 9.0)
		var floor_: float = v.card.solid[0].get("floor", v.card.get("tray", Vector3.ZERO).y)
		o.global_transform = Transform3D(v.global_basis * Basis.from_euler(Vector3(0, n, 0)), v.global_transform * Vector3(cos(a) * q, floor_ + 0.012 + 0.010 * (n / 9), sin(a) * q))
		n += 1
	v.fill(some)


func _rice(v: Item, ml: float) -> void:
	var g := Grains.at(k)
	var sack := _new("rice_sack")
	await wait(0.3)
	var h := g.grab(sack, ml, Vector2.ZERO, 0.1)
	g.give(v, h, Vector2.ZERO, v.round_part() * 0.6)
	k.remove_item(sack.id)


func _hold(kind: String) -> Item:
	var it := _new(kind)
	await get_tree().process_frame
	await _grab(it)
	return it


func _grab(it: Item) -> void:
	k.grab(f.hand(), it, it.use_grip(f.hand().side, Grips.best(it.card, f.hand().side, Vector3(0.05, 0.05, 0), Vector3(0, 0, 1)), Vector3(0, 0, 1)))
	await wait(0.6)


## how much is left in it: pieces, and millilitres of everything that flows
func _left(it: Item) -> String:
	if not is_instance_valid(it):
		return "gone"
	var out := {}
	if it.cargo.size():
		out.pieces = it.cargo.size()
	if l.brews.has(it.id) and l.brews[it.id].amount() > 1.0:
		out.ml = roundf(l.brews[it.id].amount())
	if Grains.at(k).ml(it) > 1.0:
		out.grains = roundf(Grains.at(k).ml(it))
	var m: Mash = (k.get_node("Mortars") as Mortars).bed(it)
	if m and not m.empty():
		out.mash = true
	if Noodles.at(k).in_it(it):
		out.noodles = roundf(Noodles.at(k).in_it(it).grams)
	if it is Skewer and not (it as Skewer).bare():
		out.kebab = true
	if it is ThinSkewer and (k.get_node("Seafood") as Seafood).threads.has(it):
		out.threaded = true
	return str(out) if out else ""


func _one(w: String) -> void:
	await stand(d.position.x, d.position.z - (float(OS.get_environment("AWAY")) if OS.has_environment("AWAY") else 0.78), d.global_position + Vector3(0, 0.05, 0))
	var v: Item
	var mo := k.get_node("Mortars") as Mortars
	match w:
		"bowl_soup", "pot_soup", "glass", "jug", "bucket", "ladle", "water_bowl":
			v = await _hold({bowl_soup = "bowl", pot_soup = "pot", glass = "glass", jug = "jug", bucket = "bucket", ladle = "ladle", water_bowl = "water_bowl"}[w])
			l.fill(v, {water = {pot_soup = 1800.0, glass = 60.0, ladle = 90.0, bucket = 4000.0}.get(w, 260.0), onion = 4.0}, 60.0)
		"bowl_pieces", "pot_stew", "pan", "roast_pan", "basket", "trug", "plate_mix", "scoop":
			v = await _hold({bowl_pieces = "bowl", pot_stew = "pot", pan = "pan", roast_pan = "roast_pan", basket = "basket", trug = "trug", plate_mix = "plate", scoop = "flat_plate"}[w])
			_in(v, _pieces("carrot", 0.012, 1))
			if w == "pot_stew":
				l.fill(v, {water = 900.0}, 60.0)
		"board", "knife":
			v = await _hold(w)
			if w == "board":
				_in(v, _pieces("onion", 0.012, 1))
			else:                                            # a heap on its blade, as sweep.gd piles it up
				for o: Food in _pieces("onion", 0.012, 1):
					(k.get_node("Cuts").heap as Heap).add(v, o)
		"board_whole", "board_two", "plate_whole", "board_bare":      # not cut, as it lay there
			v = await _hold("flat_plate" if w == "plate_whole" else "board")
			if w != "board_bare":
				_in(v, [_new("carrot")] as Array[Item])
			if w == "board_two":
				_in(v, [_new("bone")] as Array[Item])
		"hand_heap":
			v = _pieces("onion", 0.012, 1)[0]
			await _grab(v)
		"mash_bowl", "mash_plate", "mortar":
			v = await _hold({mash_bowl = "mixing_bowl", mash_plate = "flat_plate", mortar = "stone_mortar"}[w])
			mo.pour_in(v, {tahini = 60.0, yogurt = 40.0}, 18.0, v.global_position + Vector3(0.01, 0.05, 0))
		"rice_bowl", "rice_tray", "rice_plate", "filling":
			v = await _hold({rice_bowl = "bowl", rice_tray = "big_tray", rice_plate = "plate", filling = "filling_bowl"}[w])
			await _rice(v, 150.0)
		"noodles", "noodle_soup":
			v = await _hold("noodle_bowl")
			var b := _new("noodles")
			await wait(0.2)
			Noodles.at(k).say("into", [b.id, v.id])
			if w == "noodle_soup":
				l.fill(v, {water = 300.0}, 60.0)
		"shrimps":
			v = await _hold("thin_skewer")
			(v as ThinSkewer).threads = (k.get_node("Seafood") as Seafood).threads
			for i in 3:
				(k.get_node("Seafood") as Seafood).threads.push(v, _new("shrimp"))
		"kebab":
			v = k.thing(Manqal.iron(1))
			(v as Skewer).meat.made(Manqal.first_mix().copy().take(300.0), 300.0)
			await _grab(v)
		"wrap":
			v = await _hold("flatbread")
		"tray_bowls":
			v = await _hold("carry_tray")
			_in(v, _pieces("tomato", 0.014, 1))
	if v == null:
		print("SKIP  ", w)
		return
	await wait(0.4)
	var had := _left(v)
	f.look_to(d.global_position + Vector3(0, 0.05, float(OS.get_environment("PAST")) if OS.has_environment("PAST") else 0.0))
	await wait(0.15)
	var job := f.job
	await click()
	var t := 0.0
	while t < 5.0 and _left(v) not in ["", "gone"]:
		await wait(0.1)
		t += 0.1
	await wait(0.8)
	var now := _left(v)
	var ok := now in ["", "gone"] and (had != "" or k.items.any(func(o: Item) -> bool: return d.holds(o)))
	good += int(ok)
	bad += int(not ok)
	var lies := k.items.filter(func(o: Item) -> bool: return d.holds(o)).size()
	var spilt := k.items.filter(func(o: Item) -> bool: return not d.holds(o) and o.holders.is_empty() and o != v and o.inside == null and o.id >= 7000 and o.id < 35000 and Vector2(o.global_position.x - d.position.x, o.global_position.z - d.position.z).length() < 1.2).size()
	print("%s %-12s job %-7s %.1f s  had %s  left %s  in the dish: %d things, %s, spilt %d" % ["in  " if ok else "OUT ", w, job, t, had, now, lies, _left(d.dish), spilt])
	for h in c.hands:
		if h.held:
			k.release(h)
	for o in k.items.duplicate():
		if o.id >= 7000 and o.id < 35000 and o != d.dish and Vector2(o.global_position.x - d.position.x, o.global_position.z - d.position.z).length() < 2.5:
			k.remove_item(o.id)
	l.drink(d.dish, 1.0)
	mo.eaten_from(d.dish, 1.0) if mo.bed(d.dish) else null
	Grains.at(k).eaten_from(d.dish, 1.0)
	await wait(0.2)
