extends Node
## Smash burgers: a ball out of the basin, pressed flat, fried, cheese on it, piled up, carried, shaken, and the buns out of the pantry.
##   godot --headless --fixed-fps 60 res://tests/burger.tscn          also at 30
##   godot --headless --fixed-fps 60 res://tests/burger.tscn -- _smash      only one of them

var main := Main.new()
var k: Kitchen
var f: FlatHands
var b: Burgers
var bad := 0
var good := 0


func _enter_tree() -> void:
	OnTable.before()                                         # these checks were written for the cart's table as it was
	Places.other.bowl_4 = Vector3(0.62, 0.56, 0)             # it stood where the burgers are piled up here


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	b = k.get_node("Burger")
	await wait(0.8)
	var only := OS.get_cmdline_user_args()
	for c: Callable in tests():
		if only and String(c.get_method()) not in only:
			continue
		await _fresh()
		await c.call()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func tests() -> Array[Callable]:
	return [_ball, _smash, _smash_late, _old_news, _smash_finger, _stays, _stays_finger, _stays_too, _off, _off_by_hand, _fries, _cheese, _piles, _any_order, _shaken, _toppled, _carried, _apart, _baked, _bun, _bun_back, _late, _wished, _ordered, _moved, _new_cart, _costs]


func _fresh() -> void:
	f.grip = false
	f.walk = Vector2.ZERO
	await wait(0.3)
	if f.hand().held:
		k.release(f.hand())
	k.tidy()
	for it in k.items.duplicate():
		if it is Patty or it is Food and (it.root != it.id or it.kind == "bun_top" or it.kind == "bun_bottom" and not it.shelved):
			k.vanish(it)
	await stand(0.30, -1.05)


func stand(x: float, z: float) -> void:
	k.my_cook().place = Vector2(x, z)
	k.my_cook().yaw = k.my_cook().table_yaw()
	await wait(0.6)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func look(at: Callable) -> void:
	for i in 24:
		f.look_to(at.call())
		await get_tree().process_frame


func click() -> void:
	f.grip = true
	for i in 4:
		await get_tree().process_frame
	f.grip = false
	await get_tree().process_frame


func pull(far: float, secs: float) -> void:
	var s := 0.0
	while s < secs:
		var dt := get_process_delta_time()
		f.drag += Vector2(0, far) * dt / secs
		s += dt
		await get_tree().process_frame


func hold() -> Item:
	return f.hand().held


func take(o: Item) -> void:
	if hold():
		k.release(f.hand())
	k.grab(f.hand(), o, Grips.best(o.grip_card() if o is Patty else o.card, 1.0, Vector3(0.07, 0.09, 0), Vector3(0, 0, 1)))
	await wait(0.3)


func kind_of(what: String) -> Item:
	for it in k.items:
		if it.kind == what:
			return it
	return null


# ---------------------------------------------------------------- things to begin with

func patty(at: Vector3, grams := 110.0, high := 0.0, done := 0.0) -> Patty:
	var p := k.make("patty", k.new_id(), Transform3D(Basis(Vector3.UP, 0.7), at)) as Patty
	p.set_boss(k.me())
	b._mixed(p, Mix.new({beef = grams * 0.9, tail_fat = grams * 0.1}, 1.0, 0.6))
	if high > 0.0:
		p.high = high
		p.rag = 1.0
		p.lace = 0.012
		p.reshape()
	if done > 0.0:
		p.warm = 1.0
		p.look(done, PackedFloat32Array([0.6, 0.6, 0.6, 0.6, 0.6, 0.6]))
		Morsels.at(k).tell(p, {done = done, brown = 0.6, how = "pan", heat = 82.0})
	return p


func hot(h := 0.86) -> void:
	b.frying().irons[b.plate.id].heat = h


func on_plate(grams := 110.0, high := 0.0, done := 0.0) -> Patty:
	var p := patty(b.plate.global_position + Vector3(-0.04, 0.04, 0.0), grams, high, done)
	await wait(0.6)
	return p


## one slice out of the middle of a whole thing
func slice(kind: String, thick := 0.007) -> Item:
	var it := k.make(kind, k.new_id(), Transform3D(Basis(), Vector3(-0.3, 1.3, -0.5))) as Food
	it.set_boss(k.me())
	var all := InPan.cut(k, it, thick)
	var one := all[all.size() / 2]
	for o in all:
		if o != one:
			k.vanish(o)
	return one


func whole(kind: String, at := Vector3(0.05, Kitchen.TOP + 0.012, -0.58)) -> Item:
	var it := k.make(kind, k.new_id(), Transform3D(Basis(Vector3.UP, 0.4), at))
	it.set_boss(k.me())
	return it


## a pile on the counter, the lowest first
func pile(things: Array[Item]) -> Tower:
	for i in range(1, things.size()):
		things[i].shelve(true)
	things[0].global_position = Vector3(0.05, Kitchen.TOP + 0.012, -0.58)
	await wait(0.4)
	return await heap_on(things, 1)


## the rest of them onto the first one, from number `from` on
func heap_on(things: Array[Item], from: int) -> Tower:
	for i in range(from, things.size()):
		things[i].shelve(true)                                # they wait, and don't roll under the pile
	for i in range(from, things.size()):
		things[i].shelve(false)
		b.towers.put(things[0], b.towers.arrange(things[0], [things[i]] as Array[Item], Vector2(sin(i * 2.4), cos(i * 1.7)) * 0.006))
		await wait(0.12)
	await wait(0.6)
	return b.towers.all.get(things[0].id)


func burger(cheese := true) -> Array[Item]:
	var out: Array[Item] = [whole("bun_bottom"), patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0)]
	if cheese:
		out.append(slice("cheese_block"))
	out.append(slice("onion"))
	out.append(whole("bun_top", Vector3(-0.3, 1.4, -0.5)))
	return out


