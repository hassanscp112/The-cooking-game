extends "res://tests/cook_play.gd"
## Real dishes from many countries, cooked the way somebody from there would, and none of them is known to the game:
##   xvfb-run -a godot --rendering-driver opengl3 res://tests/world_play.tscn -- OUT_DIR "start; world tomato_egg; world fried_rice"
## "world all" cooks every one of them. Without a screen (--headless) it only says what they became.

var on_: OnStation
var _shots := true


func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w and w[0] == "world":
		on_ = OnStation.new(main.kitchen)
		_shots = DisplayServer.get_name() != "headless"
		main.kitchen.get_node("Guests").coming = false
		var names := w.slice(1)
		if names[0] == "all":
			names = PackedStringArray(get_method_list().map(func(m: Dictionary) -> String: return m.name).filter(func(n: String) -> bool: return n.begins_with("d_")).map(func(n: String) -> String: return n.substr(2)))
		for n in names:
			print("=== ", n)
			_clean()
			await call(("d_" if has_method("d_" + n) else "t_") + n)
		return
	await super._do(line)


# ---------------------------------------------------------------- what a cook does

func pan() -> Item:
	return InPan.pan(main.kitchen)


func iron(v: Item = null) -> Skillet:
	return _fry().irons[(v if v else pan()).id]


func soups() -> Liquids:
	return main.kitchen.get_node("Liquids")


func wait(s: float) -> void:
	await super._do("wait %f" % s)


func heat(to: float) -> void:
	iron().heat = to


func oil(ml := 15.0) -> void:
	soups().fill(pan(), {oil = ml}, 20.0)


## cut food falls into it. how: whole, sliced, half, cubes, chopped
func put(kind: String, how: String, most := 6, v: Item = null) -> Array[Item]:
	var some := on_.pieces(kind, how, most)
	await drop(some, v if v else pan())
	return some


func drop(some: Array[Item], v: Item) -> void:
	var r := v.round_part() * 0.5
	for i in some.size():
		on_._drop(some[i], v.global_position + Vector3(r * cos(i * 2.4), 0.07 + 0.012 * i, r * sin(i * 2.4)) * Vector3(sqrt((i + 1.0) / some.size()), 1.0, sqrt((i + 1.0) / some.size())))
		if i % 3 == 2:
			await wait(0.1)
	await wait(0.8)


## the pan fries on for so long. stirs: somebody goes round in it all the while
func fry(secs: float, stirs := false, at := -1.0) -> void:
	for n in int(secs):
		if at >= 0.0:
			iron().heat = at
		await on_.second("pan", [] as Array[Item])
		if stirs and n % 3 == 0:
			await _stir(0.5, 0.07)
		var g := Grains.at(main.kitchen)
		var l := g.lot(pan())
		if l and l.grams() > 0.5:
			for q in 4:
				g._cooks(0.25)


## with my own hands: I take this, look at that, and click. Says what the hand wanted to do there
func use(held: Item, v: Item, up := 0.0, long := 0.0) -> String:
	var k := main.kitchen
	var f := k.flat
	var c := k.my_cook()
	for h in c.hands:
		if h.held:
			k.release(h)
	var p := v.global_position
	var stand := Vector2(p.x + 0.1, -1.05) if absf(p.z) < 0.8 else Vector2(p.x, p.z - 0.7)
	var near := held.global_position.distance_to(p) < 2.0    # farther off something may stand in the way
	if near and k.items.any(func(o: Item) -> bool: return o.inside == held or k._lies_in(held, o)):   # taken where it stands and walked over, or what lies in it stays behind
		var q := held.global_position
		c.place = Vector2(q.x + 0.1, -1.05) if absf(q.z) < 0.8 else Vector2(q.x, q.z - 0.7)
		await _look(func() -> Vector3: return q, 0.3)
		k.grab(f.hand(), held, held.easy_grip(f.hand().side, Vector3(0, 0.05, 0), Vector3.BACK))
		_on_its_way(-3.0, held, v)
		await wait(0.5)
		_on_its_way(-2.0, held, v)
		var from := c.place
		for i in ceili(from.distance_to(stand) / 0.03):
			c.place = c.place.move_toward(stand, 0.03)
			await wait(0.017)
	else:
		c.place = stand
		k.grab(f.hand(), held, held.easy_grip(f.hand().side, Vector3(0, 0.05, 0), Vector3.BACK))
	_on_its_way(-1.0, held, v)
	await wait(0.3)
	_on_its_way(-0.5, held, v)
	await _look(func() -> Vector3: return v.global_position + Vector3.UP * (up if up > 0.0 else maxf(0.01, k.rim_of(v) - v.global_position.y - 0.03)), 0.35)
	var job := f.job
	var at: String = f.over.kind if is_instance_valid(f.over) and f.over else "-"
	f.grip = true
	var t := 0.0
	while t < (long if long > 0.0 else 7.0):                 # as long as something comes out of it
		await wait(0.25)
		t += 0.25
		_on_its_way(t, held, v)
		if long <= 0.0 and t > 1.4 and _left(held) < 1.0:
			break
	f.grip = false
	await wait(1.2)
	print("   HAND %s over %s: %s (%s)" % [held.kind, v.kind, job, at])
	return job


## millilitres and pieces in it
func _left(v: Item) -> float:
	var n := 0.0
	if soups().brews.has(v.id):
		n += soups().brews[v.id].amount()
	n += Grains.at(main.kitchen).ml(v)
	for it in main.kitchen.items:
		if it.card.get("food", false) and it.inside == v:
			n += 5.0
	return n


func let() -> void:
	var k := main.kitchen
	for h in k.my_cook().hands:
		if h.held:
			var o := h.held
			k.release(h)
			k.go_home(o)
	await wait(0.3)


## an empty one of these beside the pan
func clean_one(kind: String, x := 0.0, z := 0.0) -> Item:
	var v := thing(kind)
	if soups().brews.has(v.id):
		soups().brews[v.id] = Brew.new()
	var g := Grains.at(main.kitchen)
	if g.lots.has(v.id):
		g.lots[v.id].clear()
	for it in main.kitchen.items.duplicate():
		if it.card.get("food", false) and it != v and (it.inside == v or main.kitchen._lies_in(v, it)):
			main.kitchen.vanish(it, false)
	return v


func _on_its_way(t: float, held: Item, v: Item) -> void:
	if not "-trace" in OS.get_cmdline_user_args():
		return
	var w := ""
	for o in main.kitchen.items:
		if o.card.get("food", false) and not o.shelved and (o.kind == "meat" or o is NoodleBundle) and o.global_position.distance_to(held.global_position) < 1.5:
			w += " %s%.2v" % [o.kind.left(1), held.to_local(o.global_position)]
	print("      t x1 %.2f tip %.2f pan %.2v cargo %d | %s" % [t, held.global_basis.y.angle_to(Vector3.UP), held.global_position - v.global_position, held.cargo.size(), w])


## where the food near it is that isn't in it
func about(v: Item) -> void:
	for o in main.kitchen.items:
		if o.card.get("food", false) and o.global_position.distance_to(v.global_position) < 6.0 and not o.shelved and (o.global_position.distance_to(v.global_position) < 0.6 or o.global_position.y < 0.6):
			print("      about x1 %s %d at %s inside %s lies %s" % [o.kind, o.id, o.global_position - v.global_position, o.inside, main.kitchen._lies_in(v, o)])


func say(v: Item, name_: String) -> void:
	await wait(0.4)
	var d := Dish.of(main.kitchen, v)
	if d.is_empty():
		print("   DISH %s: NOTHING TO EAT" % name_)
	else:
		var seen := ""
		var ks: Array = d.seen.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return d.seen[a] > d.seen[b])
		for s: String in ks.slice(0, 9):
			seen += "%s %.2f  " % [s, d.seen[s]]
		print("   DISH %s: what %s how %s, %d g, %d degrees, raw %.2f right %.2f over %.2f burnt %.2f, word %s salt %.2f bad '%s' | %s | says '%s' name '%s' price %s" % [name_, d.what, d.how, d.grams, d.heat, d.raw, d.right, d.over, d.burnt, d.word, d.taste.salt, d.bad, seen, Spoken.of(d), Meal.name_for(d), Worth.price(d.what) + Worth.work(d)])
	if OS.has_environment("BITES") and OneDish.of(main.kitchen, v).dish:
		var by := {}
		for b: Dictionary in OneDish.of(main.kitchen, v).dish.bites:
			var e: Array = by.get_or_add(b.kind, [0, 0.0, 0.0, 0.0, 0.0, b.how])
			e[0] += 1
			for i in 4:
				e[i + 1] += [b.grams, b.grams * b.done, b.grams * b.brown, b.grams * b.black][i]
		for b: String in by:
			print("      %s x%d %d g done %.2f brown %.2f black %.2f %s" % [b, by[b][0], by[b][1], by[b][2] / by[b][1], by[b][3] / by[b][1], by[b][4] / by[b][1], by[b][5]])
		for b: Tumble.Bit in (_fry().pans[v.id].bits if _fry().pans.has(v.id) else []):
			var e := main.kitchen.thing(b.id) as Egg
			if e:
				print("      egg x1 mid %.2f edge %.2f rim %.2f under %.2f top %.2f firm %.2f high %.1f mm broad %.1f cm plain %.2f tone %s hot %.2f" % [e.mid, e.edge(), e.brown(), e.under, e.top, e.firm, e.tall() * 1000.0, e.broad() * 100.0, e.plain, e.tone.to_html(), iron().heat])
				print("      rays x1 ", Array(e.rays).map(func(r: Vector4) -> String: return "%.0f/%.2f/%.2f" % [r.x * 1000, r.y, r.w]))
	var at := v.global_position
	if _shots:
		var c := main.kitchen.my_cook()
		for h in c.hands:
			pass
		await super._do("cam %f %f %f %f %f %f 34" % [at.x, at.y + 0.36, at.z - 0.24, at.x, at.y + 0.02, at.z])
		await super._do("shot %s" % name_)
		await super._do("mycam")


func eggs(v: Item, n: int) -> void:
	soups().fill(v, {egg_white = Egg.WHITE * n, egg_yolk = Egg.YOLK * n}, 18.0)
	await wait(0.3)


func salt(v: Item, g: float) -> void:
	soups().season(v, {"~salt": g})


func rice(v: Item, grams: float, done := 1.0) -> void:
	var g := Grains.at(main.kitchen)
	g.give(v, Lot.handful({rice = grams}, {done = done, drunk = grams * 1.6 * done, starch = 0.3, loose = 0.8, heat = 40.0}), Vector2.ZERO, 0.07)
	await wait(0.6)


# ---------------------------------------------------------------- the dishes

## China: eggs beaten in a bowl, set in hot oil, tomatoes
func d_tomato_egg() -> void:
	var b := clean_one("bowl")
	await eggs(b, 3)
	salt(b, 1.5)
	await say(b, "tomato_egg_0")
	heat(0.7)
	oil(20)
	await wait(0.2)
	await use(b, pan())
	await let()
	await say(pan(), "tomato_egg_1")
	await fry(9, true, 0.6)
	await say(pan(), "tomato_egg_2")
	await put("tomato", "sliced", 6)
	await put("tomato", "sliced", 6)
	await fry(50, true, 0.6)
	await say(pan(), "tomato_egg_3")
	var to := clean_one("bowl")
	await use(pan(), to)
	await let()
	await say(to, "tomato_egg_4")


## China: cooked rice, egg, carrot and scallion in a hot pan
func d_fried_rice() -> void:
	heat(0.6)
	oil(25)
	await put("carrot", "chopped", 30)
	await fry(8, true, 0.6)
	var b := clean_one("bowl")
	await rice(b, 120)
	await use(b, pan())
	await let()
	await say(pan(), "fried_rice_1")
	await fry(8, true, 0.6)
	await eggs(pan(), 2)
	await say(pan(), "fried_rice_2")
	await fry(10, true, 0.6)
	salt(pan(), 2.0)
	await say(pan(), "fried_rice_3")
	var to := clean_one("bowl")
	await use(pan(), to)
	await let()
	await say(to, "fried_rice_4")


