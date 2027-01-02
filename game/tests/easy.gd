extends "res://tests/beginner.gd"
## How easy is it, for somebody who was never told how?
##   godot --headless --fixed-fps 60 res://tests/easy.tscn [-- _take_it _over_it _press]
## _take_it, _over_it: how far beside the middle of a thing you may look, in degrees, so that a press still means it. Under 2 one has to aim, over 3 nobody thinks about it.
## _board_waits: a full board doesn't shoot out to a bowl the look only sweeps across.
## _press: a short click does something, and so does holding without moving, for the things one does all the time. TELL=1 says more. PART=0/3: every third.

const RINGS := [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0]
const ROUND := 12
const HOLDS := ["click", "still", "trembling"]         # also "down", "side", "round"

var _food: Food
var _root := -1


func tests() -> Array[Callable]:
	return [_take_it, _over_it, _press, _board_waits, _by_hand, _switched_off, _ladle_stays, _walnuts]


func liquids() -> Liquids:
	return k.get_node("Liquids")


func grams(it: Item) -> float:
	return liquids().brews[it.id].amount() if liquids().brews.has(it.id) else 0.0


## a free cook: nothing in the hands, everything where it was
func fresh() -> void:
	f.grip = false
	f.hurl = false
	f.walk = Vector2.ZERO
	await _both_empty()
	await wait(0.2)


## stands where this can be seen and reached best, and looks at that place on it
func before(what: Callable, ok: Callable) -> bool:
	for far: float in [0.72, 0.9, 1.1]:
		for i in 12:
			var at: Vector3 = what.call()
			var a := -PI / 2 + ceilf(i * 0.5) * PI / 6 * (1 if i % 2 else -1)
			var p := Vector2(at.x, at.z) + Vector2.from_angle(a) * far
			if k.room_for(p, p, Clearing.high(p)).distance_to(p) > 0.02:
				continue
			await stand(p.x, p.y, at)
			f.look_to(what.call())
			await wait(0.25)
			f.look_to(what.call())
			await wait(0.05)
			if ok.call():
				return true
	return false


## [so many degrees beside it all ways still mean it, so many degrees half of the ways do]
func wide(ok: Callable) -> Array:
	var yaw := c.yaw
	var pitch := c.pitch
	var all := 0.0
	var half := 0.0
	var sure := true
	for r: float in RINGS:
		var n := 0
		for i in ROUND:
			var by := Vector2.from_angle(TAU * i / ROUND) * deg_to_rad(r)
			c.yaw = yaw + by.x / maxf(0.3, cos(pitch))
			c.pitch = pitch + by.y
			c.camera.global_transform = Transform3D(c.gaze(), c.head)
			f._see()
			n += int(ok.call())
		sure = sure and n == ROUND
		if sure:
			all = r
		if n * 2 >= ROUND:
			half = r
		else:
			break
	c.yaw = yaw
	c.pitch = pitch
	c.camera.global_transform = Transform3D(c.gaze(), c.head)
	f._see()
	return [all, half]


func mouth(v: Item) -> Vector3:
	return Vector3(v.global_position.x, k.rim_of(v) - 0.03, v.global_position.z)


func middle(it: Item) -> Vector3:
	return it.global_transform * it.shapes_middle()


func handle(it: Item) -> Vector3:
	for g: Dictionary in it.card.grips:
		if g.has("bar"):
			return it.global_transform * ((g.bar + g.to) * 0.5)
	return middle(it)


func say(what: String, w: Array) -> void:
	print("AIM %-34s all ways %.1f  half %.1f   %s" % [what, w[0], w[1], "HARD" if w[0] < 1.0 and w[1] < 2.0 else "so-so" if w[0] < 1.5 else ""])


func _take_it() -> void:
	for kind: String in ["onion", "carrot", "tomato", "garlic", "knife", "cleaver", "ladle", "jug", "bowl", "board", "pot", "tray", "salt_cellar", "spoon", "deep_bowl", "frypan", "pan_turner", "wood_spoon", "bucket", "egg", "peel", "lid"]:
		var it := thing(kind)
		if it == null:
			continue
		var at := func() -> Vector3: return handle(it)
		var ok := func() -> bool: return f.over == it and f.job in ["take"] or f.over is Item and f.over.kind == kind and f.job == "take"
		if await before(at, ok):
			say("take " + kind, wide(ok))
		else:
			print("AIM %-34s CAN'T from anywhere: %s %s" % ["take " + kind, f.job, f.over.kind if f.over else "-"])