## how far the lowest corner of a piece lies over what is under it, or in it: the worst of a pile, metres
func gaps(t: Tower) -> float:
	var worst := 0.0
	for l in t.layers:
		if l.fall > 0.0:
			worst = maxf(worst, 1.0)
	return worst


# ---------------------------------------------------------------- the ball

func _ball() -> void:
	var basin := k.thing(Manqal.FIRST + Manqal.BASIN) as Basin
	basin.fill_with(Manqal.first_mix().take(1200.0))
	await stand(Places.stand("block").x, Places.stand("block").y)
	var had := basin.mix.grams()
	await look(func() -> Vector3: return basin.global_position + Vector3.UP * 0.05)
	await click()
	await wait(0.8)
	check("a click on the meat: a ball in the hand", hold() is Patty and absf((hold() as Patty).grams() - 110.0) < 2.0, hold())
	if not hold() is Patty:
		return
	var p := hold() as Patty
	check("and so much less in the basin", absf(had - basin.mix.grams() - p.grams()) < 1.0, basin.mix.grams())
	await click()
	await wait(0.9)
	check("another click: a bigger ball", absf(p.grams() - 155.0) < 2.0, p.grams())
	f.grip = true
	await wait(3.0)
	f.grip = false
	await wait(0.6)
	check("holding on: it stops at %d g" % Burgers.BIG, p.grams() > 255.0 and p.grams() <= Burgers.BIG + 0.5, p.grams())
	check("nothing got lost", absf(had - basin.mix.grams() - p.grams()) < 1.5, had - basin.mix.grams() - p.grams())
	k.release(f.hand())
	k.vanish(p)
	await wait(0.4)
	# every ball lies there turned another way: the hand comes from its own side all the same, and the idle one hangs beside you
	var bent := 0.0
	var sunk := 9.0
	for i in 4:
		await look(func() -> Vector3: return basin.global_position + Vector3.UP * 0.05)
		await click()
		await wait(1.0)
		if not hold() is Patty:
			break
		var h := f.hand()
		var arm := k.my_cook().shoulder(1.0) - h.shown.origin
		var z := h.shown.basis.z
		bent = maxf(bent, absf(angle_difference(atan2(arm.x, arm.z), atan2(z.x, z.z))))
		sunk = minf(sunk, k.table_gap(Vector2(f.other().shown.origin.x, f.other().shown.origin.z)))
		p = hold() as Patty
		k.release(f.hand())
		k.vanish(p)
		await wait(0.4)
	check("four balls, and the wrist is never twisted", bent < 0.7, bent)
	check("the idle hand is not in the stump", sunk > 0.0, sunk)
	basin.fill_with(Manqal.first_mix().take(1200.0))
	f.grip = true
	await look(func() -> Vector3: return basin.global_position + Vector3.UP * 0.05)
	await wait(1.2)
	var worked := basin.mix.worked
	f.grip = false
	await wait(0.6)
	check("a long press still kneads", hold() == null and worked >= 0.0, hold())
	await look(func() -> Vector3: return basin.global_transform * Vector3(0.0, 0.075, 0.0) + k.my_cook().facing() * Vector3(0.0, 0.0, 0.150))
	await click()
	await wait(0.8)
	check("and by its rim one takes the basin", hold() == basin, hold())


# ---------------------------------------------------------------- the smash

func _with_iron() -> Item:
	var s := kind_of("smasher")
	await stand(0.75, -1.10)
	await take(s)
	return s


func _smash() -> void:
	hot()
	var p := await on_plate()
	var g := p.grams()
	var was := p.high
	await _with_iron()
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.02)
	check("the iron waits over the ball", f.job == "press flat", f.job)
	var seen: Array[float] = []
	f.grip = true
	await wait(0.15)
	var s := 0.0
	while s < 0.35:
		var dt := get_process_delta_time()
		f.drag += Vector2(0, 0.55) * dt / 0.35
		s += dt
		seen.append(p.high)
		await get_tree().process_frame
	await wait(0.4)
	f.grip = false
	await wait(0.6)
	check("pressed flat", p.high < 0.012 and was > 0.045, "%.1f mm, it was %.1f" % [p.high * 1000, was * 1000])
	check("and wide", p.broad > 0.048 and p.broad < 0.080, p.broad)
	var jump := 0.0
	for i in range(1, seen.size()):
		jump = maxf(jump, seen[i - 1] - seen[i])
	check("it gives way little by little", jump < 0.036, jump)
	check("its edge is lacy", p.lace > 0.006 and p.rag > 0.5, [p.lace, p.rag])
	check("none of the meat is gone", absf(p.grams() - g) < 0.5, p.grams() - g)
	check("it stays on the plate", not b.lies(p).is_empty(), b.lies(p))
	var high := p.high
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.01)
	await wait(0.4)
	var eye := f.cook.camera
	var gap := eye.unproject_position(hold().global_position).distance_to(eye.unproject_position(p.global_position)) / eye.unproject_position(p.global_position).distance_to(eye.unproject_position(p.global_position + eye.global_basis.x * (p.broad + 0.055)))
	check("the iron is out of the way, so one sees the meat", gap > 1.0, gap)
	f.grip = true
	await wait(0.15)
	await pull(0.5, 0.3)
	f.grip = false
	await wait(0.6)
	check("a second time it is not much flatter", p.high > Patty.THIN - 0.0001 and high - p.high < 0.005, p.high)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.01)
	await click()
	await wait(0.6)
	check("the iron is still in the hand", hold() and hold().kind == "smasher", hold())


