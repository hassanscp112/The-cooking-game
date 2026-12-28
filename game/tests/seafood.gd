extends "res://tests/moving.gd"
## Masgouf, its sauces, shrimps and narrow irons:   godot --headless --fixed-fps 60 res://tests/seafood.tscn [-- _opening ...]
## (the hands and the walking come from tests/moving.gd)


func _enter_tree() -> void:
	OnTable.before()                                         # these checks were written for the cart's table as it was


func tests() -> Array[Callable]:
	return [_opening, _in_the_ring, _fire, _forgotten, _brushing, _on_embers, _lemon, _onion, _eating, _threading, _grilling, _stripping, _from_afar, _by_finger, _late_friend, _starting_over]


func sea() -> Seafood:
	return k.get_node("Seafood")


## The head leans while one looks: look again until it is still
func aim(p: Vector3) -> void:
	for i in 4:
		f.look_to(p)
		await wait(0.1)


## an open flat carp somewhere
func fish(at := Vector3(0, 1.3, -0.3)) -> Carp:
	var it := k.make("carp_open", k.new_id(), Transform3D(Basis(), at)) as Carp
	it.pressed = 1.0
	return it


## it stands in ring N, its inside to the fire
func grilled(n: int, far: float, secs: float, turn := 0.0) -> Carp:
	var it := fish()
	sea().put_on(it, sea().stands[n], far, turn)
	sea()._keep(sea().stands[n], 1.0)
	fire(secs)
	return it


func fire(secs: float) -> void:
	for i in int(secs * 4.0):
		sea()._warm(0.25)


## hold and move by so much of the picture's height, in so many seconds
func swipe(way: Vector2, secs: float, before := 0.2, after := 0.3) -> void:
	f.grip = true
	await wait(before)
	var n := maxi(1, int(secs * 60.0))
	for i in n:
		f.drag += way / n
		await get_tree().process_frame
	await wait(after)
	f.grip = false
	await wait(0.5)


func gone(kind: String) -> void:
	for it in k.items.duplicate():
		if it.kind == kind:
			k.remove_item(it.id)


# ------------------------------------------------------------ masgouf

func _opening() -> void:
	gone("carrot")
	var board := thing("board")
	var it := k.make("carp", k.new_id(), Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, PI * 0.5), board.global_position + Vector3(0, 0.07, 0))) as Carp
	var id := it.id
	var heavy := it.volume()
	await wait(1.0)
	check("no face: it has no head at all", Foods.whole("carp").to_mesh(Vector3.ZERO).get_aabb().size.z < 0.46)
	await take(thing("knife"))
	check("the knife is in the hand", f.hand().held and f.hand().held.kind == "knife")
	await stand(-0.4, -1.10, it.global_transform * Vector3(0, 0.074, -0.05))
	check("the knife on its back says open", f.job == "open", f.job)
	await swipe(Vector2(0, 0.55), 1.0)
	await wait(0.8)
	it = k.thing(id) as Carp
	check("one pull, and it lies open", it.opened() and it.kind == "carp_open", it.kind)
	check("what is lost is only its hollow belly", it.volume() < heavy and it.volume() > heavy * 0.5, [heavy, it.volume()])
	check("but not flat yet", it.pressed < 0.5, it.pressed)
	k.release(f.hand())
	k.go_home(thing("knife"))
	await wait(0.6)
	await stand(-0.4, -1.10, it.global_position)
	check("an empty hand says press", f.job == "press", f.job)
	f.grip = true
	await wait(1.6)
	f.grip = false
	await wait(0.5)
	check("lean on it, and it is flat", it.pressed > 0.95, it.pressed)
	k.vanish(it)