func _over_it() -> void:
	var pot: Item = thing("pot")
	var big := k.items.filter(func(i: Item) -> bool: return i.card.has("hangs") and i.is_vessel())
	var part := OS.get_environment("PART").split("/")
	var nth := -1
	for v: Item in [pot, thing("bowl"), thing("deep_bowl"), thing("board"), thing("tray"), thing("frypan")] + big:
		nth += 1
		if v == null or part.size() == 2 and nth % int(part[1]) != int(part[0]):
			continue
		for kind: String in ["onion", "ladle", "jug", "salt_cellar", "bowl", "bucket", "knife"]:
			var it := thing(kind)
			if it == null or it == v or it.inside == v:
				continue
			await fresh()
			if not await give(it):
				print("AIM no %s to hold" % kind)
				continue
			var first := ""
			var at := func() -> Vector3: return mouth(v) if v.is_vessel() else middle(v)
			var any := func() -> bool: return f.job != "" and f.job not in ["throw", "offer"] and f._hit and f._hit.collider == v or f.over == v
			if not await before(at, any):
				print("AIM %-34s nothing fits" % ("%s over %s" % [kind, v.kind]))
				continue
			first = f.job
			say("%s over %s = %s" % [kind, v.kind, first], wide(func() -> bool: return f.job == first))
			await fresh()
			k.tidy()
			await wait(0.1)


## what a press brings about. `after`: what counts, before and after
func _try(what: String, hold: String, target: Callable, count: Callable, setup: Callable, job := "") -> String:
	await fresh()
	k.tidy()
	await wait(0.3)
	if not await setup.call():
		return "can't set up"
	if not await before(target, func() -> bool: return f.job != "" and (job == "" or f.job == job) and f.job not in ["throw", "offer"]):
		var has := f.hand().held
		return "no press fits (%s, %s with %s in it, %s)" % [f.job, has.kind if has else "-", grams(has) if has else 0.0, has.cargo.map(func(i: Item) -> String: return i.kind) if has else []]
	_root = _food.root if is_instance_valid(_food) else -1
	var was: float = count.call()
	var said := f.job
	match hold:
		"click":
			await click()
		"still":
			f.grip = true
			await wait(1.6)
			f.grip = false
		"trembling":                                                            # a finger is never quite still: a pixel this way and that in every picture
			f.grip = true
			for i in 96:
				f.drag += Vector2.from_angle(i * 2.4) * 0.0014
				await get_tree().process_frame
			f.grip = false
		"down", "side", "round":
			f.grip = true
			await wait(0.2)
			for i in 84:
				f.drag += {down = Vector2(0, 0.008), side = Vector2(0.012 * (1 if i % 40 < 20 else -1), 0), round = Vector2.from_angle(i * 0.16) * 0.014}[hold]
				await get_tree().process_frame
			f.grip = false
	await wait(1.4)
	if what != "" and OS.has_environment("TELL"):
		print("   in the hand afterwards: ", f.hand().held.kind if f.hand().held else "-", ", ", f.other().held.kind if f.other().held else "-")
	return "%s %+.0f" % [said, count.call() - was]


## out of the pot, the crate or the tray it is in, so that it can be given to a hand
func loose(it: Item) -> void:
	if it.inside or it.carrier or it.shelved:
		k.claim(it)
		it.inside = null
		it.carrier = null
		if it.shelved:
			it.shelve(false)
		it.global_position = Vector3(c.place.x, 1.6, c.place.y)


## where one gets water: the trough
func stream() -> Vector3:
	return Places.at("trough") * Vector3(0, WaterTrough.TOP, 0)


func sliced(root: int) -> int:
	return k.items.filter(func(i: Item) -> bool: return i is Food and i.root == root).size()


