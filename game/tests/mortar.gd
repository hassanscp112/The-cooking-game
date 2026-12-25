extends "res://tests/moving.gd"
## Checks the mortar and the cold food without a screen:
##   godot --headless --fixed-fps 60 res://tests/mortar.tscn            -- _hummus _eaten   only these

const M := "stone_mortar"
var mo: Mortars


func tests() -> Array[Callable]:
	mo = k.get_node("Mortars")
	seed(7)
	return [_there, _nothing_sinks, _nothing_is_lost, _pepper, _hummus, _seizes, _garlic_sauce, _falafel, _too_long, _full, _salad, _by_hand, _a_pinch, _with_the_spoon, _tipping, _eaten, _dirty_tools, _packed, _both_tell]


func bed(it: Item) -> Mash:
	return mo.bed(it)


## so many of them fall into a vessel
func drop(v: Item, kind: String, many: int) -> void:
	var c: Dictionary = Crush.KINDS[kind]
	for i in many:
		var g := mo.crumbs.make(kind, c.shape, c.size * randf_range(0.88, 1.12), c.one)
		g.b = Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU)
		var a := randf() * TAU
		mo.crumbs.fly(g, v.global_position + Vector3(cos(a) * 0.035, 0.18 + 0.006 * i, sin(a) * 0.035), Vector3.ZERO, bed(v))


func pound(many: int, every := 0.12) -> void:
	var v := thing(M)
	var at := Vector2.ZERO
	for i in many:
		at = bed(v).whole_one(at).limit_length(bed(v).reach - 0.044)
		mo.strike(v, at, 0.9)
		await wait(every)


func grind(turns: float, how := Mortars.RUB, v: Item = null) -> void:
	v = v if v else thing(M)
	var r := bed(v).reach * 0.38
	var at := Vector2(r, 0)
	for i in int(turns * 24):
		var to := Vector2.from_angle(TAU * i / 24.0) * r * (0.75 + 0.3 * sin(i * 0.21))
		mo.draw(v, at, to, how)
		at = to
		if i % 3 == 0:
			await get_tree().process_frame


func pour(v: Item, what: String, ml: float) -> void:
	mo.pour_in(v, {what: ml}, 18.0, v.global_position + Vector3(0.01, 0.05, 0.0))


func grams(v: Item) -> float:
	var m := bed(v)
	var s := m.soft()
	for g in m.grains:
		s += g.grams
	return s


func wipe() -> void:
	for id: int in mo.beds:
		mo.beds[id].wipe()


## how many pictures one after the other a piece has been more than 3 mm in the stone, the worst of them. A neighbour may push it in for a moment
func sunk(v: Item, since: Dictionary) -> int:
	var worst := 0
	for g in bed(v).grains:
		var h := bed(v).vessel
		var r := Vector2(g.p.x, g.p.z).length()
		var in_ := 0.0                                       # the way out of the stone, straight up or to the side
		while in_ < 0.03 and _wall(h, r - in_) > g.p.y + 0.0001 and _wall(h, r) - in_ > g.p.y:
			in_ += 0.0005
		since[g] = since.get(g, 0) + 1 if in_ > 0.003 else 0
		worst = maxi(worst, since[g])
	return worst


func _wall(v: Item, r: float) -> float:
	var holds: Array = v.card.holds
	for i in holds.size() - 1:
		if r <= float(holds[i + 1][0]):
			return lerpf(holds[i][1], holds[i + 1][1], clampf(inverse_lerp(holds[i][0], holds[i + 1][0], r), 0.0, 1.0))
	return holds[-1][1]


# ----------------------------------------------------------------

func _there() -> void:
	for p: Array in Mortars.PLACES:
		if Cards.all.has(p[0]):
			check("on its table: " + p[0], thing(p[0]) != null)
	var t := k.bring_table(Mortars.SPOT)
	await wait(1.0)
	var off := []
	var close := []
	for n in Mortars.PLACES.size():
		var it := k.thing(Mortars.FIRST + n)
		if it == null:
			continue
		if t.gap(Vector2(it.global_position.x, it.global_position.z)) > 0.0 or it.global_position.y < t.top - 0.01:
			off.append(it.kind)
	check("nothing hangs in the air or fell off", off.is_empty(), off)
	var cook := Places.stand(Mortars.SPOT)
	var to := func(kind: String) -> float: return Vector2(thing(kind).global_position.x, thing(kind).global_position.z).distance_to(cook)
	check("the mortar is near the cook, the bowls behind it", to.call(M) < to.call("spice_bowl") and to.call(M) < to.call("deep_bowl") and to.call(M) < 0.75, "%.2f" % to.call(M))
	for q: String in ["lemon_juice", "black_pepper", "sumac", "saffron", "tahini"]:
		check("the liquids and the larder know " + q, Brew.KINDS.has(q) and Larder.has(q))
	for kind: String in Crush.KINDS:
		check("the larder knows what crushed %s is" % kind, Larder.has(Crush.larder(kind)), Crush.larder(kind))


