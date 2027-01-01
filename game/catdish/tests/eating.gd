extends "res://cats/tests/cats.gd"
## The cats at their dish:   godot --headless --fixed-fps 60 res://catdish/tests/eating.tscn -- _each [_meal _soup _leblebi _rice _noodles _sauce _bitter _bones _moved _out_of_reach _full _nobody]
## Something goes into the dish: they come, eat it all up, say thank you and go again; and nobody is in the cook's way.

var d: CatDish
var _n := 0


func tests() -> Array[Callable]:
	var some := OS.get_cmdline_user_args()
	return [_each.bind(some.slice(1))]


func _each(some: Array) -> void:
	all = k.get_node("Cats")
	d = k.get_node("CatDish")
	await wait(3.0)                                          # the net of ways knows every station
	for t: String in some if some else ["_meal", "_soup", "_leblebi", "_rice", "_noodles", "_sauce", "_bitter", "_bones", "_moved", "_out_of_reach", "_full", "_nobody"]:
		print("--- ", t)
		empty()
		for c in all.cats:
			c._lets_go()
			c.plan = ""
			c.full = 0.0
			c._busy = 0.0
			c._on = Callable()
			c._then = Callable()
		all._say_home()
		for c in all.cats:
			_was.erase(c.name)
		var g := Places.ground("cat_dish")
		await stand(g.cook.x - 0.3, g.cook.y, d.global_position)
		await wait(0.5)
		await call(t)
	check("no cat made a jump on its way, %.3f m in one frame" % _jumps, _jumps < 0.12)
	check("no cat was where no cat should be", _wrong.values().all(func(s: float) -> bool: return s < 1.0), _wrong)


func empty() -> void:
	for it in k.items.duplicate():
		if d.holds(it) and not it.freeze:
			k.vanish(it)
	var l := k.get_node("Liquids") as Liquids
	if l.brews.has(d.dish.id):
		l.drink(d.dish, 1.0, 0.0)
	Grains.at(k).eaten_from(d.dish, 1.0)


## so much of it falls into the dish. Food is cut small where it can be
func put(kind: String, count: int, cut := false) -> Array[Item]:
	var out: Array[Item] = []
	for i in count:
		var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(0, 2.5, 0)))
		var some: Array = InPan.cut(k, it, 0.014, 1) if cut else [it]
		await get_tree().process_frame
		for o: Item in some:
			var at := Vector2.from_angle(_n * 2.4) * 0.13 * sqrt(float(_n % 7) / 7.0)
			o.set_boss(k.me())
			o.global_transform = Transform3D(Basis.from_euler(Vector3(_n * 1.3, _n * 0.7, _n * 2.1)), d.global_position + Vector3(at.x, 0.17 + 0.02 * (_n % 5), at.y))
			o.reset_physics_interpolation()
			o.fly(Vector3.ZERO, Vector3.ZERO)
			out.append(o)
			_n += 1
			if _n % 6 == 0:
				await wait(0.06)
	return out


func left() -> float:
	return d._inside.size() * 20.0 + d.flows() + d.grain() + (40.0 if d._noodles() else 0.0)


## They come and eat, until nothing is left. What was seen: {came, most, secs, cook: seconds one stood where the cook stands}
func watch(most_secs: float) -> Dictionary:
	var r := {came = {}, most = 0, secs = 0.0, cook = 0.0, first = -1.0, bones = 0}
	while r.secs < most_secs:
		await wait(0.1)
		r.secs += 0.1
		var at := all.cats.filter(func(c: CampCat) -> bool: return c.kit.pose == "eat" and not c.kit.walking())
		for c: CampCat in at:
			r.came[c.name] = true
			if c.kit.at().distance_to(Vector2(d.position.x, d.position.z) - Vector2(d.basis.z.x, d.basis.z.z) * 0.76) < 0.30:
				r.cook += 0.1
		if at and r.first < 0.0:
			r.first = r.secs
		r.most = maxi(r.most, at.size())
		r.bones = maxi(r.bones, all.count("bone"))
		if left() < 12.0 and r.secs > 1.0:
			break
	return r


