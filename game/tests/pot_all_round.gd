extends "res://tests/pot_journey.gd"
## Stirring, and what was cut going into the big pot on its tripod, the way people really point: past a pole, at the handle, over the rim, beside it,
## from a step too far, still walking.
##   godot --headless --fixed-fps 60 res://tests/pot_all_round.tscn
##   WHAT="ladle knife hand onion" before it: only some of these, each takes about a minute, so run them side by side
##   WHAT=guest MODE=endless: only the traveler behind the pot
##   MODE=endless or MODE=full before it: there, or with the full cart. Else a journey with the empty one
## Hassan's friend, 2027-01-01: "when I cut onion and I try put it in the big cauldron, I can't. They fall and the hand sways". Hassan: "I cannot mix the cauldron"

const SIDES := [0, 60, -60, 110, 180]
const FAR := [0.92, 1.45, 1.90]
const WHERE := {soup = Vector3(0, 0.30, 0), handle = Vector3(0, 0.56, 0), over = Vector3(0.10, 0.68, 0), right = Vector3(0.36, 0.34, 0), left = Vector3(-0.36, 0.40, 0)}
var heap: Heap
var n_new := 700000


func tests() -> Array[Callable]:
	super()
	if OS.get_environment("WHAT") == "guest":
		return [_there, _for_a_guest]
	return [_there, _not_it, _all_round, _walking] + ([_for_a_guest] if OS.get_environment("MODE") == "endless" else [])


func _there() -> void:
	match OS.get_environment("MODE"):
		"endless":
			pass
		"full":
			main.to_front()
			await wait(0.2)
			Saved.start_new(true, true)
			main.start()
			e.begin()
			await wait(4.0)
		_:
			await _looks()
			k.get_node("Travel").act("lay", [pot.id, "chain", 0.3, Vector2.INF])
			await wait(1.6)
	g.crowd.on = false
	f = k.flat
	c = k.my_cook()
	heap = k.get_node("Cuts").heap
	pot = k.thing(Tripod.POT)
	check("the handle hangs from pole to pole", absf(pot.square) < 0.01, pot.square)


func stand_at(a: float, d: float) -> void:
	for h in c.hands:
		k.release(h)
	c.stride = Stride.new()
	var r := deg_to_rad(a)
	c.place = Vector2(pot.global_position.x + sin(r) * d, pot.global_position.z + cos(r) * d)
	c.stride.feet = Clearing.high(c.place)
	c._bend = Vector3.ZERO
	f._after = Vector3.INF
	await wait(0.1)
	f.walk = Vector2.ZERO
	await aim()


## at a place seen from you: right, up from its bottom, nearer
func aim(at: Vector3 = WHERE.soup) -> void:
	for i in 30:
		var d := Vector2(pot.global_position.x - c.place.x, pot.global_position.z - c.place.y).normalized()
		f.look_to(pot.global_position + Vector3(-d.y, 0, d.x) * at.x + Vector3.UP * at.y)
		await get_tree().process_frame


func chips(n: int) -> Array:
	n_new += 20
	var out := [k.make("onion", k.new_id(), Transform3D(Basis(), c.head + Vector3(0, -0.5, 0) + c.facing() * Vector3(0, 0, 0.6)))]
	for turn in n:
		var big: Food = null
		for p: Food in out:
			if big == null or p.volume() > big.volume():
				big = p
		var dir := Heap._axis(big._turn, big._half.max_axis_index())
		var made: Food = k.get_node("Cuts")._split(big, dir, big.heart().dot(dir), k.new_id(), false, k.me())
		if made:
			out.append(made)
	return out


## -> [what is in your hand, the food that has to end in the pot]
func give(what: String) -> Array:
	var load := []
	var it: Item = null
	match what:
		"ladle":
			it = k.thing(5)
		"onion":
			load = [k.make("onion", k.new_id(), Transform3D(Basis(), c.head + Vector3.DOWN * 0.3))]
			it = load[0]
		"knife":
			load = chips(5)
			it = k.of("knife")[0]
		"hand":
			load = chips(5)
			it = load.pop_back()
	await own(it)
	if what in ["knife", "hand"]:
		for o: Food in load:
			heap.add(it, o)
		await wait(0.3)
		load = it.cargo.duplicate() + ([it] if what == "hand" else [])
	return [it, load]


func inside(o: Variant) -> bool:
	return is_instance_valid(o) and off(o) < pot.round_part() + 0.02 and o.global_position.y > pot.global_position.y - 0.02 and o.global_position.y < k.rim_of(pot) + 0.02 and o.holders.is_empty()


