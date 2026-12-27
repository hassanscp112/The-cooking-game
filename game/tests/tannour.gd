extends "res://tests/moving.gd"
## Flatbread in the tannour, from the dough on the table to the pile:
##   godot --headless --fixed-fps 60 res://tests/tannour.tscn
## (the hands and the walking come from tests/moving.gd)

const Try := preload("res://tests/tannour_try.gd")
const COOK: Vector2 = Places.GROUND.tannour.cook
const FLOUR: Vector2 = Places.TABLES.end_left[0]              # the table beside it
const TABLE := FLOUR + Vector2(-0.73, 0.12)

var t: Tannour


func tests() -> Array[Callable]:
	t = Tannour.at(k)
	return [_stands, _stretch_and_slap, _by_itself, _without_it, _bakes, _by_hand, _by_hook, _gentle, _falls, _full, _late_friend, _comes_and_goes, _afresh]


## one on the wall at once, baked for so many seconds
func stuck(at := 0.0, high := 0.5, good := 1.0, secs := 0.0) -> Tannour.Stuck:
	var b := Try.raw(k, t.global_transform * Tannour.on_wall(at, high, 0.0, 0.05))
	t.cushion.lay(b)
	t.slap(t.cushion, at, high, 0.0, good)
	var s := t._of(b)
	bake(s, secs)
	return s


## goes there and looks at that, also when the head has come to rest
func go(x: float, z: float, at: Vector3) -> void:
	await stand(x, z, at)
	await wait(0.4)
	f.look_to(at)
	await wait(0.2)


func bake(s: Tannour.Stuck, secs: float) -> void:
	for i in int(secs / 0.2):
		s.secs += 0.2
		t._bake(s, 0.2)


func clear() -> void:
	for s in t.on.duplicate():
		k.vanish(s.bread)
	t.on.clear()
	for it in k.items.duplicate():
		if it is Flatbread and it.mix or it is Dough and it.has_meta("mine"):
			k.vanish(it)
	await wait(0.1)


func lump(g: float, at: Vector2) -> Dough:
	var d := Try.lump(k, g, at)
	d.set_meta("mine", true)
	return d


## a place on its wall, in the world
func wall(at: float, high := 0.5) -> Vector3:
	return t.global_transform * Tannour.on_wall(at, high).origin


func _stands() -> void:
	check("the jar, the cushion and the hook are there", t and is_instance_valid(t.cushion) and is_instance_valid(t.hook))
	check("both tools hang at their pegs", t.cushion.shelved and t.hook.shelved and t.cushion.home.origin.distance_to(t.cushion.global_position) < 0.001)
	check("they hang outside of the clay", Vector2(t.to_local(t.cushion.global_position).x, t.to_local(t.cushion.global_position).z).length() > 0.36)
	check("a fire burns at its bottom", t.hearth.embers + t.hearth.flame > 0.3, [t.hearth.embers, t.hearth.flame])
	check("it is hot inside, and more so near the embers", t.heat_at(wall(0.0, 0.3)) > t.heat_at(wall(0.0, 0.7)) and t.heat_at(wall(0.0, 0.7)) > 0.2, [t.heat_at(wall(0.0, 0.3)), t.heat_at(wall(0.0, 0.7))])
	check("and not beside it", t.heat_at(t.to_global(Vector3(0.5, 0.5, 0))) == 0.0)
	for at: float in [-1.7, -0.6, 0.0, 1.2]:
		for high: float in [0.40, 0.58]:
			var p := t.pointed({collider = t.body, position = wall(at, high)}, f.cook.head)
			check("a look at %.1f %.2f means that place" % [at, high], p.size() == 2 and absf(p[0] - at) < 0.02 and absf(p[1] - high) < 0.02, p)
	check("a look at its outside means no place on the wall", t.pointed({collider = t.body, position = t.to_global(Vector3(0, 0.5, 0.36))}, f.cook.head).is_empty())