## everywhere: flour, egg and milk or water, poured into a hot pan
func d_pancake() -> void:
	var b := clean_one("bowl")
	await eggs(b, 1)
	soups().fill(b, {water = 120.0, cream = 30.0}, 18.0)
	Grains.at(main.kitchen).give(b, Lot.handful({flour = 90.0}), Vector2.ZERO, 0.04)
	await wait(1.0)
	await use(thing("mixing_spoon"), b, 0.0, 4.0)
	await let()
	await say(b, "pancake_0")
	heat(0.6)
	oil(8)
	await use(b, pan())
	await let()
	await say(pan(), "pancake_1")
	await fry(20, false, 0.55)
	await say(pan(), "pancake_2")
	turn_all()
	await fry(16, false, 0.55)
	await say(pan(), "pancake_3")


## cooked noodles in the pan with pepper and beef
func d_chow_mein() -> void:
	heat(0.75)
	oil(25)
	await put("meat", "sliced", 5)
	await put("pepper", "sliced", 6)
	await fry(25, true, 0.7)
	var n := Noodles.make(main.kitchen, Transform3D(Basis(), pan().global_position + Vector3.UP * 0.2), {grams = 200.0})
	Noodles.at(main.kitchen)
	n.set_cooked(1.0)
	on_.all.tell(n, {done = 1.0, how = "pot"})
	on_._drop(n, pan().global_position + Vector3.UP * 0.1)
	await wait(1.5)
	await say(pan(), "chow_mein_1")
	await fry(30, true, 0.7)
	await say(pan(), "chow_mein_2")
	var to := clean_one("noodle_bowl")
	on_._drop(to, _board() + Vector3(0.0, 0.03, 0.0))
	await wait(0.6)
	await use(pan(), to)
	print("      left x1 ", on_._in(pan()) if on_.has_method("_in") else main.kitchen.riders(pan()))
	await let()
	about(to)
	await say(to, "chow_mein_3")


## chicken in flour, egg and crumbs
func d_schnitzel() -> void:
	var c := on_.pieces("chicken_fillet", "sliced", 1)
	await drop(c, clean_one("rib_dish"))
	heat(0.65)
	oil(60)
	await drop(c, pan())
	await fry(30, false, 0.6)
	await say(pan(), "schnitzel")


## potatoes in cream under cheese, in the oven
func d_gratin() -> void:
	var v := pan()
	await put("potato", "sliced", 8)
	soups().fill(v, {cream = 150.0}, 18.0)
	await put("melting_cheese", "sliced", 4)
	await say(v, "gratin_0")
	iron().above = 0.8
	for n in 90:
		iron().above = 0.8
		iron().heat = 0.5
		for i in 8:
			iron().cook(0.125, _fry().sears, main.kitchen, _fry()._show)
		if n % 10 == 9:
			_fry()._report()
			await wait(0.05)
	iron().above = 0.0
	await say(v, "gratin_1")


## potato sticks in a pot of hot oil
func d_deep_fry() -> void:
	var v := on_.pot()
	hot_oil(1500.0)
	var some := on_.pieces("potato", "sliced", 6)
	await drop(some, v)
	await deep(24)
	await say(v, "deep_fry")


## rice on a plate with a tomato stew over it
func d_rice_and_stew() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({water = 600.0}, 95.0)
	await put("meat", "cubes", 5, v)
	await put("tomato", "sliced", 6, v)
	for n in 120:
		await on_.second("pot", [] as Array[Item])
	salt(v, 6.0)
	await say(v, "rice_and_stew_0")
	for kind: String in ["plate", "flat_plate", "bowl"]:
		var to := clean_one(kind)
		await rice(to, 80)
		var l := thing("ladle")
		soups()._pass(v.id, l.id, soups().brews[v.id].take(150.0), 90.0)
		await use(l, to)
		await let()
		await say(to, "rice_and_stew_" + kind)


## butter, flour, cream
func d_white_sauce() -> void:
	heat(0.45)
	soups().fill(pan(), {dihn = 30.0}, 60.0)
	Grains.at(main.kitchen).give(pan(), Lot.handful({flour = 30.0}), Vector2.ZERO, 0.05)
	await wait(0.5)
	await fry(14, true, 0.45)
	await say(pan(), "white_sauce_0")
	soups().fill(pan(), {cream = 200.0}, 18.0)
	await fry(25, true, 0.45)
	await say(pan(), "white_sauce_1")


## sugar melts and goes brown
func d_caramel() -> void:
	heat(0.6)
	soups().season(pan(), {"~sweet": 40.0})
	await fry(3, false, 0.6)
	await say(pan(), "caramel_0")
	await fry(11, false, 0.6)
	await say(pan(), "caramel_1")
	soups().fill(pan(), {cream = 60.0}, 20.0)
	await fry(6, true, 0.5)
	await say(pan(), "caramel_2")


## potatoes boiled, mashed, with butter and cream
func d_mash() -> void:
	var v := clean_one("mixing_bowl")
	var some := on_.pieces("potato", "sliced", 9)
	for o in some:
		on_.all.tell(o, {done = 1.1, how = "pot"}) if on_.all.has_method("tell") else null
	await drop(some, v)
	await say(v, "mash_0")
	var p := thing("stone_pestle")
	for i in 6:
		await use(p, v, 0.03, 2.0)
	await say(v, "mash_1")
	await let()


## why does a tangle of noodles not leave the pan?
func t_tip_noodles() -> void:
	heat(0.3)
	oil(15)
	var n := Noodles.make(main.kitchen, Transform3D(Basis(), pan().global_position + Vector3.UP * 0.2), {grams = 200.0})
	n.set_cooked(1.0)
	on_.all.tell(n, {done = 1.0, how = "pot"})
	on_._drop(n, pan().global_position + Vector3.UP * 0.1)
	await wait(1.5)
	var to := clean_one("noodle_bowl")
	on_._drop(to, _board() + Vector3(0.0, 0.03, 0.0))
	await wait(0.6)
	var k := main.kitchen
	k.left.connect(func(o: Item, from: Item, into: Item) -> void: print("   LEFT %s out of %s into %s, mine %s" % [o.kind, from.kind if from else "-", into.kind if into else "-", o.mine()]))
	var t: Tumble = _fry().pans[pan().id]
	print("   bits ", t.bits.size(), " flat ", t.bits[0].flat if t.bits else 0.0, " brim ", t.brim)
	use(pan(), to)
	for i in 16:
		await wait(0.5)
		print("   t %.1f  bits %d  tilt %.2f  n at %s on %d inside %s" % [i * 0.5, t.bits.size(), pan().global_basis.y.y, n.global_position if is_instance_valid(n) else "gone", n.on if is_instance_valid(n) else -1, n.inside.kind if is_instance_valid(n) and n.inside else "-"])
	await say(to, "tip_noodles")


func t_flows() -> void:
	for k: String in Brew.KINDS:
		var l := Larder.line(k)
		if l.flows or not Larder.has(k):
			print("   : ", k, " has ", Larder.has(k), " wet ", l.wet, " fat ", l.fat, " sort ", Skillet.sort(k), " thick ", Brew.KINDS[k].thick, " tint ", Brew.KINDS[k].tint)


## so much of it in a bowl: flour, or what was crushed in a mortar
func bowl_of(kind: String, grams: float, x := 0.0) -> Item:
	var v := clean_one("bowl", x)
	if Grain.ALL.has(kind):
		Grains.at(main.kitchen).give(v, Lot.handful({kind: grams}), Vector2.ZERO, 0.05)
	await wait(0.4)
	return v


var _aside := 0

## it goes into this vessel, lies there, and a hand takes it out again
func dip(o: Item, v: Item, secs := 1.6) -> void:
	var k := main.kitchen
	on_._drop(o, v.global_position + Vector3(0.0, 0.10, 0.0))
	await wait(secs)
	var h := k.my_cook().hands[0]
	k.grab(h, o, Transform3D())
	await wait(0.35)
	k.release(h)
	_aside += 1
	on_._drop(o, thing("board").global_position + Vector3(0.07 * (_aside % 3 - 1), 0.05, 0.05 * (_aside / 3 % 2)))
	await wait(0.2)


## Vienna, Milan, Tokyo: flour, egg, crumbs (here the grains of bulgur), and into hot fat
func d_cutlet() -> void:
	var some := on_.pieces("chicken", "whole", 1)
	var f := await bowl_of("flour", 80.0)
	for o in some:
		await dip(o, f)
	_crust(some, "flour")
	var b := clean_one("bowl")
	await eggs(b, 2)
	for o in some:
		await dip(o, b)
	_crust(some, "egg")
	f = await bowl_of("bulgur", 80.0)
	for o in some:
		await dip(o, f)
	_crust(some, "crumbs")
	heat(0.62)
	oil(40)
	await drop(some, pan())
	await close(some[0], "cutlet_0")
	await fry(14, false, 0.6)
	await turn_over(some)
	await say(pan(), "cutlet_1")
	await fry(14, false, 0.6)
	await say(pan(), "cutlet_2")
	await close(some[0], "cutlet_3")
	_crust(some, "fried")


## Japan, and everywhere else: vegetables through a thin batter of flour, egg and cold water into plenty of hot oil
func d_tempura() -> void:
	var b := clean_one("bowl")
	await eggs(b, 1)
	soups().fill(b, {water = 90.0, flour = 75.0}, 12.0)
	var some: Array[Item] = on_.pieces("aubergine", "sliced", 3) + on_.pieces("mushroom", "whole", 2)
	for o in some:
		await dip(o, b, 1.0)
	_crust(some.slice(0, 1), "batter")
	heat(0.66)
	oil(110)
	await drop(some, pan())
	await close(some[0], "tempura_0")
	await fry(10, false, 0.66)
	await turn_over(some)
	await fry(10, false, 0.66)
	await say(pan(), "tempura_1")
	await close(some[0], "tempura_2")


## a picture of it from near
func close(o: Item, name_: String) -> void:
	if _shots and is_instance_valid(o):
		var at := o.global_position
		await super._do("cam %f %f %f %f %f %f 30" % [at.x + 0.03, at.y + 0.17, at.z - 0.15, at.x, at.y, at.z])
		await super._do("shot %s" % name_)
		await super._do("mycam")


func turn_over(some: Array[Item]) -> void:
	_fry().turn(pan(), PackedInt32Array(some.filter(func(o: Variant) -> bool: return is_instance_valid(o)).map(func(o: Item) -> int: return o.id)), Vector3.RIGHT)
	await wait(0.6)


func _crust(some: Array[Item], when: String) -> void:
	for o in some:
		var m := Morsels.at(main.kitchen).of(o)
		print("      crust x1 after %s: %s set %.2f look %s rough %.2f wet %.2f brown %.2f skin %.0f" % [when, str(m.crust), m.crust_set, str(m.crust_look), m.crust_rough, m.crust_wet, m.brown - m.crust_from, Crusts.skin_of(o)])


## a pot of hot oil, and it stays hot
func hot_oil(ml := 1100.0) -> Item:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({oil = ml}, 150.0)
	on_.all._iron[v.id] = 0.62
	return v


func deep(secs: int) -> void:
	for s in secs * 2:
		on_.all._iron[on_.pot().id] = 0.62
		on_.all._in_pots(0.5)
		if s % 2 == 0:
			await wait(0.15)


## India, Iraq, everywhere: batter with onion and herbs, by the spoonful into hot oil
func d_fritters() -> void:
	var b := clean_one("bowl")
	await eggs(b, 1)
	soups().fill(b, {"water": 60.0, "flour": 75.0, "parsley": 2.0, "~salt": 1.6}, 15.0)
	var v := hot_oil()
	await wait(0.3)
	await use(b, v)
	await say(v, "fritters_0")
	await deep(16)
	await say(v, "fritters_1")
	for o in main.kitchen.items:
		if o is Curd:
			await close(o, "fritters_2")
			break