func _in_the_ring() -> void:
	var it := fish(Vector3(0.0, 1.0, 0.35))
	var s := sea().stands[1]
	var away := s.out()
	k.grab(f.hand(), it, it.easy_grip(1.0, Vector3.ZERO, Vector3.BACK))
	await wait(0.2)
	var foot := s.foot(s.far, 0.0) * Vector3(0, Seafood.TALL, 0)
	await stand(foot.x + away.x * 0.75, foot.z + away.z * 0.75, foot)
	if f.job != "stand":
		print("  hand holds ", f.hand().held)
	check("the ring says stand", f.job == "stand", f.job)
	await click()
	await wait(1.4)
	check("it stands in it", s.fish == it and f.hand().held == null, s.fish)
	check("the hot side is its inside", absf(wrapf(s.turn, -PI, PI)) < 0.3, s.turn)
	foot = s.shown() * Vector3(0, Seafood.TALL, 0)
	f.look_to(foot)
	await wait(0.2)
	check("an empty hand says tend", f.job == "tend", f.job)
	var was := s.turn
	await swipe(Vector2(0.45, 0), 0.6)
	check("to the side turns it round", absf(s.turn - was) > 1.2, [was, s.turn])
	var far := s.far
	f.look_to(s.shown() * Vector3(0, Seafood.TALL, 0))
	await wait(0.2)
	print("  over the ring again: '", f.job, "'")
	await swipe(Vector2(0, -0.30), 0.5)
	check("up pushes it closer", s.far < far - 0.03, [far, s.far])
	await click()
	await wait(1.0)
	check("a click takes it out", f.hand().held == it and s.fish == null, f.hand().held)
	k.vanish(it)


func _fire() -> void:
	var near := grilled(0, Seafood.NEAR, 0.0)
	var good_ := grilled(1, Seafood.STAND, 0.0)
	var far := grilled(2, Seafood.FAR, 0.0)
	for i in 5:
		fire(20.0)
		print("  %3d s: near %.2f/%.2f  good %.2f/%.2f  far %.2f/%.2f (done/brown)" % [i * 20 + 20, Carp.mean(near.done), Carp.mean(near.brown[0]), Carp.mean(good_.done), Carp.mean(good_.brown[0]), Carp.mean(far.done), Carp.mean(far.brown[0])])
	check("nearer is browner", Carp.mean(near.brown[0]) > Carp.mean(good_.brown[0]) and Carp.mean(good_.brown[0]) > Carp.mean(far.brown[0]))
	check("the skin side got little", Carp.mean(good_.brown[1]) < Carp.mean(good_.brown[0]) * 0.6, Carp.mean(good_.brown[1]))
	print("camp fire ", Clearing.fire, " heats ", [near, good_, far].map(func(c_: Carp) -> Array: return [snappedf(Heat.at(k, c_.at(0.4, 0.5), c_.global_basis.y), 0.01), snappedf(Heat.at(k, c_.at(0.4, 0.5), -c_.global_basis.y), 0.01), c_.global_position.snappedf(0.01)]))
	sea()._book()
	await wait(0.1)
	check("a minute and a half, and a good distance: done and golden brown", Carp.mean(good_.done) > 0.85 and Carp.mean(good_.done) < 1.4 and Carp.mean(good_.brown[0]) > 0.3 and Carp.mean(good_.brown[0]) < 0.8, [Carp.mean(good_.done), Carp.mean(good_.brown[0])])
	check("too near is black outside", near.black > good_.black + 0.2, [near.black, good_.black])
	var d := Dish.of(k, good_)
	check("the judges read masgouf", d.get("what") == "masgouf" and d.right > 0.9, [d.get("what"), d.get("right"), d.get("word")])
	for it: Carp in [near, good_, far]:
		k.vanish(it)


func _forgotten() -> void:
	var it := grilled(0, Seafood.NEAR, 700.0)
	var id := it.id
	await wait(0.1)
	check("forgotten at the fire it turns to coal", it.black > 0.6, it.black)
	await wait(4.0)
	check("and slides into the ash", k.thing(id) == null and sea().stands[0].fish == null, k.thing(id))