func _stretch_and_slap() -> void:
	await go(COOK.x, COOK.y - 0.2, t.cushion.global_position)
	await click()
	await wait(1.0)
	check("a click takes the cushion", f.hand().held == t.cushion, f.hand().held)
	var d := lump(290.0, FLOUR + Vector2(-0.23, 0.07))
	var id := d.id
	await go(TABLE.x, TABLE.y, d.global_position + Vector3.UP * 0.02)
	check("over a dough it will stretch it", f.job == "stretch", f.job)
	f.grip = true
	await wait(0.3)
	var was := d.edge_at(Vector2.RIGHT)
	for i in 70:
		await get_tree().process_frame
		f.drag += Vector2.from_angle(i * 0.22) * 0.030
	check("the dough gets wider under it", is_instance_valid(d) and d.edge_at(Vector2.RIGHT) > was * 1.25, [was, d.edge_at(Vector2.RIGHT) if is_instance_valid(d) else 0.0])
	f.grip = false
	await wait(0.8)
	var b := t.cushion.bread
	check("let go, and it is on the cushion", b != null and k.thing(id) == null and b.bent.x > 0.9, b)
	check("all of it", b and absf(b.grams - 290.0) < 1.0, b.grams if b else 0.0)
	check("wide and thin", b and b.half.x > 0.125 and b.thick < 0.0055, [b.half, b.thick] if b else [])
	check("it goes along with the hand", b and b.global_position.distance_to(t.cushion.global_transform * Vector3(0, -TannourCushion.FACE, 0)) < 0.02, b.global_position.distance_to(t.cushion.global_position) if b else 9.0)
	await go(COOK.x, COOK.y, wall(0.1))
	check("over the jar it will slap", f.job == "slap", f.job)
	f.grip = true
	await wait(0.45)
	check("pressed, it waits before the wall", t.cushion.bread == b and t.to_local(t.cushion.global_position).y < 0.7, t.to_local(t.cushion.global_position))
	for i in 7:
		await get_tree().process_frame
		f.drag += Vector2(0, -0.035)
	await wait(0.35)
	f.grip = false
	var s := t._of(b)
	check("a quick push slaps it on", s != null and t.cushion.bread == null and s.good > 0.9, s.good if s else -1.0)
	await wait(0.8)
	check("it sticks to the clay and has its shape", b.shelved and b.bent.y > 0.95 and t.to_local(b.global_position).distance_to(Tannour.on_wall(s.at, s.high).origin) < 0.01)
	check("there where one looked", absf(s.at - 0.1) < 0.25, s.at)
	check("the hand still has the cushion, over the jar", f.hand().held == t.cushion and t.cushion.global_position.y > 0.8)
	await clear()


## clicks only
func _by_itself() -> void:
	await go(COOK.x, COOK.y - 0.2, t.cushion.global_position)
	await click()
	await wait(1.0)
	var d := lump(1100.0, FLOUR + Vector2(-0.28, 0.0))
	await go(TABLE.x, TABLE.y, d.global_position + Vector3.UP * 0.03)
	await click()
	await wait(2.2)
	var b := t.cushion.bread
	check("a click takes one bread's worth of a big lump", b != null and absf(b.grams - 290.0) < 40.0, b.grams if b else 0.0)
	var bite := d.global_transform * (Vector3(-1, 0, 0) * (d.radius - 0.012))
	for i in 48:                                                 # where it is gone, the edge is nearest
		var w := Vector2.from_angle(i * TAU / 48)
		if d.edge_at(w) < d.radius * 0.8:
			bite = d.global_transform * Vector3(w.x * (d.radius - 0.012), 0.0, w.y * (d.radius - 0.012))
	var there := {collider = k, position = bite}
	var old: Flatbread = t.cushion.bread
	t.cushion.bread = null
	check("where a bite is gone one still means the lump", f.jobs.filter(func(j: HandJob) -> bool: return j.get_script().resource_path.ends_with("tannour_take.gd"))[0].fits(t.cushion, there) == d, bite)
	t.cushion.bread = old
	check("the rest stays there", is_instance_valid(d) and d.grams() > 700.0, d.grams() if is_instance_valid(d) else 0.0)
	check("stretched as well as by hand", b and b.half.x > 0.125 and b.half.x < 0.18 and b.thick < 0.0055, [b.half, b.thick] if b else [])
	await go(COOK.x, COOK.y, wall(-0.4))
	await click()
	await wait(1.3)
	var s := t._of(b) if b else null
	check("a click slaps it on well", s != null and s.good > 0.7, s.good if s else -1.0)
	f.look_to(t.to_global(Vector3(0.30, 0.45, 0.22)))
	await wait(0.4)
	await click()
	await wait(1.2)
	check("a click at the jar's outside hangs the cushion back at its peg", f.hand().held == null and t.cushion.shelved, [f.hand().held, t.cushion.global_position.distance_to(t.cushion.home.origin), f.job])
	await clear()