## Hungary, Germany, the Alps: a stiff batter into boiling water
func d_spaetzle() -> void:
	var b := clean_one("bowl")
	await eggs(b, 2)
	soups().fill(b, {"water": 30.0, "flour": 110.0, "~salt": 1.5}, 15.0)
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"water": 1400.0, "~salt": 10.0}, 99.0)
	await wait(0.3)
	await use(b, v)
	await say(v, "spaetzle_0")
	for s in 20:
		await on_.second("pot", [] as Array[Item])
	await say(v, "spaetzle_1")


# ---------------------------------------------------------------- dough with something in it

## a round sheet of dough on the board's table: so wide, so heavy
func disc(r := 0.046, grams := 13.0, x := 0.03, z := 0.0) -> Dough:
	var k := main.kitchen
	var b := clean_one("board")
	for o in k.items.duplicate():
		if o.card.get("food", false) and o.holders.is_empty() and o.inside == null and Vector2(o.global_position.x - b.global_position.x, o.global_position.z - b.global_position.z).length() < 0.24:
			k.vanish(o, false)
	var at := b.global_position + Vector3(x, 0, z)
	var d := k.make("dough", k.new_id(), Transform3D(Basis(), Vector3(at.x, k.rim_of(b) + 0.001, at.z))) as Dough
	var by := r / d.radius
	var less := grams / d.grams()
	for i in d.N:
		d.x[i] *= by
		d.z[i] *= by
		d.v[i] *= less
	for n: String in d.mix:
		d.mix[n] = float(d.mix[n]) * less
	for i in 60:
		d._level(0.2)
	d._dirty = true
	d.kneaded = 1.0
	d.new = false
	d._new_body()
	d.reset_physics_interpolation()
	await wait(0.3)
	print("      dough x1 r %.3f tall %.4f grams %.1f" % [d.radius, d.tall, d.grams()])
	return d


## a little of it, cut small
func bit(kind: String, grams: float) -> Array[Item]:
	var l := Foods.whole(kind)
	var want := grams * 0.001 / float(Foods.ALL[kind].density)
	for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
		if l.volume > want * 1.1:
			var span := l.along(axis)
			var side := minf((span.y - span.x) * 0.5, maxf(pow(want, 1.0 / 3.0), want / maxf(l.volume, 1e-9) * (span.y - span.x)))
			var two := l.cut(axis, (span.x + span.y) * 0.5)
			if two:
				var three: Dictionary = two.over.cut(axis, (span.x + span.y) * 0.5 + side)
				l = three.under if three else two.over
	var o := Food.new()
	o.lump = l
	o.root = -5
	o.setup(kind, main.kitchen.new_id(), Transform3D(Basis(), Vector3(0, 3, 0)), main.kitchen)
	main.kitchen.add_item(o)
	var out: Array[Item] = []
	out.assign(InPan.chopped(main.kitchen, o, 0.007, 0.007))
	print("      bit x1 %s %.1f g of %.1f in %d" % [kind, out.reduce(func(sum: float, i: Item) -> float: return sum + i.mass, 0.0) * 1000.0, grams, out.size()])
	return out


## these lie on it
func lay_on(d: Dough, some: Array[Item], wide := 0.3, off := Vector3.ZERO) -> void:
	for i in some.size():
		on_._drop(some[i], d.global_position + off + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * d.radius * wide * sqrt((i + 0.3) / some.size()) + Vector3.UP * (0.02 + 0.008 * i))
	await wait(0.9)


## my empty hand over it: held still, or pushed that way (to the right, away from me)
func shut(d: Dough, push := Vector2.ZERO, name_ := "") -> Turnover:
	var k := main.kitchen
	var f := k.flat
	await let()
	k.my_cook().place = Vector2(d.global_position.x + 0.05, -1.05)
	await _look(func() -> Vector3: return d.global_position + Vector3.UP * 0.01, 0.5)
	var job := f.job
	var all: Turnovers = k.get_node("Bakery/Turnovers")
	print("      look x1 %s at %s, ready %s, lies %s tall %.4f bend %s pull %s, on it %.1f g" % [job, f.over, all.ready_for(d), d.lies(), d.tall, d.bend, d.pull, Turnovers.grams_of(all.filling(d))])
	var before := k.of("turnover").map(func(o: Item) -> int: return o.id)
	f.grip = true
	var t := 0.0
	var shot := 0
	while t < 2.2:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if push and t < 0.3:
			_push(push * dt * 0.5)
		if name_ and _shots and t > [0.35, 0.62, 0.95, 9.9][shot]:
			shot += 1
			await super._do("shot %s_h%d" % [name_, shot])
	f.grip = false
	await wait(0.5)
	var out: Turnover = null
	for o in k.of("turnover"):
		if not o.id in before:
			out = o
	print("   CLOSE %s: %s" % [job, "nothing" if out == null else "%s %.1f g %s" % [["folded", "gathered", "rolled", "flat"][out.build.as_], out.mass * 1000.0, str(out.made.mix)]])
	return out


func _push(by: Vector2) -> void:
	main.kitchen.flat.drag += Vector2(by.x, -by.y)


## China: minced lamb and onion on a thin round of dough, folded, boiled
func boil(seconds: int) -> void:
	await wait(1.2)
	for s in seconds:
		await on_.second("pot", [] as Array[Item])


func d_jiaozi() -> void:
	var d := await disc()
	await lay_on(d, bit("lamb", 9.0) + bit("onion", 5.0))
	for e: Array in (main.kitchen.get_node("Bakery").turnovers as Turnovers).filling(d):
		print("      on it x1 %s %.1f g at %s %s" % [e[0].kind, e[0].grams, str(e[2]), e[1].to_html()])
	await close(d, "jiaozi_0")
	var o := await shut(d, Vector2(0, 1), "jiaozi")
	if o == null:
		return
	await close(o, "jiaozi_1")
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"water": 1400.0, "~salt": 10.0}, 99.0)
	on_._drop(o, v.global_position + Vector3.UP * 0.25)
	await boil(40)
	await say(v, "jiaozi_2")


## the same dough gathered up over it
func d_bao() -> void:
	var d := await disc(0.060, 42.0)
	await lay_on(d, bit("meat", 22.0) + bit("onion", 8.0))
	await close(d, "bao_0")
	var o := await shut(d, Vector2.ZERO, "bao")
	if o:
		await close(o, "bao_1")


## the same one fried in a little oil, like a pot sticker, then cut through
func d_potsticker() -> void:
	var d := await disc()
	await lay_on(d, bit("lamb", 9.0) + bit("carrot", 5.0))
	var o := await shut(d, Vector2(1, 0))
	if o == null:
		return
	await heat(0.6)
	await oil(12.0)
	on_._drop(o, pan().global_position + Vector3(0, 0.06, 0))
	await fry(13.0)
	await close(o, "potsticker_0")
	await turn_over([o] as Array[Item])
	await fry(10.0)
	await close(o, "potsticker_1")
	await halved(o, "potsticker_2")


## potato and onion in a bigger one, deep fried
func d_samosa() -> void:
	var d := await disc(0.062, 30.0)
	await lay_on(d, bit("potato", 30.0) + bit("onion", 10.0), 0.4)
	await close(d, "samosa_0")
	var o := await shut(d, Vector2(-1, 0))
	if o == null:
		return
	var v := hot_oil()
	on_._drop(o, v.global_position + Vector3.UP * 0.25)
	await wait(1.0)
	await deep(30)
	await close(o, "samosa_1")
	await halved(o, "samosa_2")


## a wide sheet covered with pieces, rolled up and baked
func d_strudel() -> void:
	var d := await disc(0.13, 150.0, 0.0, 0.03)
	var some: Array[Item] = []
	for i in 4:
		some.append_array(bit("carrot", 9.0))
	await lay_on(d, some, 0.75)
	await close(d, "strudel_0")
	var o := await shut(d, Vector2(0, 1), "strudel")
	if o == null:
		return
	await close(o, "strudel_1")
	var got := await on_.put("oven", [o] as Array[Item])
	print("      oven x1 takes it: ", not got.is_empty())
	for s in 110:
		await on_.second("oven", got)
	await close(o, "strudel_2")
	o.shelve(false)
	on_._drop(o, _board() + Vector3.UP * 0.05)
	await wait(0.8)
	await halved(o, "strudel_3")


## Italy: a pizza with sauce and cheese, and then it is folded over
func d_calzone() -> void:
	var d := await disc(0.13, 190.0, 0.0, 0.03)
	await lay_on(d, bit("tomato", 24.0), 0.3, Vector3(0, 0, 0.055))
	var ps: Pizzas = main.kitchen.get_node("Pizzas")
	var p := ps.at(d)
	for i in 30:
		p.strew(Vector2(cos(i * 2.4), sin(i * 2.4) * 0.5 + 0.55) * 0.075 * sqrt(i / 30.0), 1.5, i * 1.3)
	await wait(0.5)
	await close(d, "calzone_0")
	var o := await shut(d, Vector2(0, 1), "calzone")
	if o == null:
		return
	await close(o, "calzone_1")
	var got := await on_.put("oven", [o] as Array[Item])
	for s in 130:
		await on_.second("oven", got)
	await close(o, "calzone_2")
	o.shelve(false)
	on_._drop(o, _board() + Vector3.UP * 0.05)
	await wait(0.8)
	await halved(o, "calzone_3")


## Hungary, India, the Balkans: a flat dough with nothing in it, in hot oil. And a little ball of dough beside it
func d_langos() -> void:
	var v := hot_oil()
	var d := await disc(0.060, 45.0)
	d.puff = 0.6
	on_._drop(d, v.global_position + Vector3.UP * 0.25)
	await wait(0.8)
	var b := await disc(0.022, 24.0)
	b.puff = 0.6
	on_._drop(b, v.global_position + Vector3(0.06, 0.25, 0.05))
	await wait(0.8)
	await say(v, "langos_0")
	await deep(26)
	await say(v, "langos_1")
	for o in main.kitchen.items.duplicate():
		if o is Turnover:
			await close(o, "langos_%d" % o.id)
			await halved(o, "langos_cut_%d" % o.id)


## a stuffed bun in the oven
func d_stuffed_bun() -> void:
	var d := await disc(0.060, 42.0)
	d.puff = 0.7
	await lay_on(d, bit("meat", 22.0) + bit("onion", 8.0))
	var o := await shut(d)
	if o == null:
		return
	var got := await on_.put("oven", [o] as Array[Item])
	for s in 110:
		await on_.second("oven", got)
	await close(o, "bun_0")
	o.shelve(false)
	on_._drop(o, _board() + Vector3.UP * 0.05)
	await wait(0.8)
	await halved(o, "bun_1")


func _board() -> Vector3:
	var b := main.kitchen.of("board")[0] as Item
	return Vector3(b.global_position.x, main.kitchen.rim_of(b), b.global_position.z)


## cut in two, and one half looks at me
func halved(o: Food, name_: String) -> void:
	print("      cooked x1 done %.2f brown %.2f black %.2f mass %.0f g" % [on_.all.of(o).done, on_.all.of(o).brown, on_.all.of(o).black, o.mass * 1000.0])
	var hand := main.kitchen.my_cook().hands[0]
	if hand.held:
		main.kitchen.release(hand)
	main.kitchen.grab(hand, o, Transform3D())
	await wait(0.35)
	main.kitchen.release(hand)
	on_._drop(o, _board() + Vector3.UP * 0.03)
	await wait(0.5)
	var across := Vector3.RIGHT
	var span := o.lump.along(across)
	var p: Food = main.kitchen.get_node("Cuts")._split(o, across, (span.x + span.y) * 0.5, main.kitchen.new_id(), false, 1)
	if p == null:
		print("      x1 not cut")
		return
	await wait(0.3)
	for q: Food in [o, p]:
		var one := q == o
		var mid := q.lump.along(across)
		var face: float = 1.0 if absf(mid.y - (span.x + span.y) * 0.5) < 0.001 else -1.0
		q.freeze = true
		q.global_transform = Transform3D(Basis(Vector3.RIGHT, 0.9) * Basis(Vector3.UP, PI * 0.5 * face), _board() + Vector3(-0.05 if one else 0.05, 0.02 + q.box()[0].y * 0.6, 0.0))
		q.reset_physics_interpolation()
	print("      halves x1 at %s and %s, board %s, seen %s %s" % [o.global_position, p.global_position, _board(), o.skin.visible, o.inside])
	await close(o, name_)


