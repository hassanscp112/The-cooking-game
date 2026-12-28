extends "res://tests/moving.gd"
## The kitten on the counter:   godot --headless --fixed-fps 60 res://cat/tests/cat.tscn
## (the hands and the walking come from tests/moving.gd)

var cat: Cat
var _deep := 0.0                 # the most its middle was ever inside a thing, while it walked
var _seen := 0


func tests() -> Array[Callable]:
	cat = k.get_node("Cat")
	return [_sits_beside_you, _comes_along, _out_of_the_way, _aimed_through, _petted, _within_reach, _fed, _too_big, _snubs, _naps, _shut_in, _behind_the_slate, _hops_out, _late_friend]


func _process(dt: float) -> void:
	super(dt)
	if cat and cat.kit.walking():                              # does it walk through anything?
		_seen += 1
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.035
		q.shape = s
		q.collision_mask = 1 | Item.LAYER
		q.transform.origin = cat.kit.position + Vector3.UP * 0.11
		if not cat.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			_deep += dt


func beside(x: float) -> float:
	return absf(cat.kit.position.x - x)


func on_counter() -> bool:
	var p := cat.kit.position
	return absf(p.x) < Kitchen.TABLE.x - 0.05 and absf(p.z) < Kitchen.TABLE.y - 0.05 and absf(p.y - Kitchen.TOP) < 0.06


## where every other thing on the counter is. Not the walnuts: they go on settling in their bowl, also without a kitten
func places() -> Dictionary:
	var out := {}
	for it in k.items:
		if it.holders.is_empty() and it.kind != "walnut" and absf(it.global_position.x) < Kitchen.TABLE.x and absf(it.global_position.z) < Kitchen.TABLE.y:
			out[it.id] = it.global_position
	return out


func moved(was: Dictionary) -> float:
	var most := 0.0
	for id: int in was:
		if k.thing(id) and k.thing(id).holders.is_empty():
			var far := (was[id] as Vector3).distance_to(k.thing(id).global_position)
			if far > 0.002:
				print("       %s %d moved %.1f mm, from %v" % [k.thing(id).kind, id, far * 1000.0, was[id]])
			most = maxf(most, far)
	return most


## the counter as in the real game: a carrot, onions and a few more lie there only in tests
func real_table() -> void:
	for it: Item in k.items.duplicate():
		if it.id < 100 and it.kind in ["carrot", "onion", "mushroom", "meat"]:
			k.vanish(it)
	await wait(0.1)


## the counter is thin: its middle belongs to the pot and the bowls, and the kitten has its two ends
func _sits_beside_you() -> void:
	await real_table()
	await stand(0.0, -(Kitchen.TABLE.y + 0.42), Vector3(0, 1, -0.3))
	await wait(6.0)
	check("sits on the counter beside the cook", on_counter() and beside(0.0) < 1.05, cat.kit.position)
	check("  where the cook sees it", cat.ways.hidden(cat.kit.at(), c.head) < 0.3, cat.ways.hidden(cat.kit.at(), c.head))
	check("on a free place", cat.ways.roomy(cat.kit.at(), 0.02))
	await wait(1.5)
	cat._look([c.get_instance_id(), "head"], 9.0)
	await wait(1.0)
	var see := -(cat.kit.face.global_basis.z)
	var to := (c.head - cat.kit.mouth()).normalized()
	check("and looks up at the cook", maxf(see.dot(to), -see.dot(to)) > 0.85, see.dot(to))


