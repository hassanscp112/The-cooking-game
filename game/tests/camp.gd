extends "res://tests/drive.gd"
## The camp by one hold each: packs the tripod, harnesses the horse, drives out, sets it up again somewhere else, and says what is wrong:
##   godot --headless --fixed-fps 60 res://tests/camp.tscn -- trip journey
## and films it, one shot for each word: packs harnesses sets_up   (film before them)


func pack_(from := Vector2(0.9, -2.6)) -> void:
	await turn_(true)
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(c.place)
	await secs(0.2)
	var secs_ := await hold(leg_(), func() -> bool: return t.loaded())
	check("tripod and pot are on the cart in one hold", secs_ > 0.0 and secs_ < 8.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", smooth(), fastest)
	await secs(0.4)
	check("the hands are empty and at rest", f.hand().held == null and f.other().held == null and f.state == FlatHands.FREE, how())


func harness_() -> void:
	await turn_(true)
	var n := 0
	while not t.ready_for_it() and n < 30 * fps():
		n += 1
		await get_tree().process_frame
	check("the horse is there", t.ready_for_it(), "%.1f s later" % (n / fps()))
	var secs_ := await hold((t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * signf(from_cart(c.head).z)), func() -> bool: return t.hitched and t.reins)
	check("harnessed in one hold", secs_ > 0.0 and secs_ < 6.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", smooth(), fastest)
	await secs(0.5)


func trip() -> void:
	c.place = Vector2(0.9, -3.4)
	await secs(0.3)
	check("over the fire nothing says pack", true)
	await see(t.pot.global_position + Vector3.UP * 0.2)
	await secs(0.1)
	check("looking into the pot one cooks", job_() not in ["a_travel_pack.gd", "a_travel_set_up.gd"], job_())
	await pack_()
	await harness_()
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.45, t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	check("I sit on the bench and can go", t.seats.get(1, -1) == 0 and t.ready_to_go(), [t.seats, t.holds_us()])
	await follow([Vector2(8.6, 3.0), Vector2(8.4, 7.0)], false, 2.0)
	await keys(0, 0, 2.5)
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.2)
	check("down again", t.seats.is_empty(), t.seats)
	await sets_up_()


## how much room horses and carts have round the camp, from above: # none, + less than a hand, . enough
func room_map() -> void:
	t._around(Vector2(-3, 6))
	for z in range(-6, 17):
		var row := ""
		for x in range(-24, 25):
			var r := t.coach.room(Vector2(x * 0.5, z))
			var e := Coachman.land(Vector2(x * 0.5, z))
			row += "." if r > 0.1 else "+" if r > -0.05 else "#" if e < 0.1 else "o"
		print("%4d %s" % [z, row])
	for z in range(0, 34):
		var row := ""
		for x in range(-52, 14):
			var r := t.coach.room(Vector2(x * 0.25, z * 0.5))
			row += "." if r > 0.1 else "+" if r > 0.0 else "#" if Coachman.land(Vector2(x * 0.25, z * 0.5)) < 0.0 else "o"
		print("F%5.1f %s" % [z * 0.5, row])
	var c_ := Clearing.camp()
	for q: Array in c_.circles:
		if q[0] > -10.0 and q[0] < 5.0 and q[1] > 2.0 and q[1] < 16.0:
			print("CIRCLE ", q, " ground ", Clearing.high(Vector2(q[0], q[1])))
	for q: Dictionary in c_.bars:
		if q.a[0] > -10.0 and q.a[0] < 5.0 and q.a[2] > 2.0 and q.a[2] < 16.0:
			print("BAR ", q)
	print("others ", t.coach.others)
	print("tables ", t.coach.tables.map(func(q: Table) -> Array: return [q.at, q.half]))
	var e := k.get_node("Evening")
	print("spots ", e.gifts.slots)
	for n: Node3D in get_tree().root.find_children("*", "StaticBody3D", true, false):
		var q := n.global_position
		if q.x > -9.0 and q.x < -2.5 and q.z > 3.0 and q.z < 9.0:
			print(n.get_path(), " ", q)


## The kitchen stands already and stays at home: one rides out with the storage cart alone, and comes back.   KITCHEN=1 ... -- alone journey
func alone() -> void:
	check("the kitchen stands", t.train.there() and not t.train.two() and t.home(), [t.train.there(), t._pose.origin, t._pose.basis.x])
	await pack_()
	check("it is still one cart", t.train.many() == 1 and not t.train.two())
	await harness_()
	check("and the second horse stays where it is", not t.train._here and t.train._calls == 0 and t.train.horse().position.distance_to(KitchenComes.STALL) < 0.6, t.train.horse().position)
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.45 * signf(from_cart(c.head).z), t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	check("I sit on the bench and can go", t.seats.get(1, -1) == 0 and t.ready_to_go(), [t.seats, t.holds_us()])
	await out_by_keys(float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 8.0)
	await keys(0, 0, 2.5)
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.2)
	if t._free_place().is_finite():
		await go_to(0.6, -2.4, t.spot() + Vector3.UP, [Vector2(4.6, -2.2)] if from_cart(c.head).z > 0.0 else [])
		await sets_up_()
		await secs(0.5)
		await pack_(c.place)
	await _gone(Vector2(-5.0, 5.5), Vector2(0, -1))           # back again, as one comes in from the road
	await rolls_in_()
	check("the kitchen is as it was", t.train.there() and not t.train.two() and t.train.cart().high == 1.0 and k.tables[0].at == Vector2.ZERO, [t.train.cart().high, k.tables[0].at])