## a friend who doesn't know yet that it was pressed says where the ball lay
func _old_news() -> void:
	var p := await on_plate()
	await wait(1.5)
	var fry := b.frying()
	var news: PackedByteArray = fry._how_it_lies(b.plate.id)
	b.shape(p, 0.0065, 1.0, 0.015)
	fry._lay(b.plate.id, news)
	await wait(0.8)
	var y: float = b.plate.to_local(p.global_position).y
	check("old news doesn't lift the meat off the iron", y < 0.008, y)


func _smash_late() -> void:
	hot()
	var p := await on_plate(110.0, 0.030, 0.0)
	var se: Skillet.Sear = b.frying().sears[p.id]
	se.done = 1.0
	p.done = 1.0
	await _with_iron()
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.02)
	f.grip = true
	await wait(0.15)
	await pull(0.6, 0.3)
	await wait(1.2)
	f.grip = false
	await wait(0.4)
	check("done meat hardly gives way", p.high > 0.024, p.high)
	check("but its juice runs out", p.lost > 0.15, p.lost)


func _finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	main.touch._unhandled_input(e)


## a finger that stays down and moves, `far` in heights of the picture
func _finger_goes(at: Vector2, far: Vector2, secs: float) -> Vector2:
	var s := 0.0
	while s < secs:
		var dt := minf(get_process_delta_time(), secs - s)
		var e := InputEventScreenDrag.new()
		e.relative = far * main.view.size.y * dt / secs
		at += e.relative
		e.position = at
		main.touch._unhandled_input(e)
		s += dt
		await get_tree().process_frame
	return at


func _smash_finger() -> void:
	hot()
	var p := await on_plate()
	await _with_iron()
	main.hud.touch = true
	main.hud.cooking(true)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.02)
	var at := k.my_cook().camera.unproject_position(p.global_position) / Vector2(main.view.view.size) * main.view.size
	_finger(at, true)
	await wait(0.3)
	at = await _finger_goes(at, Vector2(0, 0.40), 0.25)
	await wait(0.5)
	_finger(at, false)
	await wait(0.6)
	check("a finger smashes it too", p.high < 0.013, p.high)
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


# ---------------------------------------------------------------- it stays on the iron

## how far its edge hangs over the rim, metres; 1 when it isn't on the plate any more
func _hangs(p: Patty) -> float:
	var at := b.lies(p)
	if at.is_empty() or at[0] != b.plate:
		return 1.0
	var t: Tumble = b.frying().pans[b.plate.id]
	var l: Vector3 = t.now.affine_inverse() * at[1].at.origin
	return Vector2(l.x, l.z).length() + p.broad - t.brim.x


## the worst of what hangs(p) says, for so long
func _watch(p: Patty, secs: float, way := Vector2.ZERO) -> float:
	var far := -1.0
	var s := 0.0
	while s < secs:
		var dt := get_process_delta_time()
		f.drag += way * dt / secs
		s += dt
		await get_tree().process_frame
		far = maxf(far, _hangs(p))
	return far


## The turner on a patty, button down, and the mouse goes off with it
func _stays() -> void:
	hot(0.3)
	await stand(1.0, -1.15)
	var tool := kind_of("pan_turner")
	var far := {}
	for i in 8:
		for quick in [0.12, 0.5]:
			var p := await on_plate(110.0, 0.0095, 0.7)
			if hold() != tool:
				await take(tool)
			await look(func() -> Vector3: return p.global_position)
			f.grip = true
			await wait(0.05)
			var a := await _watch(p, quick, Vector2.from_angle(TAU * i / 8.0) * 0.5)
			a = maxf(a, await _watch(p, 0.3))
			f.grip = false
			far["%d in %.2f s" % [i * 45, quick]] = maxf(a, await _watch(p, 0.5))
			k.vanish(p)
	check("pushed about with the turner, it stops at the plate's rim", far.values().all(func(a: float) -> bool: return a < 0.002), far)
	# three side by side, and the turner goes through them
	var some: Array[Patty] = []
	for i in 3:
		some.append(patty(b.plate.global_position + Vector3(-0.10 + i * 0.10, 0.03, 0.03 - 0.03 * i), 100.0, 0.0095, 0.7))
	await wait(0.6)
	for way: Vector2 in [Vector2(0.5, 0), Vector2(-1.0, 0), Vector2(0.5, 0.5), Vector2(0, -1.0), Vector2(1.0, 0.3)]:
		await look(func() -> Vector3: return b.plate.global_position)
		f.grip = true
		await wait(0.05)
		await _watch(some[0], 0.4, way)
		f.grip = false
		await wait(0.3)
	check("three of them too, though they push each other", some.all(func(p: Patty) -> bool: return _hangs(p) < 0.002), some.map(_hangs))
	for p in some:
		k.vanish(p)


## the same with a finger on the glass: a tap turns it over, a swipe stops at the rim
func _stays_finger() -> void:
	hot(0.3)
	await stand(1.0, -1.15)
	var p := await on_plate(110.0, 0.0095, 0.7)
	await take(kind_of("pan_turner"))
	main.hud.touch = true
	main.hud.cooking(true)
	var far := []
	for i in 5:
		await look(func() -> Vector3: return p.global_position)
		var at := k.my_cook().camera.unproject_position(p.global_position) / Vector2(main.view.view.size) * main.view.size
		var up := p.global_basis.y.y > 0.0
		_finger(at, true)
		if i == 0:
			await wait(0.08)
			_finger(at, false)
			await wait(1.5)
			check("a tap turns it over", up != (p.global_basis.y.y > 0.0))
			continue
		await wait(0.05)
		at = await _finger_goes(at, Vector2.from_angle(TAU * i / 4.0 + 0.3) * 0.5, 0.2)
		await wait(0.2)
		_finger(at, false)
		await wait(0.5)
		far.append(snappedf(_hangs(p), 0.001))
	check("a finger pushes it to the rim and no further", far.all(func(a: float) -> bool: return a < 0.002), far)
	main.touch.used = false
	main.hud.touch = false
	f.by_finger = false