## Who moves the hand is rewarded: the same time with a hand that moves as people do gets clearly more done than only holding. [by holding, by hand]
## Cutting isn't in here: there the hand doesn't make more slices but thicker or thinner ones, see tests/cutting.tscn
func _by_hand() -> void:
	var bakery := k.get_node("Bakery")
	var d: Dough = k.thing(Bakery.PIN + 1)
	var l := liquids()
	var pot: Item = thing("pot")
	var flat := func() -> float: return (d.far_out(Vector2.UP) + d.far_out(Vector2.DOWN)) * (d.far_out(Vector2.LEFT) + d.far_out(Vector2.RIGHT)) * 10000.0
	var raw := func() -> bool:
		d.fresh()
		await wait(0.6)
		return is_instance_valid(bakery)
	var rows := [
		["knead", func() -> Vector3: return d.global_position + Vector3.UP * 0.03, func() -> float: return d.kneaded * 1000.0, raw, func(t: float) -> Vector2: return Vector2(0, -0.87 if fmod(t, 0.7) < 0.33 else 0.78), 4.0],
		["roll", func() -> Vector3: return d.global_position + Vector3.UP * 0.03, flat, func() -> bool: return await raw.call() and await give(k.thing(Bakery.PIN)), func(t: float) -> Vector2: return Vector2(0, 1.1 * (1 if fmod(t, 0.8) < 0.4 else -1)), 3.0],
		["pour", func() -> Vector3: return mouth(pot), func() -> float: return grams(pot), func() -> bool:
			l.brews[thing("jug").id].parts = {}
			l.brews[thing("jug").id]._sum = -1.0
			l.fill(thing("jug"), {water = 900.0}, 20.0)
			return await give(thing("jug")), func(t: float) -> Vector2: return Vector2(0, 0.5 if t < 0.8 else 0.0), 2.0],
	]
	for r: Array in rows:
		if OS.has_environment("ONLY") and r[0] != OS.get_environment("ONLY"):
			continue
		var got := []
		for moved: bool in [false, true]:
			await fresh()
			k.tidy()
			await wait(0.4)
			if not await r[3].call() or not await before(r[1], func() -> bool: return f.job == r[0]):
				got.append(-1.0)
				continue
			_root = _food.root if is_instance_valid(_food) else -1
			var was: float = r[2].call()
			f.grip = true
			var t := 0.0
			while t < r[5]:
				if moved and t > 0.3:
					f.drag += r[4].call(t) * get_process_delta_time()
				t += get_process_delta_time()
				await get_tree().process_frame
			got.append(snappedf(r[2].call() - was, 0.1))
			f.grip = false
			await wait(0.8)
		check("%s: moving by hand gets clearly more done than holding, and holding does get somewhere" % r[0], got[0] > 0.5 and got[1] > got[0] * 1.4, got)


## A click with the ladle: one scoop where there is soup, the next one leaves it in the pot. Where there is nothing to scoop it stays at once
func _ladle_stays() -> void:
	var l := liquids()
	var ladle: Item = thing("ladle")
	var pot: Item = thing("pot")
	var over_it := func() -> Vector3: return mouth(pot)
	for water: float in [1500.0, 0.0]:
		await fresh()
		k.tidy()
		OnTable.ladle(k, 0.08)
		await wait(0.4)
		for v: Item in [pot, ladle]:
			l.brews[v.id].parts = {}
			l.brews[v.id].bits = {}
			l.brews[v.id]._sum = -1.0
		if water > 0.0:
			l.fill(pot, {water = water}, 20.0)
		await give(ladle)
		var clicks := 0
		while in_hand_now() == ladle and clicks < 4:
			await before(over_it, func() -> bool: return f.job == "stir")
			f.grip = true
			await wait(0.1)
			f.grip = false
			await wait(1.2)
			clicks += 1
			if clicks == 1 and water > 0.0:
				check("the first click fills the ladle", k.ask("pours", ladle), grams(ladle))
		check("%d ml in the pot: the ladle stays in there after %d clicks" % [water, 2 if water > 0.0 else 1], clicks == (2 if water > 0.0 else 1) and ladle.global_position.distance_to(pot.global_position) < 0.4, clicks)