func _comes_along() -> void:
	await real_table()
	var was := places()
	for x: float in [-1.25, 1.1, -0.5]:
		_deep = 0.0
		await stand(x, -(Kitchen.TABLE.y + 0.42), Vector3(x, 1, -0.3))
		await wait(7.5)
		check("comes along to %.1f" % x, on_counter() and beside(x) < 0.95 and not cat.kit.walking(), [cat.kit.position, cat.kit.pose])
		check("  and hides nothing you could take", not cat._covers(c))
		check("  not where you cut, serve or pile up burgers", free_of_work(), cat.kit.position)
		check("  and you see it there", not cat._hidden(c, cat.kit.at()), cat.kit.position)
		check("  not through anything", _deep < 0.15, "%.2f s" % _deep)
	await stand(0.0, 1.15, Vector3(0, 1, 0.3))
	await wait(6.0)
	check("stays on the counter when you go round to the other side", on_counter() and beside(0.0) < 1.0, cat.kit.position)
	check("never pushes anything", moved(was) < 0.004, moved(was))


func free_of_work() -> bool:
	return cat._kept_free().all(func(r: Rect2) -> bool: return cat.kit.at().distance_to(cat.kit.at().clamp(r.position, r.end)) > Cat.BROAD - 0.02)


func _out_of_the_way() -> void:
	const HERE := Vector3(1.34, 1.0, -0.36)                  # beside the burgers, where there is nothing before it
	var bowl := thing("bowl", 1)
	for it: Item in k.items.duplicate():                      # another bowl behind the kitten would be what you aim at
		if it.kind == "bowl" and it != bowl and it.global_position.distance_to(HERE) < 0.35:
			k.vanish(it)
	await take(bowl)
	check("a bowl in the hand", f.hand().held == bowl)
	cat._on = {}
	cat.kit.put(Vector2(HERE.x, HERE.z), 0.0, "sit")
	var here := cat.kit.position
	await stand(here.x, -(Kitchen.TABLE.y + 0.42), here)
	var was := places()
	await click()
	await wait(1.6)
	check("what you put down lies where you wanted it", Vector2(bowl.global_position.x - here.x, bowl.global_position.z - here.z).length() < 0.12 and bowl.holders.is_empty(), bowl.global_position - here)
	await wait(1.4)
	check("and the kitten has made room", cat.kit.position.distance_to(bowl.global_position) > bowl.wide() and cat.ways.roomy(cat.kit.at(), 0.03), cat.kit.position - bowl.global_position)
	check("without pushing anything", moved(was) < 0.004, moved(was))


func _aimed_through() -> void:
	await stand(0.2, -(Kitchen.TABLE.y + 0.42), Vector3(0.2, 1, -0.3))
	await wait(4.0)
	await take(thing("mushroom"))
	await stand(cat.kit.position.x, -(Kitchen.TABLE.y + 0.42), cat.kit.back(0.4).origin)
	check("with something in your hand you never aim at it", f.job not in ["pet", "feed"] and not (f._hit.get("collider") is KittenBody), [f.job, f._hit.get("collider"), f.hand().held.kind if f.hand().held else ""])


func _to_the_cat() -> void:
	if cat.kit.walking():
		await wait(3.0)
	cat._bored = -60.0
	var z := -1.15 if cat.kit.position.z < 0.1 else 1.15
	var best := 0.0                                          # like anybody, you step aside when one of the cart's posts is in between
	var least := 2.0
	for by: float in [0.0, -0.3, 0.3, -0.5]:
		var x := clampf(cat.kit.position.x, -1.2, 1.2) + by
		var much := cat.ways.hidden(cat.kit.at(), Vector3(x, Cat.EYES, z)) + absf(by) * 0.2
		if much < least:
			least = much
			best = x
	await stand(best, z, cat.kit.back(0.3).origin)
	f.look_to(cat.kit.back(0.3).origin)
	await wait(0.1)


func _petted() -> void:
	await wait(2.0)
	await _to_the_cat()
	check("an empty hand on it means: pet", f.job == "pet", [f.job, cat.kit.position, c.place, f._hit.get("collider")])
	var near := 9.0
	f.grip = true
	for i in 90:
		await get_tree().process_frame
		near = minf(near, minf(c.hands[0].shown.origin.distance_to(cat.kit.back(0.3).origin), c.hands[0].shown.origin.distance_to(cat.kit.head().origin) - cat.kit.round_))
	check("the hand reaches its fur", near < 0.06, near)
	check("it likes that", cat.kit.face.shown == "happy" and cat._purr > 0.0 and cat.fond == k.me(), cat.kit.face.shown)
	f.grip = false
	await wait(1.2)
	check("and lets go", f.state == FlatHands.FREE, f.state)
	await _to_the_cat()
	await click()
	await wait(1.4)
	check("a click is one stroke", f.state == FlatHands.FREE and cat._purr > 4.0, [f.state, cat._purr])