## A click at the very edge, one laid down half beside the plate, and a ball out of the hand that lands on the rim
func _stays_too() -> void:
	hot(0.3)
	await stand(1.0, -1.15)
	var tool := kind_of("pan_turner")
	var mid := b.plate.global_position
	var over := []
	var far := []
	for i in 8:
		var p := patty(mid + Vector3.UP * 0.03 + Vector3(0.115, 0, 0).rotated(Vector3.UP, TAU * i / 8.0), 110.0, 0.0095, 0.7)
		await wait(0.6)
		if hold() != tool:
			await take(tool)
		await look(func() -> Vector3: return p.global_position)
		var up := p.global_basis.y.y > 0.0
		if i == 0:
			check("the small picture says click", f.job == "flip once" and f._job.motion() == "click", [f.job, f._job.motion()])
		f.grip = true                                        # every second time the mouse slips a little
		await _watch(p, 0.10, Vector2.from_angle(i * 1.3) * 0.07 * (i % 2))
		f.grip = false
		far.append(maxf(await _watch(p, 1.3), _hangs(p)))
		over.append(up != (p.global_basis.y.y > 0.0))
		k.vanish(p)
	check("one click turns it over at the edge too", over.all(func(o: bool) -> bool: return o), over)
	check("and it comes down on the plate", far.all(func(a: float) -> bool: return a < 0.012), far)
	far.clear()
	for i in 8:
		var p := await on_plate(110.0, 0.0095, 0.7)
		await look(func() -> Vector3: return p.global_position)
		f.grip = true
		await wait(0.9)
		f.grip = false
		await wait(0.4)
		if p not in tool.cargo:
			far.append("not lifted")
			continue
		await look(func() -> Vector3: return mid + Vector3(0.17, 0, 0).rotated(Vector3.UP, TAU * i / 8.0))
		await click()
		await wait(1.0)
		far.append(snappedf(_hangs(p), 0.001))
		k.vanish(p)
	check("lifted and laid down near the rim, it lies on the plate", far.all(func(a: Variant) -> bool: return a is float and a < 0.002), far)
	far.clear()
	k.release(f.hand())
	await wait(0.3)
	for i in 8:
		var p := patty(Vector3(0.6, 1.3, -0.6))
		await take(p)
		await look(func() -> Vector3: return mid + Vector3(0.17, 0, 0).rotated(Vector3.UP, TAU * i / 8.0))
		await click()
		await wait(1.0)
		far.append(snappedf(_hangs(p), 0.001))
		k.vanish(p)
	check("a ball put down near the rim lies on the plate", far.all(func(a: float) -> bool: return a < 0.002), far)


# ---------------------------------------------------------------- frying and cheese

func _brown(p: Patty) -> void:
	b.frying().sears[p.id].brown.fill(0.4)
	p.look(1.0, PackedFloat32Array([0.4, 0.4, 0.4, 0.4, 0.4, 0.4]))


## From the ball on the iron to the patty off it, by clicks alone: the words say when, and the last click takes it off
func _off() -> void:
	hot(0.3)
	await stand(1.0, -1.15)
	var p := await on_plate(110.0, 0.0095)
	var tool := kind_of("pan_turner")
	await take(tool)
	await look(func() -> Vector3: return p.global_position)
	var said := []
	var flips := 0
	var at := []
	for i in 60:
		b.frying().irons[b.plate.id].heat = 0.86
		await wait(0.5)
		var w := Names.inside(p)
		if said.is_empty() or said[-1] != w:
			said.append(w)
			at.append(i * 0.5)
			print("  ", i * 0.5, " ", w, " ", f.job, " ", f._job.more() if f._job else "", " heats ", p.heats, " done ", p.done, " brown ", p.sides[1], " ", p.sides[4])
		if w == "brown below":
			check("brown below: a click turns it over", f.job == "flip once", f.job)
			await click()
			flips += 1
			await wait(1.0)
		elif w == "done":
			break
	check("the words lead from raw to done with one flip", said == ["raw below", "pale below", "brown below", "raw below", "pale below", "done"] and flips == 1, [said, at])
	check("done: now the click takes it off, and that is what it says", f.job == "take off" and Deeds.line(f.job, Names.of(p), Names.inside(p)) == "Take off, done", [f.job, f._job.more() if f._job else ""])
	await click()
	await wait(1.0)
	check("one click, and it lies on the turner", p in tool.cargo, [tool.cargo, p.inside])
	await look(func() -> Vector3: return Vector3(0.10, Kitchen.TOP, -0.60))
	await click()
	await wait(1.0)
	check("another one lays it on the table", p not in tool.cargo and p.inside == null and p.global_position.y < Kitchen.TOP + 0.05, [p.global_position, p.inside])
	k.vanish(p)
	# held on a done one it still turns over
	p = await on_plate(110.0, 0.0095, 1.0)
	_brown(p)
	var up := p.global_basis.y.y > 0.0
	await look(func() -> Vector3: return p.global_position)
	f.grip = true
	await wait(0.9)
	f.grip = false
	await wait(0.6)
	check("held, a done one is turned over instead", up != (p.global_basis.y.y > 0.0) and p not in tool.cargo, p.inside)