## nobody has to know the cushion: a dough in the bare hand sticks to the wall too, and never lies on the rim
func _without_it() -> void:
	await go(COOK.x, COOK.y, wall(0.1))
	for sheet: bool in [false, true]:
		var it: Item = Try.raw(k, Transform3D(Basis(), wall(0.1) + Vector3.UP * 0.6)) if sheet else lump(260.0, FLOUR)
		var name_ := "a sheet" if sheet else "a dough"
		it.freeze = true
		f._spot = Vector3.INF
		f._start_take(it)
		await wait(0.7)
		f.look_to(wall(0.1))
		await wait(0.3)
		check("%s in the hand: it can be slapped on" % name_, f.job == "slap" and f.hand().held == it, [f.job, f.hand().held])
		await click()
		await wait(1.6)
		check("%s: it sticks to the wall" % name_, t.on.size() == 1 and f.hand().held == null and absf(t.on[0].high - 0.5) < 0.06 and t.on[0].falls < 0.0, [t.on.size(), f.hand().held])
		if t.on:
			var b := t.on[0].bread
			check("%s: all of it, and raw" % name_, absf(b.grams - 260.0) < 2.0 or sheet, b.grams)
			bake(t.on[0], 20.0)
			check("%s: and it bakes there" % name_, b.own_baking().mean(b.own_baking().done, 1) > 0.5, b.own_baking().mean(b.own_baking().done, 1))
		await clear()
		await wait(0.2)
	var big := lump(900.0, FLOUR)
	check("a big lump is no bread", not preload("res://input/jobs/bake_on_wall.gd").hangs(big))
	await clear()


func _bakes() -> void:
	t.hot = 0.9
	var s := stuck()
	var b := s.bread
	var o := b.own_baking()
	bake(s, 8.0)
	check("after 8 seconds it is not done", o.mean(o.done, 0) < 0.95 and o.mean(o.spot, 1) < 0.3, [o.mean(o.done, 0), o.mean(o.spot, 1)])
	bake(s, 20.0)
	var sum := o.sum_up()
	check("after 28 it is done, with brown blisters on a pale bread", sum.x > 0.95 and o.mean(o.spot, 0) > 0.6 and o.mean(o.ground, 0) < 0.45 and sum.z < 0.25, [sum, o.mean(o.spot, 0), o.mean(o.ground, 0)])
	check("it has blown up", b.blows > 0.4, b.blows)
	check("whoever eats it knows that it is from here", t._breads()._known(b, sum, 160.0).how == "tannour")
	bake(s, 26.0)
	check("after 54 it is burnt", o.sum_up().z > 0.35, o.sum_up())
	await clear()


func _by_hand() -> void:
	var s := stuck(0.0, 0.5, 1.0, 26.0)
	var b := s.bread
	await wait(0.3)
	await go(COOK.x, COOK.y, wall(0.0, 0.54))
	check("an empty hand will peel it off", f.job == "peel", f.job)
	f.grip = true
	await wait(0.35)
	for i in 3:
		await get_tree().process_frame
		f.drag += Vector2(0, 0.01)
	f.grip = false
	await wait(0.9)
	check("let go too early, and it stays on the wall", t._of(b) == s and b.turning < 0.01 and f.hand().held == null, [b.turning, f.hand().held])
	f.grip = true
	await wait(0.35)
	for i in 12:
		await get_tree().process_frame
		f.drag += Vector2(0, 0.012)
	await wait(0.5)
	f.grip = false
	await wait(0.5)
	check("pulled, it is in the hand", f.hand().held == b and t.on.is_empty(), f.hand().held)
	check("soft and straight again", b.bent.y < 0.05 and b.turning < 0.05, [b.bent, b.turning])
	k.release(f.hand())
	await clear()


func _by_hook() -> void:
	var a := stuck(0.0, 0.5, 1.0, 26.0).bread
	var b := stuck(1.25, 0.5, 1.0, 26.0).bread
	await go(COOK.x, COOK.y, t.hook.global_position)
	await click()
	await wait(1.0)
	check("a click takes the hook", f.hand().held == t.hook, f.hand().held)
	for it: Array in [[0.0, a], [1.25, b]]:
		f.look_to(wall(it[0], 0.52))
		await wait(0.5)
		await click()
		await wait(1.3)
		check("a click takes a bread off with it", it[1] in t.hook.breads and t._of(it[1]) == null, [t.hook.breads, f.job])
	check("they hang over its rod", a.how == "hang" and b.how == "hang" and a.global_position.distance_to(t.hook.global_position) < 0.4, [a.how, b.how])
	f.look_to(t.to_global(Vector3(0.0, 0.5, 0.36)))
	await wait(0.3)
	await go(TABLE.x, TABLE.y + 0.1, Vector3(FLOUR.x - 0.18, 0.88, FLOUR.y + 0.42))
	check("over the table it will lay them down", f.job == "pile", f.job)
	await click()
	await wait(1.5)
	check("they lie there, one on the other", t.hook.breads.is_empty() and a.how == "flat" and b.how == "flat" and absf(a.global_position.y - b.global_position.y) > 0.002 and Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length() < 0.04, [a.global_position, b.global_position])
	check("on the table", absf(minf(a.global_position.y, b.global_position.y) - k.table_at(FLOUR + Vector2(-0.18, 0.42)).top) < 0.02 and not a.shelved and not b.shelved, a.global_position.y)
	await go(COOK.x, COOK.y, t.to_global(Vector3(-0.30, 0.45, 0.22)))
	await click()
	await wait(1.2)
	check("a click at the jar hangs the hook back", f.hand().held == null and t.hook.shelved, [f.hand().held, f.job])
	await clear()