## A bowl full of walnuts goes into the pot whole, by a click, by holding and by pulling down, and none of them falls beside
func _walnuts() -> void:
	var l := liquids()
	var pot: Item = thing("pot")
	for how: String in ["a click", "only holding", "pulling down"]:
		await fresh()
		k.tidy()
		await wait(0.5)
		for o: Item in k.items.filter(func(i: Item) -> bool: return i.inside == pot or i in pot.cargo):
			k.vanish(o)
		var nuts: Array = k.items.filter(func(i: Item) -> bool: return i.kind == "walnut")
		var bowl := thing("bowl")
		for o: Item in k.items:
			if o.kind == "bowl" and o.global_position.distance_to(nuts[0].global_position) < bowl.global_position.distance_to(nuts[0].global_position):
				bowl = o
		loose(pot)
		await give(bowl)
		await before(func() -> Vector3: return mouth(pot), func() -> bool: return f.job == "pour")
		f.grip = true
		if how == "a click":
			await wait(0.1)
			f.grip = false
		for i in 180:
			if how == "pulling down":
				f.drag += Vector2(0, 0.02)
			await get_tree().process_frame
		f.grip = false
		await wait(1.0)
		var there := nuts.filter(func(o: Item) -> bool: return is_instance_valid(o) and Vector2(o.global_position.x - pot.global_position.x, o.global_position.z - pot.global_position.z).length() < pot.round_part()).size()
		check("%s: all %d walnuts are in the pot" % [how, nuts.size()], there == nuts.size() and bowl.cargo.is_empty() and not nuts.is_empty(), [there, bowl.cargo.size(), f.job])


func in_hand_now() -> Item:
	return f.hand().held


func _carrot_there() -> bool:
	var board := thing("board")
	_food = k.items.filter(func(i: Item) -> bool: return i.kind == "carrot" and i is Food and i.root == i.id and i.cuts == 0)[0]
	loose(_food)
	for o: Item in k.items:
		if o is Food and o != _food and o.global_position.distance_to(board.global_position) < 0.3 and not o.inside and not o.shelved:
			k.claim(o)
			o.global_position += Vector3(0, 0, 2.5)
	k.claim(_food)
	_food.global_transform = Transform3D(Basis(), board.global_position + Vector3.UP * 0.07)
	await wait(0.8)
	return await give(thing("knife"))


## With "Helping hands" off only what the player moves happens: a plain hold pours nothing, kneads nothing, cuts once at most. A click still does its bit
func _switched_off() -> void:
	Settings.now.helps = false
	var pot: Item = thing("pot")
	var l := liquids()
	await fresh()
	k.tidy()
	await wait(0.4)
	l.brews[thing("jug").id].parts = {}
	l.brews[thing("jug").id]._sum = -1.0
	l.fill(thing("jug"), {water = 500.0}, 20.0)
	await give(thing("jug"))
	await before(func() -> Vector3: return mouth(pot), func() -> bool: return f.job == "pour")
	var was := grams(pot)
	f.grip = true
	await wait(1.6)
	check("switched off, holding the jug over the pot pours nothing", absf(grams(pot) - was) < 20.0, grams(pot) - was)      # brim-full it loses a sip on the way
	for i in 50:
		f.drag += Vector2(0, 0.012)
		await get_tree().process_frame
	check("and pulling down does", grams(pot) - was > 20.0, grams(pot) - was)
	f.grip = false
	await fresh()
	k.tidy()
	await _carrot_there()
	await before(func() -> Vector3: return middle(_food) if is_instance_valid(_food) else Vector3.ZERO, func() -> bool: return f.job == "cut")
	_root = _food.root
	f.grip = true
	await wait(2.5)
	f.grip = false
	check("one place, one cut", sliced(_root) <= 3, sliced(_root))
	Settings.now.helps = true


