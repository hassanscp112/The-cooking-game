extends Node
## The pond, the way a player does it:   godot --headless --fixed-fps 60 res://fishing/tests/run.tscn
## Only some of it:   ... run.tscn -- _casts _by_finger

var main := Main.new()
var k: Kitchen
var f: FlatHands
var c: Cook
var pond: Fishing
var steps := []                  # what the pond has told since the last look: [what, its numbers]
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	c = k.my_cook()
	pond = k.get_node("Fishing")
	pond.step.connect(func(what: String, a: Array) -> void: steps.append([what, a]))
	await wait(0.8)
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a != "-v")
	for t: Callable in [_stands, _casts, _bites, _too_late, _too_hard, _into_the_bucket, _to_the_ground, _slaps, _by_finger, _old_one_alone, _giant_alone, _on_the_grass, _dragged, _hurled, _wading, _kettle, _giant_by_finger, _snatch, _bait, _out_of_a_stick, _hoods, _late, _waiting]:
		if only and String(t.get_method()) not in only:
			continue
		print("-- ", t.get_method())
		await _clean()
		await t.call()
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


## empty hands, all rods in their forks, no fish about
func _clean() -> void:
	main.touch.forget()
	main.touch.used = false
	f.grip = false
	f.walk = Vector2.ZERO
	await wait(0.5)
	for h in c.hands:
		if h.held:
			k.release(h)
	await wait(0.2)
	for o in k.items.duplicate():
		if o is Giant:
			o.gone()
		if o is Catch or o is Animal and o.kind == "mangar" or o.kind in ["hazel_stick", "used_hood", "used_helmet", "used_cauldron"]:
			for l: Variant in o.limbs if o is Animal else []:
				if is_instance_valid(l):
					k.vanish(l)
			k.vanish(o)
	for r in pond.rods:
		k.go_home(r)
	for s in pond.shoal.fish:                                # nobody bites who isn't asked to
		s.shy = 1000.0
		s.mode = Shoal.ROAM
	await wait(0.8)
	steps.clear()


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func told(what: String) -> int:
	return steps.filter(func(s: Array) -> bool: return s[0] == what).size()


# ------------------------------------------------------------ what a hand does

func click() -> void:
	f.grip = true
	for i in 4:
		await get_tree().process_frame
	f.grip = false
	await get_tree().process_frame