func _brushing() -> void:
	var t: Vector3 = thing("fish_tray").global_position
	var it := fish(t + Vector3(0, 0.03, 0))
	await wait(0.8)
	var brush := k.thing(Sauces.FIRST + 4)                  # the roast has one as well
	var bowl := thing("tamarind_bowl")
	var cook: Vector2 = Places.GROUND.low_table.cook
	await stand(cook.x, cook.y, brush.global_position)
	await aim(brush.global_transform * Vector3(0, 0, 0.06))
	await click()
	await wait(0.8)
	check("takes the brush", f.hand().held == brush, f.hand().held)
	await aim(bowl.global_position + Vector3.UP * 0.03)
	check("over the tamarind it says dip", f.job == "dip", f.job)
	await click()
	await wait(1.0)
	await aim(it.at(0.3, 0.5))
	check("over the fish it says brush", f.job == "brush", f.job)
	print("  on the brush: ", (brush as SauceTool).ml, " ", (brush as SauceTool).of)
	for i in 4:
		await swipe(Vector2(0.45 if i % 2 == 0 else -0.45, 0.08), 0.8)
		await aim(it.at(0.2 + 0.2 * i, 0.5))
	print("  still on it: ", (brush as SauceTool).ml)
	var most := 0.0
	for x in it.tamarind:
		most = maxf(most, x)
	check("tamarind draws into the meat", most > 0.15, most)
	var film := it.coated().film
	var dark := 0
	var clean := 0
	var fish_dots := 0
	for i in film.size():
		if Coat.on(Coat.middle(i)):
			fish_dots += 1
			dark += int(film[i] > 0.5)
			clean += int(film[i] < 0.02)
	check("one sees it dark where the brush went, and nowhere else", dark > 60 and clean > fish_dots / 5, [dark, clean, fish_dots])
	var there := Coat.middle(Array(film).find(Array(film).max()))
	var twin := fish()
	twin.unpack(it.pack())
	check("a friend sees it at the same place", absf(twin.coated().film[Coat.dot(there)] - film[Coat.dot(there)]) < 0.01 and absf(Carp.mean(twin.coated().film) - Carp.mean(film)) < 0.005)
	k.vanish(twin)
	it.bite(there, 0.03)
	check("and it goes with the bite", it.coated().film[Coat.dot(there)] < 0.1, it.coated().film[Coat.dot(there)])
	var d := Dish.of(k, it)
	check("one can taste it: sour and sweet", d.taste.get("sour", 0.0) > 0.05, d.taste)
	k.release(f.hand())
	k.go_home(brush)
	k.vanish(it)


func _on_embers() -> void:
	var it := grilled(1, Seafood.STAND, 60.0)
	var skin := Carp.mean(it.brown[1])
	sea().stands[1].fish = null
	sea().lay_on(it, PI * 0.5)
	await wait(0.3)
	fire(15.0)
	check("skin down on the embers it gets crisp", Carp.mean(it.brown[1]) > skin + 0.2, [skin, Carp.mean(it.brown[1])])
	fire(60.0)
	check("and black when it stays there", Carp.mean(it.brown[1]) > 0.85, Carp.mean(it.brown[1]))
	k.vanish(it)


func _lemon() -> void:
	var it := fish(Vector3(-0.4, 1.06, 0.35))
	await wait(0.6)
	var l := k.make("lemon", k.new_id(), Transform3D(Basis(), Vector3(0, 1.3, 0))) as Food
	check("a whole lemon isn't squeezed", sea().juice(l) > 0.0 and l.lump == Foods.whole("lemon"))
	var halves := l.lump.cut(Vector3.FORWARD, 0.0)
	l.reshape(halves.over, (halves.over as Lump).middle)
	var full := sea().juice(l)
	var before: Dictionary = Dish.of(k, it).taste
	sea().squeeze(l, it, it.at(0.4, 0.5) + Vector3.UP * 0.1, full * 0.5)
	await wait(0.6)
	var after: Dictionary = Dish.of(k, it).taste
	check("half a lemon makes it sour", after.get("sour", 0.0) > before.get("sour", 0.0) + 0.05, [before.get("sour", 0.0), after.get("sour", 0.0)])
	check("and it has less left", sea().juice(l) < full * 0.6, [full, sea().juice(l)])
	k.vanish(it)
	k.vanish(l)


func _onion() -> void:
	var tray := thing("fish_tray")
	var it := fish(tray.global_position + Vector3(0, 0.03, 0))
	await wait(0.8)
	for i in 6:
		sea().garnish.strewn(it, "onion_sumac", 3.0, it.at(0.2 + 0.1 * i, 0.4))
	await wait(1.0)
	var n: int = sea().garnish.lies.get(it.id, []).size()
	check("onion lies where it fell", n > 8, n)
	check("the tray knows its fish", sea().fish_on(tray) == it)
	check("one can taste the onion on the tray", Dish.of(k, tray).kinds.size() >= 1, Dish.of(k, tray).kinds)
	k.vanish(it)