## Out of the camp as somebody at the keys would: straight on until the horse is past the logs, then to the left until it looks along the road, then straight on
func out_by_keys(turn: float) -> void:
	var n := 0
	var stood := 0
	var backs := 0
	var at_ := func() -> Vector2: return t.way.at(t.s + Travel.HORSE)
	while n < 30 * fps() and at_.call().x < 6.0:
		n += 1
		var h: Vector2 = at_.call()
		var a := t.way.dir(t.s + Travel.HORSE).angle()
		f.walk = Vector2(-1.0 if h.y > turn and a > 0.10 else 0.0, -1)
		await get_tree().process_frame
		_mind()
		stood = stood + 1 if absf(t.v) < 0.1 else 0
		if n % 60 == 0:
			print("   ", what(), " looks %.0f" % rad_to_deg(a), " free %.1f" % t.coach.free, " avoids" if t.coach.avoids else "")
		if stood > 60:                                        # one came too late round the corner
			backs += 1
			await frames(3)
			check("where it can't go on the keys show the way back", t.stuck() and main.hud._way == "drive_back" and main.hud._aim_new, [t._stuck, main.hud._way, main.hud._aim_new])
			if backs > 2:
				break
			await keys(0, 1, 2.6)
			stood = 0
			turn -= 1.5                                         # and turns sooner
	f.walk = Vector2.ZERO
	check("out of the camp by the keys, turning at %.1f" % turn, at_.call().x >= 6.0, [at_.call(), n / fps(), backs])