func drag(x: float, y: float, s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		f.drag += Vector2(x, y) * dt / s


func look_at(p: Vector3) -> void:
	for i in 3:
		f.look_to(p)
		await get_tree().process_frame
	await wait(0.4)


func rod_in_hand(i := 0) -> FishingRod:
	var r := pond.rods[i]
	c.place = Vector2(r.global_position.x + 0.7, r.global_position.z)
	c.stride = Stride.new()
	c.stride.feet = Clearing.high(c.place)
	await wait(0.1)
	f._spot = Vector3.INF
	f._start_take(r)
	await wait(1.0)
	return r


func on_the_jetty(back := 0.4) -> void:
	var j := pond._jetty()
	c.place = j.to - j.way * back
	c.stride = Stride.new()
	c.stride.feet = Clearing.high(c.place)
	c.yaw = atan2(-j.way.x, -j.way.y)
	c.pitch = -0.24
	await wait(0.3)


func cast(much := 0.36) -> void:
	f.grip = true
	await drag(0, 0.42, 0.35)
	await drag(0, -much, 0.10)
	f.grip = false
	await wait(1.6)


## a fish of this size comes to the hood; how long until it bites
func comes(r: FishingRod, size: int, most := 30.0) -> float:
	r.bait = ["bread", "green", "dough", "cooked", "fish", "fish"][size]
	for s in pond.shoal.fish:
		if s.size == size:
			s.at = Vector2(r.float_at.x - 1.0, r.float_at.z - 0.8)
			s.shy = 0.0
			break
	var t := 0.0
	while t < most and r.bite <= 0.0:
		await get_tree().process_frame
		for s in pond.shoal.fish:
			if s.size != size:
				s.shy = 1000.0
		t += get_process_delta_time()
	return t


## pulls, lets go, pulls again, until it is out or gone
func land(r: FishingRod, most := 40.0) -> float:
	var t := 0.0
	while t < most and r.state == FishingRod.FISH:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		f.grip = fmod(t, 1.7) < 1.15 and r.slip < 0.6
		if f.grip:
			f.drag.y += dt * 0.7
	f.grip = false
	return t


## such a fish hangs on the line of the rod in your hands
func hangs(r: FishingRod, size: int) -> Catch:
	r.fish_at = r.line.end
	pond.tell("lift", [r.id, k.new_id(), size, r.line.at[FishLine.N - 1], Vector3.ZERO])
	await wait(1.8)
	return r.catch


# ------------------------------------------------------------ and what comes of it

func _stands() -> void:
	var r: FishingRod = await rod_in_hand()
	check("both hands take the rod", c.hands[0].held == r and c.hands[1].held == r or c.hands[0].held == r, [c.hands[0].held, c.hands[1].held])
	c.place = Vector2(r.home.origin.x + 0.8, r.home.origin.z + 0.6)
	await look_at(r.home * Vector3(0, 0, -0.35))
	check("at its stand it can be put back", f.job == "put", f.job)
	await click()
	await wait(1.0)
	check("and leans there again", c.hands[0].held == null and r.shelved and r.global_position.distance_to(r.home.origin) < 0.02, r.global_position.distance_to(r.home.origin))
	await rod_in_hand()
	c.place = Vector2(-9.0, -1.0)
	c.yaw = -PI * 0.5
	c.pitch = -0.7
	await wait(0.5)
	check("on dry land one lets go of it", f.job == "put", f.job)
	await click()
	await wait(5.0)
	check("it lies there on the ground", c.hands[0].held == null and Item.near_ground(r.global_position, 0.2) and not Item.near_ground(r.global_position, -0.05), r.global_position)
	r._lost = 1000.0                                         # forgotten there
	await wait(0.5)
	check("and it finds its way home", c.hands[0].held == null and r.global_position.distance_to(r.home.origin) < 0.3, r.global_position)


func _casts() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	check("over the water it is for casting", f.job == "cast", f.job)
	await click()
	await wait(0.5)
	check("a click throws nothing", r.state == FishingRod.AIR, r.state)
	await cast(0.20)
	var near := r.float_at.distance_to(c.head)
	check("back and a soft flick: the hood lies on the water", r.state == FishingRod.WATER, r.state)
	f.grip = true
	await drag(0, 0.9, 1.6)
	f.grip = false
	await wait(1.5)
	check("a long pull brings it back", r.state == FishingRod.AIR, r.state)
	await cast(0.75)
	check("a hard one goes further", r.state == FishingRod.WATER and r.float_at.distance_to(c.head) > near + 0.4, [near, r.float_at.distance_to(c.head)])
	check("where water is", pond.water_at(r.float_at) > -INF, r.float_at)


func _bites() -> void:
	for size: int in [0, 1, 2, 4]:
		await _clean()
		var r: FishingRod = await rod_in_hand()
		await on_the_jetty()
		await cast()
		var t: float = await comes(r, size)
		check("size %d comes and bites" % size, r.bite > 0.0, t)
		f.grip = true
		await drag(0, 0.35, 0.12)
		check("a pull in time and the hood sits", r.state == FishingRod.FISH, r.state)
		t = await land(r)
		check("pull, let go, pull: it is out after a while", told("lift") == 1 and t > [1.0, 3.0, 6.0, 0.0, 12.0][size] and t < 40.0, [told("lift"), t])
		await wait(1.0)
		var it: Catch = k.items.filter(func(o: Item) -> bool: return o is Catch)[0]
		check("the right fish, under its hood", it.kind == Shoal.SIZES[size] and it.hood.visible, it.kind)


func _too_late() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	await cast()
	await comes(r, 0)
	await wait(3.0)
	check("whoever waits too long has fed a fish", r.state != FishingRod.FISH and told("hook") == 0 and told("eaten") >= 1, steps.map(func(s: Array) -> String: return s[0]))


func _too_hard() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	await cast()
	await comes(r, 2)
	f.grip = true
	await drag(0, 0.35, 0.12)
	check("a big one is on it", r.state == FishingRod.FISH and pond.shoal.size_of(r.number) == 2, steps.map(func(s: Array) -> String: return s[0]))
	var t := 0.0
	while t < 25.0 and r.state == FishingRod.FISH:
		await get_tree().process_frame
		t += get_process_delta_time()
		f.drag.y += get_process_delta_time() * 1.2
	f.grip = false
	check("whoever only holds on gets no big one", told("lift") == 0, [t, told("lose"), r.fresh, r.slip])


func _into_the_bucket() -> void:
	var pail: Item = k.thing(Fishing.FIRST + 9)
	var r: FishingRod = await rod_in_hand()
	c.place = Vector2(pail.global_position.x - 1.3, pail.global_position.z - 1.2)
	var it: Catch = await hangs(r, 1)
	check("it hangs on the line", r.state == FishingRod.UP and it != null, r.state)
	await look_at(pail.global_position + Vector3.UP * 0.2)
	await wait(1.6)
	check("over a bucket one can drop it", f.job == "drop", f.job)
	var by := INF
	var t := 0.0
	while t < 4.0 and by > 0.3:                              # it swings over and gets calm there
		await wait(0.2)
		t += 0.2
		by = Vector2(it.global_position.x - pail.global_position.x, it.global_position.z - pail.global_position.z).length()
	check("it waits right above it", by < 0.45 and it.global_position.y > pail.global_position.y, [by, it.global_position.y - pail.global_position.y, t])
	await click()
	await wait(1.6)
	check("a click and it is in", it.pail == pail and r.state == FishingRod.AIR, [it.pail, r.state])
	await wait(12.0)
	check("there it stays, alive", is_instance_valid(it) and it.pail == pail, "")
	check("and nobody cooks it", not it.card.get("food", false), "")


func _to_the_ground() -> void:
	var r: FishingRod = await rod_in_hand()
	c.place = Vector2(-15.2, -2.2)
	var it: Catch = await hangs(r, 1)
	await look_at(Vector3(-14.0, Clearing.high(Vector2(-14.0, -1.6)), -1.6))
	await click()
	await wait(1.2)
	check("a click on the ground lets it down there", r.state == FishingRod.AIR and is_instance_valid(it) and it.inside == null, r.state)
	var pail := k.thing(6909)
	pail.global_position = Vector3(-9.0, Clearing.high(Vector2(-9.0, -3.0)) + 0.05, -3.0)      # or it sometimes hops into that, which counts as caught
	var t := 0.0
	var ways := ""
	while is_instance_valid(it) and t < 40.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if fmod(t, 4.0) < 0.017:
			ways += " %.1v" % it.global_position
	check("left alone it hops back into the pond", told("swam") == 1, [t, ways])
	k.go_home(pail)


func _slaps() -> void:
	var it: Catch = k.make("catch_big", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0, -0.4, -0.6)))
	it.fishing = pond
	it.set_boss(k.me())
	c.place = Vector2(-9.0, -1.0)
	var mate := k.add_cook(77, 1, "Friend")
	f._start_take(it)
	await wait(1.0)
	var ahead := c.facing() * Vector3(0, 0, -1.0)
	mate.place = c.place + Vector2(ahead.x, ahead.z)
	mate.head = Vector3(mate.place.x, c.head.y, mate.place.y)
	await look_at(mate.head + Vector3.DOWN * 0.2)
	check("a fish in the hand and a friend before you", f.job == "slap", f.job)
	f.grip = true
	await drag(0.1, 0, 0.15)
	await drag(-0.6, 0, 0.2)
	f.grip = false
	await wait(0.6)
	check("slap", told("slap") == 1, told("slap"))
	check("a carp only pushes", mate._sits <= 0.0, mate._sits)
	k.vanish(it)
	it = k.make("catch_grand", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0, -0.4, -0.6)))
	it.fishing = pond
	it.set_boss(k.me())
	it.life = 0.1
	f._start_take(it)
	await wait(1.0)
	mate.place = c.place + Vector2(ahead.x, ahead.z)
	mate.head = Vector3(mate.place.x, c.head.y, mate.place.y)
	await look_at(mate.head + Vector3.DOWN * 0.2)
	f.grip = true
	await drag(0.1, 0, 0.15)
	await drag(-0.6, 0, 0.2)
	f.grip = false
	await wait(0.2)
	check("and with the big one they land on their backside", told("slap") == 2 and mate._sits > 0.0, [told("slap"), mate._sits])
	k.drop_cook(77)