## the bare hand takes it, with all that lies on it
func _off_by_hand() -> void:
	hot(0.86)
	await stand(1.0, -1.15)
	var p := await on_plate(110.0, 0.0095, 1.0)
	_brown(p)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.006)
	check("an empty hand over it means the patty", f.over == p and f.job == "take", [f.over, f.job])
	await click()
	await wait(0.7)
	check("and a click takes it off", hold() == p and p.inside == null and b.frying().pans[b.plate.id].find(p.id) == null, [hold(), p.inside])
	k.release(f.hand())
	k.vanish(p)
	await wait(0.3)
	p = await on_plate(110.0, 0.0095, 1.0)
	b.frying().sears[p.id].done = 1.0
	_brown(p)
	var c := slice("cheese_block")
	b.towers.put(p, b.towers.arrange(p, [c] as Array[Item], Vector2.ZERO))
	for i in 5:
		b.frying().irons[b.plate.id].heat = 0.86
		await wait(1.0)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.012)
	await click()
	await wait(0.7)
	check("with melted cheese on it both come", hold() == p and b.towers.base_of(c) == p, [hold(), b.towers.base_of(c)])
	k.release(f.hand())
	k.vanish(p)
	k.vanish(c)
	await wait(0.3)
	p = await on_plate(110.0, 0.0095, 1.0)
	c = slice("cheese_block")
	b.towers.put(p, b.towers.arrange(p, [c] as Array[Item], Vector2.ZERO))
	var tool := kind_of("pan_turner")
	await take(tool)
	await look(func() -> Vector3: return p.global_position + Vector3.UP * 0.012)
	check("with cheese on it the turner's click lifts", f.job == "take off", f.job)
	await click()
	await wait(1.0)
	check("and brings the cheese along", p in tool.cargo and b.towers.base_of(c) == p, [tool.cargo, b.towers.base_of(c)])


func _fries() -> void:
	hot()
	var p := await on_plate(110.0, 0.0095)
	check("raw at first", p.done < 0.1, p.done)
	for i in 14:
		b.frying().irons[b.plate.id].heat = 0.86
		await wait(1.0)
	var under := maxf(p.sides[1], p.sides[4])
	check("after 14 s it has a crust below", under > 0.35 and under < 0.85, p.sides)
	var other := minf(p.sides[1], p.sides[4])
	check("and none on top", other < 0.1, p.sides)
	var t: Tumble = b.frying().pans[b.plate.id]
	for bit in t.bits:
		if bit.id == p.id:
			t.turn_over(bit, Vector3.BACK)
	for i in 14:
		b.frying().irons[b.plate.id].heat = 0.86
		await wait(1.0)
	check("turned over: a crust on both sides", minf(p.sides[1], p.sides[4]) > 0.30, p.sides)
	check("and done", p.done > 0.8, p.done)


func _cheese() -> void:
	hot(0.86)
	var p := await on_plate(110.0, 0.0095, 1.0)
	b.frying().sears[p.id].done = 1.0
	var c := slice("cheese_block")
	b.towers.put(p, b.towers.arrange(p, [c] as Array[Item], Vector2.ZERO))
	await wait(1.6)
	var early: float = b.melts[c.id].much if b.melts.has(c.id) else 0.0
	await wait(5.0)
	check("cheese on hot meat goes soft little by little", early > 0.05 and early < 0.6 and b.melts.has(c.id) and b.melts[c.id].much > 0.85, [early, b.melts])
	var cold := patty(Vector3(0.05, Kitchen.TOP + 0.02, -0.58), 110.0, 0.0095)
	await wait(0.4)
	var c2 := slice("cheese_block")
	b.towers.put(cold, b.towers.arrange(cold, [c2] as Array[Item], Vector2.ZERO))
	await wait(2.0)
	check("on cold meat it stays as it is", not b.melts.has(c2.id), b.melts)


# ---------------------------------------------------------------- piles

func _piles() -> void:
	var things: Array[Item] = [whole("bun_bottom")]
	for i in 5:
		things.append(patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0))
		things.append(slice("cheese_block"))
		things.append(slice("onion"))
	things.append(whole("bun_top", Vector3(-0.3, 1.4, -0.5)))
	var t := await pile(things)
	check("seventeen pieces stand", t != null and t.layers.size() == 16, t.layers.size() if t else 0)
	if t == null:
		return
	await wait(2.5)
	check("and still do later", t.layers.size() == 16, t.layers.size())
	check("as high as a hand is long", t.high > 0.14 and t.high < 0.24, t.high)
	var low := INF
	var last := -INF
	var ordered := true
	for l in t.layers:
		var y := k.thing(l.id).global_position.y
		low = minf(low, y)
		ordered = ordered and y > last - 0.004
		last = y
	check("one over the other", ordered)
	check("everything has landed", gaps(t) == 0.0)


func _any_order() -> void:
	var things: Array[Item] = [slice("onion", 0.012), whole("bun_top", Vector3(-0.3, 1.4, -0.5)), slice("potato"), patty(Vector3(-0.3, 1.3, -0.5), 90.0, 0.0095, 1.0), whole("bun_bottom", Vector3(-0.3, 1.5, -0.5)), slice("cheese_block")]
	var t := await pile(things)
	check("any food on any other", t != null and t.layers.size() + 1 >= 3, t.layers.size() if t else 0)


func _shaken() -> void:
	var things := burger()
	var t := await pile(things)
	var n := t.layers.size()
	await stand(0.10, -1.05)
	await look(func() -> Vector3: return things[0].global_position + Vector3.UP * 0.055)
	await click()
	await wait(0.8)
	check("taken as one", hold() == things[0] and t.layers.size() == n, hold())
	f.walk = Vector2(0, 1)
	await wait(1.0)
	f.walk = Vector2.ZERO
	await wait(1.0)
	check("walking with it is safe", t.layers.size() == n, t.layers.size())
	var had := t.layers.size()
	for i in range(0, 12):                                    # and now it is shaken as nobody carries a burger
		t.sway_v += Vector2(0.9, 0.4) * (1.0 if i % 2 else -1.0)
		await wait(0.09)
	print("  shaken: %d of %d left" % [t.layers.size(), had])
	await wait(1.0)
	var lost := 0
	for o in things:
		lost += int(k.thing(o.id) == null)
	check("what falls off is still there", lost == 0, lost)