## However slow the phone is, no piece goes through the stone
func _nothing_sinks() -> void:
	for q in 9:                                              # three times at each speed, never the same heap
		var fps: int = [60, 30, 18][q % 3]
		seed(q)
		wipe()
		mo.set_process(false)
		mo.crumbs.set_process(false)
		var m := bed(thing(M))
		m.set_process(false)
		for kind: String in ["pepper", "chickpea", "leaf", "cumin", "walnut"]:
			drop(thing(M), kind, 9)
		var worst := 0
		var since := {}
		for n in fps * 4:
			mo.crumbs._process(1.0 / fps)
			m._process(1.0 / fps)
			if n == fps * 2:
				for i in 6:
					m.strike(0.01 * i, 0.0, 0.9, i + q * 10)
			worst = maxi(worst, sunk(thing(M), since))
		mo.set_process(true)
		mo.crumbs.set_process(true)
		m.set_process(true)
		check("at %d pictures a second no piece sinks into the stone" % fps, worst < 4 and m.grains.size() > 20, "for %d pictures, %d pieces" % [worst, m.grains.size()])
	wipe()


func _nothing_is_lost() -> void:
	for kind: String in ["chickpea", "garlic", "walnut", "chili", "cardamom", "lime"]:
		wipe()
		drop(thing(M), kind, 12)
		await wait(1.0)
		var before := grams(thing(M))
		await pound(14, 0.05)
		await grind(2)
		var now := grams(thing(M))
		check("crushing changes no weight: " + kind, before > 0.0 and absf(now / before - 1.0) < 0.03, "%.2f g, then %.2f g" % [before, now])
	wipe()


func _pepper() -> void:
	drop(thing(M), "pepper", 24)
	await wait(1.0)
	var m := bed(thing(M))
	var whole := m.fineness()
	await pound(12)
	var cracked := m.fineness()
	await grind(8)
	check("whole, cracked, ground", whole < 0.05 and cracked > 0.2 and m.fineness() > cracked and m.fineness() > 0.75, "%.2f %.2f %.2f" % [whole, cracked, m.fineness()])
	check("it is dry powder", m.wetness() < Loads.DRY, m.wetness())
	var d := Dish.of(k, thing(M))
	check("and it is spicy", d.taste.spicy > 0.5, d.taste)
	wipe()


func make_hummus(v: Item) -> void:
	drop(thing(M), "chickpea", 60)
	drop(thing(M), "garlic", 1)
	drop(thing(M), "salt", 5)
	await wait(1.2)
	await pound(30, 0.06)
	await grind(6)
	pour(thing(M), "tahini", 26.0)
	pour(thing(M), "lemon_juice", 22.0)
	await grind(14)
	if v:
		mo._slide(thing(M), v, 90.0, 3, true)
		await wait(1.2)


func _hummus() -> void:
	await make_hummus(null)
	var m := bed(thing(M))
	check("a smooth paste", m.fineness() > 0.7 and m.wetness() > 0.35 and m.wetness() < 0.75, "fine %.2f wet %.2f" % [m.fineness(), m.wetness()])
	var d := Dish.of(k, thing(M))
	check("cold food with chickpeas in it", d.what == "cold" and d.kinds.get("chickpeas", 0.0) > 0.4, d.kinds)
	check("salt and lemon are in it, and somebody can eat it", d.taste.salt > 0.4 and d.taste.sour > 0.2 and d.bad == "", d.taste)
	wipe()