## With food on the board in both hands: a glance across a bowl moves nothing, a look that rests there holds the board ready over it
func _board_waits() -> void:
	await fresh()
	var board := thing("board")
	var bowl: Item = k.items.filter(func(i: Item) -> bool: return i.kind == "bowl" and i.cargo.is_empty() and not i.inside)[0]
	loose(board)
	board.global_transform = Transform3D(Basis(), Vector3(c.place.x + 0.6, 1.3, c.place.y))
	var food := thing("carrot")
	loose(food)
	food.global_transform = Transform3D(Basis(), board.global_position + Vector3.UP * 0.05)
	await wait(0.05)
	check("the board is in my hands", await give(board), f.hand().held)
	k.claim(food)
	food.global_transform = board.global_transform * Transform3D(Basis(), Vector3(0, float(board.card.tray.y) + 0.03, 0))
	await wait(0.5)
	check("and the carrot lies on it", food in board.cargo, board.cargo)
	await stand(bowl.global_position.x, bowl.global_position.z - 0.75, bowl.global_position)
	var aside := bowl.global_position + Vector3(0.9, 0.9, 0.0)
	f.look_to(aside)
	await wait(0.8)
	var out := func() -> float:                                                # metres in front of my chest
		var d := board.global_position - Vector3(c.place.x, 0, c.place.y)
		return Vector2(d.x, d.z).length()
	var rest: float = out.call()
	var far := rest
	for i in 10:                                                              # 0.17 s on the way across it
		f.look_to(bowl.global_position)
		await get_tree().process_frame
		far = maxf(far, out.call())
	var meant := f.job
	f.look_to(aside)
	for i in 30:
		await get_tree().process_frame
		far = maxf(far, out.call())
	check("a glance across the bowl doesn't throw the board out", far - rest < 0.05, [rest, far, meant])
	f.look_to(bowl.global_position)
	await wait(1.0)
	check("a look that rests on it holds the board ready", out.call() > rest + 0.05, [rest, out.call(), f.job])
	await fresh()