func ate(what: String, r: Dictionary, few := 2) -> void:
	check("%s: the first cat is there after %.1f s, %d of them came, %d at once, all gone after %.0f s" % [what, r.first, r.came.size(), r.most, r.secs], r.came.size() >= few and left() < 12.0 and r.first > 0.0 and r.first < 12.0, [left(), r.came.keys()])
	check("nobody stood where the cook does", r.cook < 0.3, r.cook)


func _meal() -> void:
	await put("meat", 1, true)
	await put("carrot", 1, true)
	await put("flatbread", 1)
	await wait(0.6)
	var r := await watch(90.0)
	ate("meat, carrot and bread", r, 3)
	await wait(2.5)
	check("they are fond of whoever put it there", all.cats.filter(func(c: CampCat) -> bool: return r.came.has(c.name) and c.fond == k.me()).size() >= 2, all.cats.map(func(c: CampCat) -> int: return c.fond))
	await wait(6.0)
	check("and they go away again", all.cats.filter(func(c: CampCat) -> bool: return c.plan == "dish").is_empty(), all.cats.map(func(c: CampCat) -> String: return c.plan + " " + c.kit.pose))


func _soup() -> void:
	(k.get_node("Liquids") as Liquids).fill(d.dish, {water = 900.0, cream = 100.0}, 45.0)
	ate("a litre of soup", await watch(90.0))


## what swims in a soup stays behind as a thick rest: they eat that too
func _leblebi() -> void:
	(k.get_node("Liquids") as Liquids).fill(d.dish, {water = 350.0, chickpeas = 250.0}, 45.0)
	await wait(0.4)
	ate("a bowl of leblebi", await watch(90.0))


func _rice() -> void:
	var g := Grains.at(k)
	var sack := k.make("rice_sack", k.new_id(), Transform3D(Basis(), Vector3(0, 2.5, 0)))
	await wait(0.3)
	g.give(d.dish, g.grab(sack, 500.0, Vector2.ZERO, 0.1), Vector2.ZERO, 0.15)
	k.remove_item(sack.id)
	await wait(0.6)
	check("rice is in it", d.grain() > 300.0, d.grain())
	ate("rice", await watch(90.0))


func _noodles() -> void:
	var b := k.make("noodles", k.new_id(), Transform3D(Basis(), Vector3(0, 2.5, 0)))
	await wait(0.2)
	Noodles.at(k).say("into", [b.id, d.dish.id])
	(k.get_node("Liquids") as Liquids).fill(d.dish, {water = 300.0}, 45.0)
	await wait(0.6)
	check("noodle soup is in it", d._noodles() != null and d.flows() > 200.0)
	ate("noodle soup", await watch(90.0))
	await wait(1.0)
	b = k.make("noodles", k.new_id(), Transform3D(Basis(), Vector3(0, 2.5, 0)))
	await wait(0.2)
	Noodles.at(k).say("into", [b.id, d.dish.id])
	await wait(0.6)
	check("noodles without soup", d._noodles() != null)
	for c in all.cats:
		c.full = 0.0
	ate("noodles without soup", await watch(90.0), 1)


func _sauce() -> void:
	(k.get_node("Liquids") as Liquids).fill(d.dish, {tahini = 60.0, yogurt = 40.0}, 18.0)
	await wait(0.4)
	check("sauce is in it", d.flows() > 80.0, d.flows())
	ate("sauce", await watch(90.0), 1)