func _seizes() -> void:
	var v := thing(M)
	pour(v, "tahini", 40.0)
	pour(v, "lemon_juice", 5.0)
	await grind(6)
	var stiff := bed(v).seized()
	pour(v, "lemon_juice", 40.0)
	await grind(10)
	check("tahini gets stiff with a little lemon and loose with more", stiff > 0.5 and bed(v).seized() < 0.2, "%.2f then %.2f" % [stiff, bed(v).seized()])
	wipe()


func _garlic_sauce() -> void:
	var v := thing(M)
	for slowly: bool in [true, false]:
		drop(v, "garlic", 6)
		drop(v, "salt", 4)
		await wait(1.0)
		await pound(22, 0.05)
		await grind(6)
		var oil: float = grams(v) * 1.2
		if slowly:
			for i in 12:
				pour(v, "oil", oil / 12.0)
				await grind(1.5)
			check("oil drop by drop: a white, stiff sauce", bed(v).whipped() > 0.5 and bed(v).split < 0.3, "whipped %.2f split %.2f" % [bed(v).whipped(), bed(v).split])
		else:
			pour(v, "oil", oil)
			await grind(3)
			var split := bed(v).split
			check("all the oil at once: it splits", split > 0.5, split)
			drop(v, "garlic", 5)
			await wait(0.8)
			await pound(16, 0.05)
			await grind(12)
			check("and more garlic saves it", bed(v).split < split * 0.65, "%.2f then %.2f" % [split, bed(v).split])
		wipe()


func _falafel() -> void:
	var v := thing(M)
	drop(v, "chickpea_raw", 60)
	drop(v, "garlic", 2)
	drop(v, "leaf", 34)
	drop(v, "cumin", 10)
	drop(v, "salt", 8)
	await wait(1.2)
	await pound(6, 0.06)
	var coarse: float = mo.mix_of(v).get("holds", 0.0)
	await pound(30, 0.06)
	await grind(10)
	var mix := mo.mix_of(v)
	check("coarse it falls apart, crushed well it holds", coarse < 0.35 and mix.holds > 0.8, "%.2f then %.2f" % [coarse, mix.holds])
	check("green", mix.colour.g > mix.colour.r and mix.colour.g > mix.colour.b * 1.2, mix.colour)
	var before := bed(v).soft()
	var got := mo.take(v, 40.0, Vector2(0.01, 0.0))
	check("a handful is so many grams, and they are gone from the mortar", absf(got.grams - 40.0) < 4.0 and absf(before - bed(v).soft() - 40.0) < 4.0, "%.1f, %.1f less" % [got.grams, before - bed(v).soft()])
	check("nothing in it that the larder doesn't know", (got.mix as Dictionary).keys().all(func(n: String) -> bool: return Larder.has(n)), got.mix.keys())
	pour(v, "lemon_juice", 60.0)
	await grind(3)
	check("too wet, and it doesn't hold", mo.mix_of(v).holds < 0.3, mo.mix_of(v).holds)
	wipe()


func _too_long() -> void:
	drop(thing(M), "leaf", 30)
	await wait(1.0)
	await pound(12, 0.05)
	await grind(4)
	var soon := bed(thing(M)).bruised()
	await grind(50)
	check("herbs pounded for ever are bitter", soon < 0.3 and bed(thing(M)).bruised() > 0.6, "%.2f then %.2f" % [soon, bed(thing(M)).bruised()])
	wipe()


func _full() -> void:
	for i in 5:
		drop(thing(M), "chickpea", 60)
		await wait(0.8)
		await pound(26, 0.03)
	await wait(1.5)
	var m := bed(thing(M))
	check("a mortar takes only so much", m.too_much() < 26.0 and m.grains.size() <= 330, "%.0f ml too much, %d pieces" % [m.too_much(), m.grains.size()])
	wipe()


