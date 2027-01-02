extends "res://tests/soup.gd"
## One meal after another, the way a player does it: from plain water, out of the crates, to a traveler, onto the slate.
##   godot --headless --fixed-fps 60 res://tests/evening.tscn              or in parts, side by side:  -- _first,  -- _beef,  -- _poured,  -- _beet,  -- _fresh

const LADLE := Vector3(0.55, 1.0, -0.62)

var guests: Guests
var served := 0                   # bowls
var lines := 0                    # different meals
var slate: Slate


func _ready() -> void:
	OnTable.before()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	l = k.get_node("Liquids")
	guests = k.get_node("Guests")
	slate = k.get_node("Slate")
	OnTable.ladle(k)
	OnTable.loose(k)
	thing("bowl", 1).global_position = Vector3(0.20, Kitchen.TOP + 0.01, 0.17)      # not behind the jugs, and the ladle's handle would lie across it
	await wait(0.3)
	l.brews[thing("ladle").id] = Brew.new({}, 20.0)
	check("the pot on the cart holds only water", l.brews[thing("pot").id].parts.keys() == ["water"] and l.brews[thing("pot").id].pieces() == 0, l.brews[thing("pot").id].everything())
	var lie := func() -> int: return k.items.filter(func(o: Item) -> bool: return not o.afloat).size()      # what swims in the pot may fall to pieces
	var things: int = lie.call()
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "_first" in only:
		await _meal("carrots and mushrooms", {carrot = 2, mushroom = 2})
		await _meal("the same again", {}, "", false)
	if only.is_empty() or "_beef" in only:
		await _meal("with beef", {meat = 1})
	if only.is_empty() or "_poured" in only:
		await _past_the_jug()
		await _meal("and cream", {}, "cream")
	if only.is_empty() or "_beet" in only:
		await _meal("and beetroot", {beetroot = 1})
	if only.is_empty() or "_fresh" in only:
		await _start_over()
		await _meal("a fresh one, onion and beef", {onion = 2, meat = 1})
	check("the crates are still full", k.get_node("Pantry").crates.all(func(c: Pantry.Crate) -> bool: return c.ids.all(func(i: int) -> bool: return k.thing(i) != null and k.thing(i).shelved)))
	check("%d bowls on the slate" % served, slate.meals.reduce(func(n: int, m: Array) -> int: return n + int(m[1]), 0) == served, slate.meals)
	check("not many more things than at the start", lie.call() <= things + 5, [things, lie.call()])
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## a ladle on its way over the counter takes nothing out of a jug it comes across
func _past_the_jug() -> void:
	var ladle := thing("ladle")
	await stand(ladle.global_position.x)
	await look(ladle, Vector3(0, 0.25, 0.237))
	await click()
	await wait(0.6)
	check("has the ladle", held() == ladle, held())
	var jug := thing("jug")
	var before := [l.brews[jug.id].amount(), l.brews[jug.id].parts.size()]
	await stand(jug.global_position.x)
	for dz: float in [-0.10, 0.0, 0.05, 0.12]:
		await point(jug.global_position + Vector3(0, 0.22, dz))
		await wait(0.15)
	check("the jug is as it was", absf(l.brews[jug.id].amount() - before[0]) < 0.01 and l.brews[jug.id].parts.size() == before[1], [before, l.brews[jug.id].parts])
	check("and the ladle too", not l.brews[ladle.id].parts.has("cream"), l.brews[ladle.id].parts)
	await stand(LADLE.x)
	await point(LADLE)
	await click()
	await wait(0.6)


## tips the old soup out beside the cart, fetches water from the stream and puts the pot back on the heat
func _start_over() -> void:
	print("-- a fresh start")
	var pot := thing("pot")
	var home := pot.global_position
	await stand(0.1)
	await pick(pot, Vector3(0.15, 0.1, 0))
	check("takes the pot", held() == pot, held())
	await _empty_it(pot)
	check("the old soup is gone", l.taste(pot).is_empty() and l.bits.of_things(pot.id).is_empty(), l.taste(pot))
	await _dip_it(pot)
	check("only water is in it", l.brews[pot.id].parts.get("water", 0.0) > l.brews[pot.id].amount() - 20.0 and ml(pot) > 4000.0, l.brews[pot.id].parts)
	await stand(0.1)
	await point(home + Vector3(0.09, 0.02, 0.07))             # only about there: it finds the coals by itself. Further off it stands beside them and only simmers
	await click()
	await wait(1.5)
	var off := Vector2(pot.global_position.x - home.x, pot.global_position.z - home.z).length()
	check("back where it stood, upright", held() == null and off < 0.06 and pot.global_basis.y.y > 0.99, [held(), off, pot.global_position, home])
	check("and full", ml(pot) > 4000.0, ml(pot))
	var cold: float = l.brews[pot.id].heat
	await wait(6.0)
	check("it gets warm again", l.brews[pot.id].heat > cold + 0.2, [cold, l.brews[pot.id].heat])


func crate(kind: String) -> Pantry.Crate:
	for c: Pantry.Crate in k.get_node("Pantry").crates:
		if c.kind == kind:
			return c
	return null