# ---------------------------------------------------------------- shaped by hand

func clumps() -> Clumps:
	return Clumps.at(main.kitchen)


func mixing() -> Item:
	return await on_board(clean_one("mixing_bowl"))


func on_board(v: Item) -> Item:
	var b_ := main.kitchen.of("board")[0] as Item
	for it in main.kitchen.items.duplicate():
		if it.card.get("food", false) and it.global_position.distance_to(b_.global_position) < 0.30 and it.holders.is_empty():
			main.kitchen.vanish(it, false)
	v.global_transform = Transform3D(Basis(), _board() + Vector3.UP * 0.004)
	v.reset_physics_interpolation()
	var b := (main.kitchen.get_node("Mortars") as Mortars).bed(v)
	if b:
		b.wipe()
	await wait(0.4)
	return v


func in_bowl(v: Item, what: Dictionary) -> void:
	var b := (main.kitchen.get_node("Mortars") as Mortars).bed(v)
	for k: String in what:
		if b and not k in ["egg_white", "egg_yolk", "water", "oil", "cream"] and Crush.has(k):
			b._pulp(k, what[k], Vector3(0.01, 0.03, 0.0))
			b.mill = 0.6
		elif Brew.KINDS.has(k):
			soups().fill(v, {k: what[k]}, 18.0)
			main.kitchen.get_node("Mortars")
		else:
			for o in bit(k, what[k]):
				on_._drop(o, v.global_position + Vector3(0, 0.12, 0))
				await wait(0.05)
	await wait(0.8)


func told(v: Item) -> void:
	clumps()._known.clear()
	var w := clumps().inside(v)
	if w.is_empty():
		print("      lies_in x1 ", clumps()._loose(v).map(func(o: Item) -> String: return o.kind), " ", clumps()._inside(v).get("grams"), " ", [(main.kitchen.get_node("Mortars") as Mortars).bed(v).fine, (main.kitchen.get_node("Mortars") as Mortars).bed(v).over, (main.kitchen.get_node("Mortars") as Mortars).bed(v).grains.size()] if (main.kitchen.get_node("Mortars") as Mortars).bed(v) else "", Grains.at(main.kitchen).ml(v), soups().brews.has(v.id), " riders ", main.kitchen.riders(v).size(), " vessel ", v.is_vessel(), " speaks ", main.kitchen.ask("speaks_for", v), " round ", v.round_part(), " ", clumps()._inside(v).keys())
	print("      inside x1 ", "nothing" if w.is_empty() else "%.0f g stick %.2f free %.2f holds %.2f coarse %.4f done %.2f heat %.0f mix %s" % [w.grams, w.stick, w.free, w.holds, w.coarse, w.done, w.heat, str(w.mix)])


## my hands over it for so long, `push`: to the side, towards me
func shape(v: Item, secs := 1.2, push := Vector2.ZERO, name_ := "") -> Item:
	var k := main.kitchen
	var f := k.flat
	await let()
	k.my_cook().place = Vector2(v.global_position.x + 0.05, -1.05)
	await _look(func() -> Vector3: return v.global_position + Vector3.UP * 0.03, 0.5)
	var job := f.job
	f.grip = true
	var t := 0.0
	var shot := 0
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if push and t > 0.7 and t < 1.1:
			_push(Vector2(push.x, -push.y) * dt)
		if name_ and _shots and t > [0.38, 0.75, secs - 0.05, 99.0][shot]:
			shot += 1
			await super._do("shot %s_h%d" % [name_, shot])
	f.grip = false
	await wait(0.7)
	var held := k.my_cook().hands[0].held
	print("   SHAPE %s: %s" % [job, "nothing" if held == null else "%s %.1f g %s" % [held.kind, held.mass * 1000.0, str((held as Clump).made.mix) if held is Clump else ""]])
	return held


## a hand takes `n` of them out, and they are put down here
func shaped(v: Item, n: int, secs: float, push := Vector2.ZERO, name_ := "") -> Array[Item]:
	var out: Array[Item] = []
	for i in n:
		var o := await shape(v, secs, push, name_ if i == 0 else "")
		if not o is Clump:
			break
		main.kitchen.release(main.kitchen.my_cook().hands[0])
		on_._drop(o, _board() + Vector3(0.20 + 0.07 * i, 0.04, 0.0))
		out.append(o)
		await wait(0.3)
	return out


## Iraq, Turkey, Sweden ... minced lamb with onion, bread and egg
func d_meatball() -> void:
	var v := await mixing()
	await in_bowl(v, {lamb = 90.0, onion = 16.0, bread = 12.0, egg_white = 12.0, egg_yolk = 6.0})
	told(v)
	await close(v, "meatball_0")
	var all := await shaped(v, 3, 1.1, Vector2.ZERO, "meatball")
	told(v)
	await fry_them(all, "meatball")


func fry_them(all: Array[Item], name_: String, secs := 14.0) -> void:
	if all.is_empty():
		return
	await close(all[0], name_ + "_raw")
	await oil(30.0)
	await heat(0.8)
	await put_in(all)
	await fry(secs)
	await turn_over(all)
	await fry(secs)
	await say(pan(), name_ + "_pan")
	main.kitchen.go_home(thing("mixing_bowl"))
	await wait(0.4)
	await halved(all[0] as Food, name_ + "_cut")


func put_in(all: Array[Item]) -> void:
	for i in all.size():
		on_._drop(all[i], pan().global_position + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.055 + Vector3.UP * 0.07)
		await wait(0.25)
	await wait(0.5)


## latkes, rösti, aloo tikki: potato, onion, egg and flour, flat
func d_potato_cake() -> void:
	var v := await mixing()
	await in_bowl(v, {potato = 150.0, onion = 25.0, egg_white = 18.0, egg_yolk = 9.0})
	_strew_flour(v, 20.0)
	await wait(0.5)
	told(v)
	var all := await shaped(v, 2, 1.7, Vector2(0, 2.0), "potato_cake")
	await fry_them(all, "potato_cake")


## minced fish and green onion
func d_fish_cake() -> void:
	var v := await mixing()
	await in_bowl(v, {shrimp = 60.0, carp = 90.0, scallion = 14.0, egg_white = 16.0})
	told(v)
	var all := await shaped(v, 2, 1.5, Vector2(0, 2.0), "fish_cake")
	await fry_them(all, "fish_cake", 10.0)


## a little roll of mash, in flour, egg and crumbs, in deep oil
func d_croquette() -> void:
	var v := await mixing()
	await in_bowl(v, {potato = 120.0, cheese = 30.0})
	var b := (main.kitchen.get_node("Mortars") as Mortars).bed(v)
	b.cooked["potato"] = 1.0
	b.mill = 0.8
	told(v)
	var all := await shaped(v, 2, 1.2, Vector2(2.0, 0), "croquette")
	if all.is_empty():
		return
	await close(all[0], "croquette_raw")
	hot_oil()
	for o in all:
		on_._drop(o, on_.pot().global_position + Vector3.UP * 0.25)
		await wait(0.2)
	await deep(27)
	main.kitchen.go_home(thing("mixing_bowl"))
	await wait(0.4)
	await halved(all[0] as Food, "croquette_cut")


func _strew_flour(v: Item, grams: float) -> void:
	Grains.at(main.kitchen).give(v, Lot.handful({flour = grams}), Vector2.ZERO, 0.03)


## a click with the wooden spoon over this
func spoon(v: Item, at := Vector3.ZERO) -> String:
	var k := main.kitchen
	var f := k.flat
	var s := thing("mixing_spoon")
	if f.hand().held != s:
		await let()
		k.my_cook().place = Vector2(v.global_position.x + 0.08, -1.05) if absf(v.global_position.z) < 0.8 else Vector2(v.global_position.x, v.global_position.z - 0.7)
		k.grab(f.hand(), s, s.easy_grip(f.hand().side, Vector3(0, 0.05, 0), Vector3.BACK))
		await wait(0.3)
	k.my_cook().place = Vector2(v.global_position.x + 0.08, -1.05) if absf(v.global_position.z) < 0.8 else Vector2(v.global_position.x, v.global_position.z - 0.7)
	await _look(func() -> Vector3: return v.global_position + at + Vector3.UP * 0.03, 0.45)
	var job := f.job
	f.grip = true
	await wait(0.08)
	f.grip = false
	await wait(1.4)
	print("   HAND spoon over %s: %s, full %s, clumps %d" % [v.kind, job, (k.get_node("Mortars") as Mortars).loads.has(s), k.of("clump").size()])
	return job


## the filling goes onto the dough with a spoon, and into a soup, where it stays one ball
func d_spooned() -> void:
	var v := await mixing()
	await in_bowl(v, {lamb = 120.0, scallion = 20.0, egg_white = 10.0})
	var d := await disc(0.060, 30.0, 0.36)
	await spoon(v)
	await spoon(d)
	await close(d, "spooned_0")
	var p := on_.pot()
	soups().brews[p.id] = Brew.new({"water": 1400.0, "~salt": 10.0}, 99.0)
	await spoon(v)
	await spoon(p)
	var o := await shut(d, Vector2.ZERO, "spooned")
	if o:
		await close(o, "spooned_1")
		on_._drop(o, p.global_position + Vector3.UP * 0.25)
	await boil(60)
	await say(p, "spooned_2")


## falafel by hand, and a date and walnut ball: nothing to fry there
func d_by_hand() -> void:
	var v := await mixing()
	await in_bowl(v, {chickpea_raw = 110.0, onion = 20.0, parsley = 8.0, garlic = 5.0})
	told(v)
	var all := await shaped(v, 2, 0.9)
	if all:
		print("      hues x1 ", Array(all[0].made.colours).map(func(c: Color) -> String: return "%s/%.2f" % [c.to_html(false), c.a]))
		var m_ := (all[0] as Food)._paint
		print("      paint x1 ", ["fill_0", "fill_1", "fill_2", "fill_3", "coarse", "seed", "cooked", "wet", "breaded", "over", "as_"].map(func(n_: String) -> String: return "%s %s" % [n_, m_.get_shader_parameter(n_)]))
		await close(all[0], "by_hand_falafel")
	v = await mixing()
	await in_bowl(v, {walnut = 70.0, sesame = 12.0})
	soups().fill(v, {honey = 30.0}, 20.0)
	await wait(0.5)
	told(v)
	all = await shaped(v, 2, 0.9)
	if all:
		await close(all[0], "by_hand_sweet")
	v = await mixing()
	await in_bowl(v, {cucumber = 90.0, tomato = 90.0, onion = 20.0})
	told(v)
	await shaped(v, 1, 0.9)


## rice balls (onigiri, arancini, suppli): cooked rice, out of any bowl
func d_rice_ball() -> void:
	var b := await on_board(clean_one("bowl"))
	await rice(b, 90.0)
	told(b)
	var all := await shaped(b, 2, 1.0, Vector2.ZERO, "rice_ball")
	if all:
		await close(all[0], "rice_ball_1")
	told(b)
	main.kitchen.go_home(b)
	var v := await mixing()
	Grains.at(main.kitchen).give(v, Lot.handful({rice = 60.0}, {done = 1.0, drunk = 90.0, heat = 30.0}), Vector2.ZERO, 0.05)
	await wait(0.6)
	told(v)
	await close(v, "rice_mix_0")
	await in_bowl(v, {cheese = 20.0, egg_white = 15.0})
	told(v)
	await close(v, "rice_mix")
	all = await shaped(v, 1, 1.2)
	if all:
		await close(all[0], "rice_ball_2")