func _salad() -> void:
	var v := thing("mixing_bowl")
	var bits: Array[Item] = []
	for n in 6:
		var a := TAU * n / 6.0
		bits.append(k.make(["onion", "mushroom"][n % 2], k.new_id(), Transform3D(Basis(Vector3.UP, a), v.global_position + Vector3(cos(a) * 0.05, 0.05 + 0.03 * n, sin(a) * 0.05))))
	await wait(1.6)
	pour(v, "lemon_juice", 12.0)
	pour(v, "oil", 14.0)
	drop(v, "sumac", 12)
	await wait(0.6)
	await grind(8, Mortars.FOLD, v)
	await wait(1.5)
	var inside := bits.filter(func(b: Item) -> bool: return Vector2(b.global_position.x - v.global_position.x, b.global_position.z - v.global_position.z).length() < 0.14)
	check("tossed, and all of it is still in the bowl", inside.size() == 6, inside.size())
	var wet := bits.filter(func(b: Item) -> bool: return mo._coat.get(b.id, 0.0) > 0.2)
	check("the dressing is on the food", wet.size() >= 4, mo._coat)
	var d := Dish.of(k, v)
	check("a cold dish that is sour", d.what == "cold" and d.taste.sour > 0.15, d.get("taste"))
	check("fresh it is crisp, after minutes limp", d.get("limp", 0.0) < 0.05 and _later(v, 400.0) > 0.2, _later(v, 400.0))
	for b in bits:
		k.vanish(b)
	wipe()


func _later(v: Item, secs: float) -> float:
	mo._now += secs
	var out: float = mo.eats(v).limp
	mo._now -= secs
	return out


## stands at my table, looks at a thing
func at_mine(it: Item, off := Vector3.ZERO) -> void:
	var s := Places.stand(Mortars.SPOT)
	await stand(s.x, s.y, it.global_position + off)
	await wait(0.25)


func hold(it: Item, off := Vector3.ZERO) -> void:
	await at_mine(it, off)
	await click()
	await wait(0.7)
	check("one click takes the " + it.kind, f.hand().held == it, f.hand().held.kind if f.hand().held else "nothing")


func _by_hand() -> void:
	drop(thing(M), "chickpea", 30)
	await wait(1.0)
	await hold(thing("stone_pestle"))
	await at_mine(thing(M), Vector3(0, 0.06, 0))
	var whole := bed(thing(M)).fineness()
	await click()
	await wait(0.6)
	var once := bed(thing(M)).fineness()
	check("a click is one hit", once > whole, "%.3f then %.3f" % [whole, once])
	f.grip = true
	await wait(5.0)
	var held_ := bed(thing(M)).fineness()
	check("keep pressing and it pounds by itself", held_ > once + 0.15, "%.2f then %.2f" % [once, held_])
	for i in 200:
		f.drag += Vector2.from_angle(i * 0.16) * 0.011
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)
	check("circles grind it", bed(thing(M)).fineness() > held_, "%.2f then %.2f" % [held_, bed(thing(M)).fineness()])
	check("the mortar stands where it stood", thing(M).global_basis.y.y > 0.99)
	k.release(f.hand())
	wipe()


func _a_pinch() -> void:
	drop(thing(M), "pepper", 24)
	await wait(0.8)
	await pound(14, 0.05)
	await grind(6)
	var before := grams(thing(M))
	await at_mine(thing(M), Vector3(0, 0.03, 0))
	await click()
	await wait(0.8)
	var p := f.hand().held
	check("an empty hand takes a pinch", p != null and p.kind == "pinch", p.kind if p else "nothing")
	if p and p.kind == "pinch":
		var got := before - grams(thing(M))
		check("a gram or two", got > 0.2 and got < 2.5, got)
		var t := k.bring_table(Mortars.SPOT)
		var q := t.out(Vector2(0.25, -0.02))
		var food := k.make("carrot", k.new_id(), Transform3D(Basis(), Vector3(q.x, t.top + 0.03, q.y)))
		await wait(0.8)
		await at_mine(food)
		f.grip = true
		await wait(2.0)
		f.grip = false
		await wait(0.8)
		var bite: Dictionary = Morsels.at(k).bite(food)
		check("strewn over food it can be tasted", float(bite.tastes.get("spicy", 0.0)) > 0.0, bite.tastes)
		k.vanish(food)
	k.release(f.hand())
	wipe()


func _with_the_spoon() -> void:
	await make_hummus(null)
	await hold(thing("mixing_spoon"), Vector3.ZERO)
	await at_mine(thing(M), Vector3(0, 0.05, 0))
	var before := bed(thing(M)).volume()
	await click()
	await wait(0.9)
	check("a click takes a spoonful", mo.loads.has(thing("mixing_spoon")) and before - bed(thing(M)).volume() > 10.0, "%.0f ml" % (before - bed(thing(M)).volume()))
	var plate := thing("flat_plate", 1)
	await at_mine(plate, Vector3(0, 0.02, 0))
	await click()
	await wait(1.2)
	check("and the next one drops it on the plate", not mo.loads.has(thing("mixing_spoon")) and bed(plate).volume() > 10.0, "%.0f ml" % bed(plate).volume())
	k.release(f.hand())
	wipe()


