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
	c.place = Vector2(p.x + 0.1, -1.05) if absf(p.z) < 0.8 else Vector2(p.x, p.z - 0.7)
	k.grab(f.hand(), held, held.easy_grip(f.hand().side, Vector3(0, 0.05, 0), Vector3.BACK))
	await wait(0.3)
	await _look(func() -> Vector3: return v.global_position + Vector3.UP * (up if up > 0.0 else maxf(0.01, k.rim_of(v) - v.global_position.y - 0.03)), 0.35)
	var job := f.job
	var at: String = f.over.kind if is_instance_valid(f.over) and f.over else "-"
	f.grip = true
	var t := 0.0
	while t < (long if long > 0.0 else 7.0):                 # as long as something comes out of it
		await wait(0.25)
		t += 0.25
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
		print("   DISH %s: what %s how %s, %d g, %d degrees, raw %.2f right %.2f over %.2f burnt %.2f, word %s salt %.2f bad '%s' | %s | name '%s' price %s" % [name_, d.what, d.how, d.grams, d.heat, d.raw, d.right, d.over, d.burnt, d.word, d.taste.salt, d.bad, seen, Meal.name_for(d), Worth.PRICE.get(d.what, "?")])
	if OS.has_environment("BITES") and OneDish.of(main.kitchen, v).dish:
		var by := {}
		for b: Dictionary in OneDish.of(main.kitchen, v).dish.bites:
			var e: Array = by.get_or_add(b.kind, [0, 0.0, 0.0, 0.0, 0.0, b.how])
			e[0] += 1
			for i in 4:
				e[i + 1] += [b.grams, b.grams * b.done, b.grams * b.brown, b.grams * b.black][i]
		for b: String in by:
			print("      %s x%d %d g done %.2f brown %.2f black %.2f %s" % [b, by[b][0], by[b][1], by[b][2] / by[b][1], by[b][3] / by[b][1], by[b][4] / by[b][1], by[b][5]])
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
	heat(0.75)
	oil(25)
	await put("carrot", "chopped", 30)
	await fry(8, true, 0.7)
	var b := clean_one("bowl")
	await rice(b, 120)
	await use(b, pan())
	await let()
	await say(pan(), "fried_rice_1")
	await fry(8, true, 0.7)
	await eggs(pan(), 2)
	await say(pan(), "fried_rice_2")
	await fry(10, true, 0.7)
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
	await say(b, "pancake_0")
	heat(0.6)
	oil(8)
	await use(b, pan())
	await let()
	await say(pan(), "pancake_1")
	await fry(20, false, 0.55)
	await say(pan(), "pancake_2")
	await fry(30, false, 0.55)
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
	await fry(20, true, 0.7)
	await say(pan(), "chow_mein_2")
	var to := clean_one("noodle_bowl")
	await use(pan(), to)
	await let()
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
	soups().brews[v.id] = Brew.new({oil = 1500.0}, 180.0)
	var some := on_.pieces("potato", "sliced", 6)
	await drop(some, v)
	for n in 60:
		soups().brews[v.id].heat = 175.0
		soups().stew.step(1.0)
		on_.all.now += 1.0
		on_.all._in_pots(1.0)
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
	await fry(10, true, 0.45)
	await say(pan(), "white_sauce_0")
	soups().fill(pan(), {cream = 200.0}, 18.0)
	await fry(25, true, 0.45)
	await say(pan(), "white_sauce_1")


## sugar melts and goes brown
func d_caramel() -> void:
	heat(0.5)
	soups().season(pan(), {"~sweet": 60.0})
	await fry(5, false, 0.5)
	await say(pan(), "caramel_0")
	soups().fill(pan(), {water = 60.0}, 20.0)
	await fry(40, false, 0.5)
	await say(pan(), "caramel_1")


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
	var k := main.kitchen
	k.left.connect(func(o: Item, from: Item, into: Item) -> void: print("   LEFT %s out of %s into %s, mine %s" % [o.kind, from.kind if from else "-", into.kind if into else "-", o.mine()]))
	var t: Tumble = _fry().pans[pan().id]
	print("   bits ", t.bits.size(), " flat ", t.bits[0].flat if t.bits else 0.0, " brim ", t.brim)
	use(pan(), to)
	for i in 16:
		await wait(0.5)
		print("   t %.1f  bits %d  tilt %.2f  n at %s on %d inside %s" % [i * 0.5, t.bits.size(), pan().global_basis.y.y, n.global_position if is_instance_valid(n) else "gone", n.on if is_instance_valid(n) else -1, n.inside.kind if is_instance_valid(n) and n.inside else "-"])
	await say(to, "tip_noodles")