func sets_up_() -> void:
	await turn_(false)
	check("there is a place for the tripod", t._free_place().is_finite(), [t._free_place(), t._pose.affine_inverse() * t.spot()])
	print("cook ", c.place, " cart ", t._pose.origin, " way ", t._pose.basis.x, " poles ", t.poles.global_position)
	var at_ := t.poles.global_transform * Vector3(0, 1.1, 0) if t.home() else t.spot() + Vector3.UP
	if not t.home():
		check("and one sees its outline", (t._outlines[["poles", "stand"]] as Node3D).visible, t.packing)
	var secs_ := await hold(at_, func() -> bool: return t.stands() and t.pot.where == "chain")
	check("tripod and pot stand in one hold", secs_ > 0.0 and secs_ < 9.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", smooth(), fastest)
	await secs(1.0)


## Let go on the way, and go on
func lets_go() -> void:
	await turn_(true)
	c.place = Vector2(0.9, -2.6)
	await secs(0.3)
	await hold(leg_(), func() -> bool: return f._job and f._job.get("_do") == TripodJob.BRING and f._job.get("_st") > 0.5)
	await secs(1.2)
	check("the pot stands on the ground", t.pot.where == "" and t.pot.holders.is_empty() and t.pot.global_position.y < 0.2 and t.pot.global_basis.y.y > 0.98, [t.pot.global_transform, how()])
	await secs(1.0)
	var secs_ := await hold(t.pot.global_transform * Vector3(0, 0.3, 0), func() -> bool: return f._job and f._job.get("_do") == TripodJob.BRING and f._job.get("_it") == t.poles and f._job.get("_st") > 0.4)
	check("on it goes", secs_ > 0.0 and t.pot.where == "cart", how())
	await secs(1.2)
	check("the poles lie on the ground", t.poles.where == "" and t.poles.holders.is_empty() and t.poles.global_position.y < 0.3 and absf(t.poles.global_basis.y.y) < 0.2, [t.poles.global_transform, how()])
	secs_ = await hold(t.poles.global_transform * Vector3(0, 1.0, 0), func() -> bool: return t.loaded())
	check("and then they are packed", secs_ > 0.0, [secs_, how()])


## short presses: one for each knock
func presses() -> void:
	await turn_(true)
	c.place = Vector2(0.9, -2.6)
	await secs(0.3)
	await see(leg_())
	await press(6.0)
	check("a short press: the pot", t.pot.where == "cart" and t.poles.where == "stand", how())
	await see(leg_())
	await press(6.0)
	check("another one: the poles", t.loaded(), how())


func home_() -> void:
	await presses()
	await turn_(false)
	await see(t.poles.global_transform * Vector3(0, 1.1, 0))
	await frames(3)
	why_()
	await sets_up_()
	check("over the fire again", t.home() and t.poles.global_position.distance_to(Clearing.FIRE) < 0.05, t.poles.global_position)


func harness_only() -> void:
	t.poles.lay("cart")
	t.pot.hang("cart")
	t._ever = true
	c.place = Vector2(-0.21, -1.69)
	await harness_()


func why() -> void:
	await turn_(false)
	t.poles.lay("cart")
	t.pot.hang("cart")
	t._ever = true
	c.place = Vector2(-0.21, -1.69)
	await secs(0.5)
	await see(t.poles.global_transform * Vector3(0, 1.1, 0))
	await frames(3)
	why_()


func why_() -> void:
	var j: EasyJob = null
	for x in f._either:
		if x.get_script().resource_path.ends_with("a_travel_set_up.gd"):
			j = x
	print("fits ", j.fits_place(null, f._hit), " means ", j.means(f._hit), " it ", j._it, " choose ", j._choose(t), " part ", j.part(), " near ", j._near_enough(), " job ", job_(), " state ", f.state, " other ", f.other().held, " off ", Travel.off(f, t.poles.global_transform * Vector3(0, 0.2, 0), t.poles.global_transform * Vector3(0, 2.1, 0)), " hit ", f._hit.get("position"), " head ", c.head)


# ------------------------------------------------------------ films

## with the ring and the row of small pictures, as one sees it when playing
func roll(on: bool) -> void:
	main.hud.visible = cam == null or not cam.current
	super(on)


## through your own eyes: pack, harness
func film_pack() -> void:
	await turn_(true)
	c.place = Vector2(1.6, -3.0)
	await see(leg_(), 0.8)
	roll(true)
	await secs(0.6)
	await pack_()
	await secs(0.3)
	await harness_()
	await secs(0.8)
	roll(false)


## all in one: pack, harness, up onto the bench, out by the gate
func film_start() -> void:
	await turn_(true)
	c.place = Vector2(1.6, -3.0)
	await see(leg_(), 0.8)
	roll(true)
	await secs(0.6)
	await hold(leg_(), func() -> bool: return t.loaded())
	await secs(0.2)
	await go_to(3.2, 1.75, Vector3(6.0, 1.2, 0.0))
	while not t.ready_for_it():
		await get_tree().process_frame
	await hold((t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * signf(from_cart(c.head).z)), func() -> bool: return t.hitched and t.reins)
	await secs(0.2)
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.45, t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(1.2)
	var out := [Vector2(8.6, 3.0), Vector2(8.4, 7.0), Vector2(8.2, 11.0)]
	for p: Array in Clearing.camp().road:
		if p[0] > 8.5 and p[0] < 18.0 and (out[-1] as Vector2).distance_to(Vector2(p[0], p[1])) > 3.0:
			out.append(Vector2(p[0], p[1]))
	await follow(out, false, 2.0)
	var g: Vector2 = VillageLand._gate
	print("GATE ", what(), " in %.1f s" % await follow([g - VillageLand._out * 4.0, g, g + VillageLand._out * 5.0], false))
	roll(false)


## off the road and over the land at a gallop, a stop where one likes, and the camp stands there
func film_free() -> void:
	await at_place(Vector2(36.0, 49.6), Vector2(1.0, 0.25))
	await secs(3.4)
	roll(true)
	await secs(0.3)
	print("FREE %.1f s " % await follow([Vector2(44, 49), Vector2(50, 43)], false), what())
	print("FREE %.1f s " % await follow([Vector2(55, 38), Vector2(61, 29), Vector2(66, 20), Vector2(71, 13)], true, 4.0), what())
	await keys(0, 0, 0.3)
	while t.v > 0.8:
		await keys(0, 1, 0.05)
	while t.v != 0.0:
		await keys(0, 0, 0.05)
	await secs(0.3)
	await see(t.spot() + Vector3.UP, 0.9)                    # one gets off to where one looks
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.0)
	await sets_up_()
	await secs(0.5)
	roll(false)