## a high one does fall, and nothing gets lost
func _toppled() -> void:
	var things := burger()
	var t := await pile(things)
	for i in 2:                                              # one burger after the other: fifteen things at once push each other under the pile
		things.append_array(burger())
		t = await heap_on(things, things.size() - 5)
	await stand(0.10, -1.05)
	await look(func() -> Vector3: return things[0].global_position + Vector3.UP * 0.055)
	await click()
	await wait(1.6)
	check("picking it up throws nothing down", hold() == things[0] and t.layers.size() == 14, [hold(), t.layers.size(), t.sway])
	var ids := things.filter(func(o: Item) -> bool: return not o.one_of_many()).map(func(o: Item) -> int: return o.id)      # slices are gone when they fall on the ground
	for i in 12:
		t.sway_v += Vector2(1.6, 0.7) * (1.0 if i % 2 else -1.0)
		await wait(0.09)
	check("a high one falls when shaken", t.layers.size() < things.size() - 2, "%d of %d left, sway %s of %.3f, held %s" % [t.layers.size() + 1, things.size(), t.sway, t.high, hold()])
	await wait(2.5)
	var lost := ids.filter(func(id: int) -> bool: return k.thing(id) == null)
	check("and no meat or bun of it is lost", lost.is_empty() and ids.size() == 9, lost)


func _carried() -> void:
	var t := await pile(burger())
	var on := k.thing(t.base)
	await stand(0.10, -1.05)
	await look(func() -> Vector3: return on.global_position + Vector3.UP * 0.055)
	await click()
	await wait(0.8)
	check("a click on the lid takes the whole burger", hold() == on, hold())
	check("nothing is left behind", t.layers.size() == 4, t.layers.size())
	await look(func() -> Vector3: return Vector3(-0.15, Kitchen.TOP, -0.62))
	await click()
	await wait(1.0)
	check("and puts it down as it was", hold() == null and t.layers.size() == 4 and on.global_position.y < Kitchen.TOP + 0.05, [hold(), t.layers.size(), on.global_position])


func _apart() -> void:
	var things := burger()
	var t := await pile(things)
	await stand(0.10, -1.05)
	await look(func() -> Vector3: return things[-1].global_position + Vector3.UP * 0.02)
	f.grip = true
	await wait(0.7)
	f.grip = false
	await wait(0.7)
	check("holding on lifts only the lid", hold() == things[-1] and t.layers.size() == 3, [hold(), t.layers.size()])


# ---------------------------------------------------------------- buns

## a round bun as one bakes it, opened at its side: the lower half, and the upper one, which is behind the cook, or a guest takes it alone
static func halves(kitchen: Kitchen, at: Vector3) -> Array[Item]:
	var l := (kitchen.get_node("Bakery") as Bakery).loaves.ready_made(at, 95.0, 0.0, 0.9, 1.0, 0.5) as Food
	l.set_boss(kitchen.me())
	var up := (l.skin.global_basis.inverse() * Vector3.UP).normalized()
	var ends: Vector2 = l.lump.along(up)
	var o: Food = kitchen.get_node("Cuts")._split(l, up, (ends.x + ends.y) * 0.48, kitchen.new_id(), true, 1)
	var two: Array[Item] = [l, o]
	two.sort_custom(func(a: Food, c: Food) -> bool: return (a.global_transform * a.heart()).y < (c.global_transform * c.heart()).y)
	two[1].shelve(true)
	two[1].global_position = Vector3(0, 1, -5)
	return two


## A bun out of the oven instead of one out of the pantry
func _baked() -> void:
	var at := Vector3(0.05, Kitchen.TOP + 0.012, -0.58)
	var two := halves(k, at)
	await wait(0.4)
	two[1].shelve(false)
	var meat := patty(at + Vector3.UP * 0.3, 110.0, 0.0095, 1.0)
	Morsels.at(k).tell(meat, {done = 1.0, brown = 0.6, how = "pan", heat = 80.0})
	var t := await pile([two[0], meat, two[1]] as Array[Item])
	await wait(0.4)
	check("a pile between two halves of a baked bun", t != null and t.layers.size() == 2)
	check("a guest gets a burger, no bread", Dish.of(k, two[0]).get("what") == "burger", Dish.of(k, two[0]).get("what"))
	var before := two.map(func(o: Item) -> int: return _crumb(o))
	Ware.bite_off(two[0], 0.4)
	var way := Bite.of(two[0], 0.4)
	var starts := two.map(func(o: Item) -> float:
		var to := two[0].global_transform.affine_inverse() * o.global_transform * o.skin.transform
		return Array(o.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]).reduce(func(least: float, v: Vector3) -> float: return minf(least, (to * v - way.from).dot(way.way)), INF))
	check("one bite goes through both halves", starts.all(func(x: float) -> bool: return absf(x - way.deep) < 0.012), [starts, way.deep])
	check("and shows their crumb", _crumb(two[0]) > before[0] + 20 and _crumb(two[1]) > before[1] + 20, [before, _crumb(two[0]), _crumb(two[1])])
	Ware.bite_off(two[0], 0.0)
	check("whole again", _crumb(two[0]) == before[0] and _crumb(two[1]) == before[1])
	for o: Item in [two[1], meat, two[0]]:
		k.vanish(o)


func _crumb(o: Item) -> int:
	return Array(o.skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]).filter(func(q: Vector2) -> bool: return q.x < -0.5).size()


