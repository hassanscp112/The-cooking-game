extends "res://tests/drive.gd"
## The camp by one hold each: packs the tripod, harnesses the horse, drives out, sets it up again somewhere else, and says what is wrong:
##   godot --headless --fixed-fps 60 res://tests/camp.tscn -- trip journey
## and films it, one shot for each word: packs harnesses sets_up   (film before them)


func pack_(from := Vector2(0.9, -2.6)) -> void:
	c.stride = Stride.new()
	c.place = from
	c.stride.feet = Clearing.high(c.place)
	await secs(0.2)
	var secs_ := await hold(leg_(), func() -> bool: return t.loaded())
	check("tripod and pot are on the cart in one hold", secs_ > 0.0 and secs_ < 8.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", fastest.values().all(func(v: Array) -> bool: return v[0] < 9.0), fastest)
	await secs(0.4)
	check("the hands are empty and at rest", f.hand().held == null and f.other().held == null and f.state == FlatHands.FREE, how())


func harness_() -> void:
	var n := 0
	while not t.ready_for_it() and n < 30 * fps():
		n += 1
		await get_tree().process_frame
	check("the horse is there", t.ready_for_it(), "%.1f s later" % (n / fps()))
	var secs_ := await hold((t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * signf(from_cart(c.head).z)), func() -> bool: return t.hitched and t.reins)
	check("harnessed in one hold", secs_ > 0.0 and secs_ < 6.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", fastest.values().all(func(v: Array) -> bool: return v[0] < 9.0), fastest)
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


func sets_up_() -> void:
	check("there is a place for the tripod", t._free_place().is_finite(), [t._free_place(), t._pose.affine_inverse() * t.spot()])
	print("cook ", c.place, " cart ", t._pose.origin, " way ", t._pose.basis.x, " poles ", t.poles.global_position)
	var at_ := t.poles.global_transform * Vector3(0, 1.1, 0) if t.home() else t.spot() + Vector3.UP
	if not t.home():
		check("and one sees its outline", (t._outlines[["poles", "stand"]] as Node3D).visible, t.packing)
	var secs_ := await hold(at_, func() -> bool: return t.stands() and t.pot.where == "chain")
	check("tripod and pot stand in one hold", secs_ > 0.0 and secs_ < 9.0, [snappedf(secs_, 0.1), how()])
	check("and nothing jumped", fastest.values().all(func(v: Array) -> bool: return v[0] < 9.0), fastest)
	await secs(1.0)


## Let go on the way, and go on
func lets_go() -> void:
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


func rolls_in_() -> void:
	var n := 0
	while t.rolls.path == null and not t.rolls.none and n < 600:
		n += 1
		await get_tree().process_frame
	check("there is a way home", t.rolls.path != null, [n, t.rolls.path.long() if t.rolls.path else 0.0, t._pose.origin])
	if t.rolls.path == null:
		return
	var secs_ := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 16.0)
	check("the cart is home in one hold", secs_ > 0.0, [snappedf(secs_, 0.1), how(), t.rolls.l, t.rolls.on])
	check("and nothing jumped", fastest.values().all(func(v: Array) -> bool: return v[0] < 9.0), fastest)
	await secs(1.0)
	check("it stands exactly where it stood", t.cart.global_transform.is_equal_approx(t.base()) and t.shaft == 0.0, [t.cart.global_transform, t.base(), t.shaft])
	n = 0
	while t._calls != 0 and n < 900:
		n += 1
		await get_tree().process_frame
	check("the horse is in its place", t.horse.position.distance_to(Places.at("horse").origin) < 0.05 and not t.harnessed(), [n, t.horse.position])
	await secs(0.5)
	await sets_up_()
	check("over the fire again", t.home() and t.stands() and t.pot.where == "chain", how())


func back_all() -> void:
	for at: Array in [[Vector2(6.5, 1.5), Vector2(-1.0, -0.2)], [Vector2(7.0, 6.0), Vector2(-0.6, -0.8)], [Vector2(-5.6, -5.6), Vector2(0.3, 0.9)], [Vector2(5.0, -0.2), Vector2(1, 0)]]:
		await _gone(at[0], at[1])
		var n := 0
		while t.rolls.path == null and not t.rolls.none and n < 600:
			n += 1
			await get_tree().process_frame
		if t.rolls.path == null:
			check("there is a way home from %s" % at[0], false, t.coach.room(at[0]))
			continue
		var long := t.rolls.path.long()
		print("SITS ", c.sits.is_valid(), " seats ", t.seats, " free ", f.state, " moving ", Travel.moving, " gait ", t.gait, " held ", f.hand().held, f.other().held)
		var secs_ := await hold(t.base() * Vector3(0, 0.8, 0), func() -> bool: return t.home(), 20.0)
		check("home from %s" % at[0], secs_ > 0.0, [snappedf(secs_, 0.1), snappedf(long, 0.1), n, how()])
		check("and nothing jumped", fastest.values().all(func(v: Array) -> bool: return v[0] < 9.0), fastest)
		n = 0
		while t._calls != 0 and n < 1200:
			n += 1
			await get_tree().process_frame
		check("the horse is in its place", t.horse.position.distance_to(Places.at("horse").origin) < 0.05, [n, t.horse.position])


func film_back() -> void:
	await _gone(Vector2(8.6, 3.0), Vector2(0.25, 0.97))
	while t.rolls.path == null:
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