func _tipping() -> void:
	await make_hummus(null)
	var all := bed(thing(M)).soft()
	var plate := thing("flat_plate", 1)
	mo.slide(thing(M), plate, 70.0)
	mo.slide(thing(M), plate, 1e5)
	await wait(1.5)
	var both := bed(plate).soft() + bed(thing(M)).soft()
	check("what slides out of the mortar lies on the plate", bed(plate).soft() > 40.0 and absf(both / all - 1.0) < 0.3, "%.0f g, on the plate %.0f, left %.0f" % [all, bed(plate).soft(), bed(thing(M)).soft()])
	wipe()


## a traveler scoops it up bit by bit, see travelers/ware.gd
func _eaten() -> void:
	var plate := thing("flat_plate", 1)
	await wait(0.6)
	check("an empty plate is nothing to eat", plate.get_meta("eaten", 0.0) == 1.0 and plate.card.eaten.how == "scoop")
	await make_hummus(plate)
	await wait(0.6)
	check("with hummus on it it is", plate.get_meta("eaten", 0.0) == 0.0 and (plate.card.eaten.lump as Color).get_luminance() > 0.3, plate.get_meta("eaten", 0.0))
	check("and only this one's card knows its colour", not Cards.all.flat_plate.eaten.has("lump"))
	var was := bed(plate).volume()
	var left := []
	for share: float in [0.16, 0.5, 0.83, 1.0]:
		plate.set_meta("eaten", share)
		plate.eaten_to(share)
		left.append(snappedf(bed(plate).volume() / was, 0.01))
	check("bite by bite it gets less, until it is empty", absf(left[0] - 0.84) < 0.08 and absf(left[1] - 0.5) < 0.1 and absf(left[2] - 0.17) < 0.08 and bed(plate).empty(), left)
	await wait(0.6)
	check("then it is an empty plate again", plate.get_meta("eaten") == 1.0)
	wipe()


func _dirty_tools() -> void:
	drop(thing(M), "chickpea", 50)
	pour(thing(M), "oil", 6.0)
	await wait(1.0)
	await pound(26, 0.05)
	await wait(0.6)
	var c: PestleCoat                                        # nobody holds one here: it sticks to the pestle that lies nearest
	for it in main.kitchen.items:
		if it.kind == "stone_pestle" and (c == null or PestleCoat.of(it).amount > c.amount):
			c = PestleCoat.of(it)
	check("paste sticks to the pestle", c.amount > 0.4 and c.visible, c.amount)
	c.rinse()
	await wait(1.0)
	check("rinsed it is clean", not c.visible)
	wipe()


func _packed() -> void:
	await make_hummus(thing("flat_plate", 1))
	drop(thing("mixing_bowl"), "sumac", 9)
	await wait(1.0)
	var said := {}
	for id: int in mo.beds:
		said[id] = [mo.beds[id].soft(), mo.beds[id].volume(), mo.beds[id].grains.size(), mo.beds[id].colour()]
	var w: Dictionary = bytes_to_var(var_to_bytes(mo.pack()))
	wipe()
	mo.unpack(w)
	var ok := true
	for id: int in mo.beds:
		var m: Mash = mo.beds[id]
		ok = ok and absf(m.soft() - said[id][0]) < 0.5 and absf(m.volume() - said[id][1]) < 2.0 and m.grains.size() == said[id][2]
	check("a friend who comes late finds the same", ok)
	check("and the message isn't long", var_to_bytes(w).size() < 60000, var_to_bytes(w).size())
	wipe()


## two who pause at the same moment: whoever has the lower number is right, for both
func _both_tell() -> void:
	drop(thing(M), "chickpea", 10)
	await wait(1.0)
	var m := bed(thing(M))
	var w := m.pack()
	m.wipe()
	mo._worked[thing(M).id] = [0.0, 0.0]
	mo._hear_all(thing(M).id, w)
	check("while I work in it myself, mine counts", m.empty())
	mo._worked.clear()
	mo._told.clear()
	mo._hear_all(thing(M).id, w)
	check("afterwards the news count", not m.empty())
	wipe()
