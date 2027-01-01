extends Node
## One dish with a controller alone, from the crate to a traveler who eats it: a carrot is cut on the board and goes into the pot with a mushroom, the soup
## is stirred and ladled out, and handed over. Nothing here looks, walks or takes by itself; only the minutes it cooks go by faster.
##   godot --headless --fixed-fps 60 res://tests/pad_dish.tscn [-- journey]

var main := Main.new()
var k: Kitchen
var f: FlatHands
var c: Cook
var l: Liquids
var h := Thumb.new()
var good := 0
var bad := 0
var took := 0.0                  # seconds of the game


func _ready() -> void:
	add_child(h)
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	get_tree().root.add_child.call_deferred(main)
	await h.wait(0.3)
	var journey := "journey" in OS.get_cmdline_user_args()
	Saved.start_new(true, journey)
	Settings.keep = false
	main.start()
	main.kitchen.get_node("Evening").begin()
	await h.wait(2.0)
	k = main.kitchen
	f = k.flat
	c = k.my_cook()
	h.c = c
	l = k.get_node("Liquids")
	check("it is %s" % ("a journey" if journey else "the endless one"), Journey.on == journey)
	if "where" in OS.get_cmdline_user_args():
		_where()
		get_tree().quit()
		return
	took = 0.0
	await _dish()
	print("       the whole dish took %d seconds" % took)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func _process(dt: float) -> void:
	took += dt


func check(what: String, ok: bool, more: Variant = "") -> bool:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])
	return ok


func nearest(kind: String, to: Vector3, other: Callable = func(_i: Item) -> bool: return true) -> Item:
	var best: Item = null
	for it in k.items:
		if it.kind == kind and (it.inside == null or kind == "ladle") and it.holders.is_empty() and other.call(it) and (best == null or it.global_position.distance_to(to) < best.global_position.distance_to(to)):
			best = it
	return best


func middle(it: Item) -> Vector3:
	return it.global_transform * it.shapes_middle()


## aims, and when it is meant one pull on that trigger
func press(n: int, p: Callable, there: Callable, secs := 0.12) -> bool:
	var t := await h.human(p, there)
	if t < 0.0:
		print("       can't aim: job %s over %s hit %s, %s off" % [f.job, f.over, f._hit.get("collider"), h.off(p.call())])
		return false
	if OS.has_environment("TRACE"):
		print("       press %d: job %s over %s state %d, %.1f s" % [n, f.job, f.over, f.state, t])
	await h.squeeze(n, secs)
	if OS.has_environment("TRACE"):
		print("       then: job %s over %s state %d hands %s %s" % [f.job, f.over, f.state, c.hands[0].held, c.hands[1].held])
	await h.wait(0.7)
	return true


func has(n: int) -> String:
	return c.hands[n].held.kind if c.hands[n].held else ""


func from_crate(n: int, kind: String) -> void:
	var box: Pantry.Crate = k.get_node("Pantry").crates.filter(func(b: Pantry.Crate) -> bool: return b.kind == kind)[0]
	await press(n, func() -> Vector3: return box.global_position + Vector3.UP * 0.09, func() -> bool: return f.job in ["take", "fill"] and f.over and f.over.kind == kind)


## where nothing lies on it
func free_on(board: Item) -> Vector3:
	var there := k.items.filter(func(i: Item) -> bool: return i is Food and i.holders.is_empty() and i.global_position.distance_to(board.global_position) < 0.4)
	var room := func(q: Vector3) -> float: return there.reduce(func(least: float, i: Item) -> float: return minf(least, i.global_position.distance_to(q)), 1.0)
	var best := board.global_transform * Vector3(0, 0.01, 0)
	for x: float in [-0.12, -0.06, 0.0, 0.06, 0.12]:
		for z: float in [-0.07, 0.0, 0.07]:
			var p := board.global_transform * Vector3(x, 0.01, z)
			if room.call(p) > room.call(best) + 0.005:
				best = p
	return best


## stands where one reaches it: before the table, or before the fire
func to(it: Item, aside := 0.1) -> bool:
	var p := it.global_position
	return await h.goes(Vector2(p.x + aside, (p.z - 0.68) if p.z > -1.0 else p.z + 0.85), 0.2)