# ---------------------------------------------------------------- over steam

## a wide basket on the rim of the pot, water boiling under it
func steamer(of := "basket") -> Item:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"water": 1500.0}, 99.0)
	var b: Item = null
	for it in main.kitchen.items:
		if it.kind == of:
			b = it                                           # the last one lies on top of its pile
	for it in main.kitchen.items.duplicate():
		if it != b and it.card.get("food", false) and main.kitchen._lies_in(b, it):
			main.kitchen.vanish(it, false)
	await wait(0.2)
	on_._drop(b, v.global_position + Vector3(0, 0.20 if b.round_part() > 0.1 else 0.03, 0))
	await wait(1.5)
	print("   %s over the pot: %s, %.2f upright" % [b.kind, b.global_position - v.global_position, b.global_basis.y.y])
	return b


func d_steamed() -> void:
	var b := await steamer()
	var all: Array[Item] = []
	var lay := func(o: Item) -> void:
		var i := all.size()
		all.append(o)
		on_._drop(o, b.global_position + Vector3(0.085 * cos(i * TAU / 6.0), 0.10, 0.085 * sin(i * TAU / 6.0)))
		await wait(0.5)
	for i in 2:
		var d := await disc()
		await lay_on(d, bit("shrimp", 9.0) + bit("onion", 3.0))
		await lay.call(await shut(d, Vector2(0, 1)))
	var d2 := await disc(0.055, 36.0)
	await lay_on(d2, bit("meat", 18.0) + bit("onion", 7.0))
	await lay.call(await shut(d2, Vector2.ZERO))
	await lay.call(await disc(0.030, 50.0, 0.1))
	for o in on_.pieces("carrot", "sliced", 2):
		await lay.call(o)
	soups().brews[on_.pot().id].heat = 99.0
	await wait(1.0)
	await say(b, "steamed_0")
	for n in 3:
		await boil(18)
		await say(b, "steamed_%d" % (n + 1))


## plain buns, and one with beets in it
func d_mantou() -> void:
	var b := await steamer()
	for i in 2:
		var d := await disc(0.030, 50.0, 0.1)
		on_._drop(d, b.global_position + Vector3(0.07 - 0.14 * i, 0.08, 0))
		await wait(0.6)
	for n in 3:
		await boil(25)
		await say(b, "mantou_%d" % n)
	for o in main.kitchen.items.duplicate():
		if o is Turnover:
			await halved(o, "mantou_cut")
			break


## fish and shrimp on a plate that stands in the pot, over the water, a lid on top
func d_steamed_plate() -> void:
	var b := await steamer("dinner_plate")
	for o in on_.pieces("carp", "sliced", 3) + on_.pieces("shrimp", "whole", 1) + on_.pieces("onion", "chopped", 4):
		on_._drop(o, b.global_position + Vector3(0.03 * randf(), 0.08, 0.03 * randf()))
		await wait(0.3)
	soups().brews[on_.pot().id].heat = 99.0
	await wait(1.0)
	await say(b, "steamed_plate_0")
	for n in 2:
		await boil(20)
		await say(b, "steamed_plate_%d" % (n + 1))


## beaten egg and water in a bowl over the steam, with a few shrimps
func d_steamed_egg() -> void:
	var b := await steamer("bowl")
	soups().fill(b, {"egg_white": Egg.WHITE * 2, "egg_yolk": Egg.YOLK * 2, "broth": 90.0, "~salt": 1.0}, 20.0)
	for o in on_.pieces("shrimp", "sliced", 3):
		on_._drop(o, b.global_position + Vector3(0.0, 0.08, 0.0))
		await wait(0.3)
	await say(b, "steamed_egg_0")
	for n in 3:
		soups().brews[on_.pot().id].heat = 99.0
		await boil(20)
		print("      bowl x1 heat %.0f %s" % [soups().brews[b.id].heat, soups().brews[b.id].parts])
		for o in main.kitchen.items:
			if o is Clump:
				print("      clump x1 at %s in %s afloat %s holders %s riders %s food %s of %s" % [b.to_local(o.global_position), o.inside, o.afloat, o.holders, main.kitchen.riders(b), o.card.get("food"), OneDish.of(main.kitchen, b)])
		await say(b, "steamed_egg_%d" % (n + 1))


## flour, egg, honey, cream and carrots in a clay bowl in the oven: a cake
func d_cake() -> void:
	var oven: Oven = main.kitchen.get_node("Oven")
	await on_.put("oven", [] as Array[Item])
	var b := clean_one("bowl")
	b.set_boss(main.kitchen.me())
	b.global_transform = Transform3D(Basis(), oven.room.to_global(Vector3(0.12, 0.004, 0.10)))
	b.fly(Vector3.ZERO, Vector3.ZERO)
	await wait(0.5)
	soups().fill(b, {"flour": 60.0 / Brew.DENSE, "egg_white": Egg.WHITE, "egg_yolk": Egg.YOLK, "honey": 30.0, "cream": 30.0, "oil": 8.0, "~salt": 0.3}, 20.0)
	for o in on_.pieces("carrot", "chopped", 3):
		on_._drop(o, b.global_position + Vector3(0.0, 0.08, 0.0))
		await wait(0.1)
	var see := func(name_: String) -> void:
		var c := b.global_position
		await super._do("cam %f %f %f %f %f %f 40" % [c.x - 0.02, c.y + 0.16, c.z + 0.42, c.x, c.y + 0.02, c.z])
		await super._do("shot %s" % name_)
		await super._do("mycam")
	await see.call("cake_0")
	for n in 80:
		oven.hot = 0.6
		main.kitchen.get_node("Liquids")._warm(b, soups().brews[b.id], 1.0)
		(main.kitchen.get_node("Morsels") as Morsels)._in_pots(1.0)
		for o in oven.roaster.in_bowls():
			oven.roaster.bake(o, 1.0)
		await wait(0.1)
		if n % 20 == 19:
			await say(b, "cake_s%d" % n)
			await see.call("cake_%d" % (n / 20 + 1))
			print("      bowl x1 heat %.0f %s at %s" % [soups().brews[b.id].heat, soups().brews[b.id].parts, oven.room.to_local(b.global_position)])
	for o in main.kitchen.items.duplicate():
		if o is Clump:
			await close(o, "cake_out")
			await halved(o, "cake_cut")
			break


## a top plate from the pile, on the counter in front of the board
func plate() -> Item:
	var v: Item = null
	for it in main.kitchen.items:
		if it.kind == "dinner_plate" and it.holders.is_empty() and (v == null or it.global_position.y > v.global_position.y):
			v = it
	on_._drop(v, _board() + Vector3(0.0, 0.03, 0.0))
	for it in main.kitchen.items.duplicate():
		if it.card.get("food", false) and it.holders.is_empty() and it.inside == null and it.global_position.distance_to(_board()) < 0.3:
			main.kitchen.vanish(it, false)
	await wait(0.6)
	return v


## rice and a stew, a ladle of it over the rice, on a flat plate
func d_plate_stew() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({water = 500.0, tomato_paste = 20.0, flour = 8.0}, 95.0)
	await put("meat", "cubes", 5, v)
	await put("pepper", "sliced", 6, v)
	for n in 70:
		await on_.second("pot", [] as Array[Item])
	salt(v, 6.0)
	var to := await plate()
	await rice(to, 80)
	await say(to, "plate_stew_0")
	var l := thing("ladle")
	for n in 2:
		soups()._pass(v.id, l.id, soups().brews[v.id].take(90.0), 90.0)
		await use(l, to)
		await let()
		await say(to, "plate_stew_%d" % (n + 1))
		print("      plate x1 brew %s %s" % [soups().brews[to.id].amount(), soups().brews[to.id].parts])


## noodles, a thick tomato sauce over them
func d_plate_noodles() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({tomato_sauce = 250.0, oil = 10.0}, 95.0)
	var to := await plate()
	var n := on_.pieces("noodles", "whole")[0]
	on_._drop(n, to.global_position + Vector3.UP * 0.06)
	await wait(1.0)
	await say(to, "plate_noodles_0")
	var l := thing("ladle")
	soups()._pass(v.id, l.id, soups().brews[v.id].take(90.0), 90.0)
	await use(l, to)
	await let()
	await say(to, "plate_noodles_1")
	print("      plate x1 brew %s %s" % [soups().brews[to.id].amount(), soups().brews[to.id].parts])


## mashed potato with fried meat and a brown sauce
func d_plate_mash() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({broth = 200.0, roux = 20.0, glaze = 15.0}, 95.0)
	var to := await plate()
	var m := (main.kitchen.get_node("Mortars") as Mortars).bed(to)
	Crush.has("potato")
	m.burst("potato", 160.0, Vector3(-0.03, 0.03, 0.0), 1.0, 5)
	m._pulp("potato", 160.0, Vector3(-0.03, 0.03, 0.0))
	m.mill = 0.8
	m.heats(160.0, 70.0)
	var some := on_.pieces("meat", "sliced", 2)
	for o in some:
		on_.all.tell(o, {done = 1.0, brown = 0.5, how = "pan", heat = 70.0})
		on_._drop(o, to.global_position + Vector3(0.05, 0.05, 0.03))
		await wait(0.3)
	await say(to, "plate_mash_0")
	var l := thing("ladle")
	soups()._pass(v.id, l.id, soups().brews[v.id].take(70.0), 90.0)
	await use(l, to)
	await let()
	await say(to, "plate_mash_1")
	print("      plate x1 warm %.0f over %s wets %s fine %s" % [m.heat(), m.over, m.wets, m.fine])


func t_vessels() -> void:
	for it in main.kitchen.items:
		var s: Dictionary = it.card.solid[0]
		if s.has("wall") and not it.card.get("food", false):
			print("   x1 %s %d r %.3f deep %.3f %s at %s cargo %s own %s" % [it.kind, it.id, s.wall[-1][0], s.wall[-1][1], it.card.sound, it.global_position.snappedf(0.01), it.cargo.size(), it.card.get("own", "")])


# ---------------------------------------------------------------- more of them, as somebody from there would do it

## time over the fire goes by for everything that stands on it: swimmers swell, pieces get done
func simmer(seconds: int, stirs := false) -> void:
	for s in seconds:
		await on_.second("pot", [] as Array[Item])
		if stirs:                                            # somebody who stands by it: nothing sits on the bottom long enough to burn
			soups().stew.stuck.erase(on_.pot().id)
			soups().stew._still.erase(on_.pot().id)
	await wait(2.5)                                          # these seconds were few pictures: a colour needs them to spread in the water


## India: lentils with turmeric, and garlic and chili that fried in oil in the pan, poured over at the end
func d_dal() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"water": 900.0, "%lentils": 220.0, "turmeric": 2.0}, 95.0)
	await put("onion", "chopped", 30, v)
	await simmer(100, true)
	await say(v, "dal_0")
	heat(0.6)
	oil(30)
	await put("garlic", "sliced", 6)
	await put("chili", "sliced", 5)
	soups().season(pan(), {"~fragrant": 1.0})
	await fry(9, true, 0.6)
	await use(pan(), v)
	await let()
	salt(v, 8.0)
	await simmer(5)
	await say(v, "dal_1")
	var to := clean_one("bowl")
	var l := thing("ladle")
	soups()._pass(v.id, l.id, soups().brews[v.id].take(190.0), 90.0)
	await use(l, to)
	await let()
	await say(to, "dal_2")