func one(what: String, a: float, d: float, at: String, walks := false) -> String:
	await stand_at(a, d)
	var got: Array = await give(what)
	var it: Item = got[0]
	await aim(WHERE[at])
	var job := f.job
	if job == "take" and f.over and f.over.kind == "ladle":      # right on the handle of the ladle that waits there: the other hand takes that
		return ""
	if job == "lay" and at in ["right", "left"] and f.over and f.over.kind == "carry_tray":      # past the pot, right on the tray that stands behind it
		return ""
	var ok := true
	var far := 0.0
	if walks:
		f.walk = Vector2(0, -1)
	if what == "ladle":
		f.grip = true
		await wait(0.8)
		for i in 50:
			f.drag += Vector2.from_angle(i * 0.16) * 0.015
			await get_tree().process_frame
			far = maxf(far, off(it))
			ok = ok and f.state == FlatHands.STIR and off(it) < 0.26 and it.global_position.y < k.rim_of(pot) - 0.05
		f.grip = false
		f.walk = Vector2.ZERO
		await wait(0.2)
	else:
		await press(0.06)
		for i in 160:
			await get_tree().process_frame
			if i > 20 and got[1].all(func(o: Variant) -> bool: return inside(o)):
				break
		f.walk = Vector2.ZERO
		ok = got[1].all(func(o: Variant) -> bool: return inside(o))
	for o: Variant in got[1]:
		if is_instance_valid(o):
			k.vanish(o)
	for h in c.hands:
		k.release(h)
	return "" if ok else "%d° %.2f m %s '%s'" % [a, d, at, job]


func _whats() -> Array:
	var said := OS.get_environment("WHAT").split(" ", false)
	return Array(said).filter(func(w: String) -> bool: return w != "guest") if said else ["ladle", "knife", "hand", "onion"]


func _all_round() -> void:
	for what: String in _whats():
		for at: String in WHERE:
			var bad := []
			for a: float in SIDES:
				for d: float in FAR:
					var was := await one(what, a, d, at)
					if was:
						bad.append(was)
			check("%s, pointing at the %s: into the pot from every side and from a step away" % [what, at], bad.is_empty(), bad)


func _walking() -> void:
	for what: String in _whats():
		var was := await one(what, 20, 1.3, "soup", true)
		check("%s, still walking up to it" % what, was == "", was)


## what you point at well beside it stays what it was
func _not_it() -> void:
	for what: String in ["ladle", "onion"]:
		for at: Vector3 in [Vector3(0.75, 0.30, 0), Vector3(-0.75, 0.30, 0), Vector3(0, 1.15, 0)]:
			await stand_at(0, 1.0)
			await give(what)
			await aim(at)
			check("%s, well beside the pot at %s: not the pot" % [what, at], f.over != pot, [f.job, f.over])
			for h in c.hands:
				k.release(h)


## a traveler waits behind the pot, out of reach: a full bowl meant for them doesn't go back into it
func _for_a_guest() -> void:
	var n := g.call_one()
	var t: Traveler = g.who[n]
	for i in 900:
		await wait(0.1)
		if t.state == "waiting":
			break
	var b := k.make("bowl", k.new_id(), Transform3D(Basis(), c.head + Vector3.DOWN * 0.4))
	await own(b)
	l.brews[b.id].add({water = 250.0, broth = 100.0, meat = 60.0}, 70.0)
	var at := t.global_transform * t.puppet.joint("chest")
	var way := (Vector3(pot.global_position.x - at.x, 0, pot.global_position.z - at.z)).normalized()
	var was := pot.top
	pot.top = Vector3(at.x, was.y, at.z) + way * 1.5
	await wait(0.3)
	for h in c.hands:
		k.release(h)
	c.stride = Stride.new()
	c.place = Vector2(pot.global_position.x, pot.global_position.z) + Vector2(way.x, way.z) * 1.1
	await own(b)
	for i in 40:
		f.look_to(t.global_transform * t.puppet.joint("chest") + Vector3.UP * 0.05)
		await get_tree().process_frame
	check("a full bowl is for the traveler behind the pot", t.state == "waiting" and g.wants(t, b) and f.job != "pour", [t.state, g.wants(t, b), f.job, f.over])
	check("and the pot is on that line", not f._hung_near().is_empty() or f._for_guest(c.camera.project_ray_origin(f.at), c.camera.project_ray_normal(f.at)))
	await aim()
	check("looking into the soup it is poured back", f.job == "pour" and f.over == pot, [f.job, f.over])
	pot.top = was