func _old_one_alone() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	pond.tell("bait", [pond.bowl.id, "cooked", BaitBowl.MOST, Color.WHITE])
	await cast()
	await comes(r, 3)
	f.grip = true
	await drag(0, 0.35, 0.12)
	check("the old one can be hooked", r.state == FishingRod.FISH, r.state)
	var t := await land(r, 110.0)
	check("alone it takes a good while", told("lift") == 1 and t > 25.0, [t, r.fresh, told("lose")])


func _giant_alone() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty(0.8)
	pond.tell("bait", [pond.bowl.id, "fish", BaitBowl.MOST, Color.WHITE])
	await cast()
	await comes(r, 5)
	f.grip = true
	await drag(0, 0.35, 0.12)
	check("the giant can be hooked", r.state == FishingRod.FISH and pond.shoal.size_of(r.number) == Shoal.GIANT, r.state)
	var t := await land(r, 170.0)
	check("one alone gets it out, with patience", told("lift") == 1 and t > 40.0, [t, r.fresh, told("lose")])
	await wait(3.0)
	var g := giant()
	check("it flies over the head and lies on the land", g != null and pond.water_at(g.global_position) == -INF and g.global_position.y > -1.0, g.global_position if g else null)


func giant() -> Giant:
	for o in k.items:
		if o is Giant:
			return o
	return null