func _eating() -> void:
	var it := fish(thing("fish_tray").global_position + Vector3(0, 0.03, 0))
	await wait(0.6)
	it.done.fill(1.0)
	var hands := [Vector3(2.6, 0.8, 4.0), Vector3(2.5, 0.8, 4.3), Vector3(1.6, 0.8, 3.9)]
	var n := 0
	while it.left() > 0.04 and n < 200:
		var p := it.next_bite(hands[n % 3])
		if p.x < -0.9 and p.y < 0.0:
			break
		sea().bite(it, p, 0.03)
		n += 1
	check("some dozen bites until only bones are left", n >= 12 and n < 120 and it.left() < 0.08, [n, it.left()])
	k.vanish(it)


# ------------------------------------------------------------ shrimps, chunks and irons

func iron(i := 0) -> ThinSkewer:
	return k.thing(Threads.FIRST + i) as ThinSkewer


## so many shrimps on iron i, at once
func threaded(n: int, i := 0) -> Array[Food]:
	var out: Array[Food] = []
	for j in n:
		var o := k.make("shrimp", k.new_id(), Transform3D(Basis(), Vector3(0, 1.3, -0.3))) as Food
		sea().threads._push(iron(i).id, o.id, true)
		out.append(o)
	return out


func _threading() -> void:
	var s := iron()
	check("the irons stand in their jar", s.shelved and s.global_position.distance_to(Places.on_counter("irons").origin) < 0.65)
	await stand(1.0, -1.15, Places.on_counter("irons").origin)
	await aim(Places.on_counter("irons").origin + Vector3.UP * 0.11)
	await click()
	await wait(0.8)
	var got := f.hand().held as ThinSkewer
	check("takes one out of it", got != null, f.hand().held)
	if got == null:
		return
	var cr: Vector3 = Pantry.lines().shrimp.stands.origin
	await stand(Places.ground("shrimp").cook.x, Places.ground("shrimp").cook.y, cr + Vector3.UP * 0.05)           # between the butcher's block and the stream
	check("over the shrimps it says thread", f.job == "thread", f.job)
	await click()
	await wait(0.9)
	check("a click takes one", sea().threads.on.get(got.id, []).size() == 1, sea().threads.on.get(got.id, []).size())
	await aim(cr + Vector3.UP * 0.05)                          # so close by, one looks for them again
	f.grip = true
	await wait(2.4)
	f.grip = false
	await wait(0.7)
	var n: int = sea().threads.on.get(got.id, []).size()
	check("hold, and it fills", n >= 5, n)
	check("never more than it is long", sea().threads.length(got) < Threads.ENDS - Threads.STARTS, sea().threads.length(got))
	var in_row := true
	var at := 0.0
	for b: Threads.Bit in sea().threads.on.get(got.id, []):
		in_row = in_row and b.at > at
		at = b.at
	check("one behind the other", in_row)
	var big := k.make("carp", k.new_id(), Transform3D(Basis(), Vector3(-0.4, 1.3, 0.3)))
	check("a whole carp doesn't go on", not sea().threads.takes(got, big))
	k.vanish(big)
	check("minced meat neither", got.room() == 0.0)


func _grilling() -> void:
	var m: Manqal = k.get_node("Manqal")
	m.coals.settled()
	for i in 3:
		k.remove_item(Manqal.iron(2 + i))
	await wait(0.2)
	var all := threaded(5)
	var raw: float = (all[0] as Shrimp).curl()
	m.lay(iron(), 9)
	await wait(0.4)
	var th := sea().threads
	var first: Threads.Bit = th.on[iron().id][0]
	var t := 0.0
	var turned := false
	while first.sear.done < 1.0 and t < 200.0:
		th._cook(iron(), th.on[iron().id], 0.25)
		t += 0.25
		if not turned and first.sear.done > 0.5:
			turned = true
			m.turn(1 << m.slot_of(iron().id), 1.0)
			await wait(0.6)
	var most := 0.0
	for b in first.sear.brown:
		most = maxf(most, b)
	print("a shrimp is done after %.0f s, turned once, its brownest side %.2f" % [t, most])
	check("a shrimp takes well under a minute", t > 12.0 and t < 50.0, t)
	check("turned once it isn't burnt", most > 0.2 and most < 0.85, most)
	await wait(0.4)
	check("it has curled", (all[0] as Shrimp).curl() > raw + 4.0, [raw, (all[0] as Shrimp).curl()])
	var d := Dish.of(k, iron())
	check("the judges read the whole iron", d.get("grams", 0.0) > 40.0 and d.right > 0.9, [d.get("grams"), d.get("right"), d.get("what")])
	for i in 200:
		th._cook(iron(), th.on[iron().id], 0.25)
	await wait(0.3)
	check("too long, and it is a tight O", (all[0] as Shrimp).curl() > Shrimp.TIGHT - 6.0, (all[0] as Shrimp).curl())
	check("and nobody likes it", Dish.of(k, iron()).right < 0.2, Dish.of(k, iron()))