func _bun() -> void:
	var bun: Item
	for it in k.items:
		if it.kind == "bun_bottom" and it.shelved:
			bun = it
	check("buns lie in the pantry", bun != null)
	if bun == null:
		return
	await stand(Places.stand("end_right").x, bun.global_position.z + 0.10)
	await look(func() -> Vector3: return bun.global_position + Vector3.UP * 0.02)
	await click()
	await wait(1.0)
	check("one takes a whole bun", hold() and hold().kind == "bun_bottom" and b.towers.all.has(hold().id) and b.towers.all[hold().id].layers.size() == 1, hold())
	if hold() == null:
		return
	bun = hold()
	await stand(0.10, -1.05)
	await look(func() -> Vector3: return Vector3(0.05, Kitchen.TOP, -0.60))
	await click()
	await wait(1.0)
	var t: Tower = b.towers.all.get(bun.id)
	check("it lies closed on the counter", hold() == null and t != null and t.layers.size() == 1, hold())
	if t == null:
		return
	var lid := k.thing(t.layers[0].id)
	await look(func() -> Vector3: return lid.global_position + Vector3.UP * 0.03)
	await click()
	await wait(0.8)
	check("a click opens it", hold() == lid and not b.towers.all.has(bun.id), [hold(), b.towers.all])


func _bun_back() -> void:
	var store := k.get_node("Pantry") as Pantry
	var n := 0
	for c in store.crates:
		if c.kind == "bun_bottom":
			n += 1
			var top := whole("bun_top", c.global_position + Vector3(0, 0.16, 0) if c is Node3D else Vector3.ZERO)
			await wait(2.0)
			check("a lid laid back into the crate is gone", not is_instance_valid(top) or top.is_queued_for_deletion())
	check("there is a crate of buns", n == 1, n)


## somebody comes in the middle of it
func _late() -> void:
	var t := await pile(burger())
	await wait(3.0)
	var w := b.pack()
	var soft: Dictionary = w.soft
	check("how soft the cheese is goes along", soft.size() == 1 and soft.values()[0][1] > 0.1, soft.values().map(func(x: Array) -> float: return x[1]))
	var p: Patty
	for l in t.layers:
		if k.thing(l.id) is Patty:
			p = k.thing(l.id)
	var bytes := p.pack()
	var q := patty(Vector3(-0.3, 1.2, -0.5))
	q.unpack(bytes)
	var id: int = soft.keys()[0]                                  # and he sees it as soft as it is, also when it lies on nothing warm any more
	var was: Melt = b.melts[id]
	b.melts.erase(id)
	was.queue_free()
	b.unpack(w)
	await wait(0.1)
	var m: Melt = b.melts.get(id)
	check("a late friend sees it soft", m != null and m != was and m.much >= soft[id][1] and not k.thing(id).skin.visible, m.much if m else -1.0)
	check("and the shape of the meat", absf(q.high - p.high) < 0.0005 and absf(q.broad - p.broad) < 0.001 and absf(q.grams() - p.grams()) < 1.0, [q.high, p.high, q.broad, p.broad])


## what travelers ask for on their slips, and what they say when they get it
func _wished() -> void:
	var plain := await pile(burger(false))
	var d := Dish.of(k, k.thing(plain.base))
	check("it counts as a burger", d.what == "burger" and d.grams > 150.0, [d.what, d.grams, d.kinds])
	check("and as meat, for those who want some and for those who don't", Judge.misses(d, {has = ["meat"]}) == "" and Judge.misses(d, {none = ["meat", "fish"]}) != "")
	var w: Dictionary = b_lines().wishes
	check("flat and good: that was it", Judge.judge(d, w.smash).asked, Judge.judge(d, w.smash))
	check("no cheese, dry knees", Judge.misses(d, w.drip.want) == "has:melting_cheese", Judge.misses(d, w.drip.want))
	check("not high enough", Judge.misses(d, w.high.want) == "grams", Judge.misses(d, w.high.want))
	var all := burger()
	all.insert(2, slice("onion"))
	all.insert(3, slice("beetroot"))
	all.insert(4, patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0))
	var high := await pile(all)
	check("without salt it is dull", Judge.judge(Dish.of(k, k.thing(high.base)), w.high).why == "bland")
	for l in high.layers:
		if k.thing(l.id) is Patty:
			Morsels.at(k).season(k.thing(l.id), {salt = 1.6})
	var h := Dish.of(k, k.thing(high.base))
	check("cheese and more on it: that is what they meant", Judge.misses(h, w.drip.want) == "" and Judge.misses(h, w.high.want) == "", [h.grams, h.kinds])
	check("and it pays", Judge.judge(h, w.high).coins >= 4, Judge.judge(h, w.high))


## somebody has ordered one burger and no other: see evening/orders.gd
func _ordered() -> void:
	var off := func(d: Dictionary, id: String) -> int: return Orders.off(Orders.compare(d, Orders.order(id)))
	var plain := Dish.of(k, k.thing((await pile([whole("bun_bottom"), patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0), whole("bun_top", Vector3(-0.3, 1.4, -0.5))] as Array[Item])).base))
	check("meat and bun and nothing else: exactly that", off.call(plain, "burger_plain") == 0, Orders.compare(plain, Orders.order("burger_plain")))
	check("for a cheeseburger the cheese is missing", Orders.compare(plain, Orders.order("cheeseburger")).missing == ["melting_cheese"], plain.seen)
	await _fresh()
	var onion := Dish.of(k, k.thing((await pile(burger())).base))
	check("cheese and onion on it: exactly that", off.call(onion, "burger_onion") == 0, [Orders.compare(onion, Orders.order("burger_onion")), onion.seen])
	check("who wants no onion gets one thing more", Orders.compare(onion, Orders.order("cheeseburger")).extra == ["onion"] and off.call(onion, "cheeseburger") == 1, Orders.compare(onion, Orders.order("cheeseburger")))
	check("and where is the second patty?", Orders.compare(onion, Orders.order("double")).right == [true, false, true], onion.patties)
	await _fresh()
	var two := burger()
	two.remove_at(3)
	two.insert(2, patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0))
	var double := Dish.of(k, k.thing((await pile(two)).base))
	check("two patties and cheese: exactly that", off.call(double, "double") == 0 and double.patties == 2, [Orders.compare(double, Orders.order("double")), double.patties])
	await _fresh()
	var garden := Dish.of(k, k.thing((await pile([whole("bun_bottom"), patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0), slice("tomato"), slice("cucumber"), slice("onion"), whole("bun_top", Vector3(-0.3, 1.4, -0.5))] as Array[Item])).base))
	check("one thin slice of each is enough", off.call(garden, "burger_garden") == 0, [Orders.compare(garden, Orders.order("burger_garden")), garden.seen])