## it lies on the grass by the pond, this lively, and you stand beside it, `along` metres from its middle, `far` away
func lies(life: float, along: float, far := 0.85) -> Giant:
	var at := Vector2(-14.4, -1.3)
	var g: Giant = k.make("catch_giant", k.new_id(), Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.BACK, PI / 2), Vector3(at.x, k.floor_at(at, -INF) + 0.12, at.y)))
	g.fishing = pond
	g.set_boss(k.me())
	g.make_ends([k.new_id(), k.new_id()])
	g.life = life
	g._next = 3.0
	await wait(0.3)
	await beside(g, along, far)
	return g


func beside(g: Giant, along: float, far := 0.85) -> void:
	var z := Vector2(g.global_basis.z.x, g.global_basis.z.z).normalized()
	var p := g.global_transform * Vector3(0, 0, along)
	c.place = Vector2(p.x, p.z) + Vector2(-z.y, z.x) * far
	c.stride = Stride.new()
	c.stride.feet = Clearing.high(c.place)
	await wait(0.1)
	await look_at(p)


func _on_the_grass() -> void:
	var g: Giant = await lies(1.0, -0.2, 0.45)
	var t := 0.0
	while t < 14.0 and c._sits <= 0.0:
		await wait(0.1)
		t += 0.1
	check("whoever stands beside it lands on their backside", c._sits > 0.0, [t, told("flop")])
	await wait(3.0)
	var was := g.life
	check("and every flop makes it a little more tired", was < 1.0, was)
	g.life = 0.6
	g._next = 2.5
	while c._sits > 0.0:                                      # it may have thrown you over once more
		await wait(0.1)
	g._next = 2.5
	await beside(g, -0.2)
	check("with empty hands one can lie down on it", f.job == "hold", f.job)
	f.grip = true
	await wait(1.2)
	check("then it lies under you", g.lying.has(c.peer) and c.head.y - c.stride.feet < 1.0, [g.lying, c.head.y - c.stride.feet])
	t = 0.0
	while t < 40.0 and not g.calm():
		await wait(0.1)
		t += 0.1
		if not g.lying.has(c.peer) and c._sits <= 0.0:           # thrown off: once more
			f.grip = false
			await wait(0.3)
			await beside(g, -0.2)
			f.grip = true
	f.grip = false
	await wait(0.4)
	check("until it has had enough", g.calm() and g.lying.is_empty(), [t, g.life, g.lying])
	check("and it never got back into the water", is_instance_valid(g), "")


func _dragged() -> void:
	var g: Giant = await lies(0.1, 0.45)
	check("a calm one is taken by its tail", f.job == "take", f.job)
	await click()
	await wait(1.6)
	check("with both hands", c.hands[0].held is GiantEnd and c.hands[1].held == c.hands[0].held and g.hauled(), c.hands[0].held)
	var from := g.global_position
	c.yaw = 1.9
	f.walk = Vector2(0, 1)
	await wait(2.5)
	f.walk = Vector2.ZERO
	await wait(0.4)
	var went := Vector2(g.global_position.x - from.x, g.global_position.z - from.z).length()
	check("it comes along over the ground", went > 1.2 and g.global_position.y < Clearing.high(Vector2(g.global_position.x, g.global_position.z)) + 0.7, [went, g.global_position])
	check("as long as it always was", absf(g.ends[0].global_position.distance_to(g.ends[1].global_position) - Giant.LONG) < 0.02, g.ends[0].global_position.distance_to(g.ends[1].global_position))
	check("one can put it down", f.job == "put", f.job)
	await click()
	await wait(1.5)
	check("and there it lies", not g.hauled() and g.global_position.y < Clearing.high(Vector2(g.global_position.x, g.global_position.z)) + 0.35, g.global_position)