## over the bridge, and at a gallop up to the green
func film_street() -> void:
	await at_place(Vector2(38.0, 50.0), Vector2(1.0, 0.1))
	await secs(3.4)
	roll(true)
	await secs(0.2)
	var l := lane(24.0, 172.0)
	print("STREET %.1f s " % await follow(l.filter(func(p: Vector2) -> bool: return p.x > 44.0 and p.x < 70.0), false), what())
	print("STREET %.1f s " % await follow(l.filter(func(p: Vector2) -> bool: return p.x > 70.0 and p.x < 108.0), true, 5.0), what())
	print("STREET %.1f s " % await follow(l.filter(func(p: Vector2) -> bool: return p.x > 108.0 and p.x < 141.0), false), what())
	await keys(0, 0, 1.6)
	roll(false)


## the same from beside it
func film_pack_side() -> void:
	c.place = Vector2(1.6, -3.0)
	await see(leg_(), 0.8)
	_outside()
	cam.look_at_from_position(Vector3(-4.6, 2.3, -4.6), Vector3(-0.4, 0.8, -2.2))
	roll(true)
	await secs(0.4)
	await pack_()
	cam.look_at_from_position(Vector3(6.4, 1.9, 3.4), Vector3(2.9, 0.9, 0.0))
	await harness_()
	await secs(0.6)
	roll(false)


## A trip and back: packs, drives a few metres out, turns and comes back, and rolls it in from there
func back() -> void:
	await _gone(Vector2(8.6, 3.0), Vector2(0.25, 0.97))
	await rolls_in_()


func _gone(at: Vector2, dir: Vector2) -> void:
	t.poles.lay("cart")
	t.pot.hang("cart")
	t._ever = true
	await at_place(at, dir)
	await secs(0.6)
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.5)
	await turn_(false)


func rolls_in_() -> void:
	await turn_(false)
	var n := 0
	while t.rolls.plan == null and not t.rolls.none and n < 600:
		n += 1
		await get_tree().process_frame
	check("there is a way home", t.rolls.plan != null, [n, t.rolls.plan.long() if t.rolls.plan else 0.0, t._pose.origin])
	if t.rolls.plan == null:
		return
	var secs_ := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 16.0)
	check("the cart is home in one hold", secs_ > 0.0, [snappedf(secs_, 0.1), how(), t.rolls.l, t.rolls.on])
	check("and nothing jumped", smooth(), fastest)
	await secs(1.0)
	check("it stands exactly where it stood", t.cart.global_transform.is_equal_approx(t.base()) and t.shaft == 0.0, [t.cart.global_transform, t.base(), t.shaft])
	n = 0
	while t._calls != 0 and n < 900:
		n += 1
		await get_tree().process_frame
	check("the horse is in its place", t.horse.position.distance_to(Places.at("horse").origin) < 0.05 and not t.harnessed(), [n, t.horse.position])
	await secs(0.5)
	await go_to(1.0, -1.7, t.poles.global_transform * Vector3(0, 1.1, 0))      # (its horse may have pushed you aside on its way)
	await sets_up_()
	check("over the fire again", t.home() and t.stands() and t.pot.where == "chain", how())


func back_all() -> void:
	for at: Array in [[Vector2(6.5, 1.5), Vector2(-1.0, -0.2)], [Vector2(7.0, 6.0), Vector2(-0.6, -0.8)], [Vector2(-5.6, -5.6), Vector2(0.3, 0.9)], [Vector2(5.0, -0.2), Vector2(1, 0)]]:
		await _gone(at[0], at[1])
		var n := 0
		while t.rolls.plan == null and not t.rolls.none and n < 600:
			n += 1
			await get_tree().process_frame
		if t.rolls.plan == null:
			check("there is a way home from %s" % at[0], false, t.coach.room(at[0]))
			continue
		var long := t.rolls.plan.long()
		print("SITS ", c.sits.is_valid(), " seats ", t.seats, " free ", f.state, " moving ", Travel.moving, " gait ", t.gait, " held ", f.hand().held, f.other().held)
		var secs_ := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 20.0)
		check("home from %s" % at[0], secs_ > 0.0, [snappedf(secs_, 0.1), snappedf(long, 0.1), n, how()])
		check("and nothing jumped", smooth(), fastest)
		n = 0
		while t._calls != 0 and n < 1200:
			n += 1
			await get_tree().process_frame
		check("the horse is in its place", t.horse.position.distance_to(Places.at("horse").origin) < 0.05, [n, t.horse.position])