func _stripping() -> void:
	var all := threaded(5, 1)
	var s := iron(1)
	k.grab(f.hand(), s, Transform3D(Basis(), Vector3(0, 0.02, 0.06)))
	await wait(0.3)
	var b := thing("bowl", 1)
	await stand(0.3, -1.10, b.global_position + Vector3.UP * 0.05)
	check("over a bowl it says strip", f.job == "strip", f.job)
	await click()
	await wait(2.2)
	check("nothing is left on it", not sea().threads.has(s))
	var inside := 0
	for o in all:
		inside += int(is_instance_valid(o) and k.vessel_at(o.global_position, o) == b)
	check("all of it is in the bowl", inside == 5, inside)
	await stand(1.0, -1.15, Places.on_counter("irons").origin)
	await aim(Places.on_counter("irons").origin + Vector3.UP * 0.11)
	await click()
	await wait(1.2)
	check("the iron goes back into its jar", f.hand().held == null and s.global_position.distance_to(s.home.origin) < 0.03, s.global_position)


# ------------------------------------------------------------ together

## a tap
func tap(p: Vector3) -> void:
	var g := _on_glass(p)
	_finger(0, g, 1)
	await wait(0.08)
	_finger(0, g, -1)


## a finger on this place that goes `by` over the glass, 1 = as high as the picture
func stroke(p: Vector3, by: Vector2, secs: float) -> void:
	var g := _on_glass(p)
	_finger(0, g, 1)
	await wait(0.35)
	await _drag(0, g, g + by * main.view.size.y, secs)
	await wait(0.1)
	_finger(0, g, -1)


func _by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var s := sea().stands[1]
	var it := fish(Vector3(0.0, 1.3, -0.3))
	sea().put_on(it, s, Seafood.STAND, 0.0)
	var out := s.out()
	var foot := s.foot(s.far, 0.0) * Vector3(0, Seafood.TALL, 0)
	await stand(foot.x + out.x * 0.75, foot.z + out.z * 0.75, foot)
	await stroke(foot, Vector2(0.4, 0.0), 0.6)
	await wait(0.6)
	check("a finger turns the ring", absf(s.turn) > 1.0 and s.fish == it, [s.turn, s.fish])
	await tap(s.shown() * Vector3(0, Seafood.TALL, 0))
	await wait(1.0)
	check("a tap takes the fish out", f.hand().held == it, f.hand().held)
	await tap(s.shown() * Vector3(0, Seafood.TALL, 0))
	await wait(1.6)
	check("a tap on the ring puts it back", s.fish == it, [s.fish, f.hand().held])
	k.vanish(it)
	k.release(f.hand())
	# the brush follows the finger
	it = fish(thing("fish_tray").global_position + Vector3(0, 0.03, 0))
	await wait(0.8)
	var brush := k.thing(Sauces.FIRST + 4)                  # the roast has one as well
	var cook: Vector2 = Places.GROUND.low_table.cook
	await stand(cook.x, cook.y, brush.global_position.lerp(it.global_position, 0.4))
	await tap(brush.global_transform * Vector3(0, 0, 0.06))
	await wait(0.9)
	check("a tap takes the brush", f.hand().held == brush, f.hand().held)
	await tap(thing("tamarind_bowl").global_position + Vector3.UP * 0.03)
	await wait(1.1)
	check("a tap dips it", (brush as SauceTool).ml > 10.0, (brush as SauceTool).ml)
	await aim(it.at(0.45, 0.5))
	var from := it.at(0.25, 0.5)
	var to := it.at(0.70, 0.5)
	var a := _on_glass(from)
	var b := _on_glass(to)
	_finger(0, a, 1)
	await wait(0.35)
	check("it brushes", f.job == "brush", f.job)
	await _drag(0, a, b, 1.0)
	await wait(0.35)
	var wet := brush.global_transform * (brush.card.tip as Vector3)
	var off := _on_glass(wet).distance_to(b) / main.view.size.y      # not `to`: the head has come closer meanwhile
	check("and is where the finger is", off < 0.04, off)
	_finger(0, b, -1)
	await wait(0.4)
	k.release(f.hand())
	k.go_home(brush)
	k.vanish(it)
	# shrimps
	var i := iron()
	var cr: Vector3 = Pantry.lines().shrimp.stands.origin
	await stand(1.0, -1.15, Places.on_counter("irons").origin)
	await tap(Places.on_counter("irons").origin + Vector3.UP * 0.11)
	await wait(0.9)
	i = f.hand().held as ThinSkewer
	check("a tap takes an iron out of the jar", i != null, f.hand().held)
	if i:
		await stand(Places.ground("shrimp").cook.x, Places.ground("shrimp").cook.y, cr + Vector3.UP * 0.05)
		await stroke(cr + Vector3.UP * 0.06, Vector2.ZERO, 2.0)
		await wait(0.6)
		var n: int = sea().threads.on.get(i.id, []).size()
		check("a finger held over the shrimps fills it", n >= 4, n)
		sea().threads._empty()
		k.release(f.hand())
		k.go_home(i)
	main.touch.forget()
	main.touch.used = false
	main.hud.touch = false
	main.hud.cooking(true)
	f.by_finger = false