## beside the jar of coins you can pet it from the middle of the counter and from everywhere on that side
func _within_reach() -> void:
	await real_table()
	var from := []
	for x: float in [0.0, -0.4, -0.7, -1.1]:
		cat.kit.put(Cat.START, 0.1, "sit")
		cat._bored = -99.0
		await stand(x, -(Kitchen.TABLE.y + 0.42), cat.kit.head().origin)
		f.look_to(cat.kit.head().origin)
		await wait(0.2)
		if f.job == "pet":
			from.append(x)
	check("and in its favourite place you reach it from the middle and from there", from.size() == 4, from)


## a cube of beef as it comes off the board
func _bit() -> Food:
	var whole := thing("meat") as Food
	var cuts := k.get_node("Cuts")
	var n := Vector3(0, 0, 1)
	var id := k.new_id()
	return cuts._split(whole, n, whole.lump.along(n).y - 0.02, id, false, 1)


func _fed() -> void:
	await _to_the_cat()
	var bit := _bit()
	await wait(0.2)
	bit.global_position = cat.kit.position + Vector3(0.0, 0.3, -0.3)
	k.grab(f.hand(), bit, bit.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.3, -0.3)))
	await wait(0.6)
	check("a slice of beef in the hand", f.hand().held == bit, bit.wide())
	check("it begs", cat.kit.face.shown in ["begs", "hunts"], cat.kit.face.shown)
	var id := bit.id
	check("that it can eat", cat.fits(bit) and not cat.fits(thing("meat")), [bit._half, (thing("meat") as Food)._half])
	await _to_the_cat()
	check("beef on it means: feed", f.job == "feed", f.job)
	await click()
	await wait(2.2)
	check("it is gone, into the dark", k.thing(id) == null and f.hand().held == null)
	check("it eats", cat.kit.face.shown in ["eats", "happy"], cat.kit.face.shown)


func _too_big() -> void:
	await _to_the_cat()
	var whole := thing("meat")
	k.grab(f.hand(), whole, whole.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.3, -0.3)))
	await wait(0.6)
	await _to_the_cat()
	await click()
	await wait(2.6)
	check("a whole piece of beef doesn't go in", k.thing(whole.id) == whole and f.hand().held == whole and f.state == FlatHands.CARRY, f.state)


func _snubs() -> void:
	await _to_the_cat()
	var o := thing("onion")
	k.grab(f.hand(), o, o.easy_grip(1.0, Vector3.ZERO, Vector3(0, 0.3, -0.3)))
	await wait(0.3)
	f.state = FlatHands.CARRY
	var seen := false
	for i in 40:
		o.global_position = cat.kit.mouth() + Vector3(0, 0.05, -0.15)
		cat._smell(0.02)
		seen = seen or cat._mood == "snubs"
		await get_tree().process_frame
	check("an onion is not for kittens", seen)


func _naps() -> void:
	await real_table()
	await stand(0.1, -(Kitchen.TABLE.y + 0.42), Vector3(0.1, 1, -0.3))
	await wait(5.0)
	var poses := {}
	var t := 0.0
	while t < 240.0 and not poses.has("sleep"):              # it may change its mind a few times: that is luck
		cat._bored += 0.5                                     # its time runs faster
		poses[cat.kit.pose] = true
		await wait(0.1)
		t += 0.1
	check("it naps after a while", poses.has("sleep") and poses.has("loaf"), poses.keys())
	check("  where you can see it", not cat._hidden(c, cat.kit.at(), true), cat.kit.position)
	await wait(0.4)
	check("then its face goes to sleep too", cat.kit.face.shown == "asleep")
	await _to_the_cat()
	await click()
	await wait(2.2)
	check("a hand wakes it gently", cat.kit.wanted == "loaf" and cat.kit.face.shown == "happy", [cat.kit.wanted, cat.kit.face.shown])