func _gentle() -> void:
	await go(COOK.x, COOK.y - 0.2, t.cushion.global_position)
	await click()
	await wait(1.0)
	t.cushion.lay(Try.raw(k, t.cushion.global_transform))
	var b := t.cushion.bread
	await go(COOK.x, COOK.y, wall(0.0))
	f.grip = true
	await wait(0.7)
	f.grip = false
	await wait(0.8)
	var s := t._of(b)
	check("without a push it hardly sticks, and hangs crooked", s != null and s.good < 0.4 and absf(s.tilt) > 0.1, [s.good, s.tilt] if s else [])
	if s:
		s.secs = lerpf(Tannour.HOLDS.x, Tannour.HOLDS.y, s.good) - 0.1
		await wait(1.5)
		check("so it falls early", s.falls > 0.7, s.falls)
	k.release(f.hand())
	await clear()
	t.cushion.hang_up()


func _falls() -> void:
	var s := stuck(0.3, 0.5, 1.0, 20.0)
	var b := s.bread
	var o := b.own_baking()
	s.secs = Tannour.HOLDS.y - 0.1
	await wait(0.5)
	check("after a minute it lets go", s.falls > 0.0, s.falls)
	await wait(1.0)
	var p := t.to_local(b.global_position)
	check("and lies in the embers", absf(p.y - Tannour.ASHES) < 0.02 and Vector2(p.x, p.z).length() < 0.06 and b.bent.y < 0.1, [p, b.bent])
	bake(s, 14.0)
	check("where it burns", o.sum_up().z > 0.5, o.sum_up())
	await go(COOK.x, COOK.y, b.global_position)
	check("one can still fish it out", f.job == "peel", f.job)
	await click()
	await wait(1.4)
	check("with a hand", f.hand().held == b and t.on.is_empty(), f.hand().held)
	k.release(f.hand())
	await clear()


func _full() -> void:
	var n := 0
	for i in 6:
		var to := t.free_at([0.0, 0.5], 0.155)
		if to.is_empty():
			break
		n += 1
		stuck(to[0], to[1])
	check("three breads fit on its wall, or four", n in [3, 4], n)
	var ok := true
	for a in t.on:
		for b in t.on:
			if a != b and absf(a.at - b.at) * Tannour.round_at(0.5) < 0.24:
				ok = false
	check("side by side", ok, t.on.map(func(s: Tannour.Stuck) -> float: return s.at))
	await clear()


func _late_friend() -> void:
	var a := stuck(-0.8, 0.5, 1.0, 12.0)
	t.cushion.lay(Try.raw(k, t.cushion.global_transform))
	t.hook.lay(Try.raw(k, t.hook.global_transform))
	var id := a.bread.id
	var on_c := t.cushion.bread.id
	var on_h := t.hook.breads[0].id
	var w := t.pack()
	var tools := [[t.cushion, t.cushion.pack()], [t.hook, t.hook.pack()]]
	t.on.clear()
	t.unpack(w)
	for it: Array in tools:                                  # as in Kitchen.become()
		it[0].empty_out()
		it[0].unload()
		it[0].hold_changed()
		it[0].unpack(it[1])
	k.thing(on_c).ride(t.cushion)
	k.thing(on_h).ride(t.hook)
	await wait(0.6)
	check("who comes late sees the bread on the wall", t.on.size() == 1 and t.on[0].bread.id == id and t.on[0].bread.bent.y > 0.9 and absf(t.on[0].secs - a.secs) < 1.0)
	check("the one on the cushion, and the one on the hook", t.cushion.bread and t.cushion.bread.id == on_c and t.hook.breads.size() == 1)
	k.vanish(t.cushion.bread)
	k.vanish(t.hook.breads[0])
	await clear()
	check("what vanishes is forgotten", t.cushion.bread == null and t.hook.breads.is_empty(), [t.cushion.bread, t.hook.breads])


func _comes_and_goes() -> void:
	stuck()
	var many := k.items.size()
	k.drop_part("Tannour")
	await wait(0.4)
	check("a traveler takes it away, and nothing of it stays", Tannour.at(k) == null and k.thing(Tannour.CUSHION) == null and k.thing(Tannour.HOOK) == null)
	check("the bread that was in it lies there and can be taken", k.items.size() >= many - 2)
	k.bring_part("Tannour")
	await wait(0.4)
	t = Tannour.at(k)
	check("and it comes back", t != null and t.cushion.shelved and t.hook.shelved)
	await clear()


func _afresh() -> void:
	stuck()
	k.tidy()
	await wait(0.2)
	check("starting over empties it", t.on.is_empty() and t.cushion.shelved and t.hook.shelved)