## nobody likes onion and lemon: it goes last, with a face, but it goes
func _bitter() -> void:
	var on := await put("onion", 1, true)
	var me := await put("meat", 1, true)
	await wait(0.6)
	var faces := {}
	var half := -1.0
	var t := 0.0
	while t < 90.0 and (left() > 12.0 or t < 1.0):
		await wait(0.1)
		t += 0.1
		for c in all.cats:
			faces[c.kit.face.shown] = true
		if half < 0.0 and me.filter(func(x: Variant) -> bool: return is_instance_valid(x)).size() <= me.size() * 0.2:
			half = on.filter(func(x: Variant) -> bool: return is_instance_valid(x)).size() / float(on.size())
	check("the meat goes first: %.0f %% of the onion is left when it is gone" % (half * 100.0), half > 0.5)
	check("and the onion in the end too, after %.0f s" % t, left() < 12.0, left())
	check("with a face about it", faces.size() > 2, faces.keys())


func _bones() -> void:
	await put("bone", 2)
	await wait(0.6)
	var r := await watch(60.0)
	check("two bones are gone after %.0f s, %d were carried off" % [r.secs, r.bones], left() < 12.0 and r.bones == 2, left())
	var some := all.cats.filter(func(x: CampCat) -> bool: return x.plan == "bone")
	var c: CampCat = some[0] if some else null
	if c:
		check("it has the bone in its mouth", is_instance_valid(c._bone) and c._bone.global_position.distance_to(c.kit.mouth()) < 0.12, c._bone.global_position.distance_to(c.kit.mouth()) if is_instance_valid(c._bone) else -1.0)
		await wait(20.0)
		check("gnaws at it where it has peace, and nothing is left", not is_instance_valid(c._bone) and c.plan != "bone", [c.plan, c._bone])
		check("away from the dish: %.1f m" % c.kit.at().distance_to(Vector2(d.position.x, d.position.z)), c.kit.at().distance_to(Vector2(d.position.x, d.position.z)) > 0.9)


## somebody carries the dish away while they eat
func _moved() -> void:
	await put("meat", 2, true)
	await wait(5.0)
	var was := d.transform
	var at := all.cats.filter(func(c: CampCat) -> bool: return c.plan == "dish").size()
	var mine := d._inside.duplicate()
	var to := Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.6, 0.0, 5.0)).translated(Vector3.UP * Clearing.high(Vector2(0.6, 5.0)))
	for it: Variant in mine:
		if is_instance_valid(it):
			it.global_transform = to * was.affine_inverse() * it.global_transform
	d.global_transform = to
	d.dish.global_transform = to
	await wait(1.5)
	var there := all.cats.filter(func(c: CampCat) -> bool: return c.kit.pose == "eat" and not c.kit.walking() and not d.has(c))
	check("%d were eating, none of them goes on where the dish was" % at, at > 0 and there.is_empty(), there.map(func(c: CampCat) -> String: return c.name))
	var r := await watch(60.0)
	print("after it was moved: ", r, " left ", left())
	check("they come after it", r.came.size() > 0)
	d.global_transform = was
	d.dish.global_transform = was
	await wait(1.0)


## where no cat can get to it
func _out_of_reach() -> void:
	await put("carrot", 1, true)
	(k.get_node("Liquids") as Liquids).fill(d.dish, {water = 200.0}, 45.0)
	for c in all.cats:
		c.full = 999.0
	await wait(5.0)
	check("nobody can get there, it waits", left() > 200.0, left())
	d._alone = 119.0
	await wait(5.0)
	check("and as long as a cook stands beside it nothing vanishes", left() > 200.0, left())
	await stand(-5.0, 1.0, Vector3(-9, 1, 1))
	await wait(40.0)
	check("when nobody is near somebody from the forest eats it", left() < 12.0, left())


## heaped full: it still gets empty
func _full() -> void:
	for kind: String in ["potato", "carrot", "meat", "beetroot", "cucumber", "tomato"]:
		await put(kind, 1, true)
	await wait(1.0)
	var many := d._inside.size()
	check("heaped full, %d pieces" % many, many > 45)
	var r := await watch(120.0)
	ate("%d pieces" % many, r, 4)


func _nobody() -> void:
	await wait(10.0)
	check("nobody stands at the empty dish", all.cats.all(func(c: CampCat) -> bool: return c.plan != "dish"))