## Spain: raw rice in the wide pan, stock and tomato over it, shrimps on top, nobody stirs
func d_paella() -> void:
	heat(0.65)
	oil(25)
	await put("onion", "chopped", 20)
	await put("pepper", "sliced", 6)
	await fry(10, true, 0.65)
	await rice(pan(), 110, 0.0)
	soups().fill(pan(), {broth = 340.0, tomato = 20.0, saffron_water = 8.0}, 90.0)
	salt(pan(), 2.5)
	await say(pan(), "paella_0")
	await fry(30, false, 0.6)
	await put("shrimp", "whole", 1)
	await put("shrimp", "whole", 1)
	await say(pan(), "paella_1")
	await fry(40, false, 0.55)
	await say(pan(), "paella_2")
	var to := await plate()
	await use(pan(), to)
	await let()
	await say(to, "paella_3")


## China: beaten egg in a thin stream into boiling broth
func d_egg_drop() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 900.0, "~salt": 7.0}, 99.0)
	var b := clean_one("bowl")
	await eggs(b, 2)
	await use(b, v)
	await let()
	await put("parsley", "chopped", 10, v)
	await simmer(10)
	await say(v, "egg_drop_0")


## Tunisia, Turkey: eggs opened into tomatoes and peppers
func d_shakshuka() -> void:
	heat(0.65)
	oil(25)
	await put("onion", "chopped", 20)
	await put("pepper", "chopped", 20)
	await fry(12, true, 0.65)
	for i in 3:
		await put("tomato", "sliced", 6)
	await fry(40, true, 0.6)
	salt(pan(), 2.5)
	await say(pan(), "shakshuka_0")
	for i in 2:
		await eggs(pan(), 1)
		await wait(0.5)
	await fry(25, false, 0.45)
	await say(pan(), "shakshuka_1")


## Spain: potatoes soft in oil, beaten eggs over them, turned over once
func d_tortilla() -> void:
	heat(0.55)
	oil(40)
	await put("potato", "sliced", 8)
	await put("onion", "sliced", 6)
	await fry(45, true, 0.5)
	await say(pan(), "tortilla_0")
	var b := clean_one("bowl")
	await eggs(b, 4)
	soups().fill(b, {"cream": 5.0, "~salt": 2.5}, 18.0)
	await use(thing("mixing_spoon"), b, 0.0, 2.0)
	await let()
	await use(b, pan())
	await let()
	await fry(25, false, 0.45)
	await say(pan(), "tortilla_1")
	turn_all()
	await fry(15, false, 0.45)
	await say(pan(), "tortilla_2")
	var to := await plate()
	await use(pan(), to)
	await let()
	await say(to, "tortilla_3")


## Mexico: a flat bread, cheese and peppers on it, another flat bread on top
func d_quesadilla() -> void:
	heat(0.5)
	await put("flatbread", "whole", 1)
	await put("melting_cheese", "sliced", 3)
	await put("pepper", "chopped", 10)
	await put("flatbread", "whole", 1)
	await say(pan(), "quesadilla_0")
	await fry(20, false, 0.5)
	await say(pan(), "quesadilla_1")


## Iraq, Turkey, India, Sweden: meatballs that were browned, then a sauce round them
func d_kofta_sauce() -> void:
	var v := await mixing()
	await in_bowl(v, {lamb = 120.0, onion = 18.0, bread = 12.0, egg_white = 12.0, egg_yolk = 6.0, salt = 2.0})
	var all := await shaped(v, 3, 1.0, Vector2.ZERO, "")
	oil(20)
	heat(0.75)
	await put_in(all)
	await fry(10)
	await turn_over(all)
	await fry(8)
	soups().fill(pan(), {tomato_sauce = 160.0, water = 60.0}, 20.0)
	await fry(25, false, 0.55)
	await say(pan(), "kofta_sauce_0")
	var to := await plate()
	await rice(to, 60)
	await use(pan(), to)
	await let()
	await say(to, "kofta_sauce_1")


## China, Thailand, Vietnam: a little rice in much water until it falls apart
func d_congee() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 500.0, "water": 700.0, "%rice": 120.0, "~salt": 8.0}, 97.0)
	await put("chicken_fillet", "cubes", 6, v)
	await simmer(160, true)
	await say(v, "congee_0")
	var to := clean_one("bowl")
	var l := thing("ladle")
	for i in 2:
		soups()._pass(v.id, l.id, soups().brews[v.id].take(180.0), 90.0)
		await use(l, to)
	await let()
	await say(to, "congee_1")


## India, Turkey, Iran, England: rice, milk, sugar
func d_rice_pudding() -> void:
	var v := on_.pot()
	for o in main.kitchen.items.duplicate():
		if o.card.get("food", false) and main.kitchen._lies_in(v, o):
			main.kitchen._gone(o.id)
	soups().brews[v.id] = Brew.new({"cream": 350.0, "water": 350.0, "%rice": 130.0, "~sweet": 30.0, "cinnamon": 1.0}, 97.0)
	await simmer(140, true)
	await say(v, "rice_pudding_0")


## Greece, Iraq, the Balkans: aubergine, minced meat and tomato in layers in the oven
func d_moussaka() -> void:
	var oven: Oven = main.kitchen.get_node("Oven")
	await on_.put("oven", [] as Array[Item])
	var v := clean_one("mixing_bowl")
	await in_oven(v)
	for a: Array in [["aubergine", "sliced", 6], ["lamb", "chopped", 8], ["tomato", "sliced", 5], ["potato", "sliced", 6], ["melting_cheese", "sliced", 3]]:
		await put(a[0], a[1], a[2], v)
	salt(v, 3.0)
	await say(v, "moussaka_0")
	await see_in("moussaka_in_0", v)
	await bakes(v, 110)
	await say(v, "moussaka_1")
	await see_in("moussaka_in_1", v)


## what lies in a bowl bakes in the oven for so long
func in_oven(v: Item) -> void:
	var oven: Oven = main.kitchen.get_node("Oven")
	v.set_boss(main.kitchen.me())
	v.global_transform = Transform3D(Basis(), oven.room.to_global(Vector3(0.12, 0.004, 0.10)))
	v.fly(Vector3.ZERO, Vector3.ZERO)
	await wait(0.5)


func bakes(v: Item, seconds: int) -> void:
	var oven: Oven = main.kitchen.get_node("Oven")
	for n in seconds:
		oven.hot = 0.6
		if soups().brews.has(v.id):
			soups()._warm(v, soups().brews[v.id], 1.0)
		(main.kitchen.get_node("Morsels") as Morsels)._in_pots(1.0)
		for o in oven.roaster.in_bowls():
			oven.roaster.bake(o, 1.0)
		oven.roaster._gratins(1.0)
		if n % 4 == 0:
			await wait(0.05)


func see_in(name_: String, v: Item) -> void:
	if not _shots:
		return
	var c := v.global_position
	await super._do("cam %f %f %f %f %f %f 40" % [c.x - 0.02, c.y + 0.16, c.z + 0.42, c.x, c.y + 0.02, c.z])
	await super._do("shot %s" % name_)
	await super._do("mycam")


## a heap of mince from the butcher's block, thrown into the pan, into water, into a bowl
func d_block_mince() -> void:
	heat(0.75)
	oil(12)
	for v: Item in [pan(), on_.pot(), clean_one("bowl")]:
		if v == on_.pot():
			soups().brews[v.id] = Brew.new({"water": 700.0}, 97.0)
		var p: Mince = main.kitchen.make("mince", main.kitchen.new_id(), Transform3D(Basis(), v.global_position + Vector3.UP * 0.12))
		p.add(Mix.of("lamb", 160.0), Vector2(0.01, 0.0))
		p.add(Mix.of("onion", 30.0), Vector2(-0.01, 0.0))
		p.redraw()
		on_._drop(p, v.global_position + Vector3.UP * 0.12)
		await wait(1.5)
		print("      mince x1 there %s in %s, lies in %s" % [is_instance_valid(p) and p.is_inside_tree(), p.inside if is_instance_valid(p) else null, main.kitchen._lies_in(v, p) if is_instance_valid(p) else null])
		await say(v, "block_mince_" + v.kind)
		if v == pan():
			await fry(25, true, 0.7)
		elif v == on_.pot():
			await simmer(40)
		await say(v, "block_mince_" + v.kind + "_1")


## Turkey, Greece, Iraq: drops of batter in deep oil, honey over them
func d_lokma() -> void:
	var b := clean_one("bowl")
	soups().fill(b, {"water": 70.0, "flour": 80.0, "~salt": 0.5}, 15.0)
	var v := hot_oil()
	await wait(0.3)
	await use(b, v)
	await let()
	await deep(40)
	await say(v, "lokma_0")
	var to := await plate()
	for o in main.kitchen.items.duplicate():
		if o is Curd:
			soups()._free(o.id)
			on_._drop(o, to.global_position + Vector3(randf_range(-0.05, 0.05), 0.07, randf_range(-0.05, 0.05)))
			await wait(0.3)
	(main.kitchen.get_node("Mortars") as Mortars).pour_in(to, {honey = 25.0}, 30.0, to.global_position)
	await wait(1.0)
	await say(to, "lokma_1")


## China: minced meat, garlic and chili, a broth bound with flour
func d_mapo() -> void:
	heat(0.75)
	oil(20)
	await put("lamb", "chopped", 8)
	await fry(14, true, 0.75)
	await put("garlic", "chopped", 6)
	await put("chili", "chopped", 8)
	await fry(6, true, 0.55)
	await say(pan(), "mapo_0")
	var b := clean_one("bowl")
	soups().fill(b, {"broth": 200.0, "flour": 10.0, "~salt": 3.0}, 20.0)
	await use(b, pan())
	await let()
	await fry(20, true, 0.65)
	await say(pan(), "mapo_1")
	var to := await plate()
	await rice(to, 80)
	await use(pan(), to)
	await let()
	await say(to, "mapo_2")


## what was fried in the pan, tipped on a piece of dough, and the dough closed over it: pirozhki, empanadas, momos
func d_tipped_filling() -> void:
	heat(0.7)
	oil(12)
	await put("onion", "chopped", 4)
	await put("mushroom", "chopped", 8)
	await fry(16, true, 0.7)
	salt(pan(), 0.8)
	await say(pan(), "tipped_filling_0")
	var d := await disc(0.11, 125.0)
	await use(pan(), d, 0.02)
	await let()
	print("      on it x1 %s" % [(main.kitchen.get_node("Bakery").turnovers as Turnovers).filling(d).map(func(e: Array) -> String: return "%s %.1f" % [e[0].kind, e[0].grams])])
	await close(d, "tipped_filling_1")
	var o := await shut(d, Vector2(0, 1), "tipped_filling")
	if o:
		await close(o, "tipped_filling_2")


# ---------------------------------------------------------------- pizzas that aren't Naples, and a few more

func poured_on(d: Dough, what: Dictionary, ml: float, wide := 0.6) -> void:
	var l := thing("ladle")
	var ps: Pizzas = main.kitchen.get_node("Pizzas")
	soups().brews[l.id] = Brew.new(what, 30.0)
	var c := soups()._looks(l)
	for i in 30:
		ps.takes_pour(l, d.global_position + Vector3(cos(i * 2.4), 0.0, sin(i * 2.4)) * d.radius * wide * sqrt(i / 30.0) + Vector3.UP * 0.02, ml / 30.0, c)
		if i % 6 == 0:
			await wait(0.1)
	soups().brews[l.id] = Brew.new()
	await wait(0.8)


func baked_flat(d: Dough, name_: String, seconds := 90) -> void:
	print("      raw x1 ", Dish.of(main.kitchen, d).get("what"), " ", Spoken.on(main.kitchen, d))
	await close(d, name_ + "_0")
	var p := (main.kitchen.get_node("Pizzas") as Pizzas).at(d)
	for i in seconds * 5 / 6:
		p.bake(0.2, func(_at: Vector3, _f: Vector3) -> float: return 0.8)
	p.warm = 1.0
	await wait(0.5)
	var e := Dish.of(main.kitchen, d)
	print("      baked x1 %s: %s, %s %s taste %s juices %s" % [name_, Spoken.of(e), e.get("what"), e.get("bad"), e.get("taste"), (main.kitchen.get_node("Pizzas") as Pizzas).at(d).poured_ml(1.0)])
	await close(d, name_ + "_1")