## the throwing button: the big one goes a few metres and lies there, the giant only slips out of the hands
func _hurled() -> void:
	c.place = Vector2(-3.0, 8.6)                             # along the road: no tree in its way
	await wait(0.2)
	var it: Catch = k.make("catch_grand", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0, -0.4, -0.6)))
	it.fishing = pond
	it.set_boss(k.me())
	it.life = 0.0
	f._start_take(it)
	await wait(1.2)
	await look_at(Vector3(c.place.x + 6.0, c.head.y - 0.2, c.place.y))      # dry all the way: in water it would swim off
	var from := it.global_position
	f.hurl = true
	await wait(0.5)
	check("the arm waits, drawn back", c.hands[f.lead].held == it and f.state == FlatHands.HURL, f.state)
	f.hurl = false
	var high := 0.0
	var far := 0.0                                           # to where it comes down. On the stones of the road it slides on
	for i in 25:
		await wait(0.1)
		high = maxf(high, it.global_position.y - from.y)
		if far == 0.0 and it.global_position.y - Clearing.high(Vector2(it.global_position.x, it.global_position.z)) < 0.40:
			far = Vector2(it.global_position.x - from.x, it.global_position.z - from.z).length()
	check("the big one flies a few metres", it.holders.is_empty() and far > 1.8 and far < 6.5, [far, high, from, it.global_position])
	check("and lies on the ground", it.global_position.y < Clearing.high(Vector2(it.global_position.x, it.global_position.z)) + 0.3, it.global_position)
	k.vanish(it)
	var g: Giant = await lies(0.0, 0.45)
	await click()
	await wait(1.6)
	check("the giant is in the hands", g.hauled(), "")
	from = g.global_position
	f.hurl = true
	await wait(0.5)
	f.hurl = false
	high = 0.0
	for i in 20:
		await wait(0.1)
		high = maxf(high, g.global_position.y - from.y)
	far = Vector2(g.global_position.x - from.x, g.global_position.z - from.z).length()
	check("nobody throws two metres of fish, it only slips down", not g.hauled() and far < 0.6 and high < 0.4, [far, high])


## cooks may walk through the pond now: the giant comes along, and what is pulled out from there still lands on dry ground
func _wading() -> void:
	var deep := Vector2(-22.0, 1.0)
	c.place = deep
	await wait(0.6)
	check("a cook stands in the pond up to the waist", Clearing.wet(c.place, c.stride.feet) > 0.4 and c.place.distance_to(deep) < 0.3, [c.place, Clearing.wet(c.place, c.stride.feet)])
	for from: Vector2 in [deep, Vector2(-30.0, -4.0), Vector2(-18.5, 1.2)]:
		var p := pond.landing(Vector3(from.x - 1.5, -0.6, from.y), from)
		check("from there it still comes down on dry ground", pond.water_at(p) == -INF and p.y > Clearing.high(Vector2(p.x, p.z)) + 0.1, [from, p])
	var s: Shoal.Swimmer = pond.shoal.fish[0]
	s.at = c.place + Vector2(0.8, 0.3)
	s.mode = Shoal.ROAM
	f.walk = Vector2(0, 1)
	await wait(1.0)
	f.walk = Vector2.ZERO
	await wait(1.0)
	check("and the fish keep away from one who wades", s.at.distance_to(c.place) > 1.6, s.at.distance_to(c.place))
	var g: Giant = await lies(0.1, 0.45)
	await click()
	await wait(1.6)
	check("one has its tail", c.hands[0].held is GiantEnd, c.hands[0].held)
	c.place = Vector2(-20.0, 0.5)
	for e in g.ends:
		e._was = Vector2.INF
	g._trails = Vector3(-18.6, 0.1, 0.2)
	c.yaw = -PI * 0.5
	f.walk = Vector2(0, 1)
	await wait(1.6)
	f.walk = Vector2.ZERO
	await wait(0.4)
	check("it is pulled through the water", c.place.x < -21.0 and Clearing.wet(c.place, c.stride.feet) > 0.4, c.place)
	var kettle := g.ends[0].global_position
	check("and swims behind, not under it", absf(kettle.y - pond.level) < 0.35, [kettle, pond.level])
	check("as long as ever", absf(g.ends[0].global_position.distance_to(g.ends[1].global_position) - Giant.LONG) < 0.02, "")
	f.hurl = true
	await wait(0.5)
	f.hurl = false
	await wait(0.6)
	check("the throwing button lets go of it, and nobody throws two metres of fish", c.hands[0].held == null and c.hands[1].held == null, c.hands[0].held)
	await wait(2.0)
	check("left in the water, it is gone", giant() == null, giant())