## What a click and a plain hold bring about. Both have to do something, for everything one does all the time
func _press() -> void:
	var l := liquids()
	var pot: Item = thing("pot")
	var jug: Item = thing("jug")
	var bowl: Item = k.items.filter(func(i: Item) -> bool: return i.kind == "bowl" and i.cargo.is_empty())[0]
	var ladle: Item = thing("ladle")
	var big: Array = k.items.filter(func(i: Item) -> bool: return i.card.has("hangs") and i.is_vessel())
	var hung: Item = big[0] if big else pot
	var full := func(v: Item, what: Dictionary) -> bool:                       # exactly that is in it, and it is in my hand
		if v == ladle:
			OnTable.ladle(k, 0.08)
			await wait(0.2)
		if (l.brews[hung.id] as Brew).amount() < 2000.0:                        # the cooks' own big one starts empty: one bucket of water
			l.fill(hung, {water = 5900.0, carrot = 100.0}, 90.0)
		loose(v)
		for o: Item in k.items.duplicate():                                     # the first bowl begins full of them
			if o.kind == "walnut":
				k.vanish(o)
		var b: Brew = l.brews[v.id]
		b.parts = {}
		b.bits = {}
		b._sum = -1.0                                                # it keeps what it added up
		if what:
			l.fill(v, what, 20.0)
		await wait(0.1)
		return await give(v)
	var on_board := func(kind: String) -> bool:                                # it lies on the board, and the knife is in my hand
		var board := thing("board")
		_food = k.items.filter(func(i: Item) -> bool: return i.kind == kind and i is Food and i.root == i.id and i.cuts == 0)[0]
		loose(_food)
		for o: Item in k.items:                                                 # nothing else on it
			if o is Food and o != _food and o.global_position.distance_to(board.global_position) < 0.3 and not o.inside and not o.shelved:
				k.claim(o)
				o.global_position += Vector3(0, 0, 2.5)
		k.claim(_food)
		_food.global_transform = Transform3D(Basis(), board.global_position + Vector3.UP * (float(board.card.tray.y if board.card.has("tray") else 0.03) + 0.04))
		await wait(0.8)
		return await give(thing("knife"))
	var over_pot := func() -> Vector3: return mouth(pot)
	var over_hung := func() -> Vector3: return mouth(hung)
	var in_pot := func() -> float: return grams(pot)
	var in_hung := func() -> float: return grams(hung)
	var in_hand := func() -> float: return grams(f.hand().held) if f.hand().held else 0.0
	var food_at := func() -> Vector3: return middle(_food) if is_instance_valid(_food) else middle(thing("board"))
	var pieces := func() -> float: return float(sliced(_root))
	var fry := k.get_node("Frying") as Frying
	var out_of_pan := func() -> float: return -float(fry.pans[thing(Frying.PAN).id].bits.size()) if fry.pans.has(thing(Frying.PAN).id) else 0.0
	var in_pan := func() -> bool:
		var pan := thing(Frying.PAN)
		loose(pan)
		InPan.fill(k, InPan.cut(k, InPan.whole(k, "onion")[0], 0.014, 1))
		await wait(0.8)
		return await give(pan)
	var in_slices := func() -> bool:                                            # an onion in slices, spread on the board
		var board := thing("board")
		var n := 0
		for o: Food in InPan.cut(k, InPan.whole(k, "onion")[0], 0.014, 1):
			k.claim(o)
			o.global_transform = Transform3D(Basis(), board.global_position + Vector3(0.035 * (n % 4) - 0.05, 0.05, 0.035 * (n / 4) - 0.05))
			o.reset_physics_interpolation()
			n += 1
		await wait(0.9)
		return true
	var slices_at := func() -> Vector3:
		for o: Item in k.items:
			if o is Food and o.cuts > 0 and o.kind == "onion" and o.holders.is_empty():
				return middle(o)
		return middle(thing("board"))
	var beside_slices := func() -> Vector3: return thing("board").global_position + Vector3(0.10, 0.02, -0.10)
	var sliced_in_hand := func() -> float:
		var it := f.hand().held
		return 0.0 if it == null else float(it.cargo.size() + int(it is Food))
	var rows := [
		["jug of water into the pot", over_pot, in_pot, func() -> bool: return await full.call(jug, {water = 700.0}), "pour"],
		["bowl of water into the pot", over_pot, in_pot, func() -> bool: return await full.call(bowl, {water = 250.0}), "pour"],
		["jug of water into the big pot", over_hung, in_hung, func() -> bool: return await full.call(jug, {water = 700.0}), "pour"],
		["empty ladle on the pot", over_pot, in_hand, func() -> bool: return await full.call(ladle, {}), "stir"],
		["empty ladle on the big pot", over_hung, in_hand, func() -> bool: return await full.call(ladle, {}), "stir"],
		["empty bowl on the big pot", over_hung, in_hand, func() -> bool: return await full.call(bowl, {}), "dip out"],
		["bucket of water into the big pot", over_hung, in_hung, func() -> bool: return await full.call(thing("bucket"), {water = 4000.0}), "pour"],
		["bowl of soup back into the big pot", over_hung, in_hung, func() -> bool: return await full.call(bowl, {water = 250.0}), "pour"],
		["empty bucket on the big pot", over_hung, in_hand, func() -> bool: return await full.call(thing("bucket"), {}), "dip out"],
		["empty bucket on the trough", func() -> Vector3: return stream(), in_hand, func() -> bool: return await full.call(thing("bucket"), {}), "dip"],
		["empty bowl on the trough", func() -> Vector3: return stream(), in_hand, func() -> bool: return await full.call(bowl, {}), "dip"],
		["onion in the pan, over the pot", over_pot, out_of_pan, func() -> bool: return await in_pan.call(), "pour"],
		["onion in the pan, over the board", func() -> Vector3: return middle(thing("board")), out_of_pan, func() -> bool: return await in_pan.call(), "pour"],
		["onion into the pot", over_pot, func() -> float: return float(f.hand().held == null) * 100.0, func() -> bool: return await give(thing("onion")), ""],
		["salt over the pot", over_pot, func() -> float: return l.brews[pot.id].melted.get("~salt", 0.0) * 10.0, func() -> bool: return await give(thing("salt_cellar")), "strew"],
		["knife on an onion", food_at, pieces, func() -> bool: return await on_board.call("onion"), "cut"],
		["empty hand on slices", slices_at, sliced_in_hand, func() -> bool: return await in_slices.call(), ""],
		["knife beside slices", beside_slices, sliced_in_hand, func() -> bool: return await in_slices.call() and await give(thing("knife")), "sweep"],
		["knife on a carrot", food_at, pieces, func() -> bool: return await on_board.call("carrot"), "cut"],
	]
	var part := OS.get_environment("PART").split("/")
	var only := OS.get_environment("ONLY")
	for n in rows.size():
		var r: Array = rows[n]
		if only != "" and not String(r[0]).contains(only):
			continue
		if part.size() == 2 and n % int(part[1]) != int(part[0]):
			continue
		for hold: String in HOLDS:
			var was: String = await _try(r[0], hold, r[1], r[2], r[3], r[4])
			var got := float(was.get_slice(" ", was.get_slice_count(" ") - 1))
			check("%s, %s: something happens" % [r[0], {click = "a click", still = "only holding", trembling = "holding with a finger that trembles"}.get(hold, hold)], got >= 1.0, was)