func _dish() -> void:
	var table := Vector3(0, 1, -0.4)
	var board := nearest("board", table)
	var pot := nearest("pot", table) if not Journey.on else nearest("cauldron", table)      # on a journey the one over the fire
	if Journey.on:                                            # which is empty in the morning. The way to the water with a bucket is another check's
		l.fill(pot, {water = 9000.0}, 88.0)
	var box: Pantry.Crate = k.get_node("Pantry").crates.filter(func(b: Pantry.Crate) -> bool: return b.kind == "carrot")[0]
	var mush: Pantry.Crate = k.get_node("Pantry").crates.filter(func(b: Pantry.Crate) -> bool: return b.kind == "mushroom")[0]
	var mid := (box.global_position + mush.global_position) * 0.5 - box.global_basis.z * 1.20
	check("walks to the crates", await h.goes(Vector2(mid.x, mid.z)), c.place)
	await from_crate(0, "carrot")
	await from_crate(1, "mushroom")
	if not check("a carrot in the right hand, a mushroom in the left", has(0) == "carrot" and has(1) == "mushroom", [has(0), has(1)]):
		return
	var carrot := c.hands[0].held
	check("and back to the board", await h.goes(Vector2(board.global_position.x, -1.18)), c.place)
	var bare := free_on(board)
	await press(0, func() -> Vector3: return bare, func() -> bool: return f.job == "put" and f._spot.distance_to(bare) < 0.05)
	check("the carrot lies on the board, the mushroom is still there", carrot.holders.is_empty() and carrot.global_position.distance_to(board.global_position) < 0.2 and has(1) == "mushroom", [has(0), has(1), carrot.global_position])
	var knife := nearest("knife", board.global_position)
	await press(0, middle.bind(knife), func() -> bool: return f.over == knife)
	check("a knife in the right hand", has(0) == "knife", [has(0), has(1)])
	var t := await h.human(middle.bind(carrot), func() -> bool: return f.job == "cut" and f.over == carrot)
	check("over the carrot", t >= 0.0, [f.job, f.over])
	var bits := func() -> Array: return k.items.filter(func(i: Item) -> bool: return i is Food and i.kind == "carrot" and not i.shelved and i.inside == null and i.global_position.distance_to(board.global_position) < 0.5)
	h.pull(0, true)
	await h.wait(0.2)
	for x: float in [-0.35, 0.35, 0.35, -0.35]:              # along it, to one end and to the other
		h.right(Vector2(x, 0))
		await h.wait(0.9)
	h.right(Vector2.ZERO)
	await h.wait(0.2)
	h.pull(0, false)
	await h.wait(1.0)
	var many: int = bits.call().size()
	check("cut into pieces", many >= 3, many)
	await h.tap(JOY_BUTTON_B)
	await h.wait(0.8)
	check("the knife goes back to its place", has(0) == "", [has(0), has(1)])
	var into := func() -> Vector3: return Vector3(pot.global_position.x, k.rim_of(pot) - 0.05, pot.global_position.z)
	var over := func() -> bool: return f.job != "" and h.off(into.call()).length() < 0.05
	var inside := func() -> Array: return k.items.filter(func(i: Item) -> bool: return i.inside == pot)
	check("to the pot", await to(pot), c.place)
	await press(1, into, over)
	print("       left: job %s with %d spot %s pot %s" % [f.job, f._with, f._spot, pot.global_position])
	await h.wait(0.8)
	check("the left trigger drops the mushroom in", has(1) == "" and inside.call().any(func(i: Item) -> bool: return i.kind == "mushroom"), [has(0), has(1), f.job, k.items.filter(func(i: Item) -> bool: return i.kind == "mushroom" and not i.shelved).map(func(i: Item) -> Vector3: return i.global_position)])
	await h.goes(Vector2(board.global_position.x, -1.18))
	var free := free_on(board)
	await press(0, func() -> Vector3: return free, func() -> bool: return f.over == board or f.job == "put" and f._hit.get("collider") == board)
	check("the board in both hands", has(0) == "board" and has(1) == "board", [has(0), has(1), f.job, f.over])
	check("to the pot", await to(pot), c.place)
	t = await h.human(into, over)
	print("       board over the pot: job %s %s" % [f.job, f._job.get_script().resource_path.get_file() if f._job else ""])
	h.pull(0, true)
	await h.wait(0.3)
	h.right(Vector2(0, 1))
	await h.wait(1.0)
	h.right(Vector2.ZERO)
	await h.wait(1.5)
	h.pull(0, false)
	await h.wait(0.8)
	check("most pieces are in the pot", inside.call().size() - 1 > many / 2, [many, inside.call().size(), bits.call().map(func(i: Item) -> Vector3: return i.global_position)])
	await h.goes(Vector2(0.75, -1.18), 0.15)
	await press(0, func() -> Vector3: return Vector3(0.9, 1.0, -0.5), func() -> bool: return f.job == "put" and f._spot.distance_to(Vector3(0.9, 1.0, -0.5)) < 0.15)
	check("the board lies on the table again", has(0) == "" and board.global_position.y > 0.9, [has(0), board.global_position])
	await to(pot)
	var ladle := nearest("ladle", pot.global_position)
	await press(0, middle.bind(ladle), func() -> bool: return f.over == ladle)
	check("the ladle", has(0) == "ladle", [has(0), f.job, f.over])
	t = await h.human(into, func() -> bool: return f.job == "stir")
	h.pull(0, true)
	await h.wait(0.3)
	check("stirs", f.working(), [f.job, t])
	for i in 100:
		h.right(Vector2.from_angle(TAU * 1.1 * i / 60.0))
		await h.frame()
	h.right(Vector2.ZERO)
	h.pull(0, false)
	await h.wait(0.5)
	for i in 240:                                             # four minutes go by
		l._warm(pot, l.brews[pot.id], 1.0)
		l._cook(1.0)
		if i % 20 == 0:
			await h.frame()
	l.brews[pot.id].heat = 70.0
	check("it is soup", l.brews[pot.id].parts.get("broth", 0.0) + l.brews[pot.id].parts.get("glaze", 0.0) * 5.0 > 200.0, l.brews[pot.id].parts)
	var bowl := nearest("bowl", Vector3(0.8, 1, -0.3), func(b: Item) -> bool: return l.brews[b.id].amount() < 1.0 and k.riders(b).is_empty())
	await to(bowl, -0.1)
	await press(1, middle.bind(bowl), func() -> bool: return f.over == bowl)
	check("a bowl in the left hand", has(1) == "bowl" and has(0) == "ladle", [has(0), has(1), f.job])
	bowl = c.hands[1].held if has(1) == "bowl" else bowl
	await to(pot, 0.15)
	for i in 3:
		if l.brews[bowl.id].amount() > 150.0:
			break
		t = await h.human(into, func() -> bool: return f.job == "stir")
		h.pull(0, true)
		await h.wait(0.5)
		h.pull(0, false)
		await h.wait(0.8)
		print("       ladle holds %d ml, job %s" % [l.brews[ladle.id].amount(), f.job])
		t = await h.human(func() -> Vector3: return c.place3() if c.has_method("place3") else Vector3(pot.global_position.x + 0.45, 1.05, -0.35), func() -> bool: return f.job != "stir" and f.job != "" and f._job != null, 3.0)
		print("       over the table: job %s, %.1f s" % [f.job, t])
		h.pull(0, true)
		await h.wait(0.4)
		h.right(Vector2(0, 1))
		await h.wait(0.6)
		h.right(Vector2.ZERO)
		await h.wait(0.8)
		h.pull(0, false)
		await h.wait(0.7)
	check("soup in the bowl", l.brews[bowl.id].amount() > 80.0, [l.brews[bowl.id].amount(), has(0), has(1)])
	if has(0) != "ladle":
		await h.tap(JOY_BUTTON_Y)
		await h.wait(0.6)
	check("the other button lets them change hands", has(0) == "ladle" and has(1) == "bowl", [has(0), has(1)])
	await h.tap(JOY_BUTTON_B)
	await h.wait(0.9)
	check("the ladle goes home, the bowl stays", has(0) == "" and has(1) == "bowl", [has(0), has(1)])
	var g := k.get_node("Guests") as Guests
	var slate := k.get_node("Slate") as Slate
	var sold := func() -> int: return slate.meals.reduce(func(sum: int, m: Array) -> int: return sum + int(m[1]), 0)
	var before: int = sold.call()
	g.call_one()
	var there := Vector3.ZERO                                # a free place on the travelers' side
	for x: float in [-0.5, -0.2, -0.8, 0.1, -1.1, 0.4, 0.7]:
		var p := Vector3(x, 1.0, 0.36)
		if there == Vector3.ZERO and k.items.all(func(i: Item) -> bool: return i.holders.size() > 0 or Vector2(i.global_position.x - x, i.global_position.z - 0.36).length() > 0.22):
			there = p
	await h.goes(Vector2(there.x, -1.02), 0.12)
	var ok := await press(0, func() -> Vector3: return there, func() -> bool: return f.job == "put" and f._spot.distance_to(there) < 0.15)
	await h.wait(0.5)
	check("served: the bowl stands on their side", ok and has(1) == "" and bowl.global_position.z > 0.15, [there, c.place, f.job, f._spot, f._hit.get("position"), bowl.global_position])
	for i in 120:
		if sold.call() > before:
			break
		await h.wait(0.5)
	check("and somebody eats it: one more on the slate", sold.call() == before + 1, [before, sold.call()])


func _where() -> void:
	print("cook ", c.place)
	for b: Pantry.Crate in k.get_node("Pantry").crates:
		if b.kind in ["carrot", "mushroom"]:
			print("crate ", b.kind, b.global_position, b.global_basis.z)
	for i in k.items:
		if i.inside == null and not i.shelved and i.kind in ["pot", "cauldron", "board", "bowl"]:
			print(i.kind, i.id, " ", i.global_position)
	for kind: String in ["knife", "ladle"]:
		var i := nearest(kind, Vector3(0, 1, -0.4))
		print("nearest ", kind, i, i.global_position if i else Vector3.ZERO)