func _kettle() -> void:
	var g: Giant = await lies(0.1, -0.95)
	check("at the kettle one pulls", f.job == "pull", f.job)
	f.grip = true
	await wait(0.6)
	for i in 5:
		if told("unhood") == 0:
			await drag(0.0, 0.26, 0.3)
			await wait(0.3)
	f.grip = false
	await wait(2.5)
	var clean := k.items.filter(func(o: Item) -> bool: return o is Animal and o.kind == "mangar")
	check("plop, and it is off", told("unhood") == 1 and giant() == null and k.items.any(func(o: Item) -> bool: return o.kind == "used_cauldron"), told("unhood"))
	if Animals.at(k) == null:
		check("it came apart by itself", k.items.any(func(o: Item) -> bool: return o.kind == "mangar_tail"))
		return
	check("what is left is for the spit and the cleaver", clean.size() == 1 and clean[0].left_on() == 4, clean.size())
	if clean.is_empty():
		return
	var it: Animal = clean[0]
	it.shelve(false)
	it.global_position.y += 0.3
	await wait(4.0)
	check("it lies still on the ground, and stays there", it.linear_velocity.length() < 0.1 and it.global_position.distance_to(g_at) < 1.5 and it.global_position.y > Clearing.high(Vector2(it.global_position.x, it.global_position.z)) - 0.1, [it.global_position, it.linear_velocity])
	c.place = Vector2(it.global_position.x, it.global_position.z) + Vector2(0.4, 0.8)
	await wait(0.2)
	await look_at(it.global_transform * Vector3(0, 0, 0.0))
	await click()
	await wait(1.4)
	check("both hands carry it", c.hands[0].held == it and c.hands[1].held == it, [c.hands[0].held, f.job])


const g_at := Vector3(-14.4, 0.2, -1.3)


func _giant_by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var s := main.view.size
	var mid := s * 0.5
	var g: Giant = await lies(0.6, -0.2)
	g._next = 4.0
	_finger(0, mid, 1)
	await wait(1.3)
	check("a finger that stays on it lies down on it", g.lying.has(c.peer), [g.lying, f.job])
	_finger(0, mid, -1)
	await wait(0.6)
	check("lifted, and one gets up", g.lying.is_empty(), g.lying)
	g.life = 0.1
	await beside(g, -0.95)
	_finger(0, mid, 1)
	await wait(0.6)
	var at := mid
	for i in 6:
		if told("unhood") == 0:
			await _slide(0, at, at + Vector2(0, s.y * 0.24), 0.3)
			at += Vector2(0, s.y * 0.24)
			if at.y > s.y * 0.8:
				_finger(0, at, -1)
				await wait(0.05)
				at = mid
				_finger(0, at, 1)
				await wait(0.05)
	_finger(0, at, -1)
	await wait(0.5)
	check("and pulls the kettle off by finger", told("unhood") == 1, told("tugs"))
	main.hud.touch = false
	main.hud.cooking(true)


func _snatch() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty(0.8)
	await cast()
	await comes(r, 1)
	f.grip = true
	await drag(0, 0.35, 0.12)
	f.grip = false
	pond.shoal.greed = 1.0
	for s in pond.shoal.fish:
		if s.size == Shoal.GIANT:
			s.at = Vector2(r.fish_at.x - 2.5, r.fish_at.z)
			s.mode = Shoal.ROAM
			s.shy = 0.0
	await wait(3.0)
	pond.shoal.greed = 0.4
	check("something very big takes the little one from the line", told("snatch") == 1 and r.state == FishingRod.FISH and pond.shoal.size_of(r.number) == Shoal.GIANT, [told("snatch"), r.state])