func _meal(name_: String, what: Dictionary, pour := "", new := true) -> void:
	served += 1
	lines += int(new)
	print("-- ", name_)
	var pot := thing("pot")
	for kind: String in what:
		for i in int(what[kind]):
			var b := crate(kind)
			var here := b.global_position - b.global_basis.z * 1.30        # in front of the lowest step
			await stand(here.x, here.z)
			await point(b.global_position + Vector3.UP * 0.09)
			await click()
			await wait(0.6)
			var it := held()
			check("takes a %s out of its crate" % kind, it != null and it.kind == kind, it)
			await stand(0.1)
			await point(pot.global_position + Vector3.UP * 0.14)
			await click()
			await wait(1.2)
			check("it is in the pot", it and it.afloat and it.inside == pot, it)
	if pour:
		l.brews[pot.id].add({pour: 500.0}, 20.0)
	for i in 240:                                             # four minutes go by
		l._warm(pot, l.brews[pot.id], 1.0)
		l._cook(1.0)
		if i % 20 == 0:
			await get_tree().process_frame
	if what:
		check("it has become soup", l.brews[pot.id].parts.get("broth", 0.0) + l.brews[pot.id].parts.get("glaze", 0.0) * 5.0 > 400.0, l.brews[pot.id].parts)
	l.brews[pot.id].heat = 70.0
	var bowl: Item = null
	for b in k.items:
		if b.kind == "bowl" and ml(b) < 1.0 and k.riders(b).is_empty() and b.holders.is_empty() and b.global_position.y > 0.9:
			bowl = b
			break
	check("there is an empty bowl", bowl != null)
	if bowl == null:
		return
	var before: int = slate.meals.reduce(func(s: int, m: Array) -> int: return s + int(m[1]), 0)
	await ladle_in(bowl)
	var n := guests.call_one()
	check("a traveler comes", n > 0, n)
	if bowl.holders.is_empty() and bowl.global_position.z < 0.2:      # one from the cook's side goes over to the travelers
		if held() == null:
			OnTable.ladle(k, 0.08)                               # let go of here it may lie across the bowl
			await wait(0.3)
		await stand(clampf(bowl.global_position.x, -1.0, 1.2))
		await look(bowl, Vector3(0.078, 0.05, 0))
		await click()
		await wait(0.6)
		check("takes the bowl", held() == bowl, held())
		await stand(-0.45)
		await point(Vector3(-0.55, 1.0, 0.40))
		await click()
		await wait(0.8)
		check("and serves it", held() == null and bowl.global_position.z > 0.20 and ml(bowl) > 80.0, [held(), bowl.global_position, ml(bowl)])
	var t := 0.0
	var states := []
	while t < 150.0 and not (ml(bowl) < 5.0 and bowl.holders.is_empty() and bowl.global_position.y > 0.9 and bowl.global_position.z < 0.7 and bowl.quiet > 1.0 and t > 5.0):      # there are many now, and another one may be quicker
		if guests.who.has(n) and (states.is_empty() or states[-1][0] != guests.who[n].state):
			states.append([guests.who[n].state, t])
		await wait(0.5)
		t += 0.5
	check("somebody comes and eats it up", t < 150.0, [t, states])
	check("the slate has one bowl more", slate.meals.reduce(func(s: int, m: Array) -> int: return s + int(m[1]), 0) == before + 1 and slate.meals.size() == lines, slate.meals)
	check("the bowl is back, and empty", bowl.global_position.y > 0.9 and ml(bowl) < 5.0 and k.riders(bowl).is_empty(), [bowl.global_position, ml(bowl), k.riders(bowl)])


func point(p: Vector3) -> void:
	for i in 24:
		k.flat.look_to(p)
		await get_tree().process_frame


## the way a hand does it: into the pot, once round, over the bowl, tip it
func ladle_in(bowl: Item) -> void:
	var pot := thing("pot")
	var ladle := thing("ladle")
	if held() != ladle and Vector2(ladle.global_position.x - LADLE.x, ladle.global_position.z - LADLE.z).length() > 0.2:
		OnTable.ladle(k)                                         # it rolled off the press and lies under the edge of the iron plate
		await wait(0.5)
	await stand(ladle.global_position.x)
	for i in 3:
		if held() != ladle:
			await look(ladle, Vector3(0, 0.25, 0.237))
			await click()
			await wait(0.7)
	check("takes the ladle", held() == ladle, held())
	for i in 2:
		await stand(0.1)
		await look(pot, Vector3(0, 0.14, 0))
		k.flat.grip = true
		await wait(0.4)
		for j in 40:
			await get_tree().process_frame
			k.flat.drag += Vector2.from_angle(j * 0.1) * 0.012
		k.flat.grip = false
		await wait(0.7)
		await stand(clampf(bowl.global_position.x, -1.0, 1.2))
		await look(bowl, Vector3(0, 0.05, 0))
		k.flat.grip = true
		await wait(0.4)
		for j in 30:
			await get_tree().process_frame
			k.flat.drag += Vector2(0, 0.017)
		await wait(1.2)
		k.flat.grip = false
		await wait(0.6)
	check("soup in the bowl", ml(bowl) > 80.0, ml(bowl))
	await stand(LADLE.x)
	await point(LADLE)
	await click()
	await wait(0.8)
	check("puts the ladle down", held() == null, [held(), ladle.global_position, ladle.global_basis.get_euler() * 57.3, k.items.filter(func(o: Item) -> bool: return o.global_position.distance_to(LADLE) < 0.45 and o != ladle).map(func(o: Item) -> String: return "%s %s" % [o.kind, o.global_position.snappedf(0.01)])])