## Alsace: thick cream, onions and sausage, no tomato
func d_white_pizza() -> void:
	var d := await disc(0.13, 170.0, 0.0, 0.03)
	await poured_on(d, {"cream": 60.0, "flour": 4.0, "~salt": 1.0}, 60.0)
	await lay_on(d, bit("onion", 8.0) + bit("onion", 8.0) + bit("sausage", 12.0) + bit("sausage", 12.0) + bit("mushroom", 10.0), 0.6)
	await baked_flat(d, "white_pizza")


## Lebanon, Iraq: oil with thyme, sumac and sesame
func d_manakish() -> void:
	var d := await disc(0.12, 150.0, 0.0, 0.03)
	await poured_on(d, {"oil": 26.0, "~sour": 0.4, "~herb": 3.0, "~salt": 0.8}, 26.0)
	await baked_flat(d, "manakish", 70)


## Turkey, Armenia, Syria: minced meat with tomato and onion, thin all over it
func d_lahmacun() -> void:
	var d := await disc(0.13, 130.0, 0.0, 0.03)
	await poured_on(d, {tomato_sauce = 24.0}, 24.0)
	var p: Mince = main.kitchen.make("mince", main.kitchen.new_id(), Transform3D(Basis(), d.global_position + Vector3.UP * 0.12))
	p.add(Mix.of("lamb", 90.0), Vector2(0.01, 0.0))
	p.add(Mix.of("onion", 20.0), Vector2(-0.01, 0.0))
	p.redraw()
	on_._drop(p, d.global_position + Vector3.UP * 0.08)
	await wait(1.5)
	await baked_flat(d, "lahmacun")
	await cut_up(d, "lahmacun")


func cut_up(d: Dough, name_: String) -> void:
	var ps: Pizzas = main.kitchen.get_node("Pizzas")
	var mid := d.global_position
	for i in 3:
		var them: Array[Item] = []
		them.assign([d] if i == 0 else main.kitchen.items.filter(func(o: Item) -> bool: return o is PizzaSlice))
		ps.cut(them, mid, Vector3.FORWARD.rotated(Vector3.UP, 0.3 + i * PI / 3.0))
	await wait(1.0)
	for o in main.kitchen.items.duplicate():
		if o is PizzaSlice:
			print("      slice x1 ", Spoken.on(main.kitchen, o), " ", OneDish.of(main.kitchen, o).get("dish", {}).get("kinds"))
			on_._drop(o, o.global_position + (o as PizzaSlice).out * 0.015 + Vector3.UP * 0.01)
			await close(o, name_ + "_2")
			break


## Georgia, Turkey: cheese, and an egg opened over it
func d_egg_pizza() -> void:
	var d := await disc(0.12, 190.0, 0.0, 0.03)
	var p := (main.kitchen.get_node("Pizzas") as Pizzas).at(d)
	for i in 40:
		p.strew(Vector2(cos(i * 2.4), sin(i * 2.4)) * 0.085 * sqrt(i / 40.0), 1.6, i * 1.3)
	var e: Item = main.kitchen.make("egg", main.kitchen.new_id(), Transform3D(Basis(), d.global_position + Vector3.UP * 0.2))
	await use(e, d)
	await let()
	await wait(0.8)
	await baked_flat(d, "egg_pizza")
	await cut_up(d, "egg_pizza")


## China: dough with green onion in it, rolled flat, fried in a little oil
func d_scallion_pancake() -> void:
	heat(0.6)
	oil(14)
	var d := await disc(0.075, 80.0)
	d.mix["scallion"] = 9.0
	on_._drop(d, pan().global_position + Vector3.UP * 0.06)
	await wait(1.0)
	await say(pan(), "scallion_pancake_0")
	await wait(16.0)
	await say(pan(), "scallion_pancake_1")
	print("      there x1 ", main.kitchen.items.filter(func(o: Item) -> bool: return o.kind in ["flatbread", "dough", "turnover"] and o.global_position.distance_to(pan().global_position) < 0.2))
	var to := await plate()
	for o in main.kitchen.items.duplicate():
		if o.kind in ["flatbread", "turnover"] and o.global_position.distance_to(pan().global_position) < 0.2:
			on_._drop(o, to.global_position + Vector3.UP * 0.06)
	await wait(0.8)
	await say(to, "scallion_pancake_2")


## China, Vietnam, Turkey: rolled thin round carrots and meat, and into deep oil
func d_spring_roll() -> void:
	var d := await disc(0.075, 42.0)
	await lay_on(d, bit("carrot", 7.0) + bit("onion", 5.0) + bit("meat", 9.0), 0.5)
	var o := await shut(d, Vector2(0, 1), "spring_roll")
	if o == null:
		return
	await close(o, "spring_roll_0")
	var v := hot_oil()
	on_._drop(o, v.global_position + Vector3.UP * 0.25)
	await wait(1.0)
	await deep(28)
	await close(o, "spring_roll_1")
	await halved(o, "spring_roll_2")


## Italy, Greece: sheets of dough, meat sauce, white sauce and cheese, one over the other, in the oven
func d_lasagne() -> void:
	await on_.put("oven", [] as Array[Item])
	var v := clean_one("mixing_bowl")
	await in_oven(v)
	for n in 3:
		soups().fill(v, {"tomato_sauce": 40.0, "cream": 20.0, "~salt": 0.6}, 30.0)
		await put("lamb", "chopped", 5, v)
		var d := await disc(0.085, 60.0)
		on_._drop(d, v.global_position + Vector3(0.0, 0.10, 0.0))
		await wait(1.0)
		print("      sheet x1 at %s in %s" % [v.to_local(d.global_position) if is_instance_valid(d) and d.is_inside_tree() else null, d.inside if is_instance_valid(d) else null])
	await put("melting_cheese", "sliced", 4, v)
	await say(v, "lasagne_0")
	await see_in("lasagne_in_0", v)
	await bakes(v, 110)
	await say(v, "lasagne_1")
	await see_in("lasagne_in_1", v)


## anywhere: a stew with a lid of dough over it, in the oven
func d_pie() -> void:
	await on_.put("oven", [] as Array[Item])
	var v := clean_one("mixing_bowl")
	await in_oven(v)
	soups().fill(v, {"water": 120.0, "roux": 8.0, "onion": 10.0, "~salt": 1.5}, 70.0)
	await put("lamb", "chopped", 6, v)
	await put("carrot", "chopped", 4, v)
	var d := await disc(0.10, 120.0)
	on_._drop(d, v.global_position + Vector3(0.0, 0.11, 0.0))
	await wait(1.5)
	await see_in("pie_in_0", v)
	await bakes(v, 110)
	await say(v, "pie_1")
	await see_in("pie_in_1", v)


## Morocco, Algeria: bulgur in a basket over the boiling pot. Laos and Thailand do the same with rice
func d_couscous() -> void:
	var b := await steamer()
	var g := Grains.at(main.kitchen)
	g.give(b, Lot.handful({bulgur = 120.0}, {done = 0.0, drunk = 20.0, heat = 20.0}), Vector2.ZERO, 0.07)
	await wait(0.6)
	await say(b, "couscous_0")
	for n in 3:
		soups().brews[on_.pot().id].heat = 99.0
		await boil(18)
		for s in 18:
			g._cooks(1.0)
			Steaming.step(main.kitchen.get_node("Morsels"), soups(), 1.0)
		print("      grains x1 done %.2f drunk %.0f of %.0f at %.0f" % [g.lot(b).done, g.lot(b).drunk, g.lot(b).thirst(), g.lot(b).heat])
	await say(b, "couscous_1")



## Lebanon: a salad that is more parsley than wheat
func d_tabbouleh() -> void:
	var v := clean_one("mixing_bowl")
	Grains.at(main.kitchen).give(v, Lot.handful({bulgur = 60.0}, {done = 1.0, drunk = 75.0, heat = 20.0}), Vector2.ZERO, 0.05)
	await put("parsley", "chopped", 60, v)
	await put("mint", "chopped", 20, v)
	await put("tomato", "chopped", 24, v)
	await put("onion", "chopped", 12, v)
	soups().fill(v, {lemon_juice = 18.0, oil = 22.0}, 18.0)
	salt(v, 5.0)
	await wait(0.8)
	await say(v, "tabbouleh_0")
	var to := await plate()
	await use(v, to)
	await let()
	await say(to, "tabbouleh_1")


## Iraq, Syria: minced lamb and soaked wheat in one dough, in the hand, into the oil
func d_kibbeh() -> void:
	var v := await mixing()
	Grains.at(main.kitchen).give(v, Lot.handful({bulgur = 50.0}, {done = 1.0, drunk = 55.0, heat = 20.0}), Vector2.ZERO, 0.05)
	await in_bowl(v, {lamb = 110.0, onion = 16.0})
	told(v)
	await close(v, "kibbeh_0")
	var all := await shaped(v, 3, 1.1, Vector2.ZERO, "kibbeh")
	told(v)
	await fry_them(all, "kibbeh")
	await say(pan(), "kibbeh_2")


## China, Vietnam: noodles in a bowl, broth over them, thin slices of beef and green on top
func d_noodle_soup() -> void:
	heat(0.75)
	oil(12)
	await put("meat", "sliced", 5)
	await fry(16, true, 0.75)
	var to := clean_one("noodle_bowl")
	on_._drop(to, _board() + Vector3(0.0, 0.03, 0.0))
	await wait(0.6)
	var n := Noodles.make(main.kitchen, Transform3D(Basis(), to.global_position + Vector3.UP * 0.2), {grams = 180.0})
	n.set_cooked(1.0)
	on_.all.tell(n, {done = 1.0, how = "pot"})
	on_._drop(n, to.global_position + Vector3.UP * 0.1)
	await wait(1.5)
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 1200.0, "~salt": 9.0, "~fragrant": 3.0}, 96.0)
	var l := thing("ladle")
	for i in 2:
		soups()._pass(v.id, l.id, soups().brews[v.id].take(190.0), 90.0)
		await use(l, to)
		await let()
	await say(to, "noodle_soup_0")
	await use(pan(), to)
	await let()
	await put("parsley", "chopped", 14, to)
	await say(to, "noodle_soup_1")


## Jordan: flatbread, rice on it, lamb on the rice, a warm yogurt sauce over everything
func d_mansaf() -> void:
	var to := clean_one("big_tray")
	on_._drop(on_.pieces("flatbread", "whole", 1)[0], to.global_position + Vector3.UP * 0.06)
	await wait(0.8)
	var b := clean_one("bowl")
	await rice(b, 260.0)
	await use(b, to)
	await let()
	await say(to, "mansaf_0")
	heat(0.7)
	oil(12)
	await put("lamb", "chopped", 10)
	await fry(25, true, 0.7)
	await use(pan(), to)
	await let()
	for it in main.kitchen.items:
		if it.kind == "lamb" and it.global_position.distance_to(to.global_position) < 0.8:
			print("      lamb x1 %s inside %s within %s mid %s" % [it.global_position - to.global_position, it.inside, main.kitchen._within(to, it), it.skin.position])
	await say(to, "mansaf_1")
	var sauce := clean_one("bowl", 0.1)
	soups().fill(sauce, {yogurt = 120.0, broth = 60.0}, 65.0)
	salt(sauce, 2.5)
	print("      sauce x1 %s" % soups().brews[sauce.id].parts)
	await use(sauce, to)
	await let()
	await say(to, "mansaf_2")


## Spain, Balkans: cold, with cucumber in it that is as raw as it should be
func d_cold_soup() -> void:
	var v := clean_one("bowl")
	soups().fill(v, {yogurt = 140.0, water = 60.0}, 12.0)
	salt(v, 2.0)
	await put("cucumber", "chopped", 5, v)
	await put("garlic", "sliced", 1, v)
	await put("dill", "chopped", 8, v)
	await wait(0.8)
	await say(v, "cold_soup_0")