func b_lines() -> Dictionary:
	return Plugs.lines("dishes").burger


## travelers bring it to a new cart: it comes and goes as a whole, and leaves nothing behind
func _new_cart() -> void:
	var salted := patty(Vector3(-0.3, 1.2, -0.5))
	b._mixed(salted, Mix.new({beef = 100.0, "~salt" = 1.2}, 1.0, 0.6))
	check("salt from the basin is a taste, not a food", is_equal_approx(Morsels.at(k).of(salted).tastes.get("salt", 0.0), 1.2) and not Morsels.at(k).of(salted).mix.has("~salt"))
	var there := Places.on_counter("burgers").origin + Vector3.UP * Griddle.HIGH
	check("travelers set it up where it stands", Plugs.all().filter(func(p: RefCounted) -> bool: return p.get("title") == "Burger")[0].gift.get("counter", "") == "burgers")
	k.drop_part("Burger")
	await wait(0.3)
	check("without it no plate, no iron and no fire", k.thing(Burgers.FIRST) == null and k.thing(Burgers.FIRST + 1) == null and Heat.at(k, there) < 0.05, Heat.at(k, there))
	b = k.bring_part("Burger")
	await wait(0.5)
	check("and there it is again", k.thing(Burgers.FIRST) != null and k.thing(Burgers.FIRST + 1) != null and Heat.at(k, there) > 0.7, Heat.at(k, there))
	check("and it fries", b.frying().pans.has(Burgers.FIRST))


## the whole of it is moved to another place, with meat on it
func _moved() -> void:
	hot()
	var p := patty(b.plate.global_position + Vector3(0.05, 0.03, 0.04), 110.0, 0.0095)
	await wait(1.0)
	var iron := k.thing(Burgers.FIRST + 1)
	var was := b.griddle.global_transform
	var inv := b.plate.global_transform.affine_inverse()
	var lies := [inv * p.global_position, inv * iron.global_position]
	var to := Transform3D(Basis(Vector3.UP, 0.9), Vector3(-0.30, Kitchen.TOP, 0.10))
	for i in 20:                                              # pushed along, not in one go
		b.stand_at(was.interpolate_with(to, (i + 1) / 20.0))
		await get_tree().physics_frame
	await wait(0.6)
	inv = b.plate.global_transform.affine_inverse()
	check("plate and iron came along", b.plate.global_position.distance_to(to.origin + Vector3.UP * Griddle.HIGH) < 0.004 and lies[1].distance_to(inv * iron.global_position) < 0.02, [b.plate.global_position, lies[1].distance_to(inv * iron.global_position)])
	check("the meat still lies where it lay on it", b.lies(p).size() == 2 and lies[0].distance_to(inv * p.global_position) < 0.02, lies[0].distance_to(inv * p.global_position))
	check("the heat came along too", Heat.at(k, b.plate.global_position) > 0.7 and Heat.at(k, was.origin + Vector3.UP * Griddle.HIGH) < 0.1, [Heat.at(k, b.plate.global_position), Heat.at(k, was.origin + Vector3.UP * Griddle.HIGH)])
	var brown: float = b.frying().sears[p.id].brown[4] + b.frying().sears[p.id].brown[1]
	await wait(4.0)
	check("and it goes on frying", b.frying().sears[p.id].brown[4] + b.frying().sears[p.id].brown[1] > brown + 0.01, brown)
	check("put down beside it, the plate finds its coals", k.seat_for(b.plate, to.origin + Vector3(0.12, 0, 0.1)).distance_to(b.griddle.seat_of("iron_plate").origin) < 0.001)
	var over := iron.global_position + Vector3(0, 0.3, 0)
	k.vanish(p)
	b.stand_at(was)
	iron.global_position = over
	iron.home = b.griddle.seat_of("smasher")
	await wait(0.8)


## what one frame costs on this machine, thousandths of a second. A weak phone needs six to ten times as long
func _costs() -> void:
	for j in 3:
		var things: Array[Item] = [whole("bun_bottom", Vector3(-0.35 + 0.3 * j, Kitchen.TOP + 0.012, -0.58))]
		await wait(0.3)
		for i in 5:
			things.append(patty(Vector3(-0.3, 1.3, -0.5), 110.0, 0.0095, 1.0))
			things.append(slice("cheese_block"))
			things.append(slice("onion"))
		for i in range(1, things.size()):
			b.towers.put(things[0], b.towers.arrange(things[0], [things[i]] as Array[Item], Vector2.ZERO))
		await wait(0.5)
	var from := Time.get_ticks_usec()
	for i in 100:
		b._process(1.0 / 60.0)
		b.towers._process(1.0 / 60.0)
	var each := (Time.get_ticks_usec() - from) / 100000.0
	check("three high piles are cheap", each < 1.6, "%.2f ms" % each)