func _from_afar() -> void:
	var pot := thing("sauce_pot")
	var tray := thing("fish_tray")
	await stand(0.0, -1.2, Vector3(0, 1, 4))
	await wait(1.6)
	check("from the cart the low table is one shape", not pot.skin.visible and not tray.skin.visible, [pot.skin.visible, tray.skin.visible])
	pot.global_position.y += 0.05
	var both := false                                        # what stands still may be one shape again a moment later
	for i in 8:
		await get_tree().process_frame
		both = both or pot.skin.visible and tray.skin.visible
	check("whatever moves is itself again", both and pot.skin.visible, [both, pot.skin.visible, tray.skin.visible])
	await wait(2.0)
	check("until it stands still", not pot.skin.visible)
	await stand(Places.ground("low_table").cook.x, Places.ground("low_table").cook.y, pot.global_position)
	await wait(0.2)
	check("from close by, too", pot.skin.visible and tray.skin.visible)


func _late_friend() -> void:
	var it := grilled(2, 0.9, 60.0, 0.4)
	it.coated().stroke(Vector2(-0.05, 0.1), Vector2(0.05, 0.1), 20.0, Color(0.3, 0.1, 0.05), 0.0, 0.026, 1.0)
	threaded(3, 2)
	sea().threads.on[iron(2).id][0].sear.brown[2] = 0.5
	var w: Array = bytes_to_var(var_to_bytes(sea().pack()))
	var fish_data := it.pack()
	print("told to a late friend: %d bytes, and %d for one fish with sauce" % [var_to_bytes(w).size(), fish_data.size()])
	sea().threads._empty()
	sea().stands[2].fish = null
	sea().stands[2].id = -1
	sea().unpack(w)
	await wait(0.4)
	check("the fish stands in its ring again", sea().stands[2].fish == it and absf(sea().stands[2].far - 0.9) < 0.001)
	var bits: Array = sea().threads.on.get(iron(2).id, [])
	check("and the shrimps are on their iron", bits.size() == 3 and absf(bits[0].sear.brown[2] - 0.5) < 0.01, bits.size())
	var twin := fish()
	twin.unpack(fish_data)
	check("a fish looks the same there", absf(Carp.mean(twin.brown[0]) - Carp.mean(it.brown[0])) < 0.01 and absf(twin.coated().much() - it.coat.much()) < 1.0, [Carp.mean(twin.brown[0]), Carp.mean(it.brown[0]), twin.coated().much(), it.coat.much()])
	k.vanish(twin)


func _starting_over() -> void:
	threaded(4, 0)
	sea().garnish.strewn(thing("fish_tray"), "pickles", 8.0, thing("fish_tray").global_position)
	await wait(0.8)
	k.tidy()
	await wait(0.6)
	check("all irons are empty and in the jar", sea().threads.on.is_empty() and range(Threads.MANY).all(func(i: int) -> bool: return iron(i).shelved))
	check("nothing lies on the tray", sea().garnish.lies.is_empty(), sea().garnish.lies.size())
	check("no fish is left", sea().stands.all(func(s: Seafood.Stand) -> bool: return s.fish == null))