## Mexico, Greece: fried meat, raw onion and tomato, a sauce, in a flatbread on a plate
func d_taco() -> void:
	var to := await plate()
	on_._drop(on_.pieces("flatbread", "whole", 1)[0], to.global_position + Vector3.UP * 0.05)
	await wait(0.8)
	await say(to, "taco_bread")
	heat(0.75)
	oil(12)
	await put("meat", "chopped", 6)
	await put("chili", "sliced", 3)
	await fry(28, true, 0.75)
	salt(pan(), 2.0)
	await use(pan(), to)
	await let()
	for it in main.kitchen.items:
		if it.card.get("food", false) and it.global_position.distance_to(to.global_position) < 0.4:
			print("      near x1 %s %s inside %s within %s lies %s" % [it.kind, it.global_position - to.global_position, it.inside, main.kitchen._within(to, it), main.kitchen._lies_in(to, it)])
	await say(to, "taco_0")
	await put("tomato", "chopped", 3, to)
	await put("onion", "chopped", 2, to)
	var b := clean_one("bowl")
	soups().fill(b, {yogurt = 40.0, lemon_juice = 5.0}, 15.0)
	await use(b, to)
	await let()
	await say(to, "taco_1")


## England: fish in batter and potatoes, both out of deep oil, on one plate
func d_fish_and_chips() -> void:
	var v := hot_oil()
	await put("potato", "sliced", 8, v)
	await deep(40)
	await say(v, "chips_0")
	var to := await plate()
	for it in main.kitchen.items.duplicate():
		if it.kind == "potato" and it.card.get("food", false) and it.global_position.distance_to(v.global_position) < 0.2:
			main.kitchen.vanish(it, false)
	await put("potato", "sliced", 6, to)
	for it in main.kitchen.items:
		if it.kind == "potato" and it.global_position.distance_to(to.global_position) < 0.2:
			on_.all.tell(it, {done = 1.0, brown = 0.4, how = "pan", heat = 80.0})
	for o in on_.pieces("carp_open", "sliced", 2):
		on_.all.tell(o, {done = 1.0, brown = 0.4, how = "pan", heat = 80.0})
		on_._drop(o, to.global_position + Vector3(0.03, 0.06, 0.02))
		await wait(0.3)
	var l := on_.pieces("lemon", "sliced", 1)
	on_._drop(l[0], to.global_position + Vector3(-0.05, 0.07, 0.02))
	await wait(0.6)
	await say(to, "fish_and_chips_0")


# ---------------------------------------------------------------- with what stands on the stall from far away, see east/

func nests(v: Item, n := 1) -> void:
	for i in n:
		on_._drop(main.kitchen.make("rice_noodles", main.kitchen.new_id(), Transform3D(Basis(), v.global_position + Vector3.UP * 0.2)), v.global_position + Vector3.UP * (0.12 + 0.05 * i))
		await wait(0.5)
	await wait(0.6)


## China: cabbage torn in the pan with garlic and ginger, a little sesame oil at the end
func d_cabbage_fry() -> void:
	heat(0.8)
	oil(18)
	await put("garlic", "sliced", 3)
	await put("ginger", "sliced", 4)
	await fry(5, true, 0.6)
	await put("cabbage", "sliced", 6)
	await say(pan(), "cabbage_fry_0")
	await fry(14, true, 0.8)
	salt(pan(), 1.6)
	soups().fill(pan(), {sesame_oil = 4.0}, 20.0)
	await say(pan(), "cabbage_fry_1")
	var to := await plate()
	await use(pan(), to)
	await let()
	await say(to, "cabbage_fry_2")
	var b: Brew = soups().brews[to.id]
	print("      plate x1 brew %s cloud %.2f colour %s, %.0f ml" % [b.everything(), b.cloud(), b.colour(), b.amount()])
	for w in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		if w.is_visible_in_tree() and w.global_position.distance_to(to.global_position) < 0.04 and w.mesh:
			print("      over x1 %s %s" % [w.get_path(), (w.material_override.shader.resource_path if w.material_override is ShaderMaterial else "")])


## China: mapo tofu. Mince, chili, garlic, ginger, Sichuan pepper, broth bound with flour, and tofu that must not break
func d_mapo_tofu() -> void:
	heat(0.75)
	oil(20)
	await put("lamb", "chopped", 4)
	await fry(18, true, 0.75)
	await put("garlic", "chopped", 4)
	await put("ginger", "chopped", 5)
	await put("chili", "chopped", 7)
	await fry(6, true, 0.55)
	var b := clean_one("bowl")
	soups().fill(b, {"broth": 220.0, "flour": 10.0, "~salt": 6.0, "~sichuan_pepper": 1.2}, 20.0)
	await use(b, pan())
	await let()
	await put("tofu", "cubes", 6)
	await say(pan(), "mapo_tofu_0")
	await fry(20, true, 0.6)
	await say(pan(), "mapo_tofu_1")
	var to := await plate()
	await rice(to, 80)
	await use(pan(), to)
	await let()
	await say(to, "mapo_tofu_2")


## tofu alone in hot oil: a golden skin, white inside
func d_fried_tofu() -> void:
	heat(0.8)
	oil(30)
	var some := await put("tofu", "sliced", 3)
	await fry(12, false, 0.8)
	turn_over(some)
	await wait(1.0)
	await say(pan(), "fried_tofu_0")
	await fry(9, false, 0.8)
	salt(pan(), 1.0)
	var to := await plate()
	await use(pan(), to)
	await let()
	await say(to, "fried_tofu_1")


## Vietnam: a broth of bones with star anise, ginger and onion, rice noodles, beef, herbs
func d_pho() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 1300.0, "~salt": 11.0}, 97.0)
	await put("star_anise", "whole", 1, v)
	await put("star_anise", "whole", 1, v)
	await put("ginger", "sliced", 4, v)
	await put("onion", "sliced", 3, v)
	await simmer(30)
	await nests(v, 1)
	await say(v, "pho_0")
	await simmer(9)
	await say(v, "pho_1")
	var n: NoodleBundle = Noodles.at(main.kitchen).in_it(v)
	print("      noodles x1 cooked %.2f count %d grams %.0f kind %s" % [n.cooked, n.count, n.grams, n.kind])
	var to := clean_one("noodle_bowl")
	on_._drop(to, _board() + Vector3(0.0, 0.03, 0.0))
	await wait(0.6)
	Noodles.at(main.kitchen).say("into", [n.id, to.id])
	await wait(1.0)
	var l := thing("ladle")
	for i in 2:
		soups()._pass(v.id, l.id, soups().brews[v.id].take(190.0), 90.0)
		await use(l, to)
		await let()
	heat(0.75)
	oil(8)
	await put("meat", "sliced", 4)
	await fry(12, true, 0.75)
	await say(to, "pho_2")
	about(pan())
	await use(pan(), to)
	await let()
	about(to)
	await use(thing("scallions"), to)
	await let()
	await put("mint", "chopped", 5, to)
	await say(to, "pho_3")


## south China, Thailand: soft rice noodles fried with egg, shrimp and cabbage
func d_rice_noodles() -> void:
	heat(0.8)
	oil(22)
	await put("garlic", "sliced", 2)
	await put("shrimp", "whole", 4)
	await fry(12, true, 0.75)
	await put("cabbage", "sliced", 3)
	await fry(6, true, 0.8)
	var n: NoodleBundle = main.kitchen.make("rice_noodles", main.kitchen.new_id(), Transform3D(Basis(), pan().global_position + Vector3.UP * 0.2))
	n.set_cooked(0.9)
	n.wet = 1.0
	on_.all.tell(n, {done = 0.9, how = "pot"})
	on_._drop(n, pan().global_position + Vector3.UP * 0.1)
	await wait(1.5)
	await say(pan(), "rice_noodles_0")
	await eggs(pan(), 1)
	await fry(24, true, 0.75)
	salt(pan(), 2.0)
	soups().fill(pan(), {sesame_oil = 3.0}, 20.0)
	await say(pan(), "rice_noodles_1")
	var to := await plate()
	await use(pan(), to)
	await let()
	await say(to, "rice_noodles_2")


## China: beef that stood on the fire for long, with star anise, ginger and a little sugar
func d_red_beef() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 700.0, "~salt": 6.5, "~sweet": 8.0}, 96.0)
	await put("beef_shank", "cubes", 4, v)
	await put("star_anise", "whole", 1, v)
	await put("star_anise", "whole", 1, v)
	await put("ginger", "sliced", 4, v)
	await simmer(110)
	await put("carrot", "sliced", 5, v)
	await say(v, "red_beef_0")
	await simmer(50)
	await say(v, "red_beef_1")


## Korea, Japan: a clear soup with soft cabbage and tofu
func d_tofu_soup() -> void:
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"broth": 900.0, "~salt": 6.0}, 97.0)
	await put("cabbage", "sliced", 5, v)
	await put("mushroom", "sliced", 4, v)
	await simmer(16)
	await put("tofu", "cubes", 8, v)
	await use(thing("scallions"), v)
	await let()
	await say(v, "tofu_soup_0")
	await simmer(8)
	soups().fill(v, {sesame_oil = 5.0}, 20.0)
	await say(v, "tofu_soup_1")


## dumplings with lamb, cabbage and ginger
func d_cabbage_dumpling() -> void:
	var d := await disc()
	await lay_on(d, bit("lamb", 8.0) + bit("cabbage", 6.0) + bit("ginger", 1.5))
	await close(d, "cabbage_dumpling_0")
	var o := await shut(d, Vector2(0, 1), "cabbage_dumpling")
	if o == null:
		return
	var v := on_.pot()
	soups().brews[v.id] = Brew.new({"water": 1400.0, "~salt": 10.0}, 99.0)
	on_._drop(o, v.global_position + Vector3.UP * 0.25)
	await boil(70)
	await say(v, "cabbage_dumpling_2")
	await halved(o, "cabbage_dumpling_3")


## cold: cucumber beaten and dressed with sesame oil, garlic, chili and Sichuan pepper
func d_cucumber_salad() -> void:
	var v := clean_one("bowl")
	await put("cucumber", "chopped", 7, v)
	await put("garlic", "chopped", 3, v)
	await put("chili", "chopped", 3, v)
	soups().fill(v, {sesame_oil = 8.0, lemon_juice = 5.0}, 15.0)
	salt(v, 1.0)
	soups().season(v, {"~sichuan_pepper": 0.3})
	await wait(0.8)
	await say(v, "cucumber_salad_0")


## fish steamed with ginger and spring onion, hot sesame oil over it
func d_ginger_fish() -> void:
	var b := await steamer("dinner_plate")
	for o in on_.pieces("carp", "sliced", 2) + on_.pieces("ginger", "sliced", 4):
		on_._drop(o, b.global_position + Vector3(0.03 * randf(), 0.08, 0.03 * randf()))
		await wait(0.3)
	soups().brews[on_.pot().id].heat = 99.0
	for n in 2:
		await boil(20)
	await use(thing("scallions"), b)
	await let()
	soups().fill(b, {sesame_oil = 8.0}, 120.0)
	salt(b, 1.0)
	about(b)
	await say(b, "ginger_fish_0")


## chicken and ginger on sticks over the coals would need hands: here in the pan, with a glaze of honey
func d_ginger_chicken() -> void:
	heat(0.75)
	oil(15)
	await put("chicken_fillet", "cubes", 6)
	await fry(34, true, 0.6)
	await put("ginger", "sliced", 4)
	await put("garlic", "sliced", 2)
	await fry(8, true, 0.65)
	soups().fill(pan(), {honey = 14.0, sesame_oil = 4.0, water = 20.0}, 20.0)
	salt(pan(), 2.0)
	await fry(10, true, 0.65)
	await say(pan(), "ginger_chicken_0")