func _bait() -> void:
	var b := pond.bowl
	b.put("", 0, Color.WHITE)
	c.place = Vector2(b.global_position.x + 0.5, b.global_position.z + 0.5)
	await wait(0.2)
	var it := k.make("mushroom", k.new_id(), Transform3D(Basis(), c.head + c.facing() * Vector3(0.2, -0.4, -0.5)))
	it.set_boss(k.me())
	f._spot = Vector3.INF
	f._start_take(it)
	await wait(0.8)
	await look_at(b.global_position + Vector3.UP * 0.05)
	check("with food over the bowl", f.job == "bait", f.job)
	await click()
	await wait(2.5)
	check("it is crumbs in there", b.left == BaitBowl.MOST and b.group == "green" and k.thing(it.id if is_instance_valid(it) else -1) == null, [b.left, b.group])
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	r.bait = ""
	var was := b.left
	await cast()
	check("a new hood takes a pinch by itself", r.bait == "green" and b.left == was - 1, [r.state, r.bait, b.left, was])


func _out_of_a_stick() -> void:
	var r := pond.rods[3]
	r.make(-1.0)
	var back := r.home.basis.y * Vector3(1, 0, 1)
	c.place = Vector2(r.home.origin.x, r.home.origin.z) + Vector2(back.x, back.z).normalized() * 0.95
	var one := k.make("hazel_stick", k.new_id(), Transform3D(c.facing(), c.head + c.facing() * Vector3(0.2, -0.5, -0.5)))
	one.set_boss(k.me())
	await wait(0.1)
	f._spot = Vector3.INF
	f._start_take(one)
	await wait(1.0)
	await look_at(r.home * Vector3(0, 0, -0.3))
	check("a stick fits the empty fork", f.job == "stand", f.job)
	await click()
	await wait(1.0)
	check("there it stands", told("stick") == 1 and r.wound >= 0.0 and r.wound < 1.0, r.wound)
	await look_at(r.home * Vector3(0, 0, -0.9))
	check("and wants a line", f.job == "wind", f.job)
	f.grip = true
	var t := 0.0
	while r.wound < 1.0 and t < 12.0:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		f.drag += Vector2(cos(t * 7.0), sin(t * 7.0)) * dt * 0.6
	f.grip = false
	await wait(0.5)
	check("a few circles and it is a rod", r.wound >= 1.0 and r.own_made, [r.wound, t])


func _hoods() -> void:
	var it: Catch = k.make("catch_middle", k.new_id(), Transform3D(Basis(), Vector3(-0.2, 1.15, -0.15)))
	it.fishing = pond
	it.set_boss(k.me())
	if not it.opens():
		print("      the seafood part is not here: no hood comes off")
		return
	it.life = 0.05                                           # it has hopped about enough, so it lies still
	c.place = Vector2(0.0, -1.2)
	await wait(1.2)
	await look_at(it.global_transform * Vector3(0, 0, -it.long * 0.35))
	check("at the counter the hood comes off", f.job == "unhood", f.job)
	f.grip = true
	await wait(0.4)
	for i in 3:
		await drag(0.07, 0.22, 0.5)
		await wait(0.2)
	f.grip = false
	await wait(1.0)
	check("a clean fish is left", told("unhood") == 1 and k.items.any(func(o: Item) -> bool: return o.kind == "bunni"), steps.map(func(s: Array) -> String: return s[0]))


## a friend who comes late: everything as it is, out of the bytes
func _late() -> void:
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	await cast()
	var b: Variant = pond.pack()
	var had := [r.state, r.bait, pond.bowl.left if "left" in pond.bowl else 0]
	pond.unpack(b)
	await wait(0.1)
	check("a late friend sees the same", [r.state, r.bait, pond.bowl.left if "left" in pond.bowl else 0] == had, [had, r.state])


# ------------------------------------------------------------ fingers

## how long one waits for a bite, quietly, two rods side by side, 40 times each bait
func _waiting() -> void:
	pond.set_process(false)
	var sum := []
	for bait: String in ["", "bread", "green", "dough", "cooked", "fish"]:
		var waits := []
		var who := [0, 0, 0, 0, 0, 0]
		for many: int in [1, 2]:
			var mine := pond.rods.slice(0, many)
			for turn in 20:
				for s in pond.shoal.fish:                          # wherever they are by now
					s.at = pond.shoal._spot(s.size)
					s.goal = pond.shoal._spot(s.size)
					s.mode = Shoal.ROAM
					s.shy = 0.0
					s.rod = -1
				var got := {}
				for r in mine:
					r.set_physics_process(false)
					r.set_process(false)
					r.state = FishingRod.WATER
					r.bait = bait
					r.lonely = 0.0
					r.float_at = Vector3(-26.4, -0.5, -3.3 - 0.9 * r.id + 0.9 * Fishing.FIRST)
					pond.shoal.scare(Vector2(r.float_at.x, r.float_at.z), 0.9)
				var t := 0.0
				while t < 120.0 and got.size() < many:
					t += 0.05
					pond.shoal.think(0.05)
					for s in pond.shoal.fish:
						if s.mode == Shoal.BITE and s.rod >= 0 and not got.has(s.rod):
							got[s.rod] = t
							who[s.size] += 1
							pond.shoal._leave(s, true)
				for r in mine:
					waits.append(got.get(r.id, 120.0))
					r.state = FishingRod.AIR
					r.set_physics_process(true)
					r.set_process(true)
				await get_tree().process_frame
		waits.sort()
		sum.append("%s: half %.0f s, nine of ten %.0f s, most %.0f s, who %s" % [bait, waits[waits.size() / 2], waits[waits.size() * 9 / 10], waits[-1], who])
		check("with %s in the hood nobody waits for ages" % (bait if bait else "nothing"), waits[waits.size() / 2] < (18.0 if bait else 22.0) and waits[waits.size() * 9 / 10] < 34.0, sum[-1])
	pond.set_process(true)