func _shut_in() -> void:
	await wait(3.0)
	var at := cat.kit.position
	var n := 0
	for it in k.items.duplicate():
		if it.kind in ["bowl", "jug", "lid"]:
			var a := TAU * n / 8.0
			it.global_position = Vector3(clampf(at.x + cos(a) * 0.21, -1.6, 1.6), 1.01, clampf(at.z + sin(a) * 0.21, -0.65, 0.65))
			it.linear_velocity = Vector3.ZERO
			n += 1
	await wait(4.0)
	check("things all around it: it stays on the counter and doesn't mind", on_counter(), cat.kit.position)


## the corner behind the slate: no walk leads out of there
func _behind_the_slate() -> void:
	await real_table()
	await stand(0.1, -(Kitchen.TABLE.y + 0.42), Vector3(0.1, 1, -0.3))
	cat.kit.put(Vector2(-1.32, 0.66), 0.0, "sit")
	cat._on = {}
	cat.ways.look_at_all()
	check("behind the slate it is shut in", cat.ways.way(cat.kit.at(), Cat.START).is_empty())
	await wait(9.0)
	check("  and finds its way out to you", beside(0.1) < 1.05 and on_counter(), cat.kit.position)


## a ring round it without a gap, and you go away: it comes after you all the same
func _hops_out() -> void:
	const HERE := Vector2(-0.72, 0.05)
	await real_table()
	for it: Item in k.items.duplicate():                     # the salts stand there
		if it.global_position.y > 0.95 and absf(it.global_position.x - HERE.x) < 0.27 and absf(it.global_position.z) < 0.4:
			k.vanish(it)
	var ring: Array[Item] = []
	for it in k.items.duplicate():
		if it.kind in ["bowl", "jug", "lid"]:
			it.global_position = Vector3(3.0 + 0.4 * ring.size(), 0.5, -3.0)
	await stand(1.1, -(Kitchen.TABLE.y + 0.42), Vector3(1.1, 1, -0.3))
	cat.kit.put(HERE, 0.0, "sit")
	for i in 8:
		var a := TAU * i / 8.0
		var it := k.make("bowl", k.new_id(), Transform3D(Basis.IDENTITY, Vector3(HERE.x + cos(a) * 0.20, 1.01, HERE.y + sin(a) * 0.20)))
		ring.append(it)
	await wait(0.6)
	cat.ways.look_at_all()
	var was := {}
	for it in ring:
		was[it.id] = it.global_position
	var here := cat.kit.at()
	check("a ring of bowls: there is no way out", cat.ways.way(here, Vector2(1.2, 0.2)).is_empty())
	var high := 0.0
	for i in 300:
		await get_tree().process_frame
		high = maxf(high, cat.kit.position.y - Kitchen.TOP)
	check("it hops over them", high > 0.08 and cat.kit.at().distance_to(here) > 0.3, [high, cat.kit.position])
	check("  and is on the counter again, on a free place", on_counter() and cat.ways.roomy(cat.kit.at(), 0.03), cat.kit.position)
	check("  and pushed none of them", moved(was) < 0.004, moved(was))
	for it in ring:
		k.vanish(it)


func _late_friend() -> void:
	var w := cat.pack()
	var was := cat.kit.at()
	cat.kit.put(Vector2(1.0, 0.2), 0.0, "sleep")
	cat.unpack(w)
	check("a friend who comes later sees it where it is", cat.kit.at().distance_to(was) < 0.01 or cat.kit.at().distance_to(w[0]) < 0.01, cat.kit.position)
	check("it walked a good deal in this test", _seen > 300, _seen)