## Only a few metres out, and in again: the shortest way home there is.   KITCHEN=1 for the storage cart's place
func short_way() -> void:
	await pack_()
	await harness_()
	await see(t.seat_at(0).origin)
	await go_to(2.62, 1.45 * signf(from_cart(c.head).z), t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	await keys(0, -1, 2.0)
	await keys(0, 0, 1.5)
	f.hop = true
	await frames(2)
	f.hop = false
	await secs(1.2)
	print("SHORT ", what())
	await rolls_in_()


## Which ways home there are when the kitchen stands: only looked for, not gone.   KITCHEN=1 ... -- ways_home journey
func ways_home() -> void:
	for at: Array in [[Vector2(-5.1, 7.6), Vector2(0, -1)], [Vector2(-5.0, 5.5), Vector2(0, -1)], [Vector2(-4.6, 3.5), Vector2(0.2, -1)], [Vector2(-5.6, 3.5), Vector2(0, 1)], [Vector2(-5.6, 7.0), Vector2(0, 1)],
			[Vector2(-1.0, 3.0), Vector2(-1, 0)], [Vector2(3.0, 3.0), Vector2(-1, 0)], [Vector2(-9.5, 3.8), Vector2(1, 0)], [Vector2(-3.0, -5.0), Vector2(-1, 0)], [Vector2(-5.0, 12.6), Vector2(-1, 0)], [Vector2(-5.2, 10.5), Vector2(-0.4, -1)]]:
		await _gone(at[0], at[1])
		var n := 0
		while t.rolls.plan == null and not t.rolls.none and n < 900:
			n += 1
			await get_tree().process_frame
		var s_ := t.rolls._seeks
		print("HOME from %s to %s: %s, %.1f m, %d frames, room %.2f, away %.1f" % [at[0], at[1], "yes" if t.rolls.plan else "NO", s_.long() if s_ and s_.found else -1.0, n, t.coach.room(at[0]), (at[0] as Vector2).distance_to(Vector2(t.base().origin.x, t.base().origin.z))])


func film_back() -> void:
	await _gone(Vector2(8.6, 3.0), Vector2(0.25, 0.97))
	while t.rolls.plan == null:
		await get_tree().process_frame
	await see(t.base() * Vector3(0, 0.8, 0), 0.8)
	roll(true)
	await secs(0.6)
	await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 16.0)
	await secs(0.4)
	await see(t.spot() + Vector3.UP, 0.6)
	await hold(t.poles.global_transform * Vector3(0, 1.1, 0), func() -> bool: return t.stands() and t.pot.where == "chain")
	await secs(0.8)
	roll(false)


## Ready to go, and then you change your mind: the horse is let out again, and harnessed again. And home again with everything still on the cart you can go
## out once more
func changes_mind() -> void:
	await pack_()
	await harness_()
	var tip := func() -> Vector3: return (t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * signf(from_cart(c.head).z))
	await turn_(false)
	await see(tip.call())
	await secs(0.2)
	check("it can be let out again", job_() == "a_travel_undo.gd", [job_(), how()])
	var out := await hold(tip.call(), func() -> bool: return not t.hitched, 5.0)
	check("let out in one short hold", out > 0.0 and out < 3.0, [out, t.hitched, t.reins])
	await secs(1.0)
	await harness_()
	await _gone(Vector2(7.0, 6.0), Vector2(-0.6, -0.8))
	var n := 0
	while t.rolls.plan == null and n < 600:
		n += 1
		await get_tree().process_frame
	await turn_(false)
	var home := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 20.0)
	check("home", home > 0.0, home)
	await secs(9.0)
	check("all is still on the cart", t.loaded() and t.home() and not t.harnessed(), how())
	await go_to(OpenCart.HALF.x + 3.0, -2.2, tip.call())
	await see(tip.call())
	await secs(0.2)
	print("AGAIN ", job_(), " ", what(), " calls ", t._calls)
	await turn_(true)
	var again := await hold(tip.call(), func() -> bool: return t._calls == 1 or t.harnessed(), 3.0)
	check("and the horse comes again as soon as the sign says ROAD", again >= 0.0 and again < 0.5, [again, t.wanted, t.packing])
	check("a friend may let it out, too, when all is ready", t._may_hitch(2, false) == t.hitched)
	await harness_()