func _finger(i: int, p: Vector2, down: int) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down > 0
	main.touch._unhandled_input(e)


func _slide(i: int, from: Vector2, to: Vector2, s: float) -> void:
	var n := maxi(1, int(s * 60))
	for j in n:
		var e := InputEventScreenDrag.new()
		e.index = i
		e.position = from.lerp(to, (j + 1.0) / n)
		e.relative = (to - from) / n
		main.touch._unhandled_input(e)
		await get_tree().process_frame


func _by_finger() -> void:
	main.hud.touch = true
	main.hud.cooking(true)
	var s := main.view.size
	var r: FishingRod = await rod_in_hand()
	await on_the_jetty()
	var mid := s * Vector2(0.6, 0.45)
	var yaw := c.yaw
	_finger(0, mid, 1)
	await _slide(0, mid, mid + Vector2(-s.y * 0.2, 0), 0.3)
	_finger(0, mid, -1)
	await wait(0.3)
	check("with a rod in the hands a finger still looks around", absf(wrapf(c.yaw - yaw, -PI, PI)) > 0.3 and r.state == FishingRod.AIR, c.yaw - yaw)
	await on_the_jetty()
	_finger(0, mid, 1)
	await _slide(0, mid, mid + Vector2(0, s.y * 0.42), 0.35)
	await _slide(0, mid + Vector2(0, s.y * 0.42), mid + Vector2(0, s.y * 0.05), 0.10)
	_finger(0, mid, -1)
	await wait(1.6)
	check("down and a flick up casts", r.state == FishingRod.WATER, r.state)
	yaw = c.yaw
	_finger(0, mid, 1)
	await _slide(0, mid, mid + Vector2(s.y * 0.15, 0), 0.3)
	_finger(0, mid, -1)
	check("one can look around while waiting", absf(wrapf(c.yaw - yaw, -PI, PI)) > 0.2 and r.state == FishingRod.WATER, c.yaw - yaw)
	await wait(0.2)
	var t: float = await comes(r, 0)
	_finger(0, mid, 1)
	await _slide(0, mid, mid + Vector2(0, s.y * 0.35), 0.15)
	check("a quick pull hooks it", r.state == FishingRod.FISH, [t, r.state])
	t = 0.0
	var at := mid + Vector2(0, s.y * 0.35)
	while t < 25.0 and r.state == FishingRod.FISH:
		_finger(0, at, -1)
		await wait(0.4)
		at = mid
		_finger(0, at, 1)
		await _slide(0, at, at + Vector2(0, s.y * 0.45), 0.8)
		at += Vector2(0, s.y * 0.45)
		t += 1.2
	_finger(0, at, -1)
	check("and brings it out", told("lift") == 1, [t, told("lose")])
	await wait(1.8)
	var pail: Item = k.thing(Fishing.FIRST + 9)
	c.place = Vector2(pail.global_position.x - 1.3, pail.global_position.z - 1.2)
	await look_at(pail.global_position + Vector3.UP * 0.2)
	var on := c.camera.unproject_position(pail.global_position + Vector3.UP * 0.2) / Vector2(main.view.view.size) * s
	_finger(0, on, 1)
	await wait(0.08)
	_finger(0, on, -1)
	await wait(1.8)
	check("a tap on the bucket and it is in", r.state == FishingRod.AIR and told("in") == 1, [r.state, told("in")])
	main.hud.touch = false
	main.hud.cooking(true)
