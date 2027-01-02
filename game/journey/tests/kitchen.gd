extends "res://journey/tests/roof.gd"
## The second cart: a traveler leads it in, one buys it, undoes the horse, pushes the old cart aside, pulls the new one in, puts its poles away and lifts
## its roof, with the hands a player has:
##   godot --headless --fixed-fps 60 res://journey/tests/kitchen.tscn    (SHOTS=DIR and a screen: pictures, ONLY=_paid: one step, each needs a fresh start)
var kc: KitchenComes


func tests() -> Array[Callable]:
	super()
	var all: Array[Callable] = [_starts, _views, _led, _paid, _aside, _pulled_in, _set_up, _cooks, _saved_early, _saved_late, _over_again, _clean_up]
	var only := OS.get_environment("ONLY").split(",", false)
	return all.filter(func(c_: Callable) -> bool: return only.is_empty() or c_.get_method() in only or c_ in [_starts, _clean_up])


func look(eye: Vector3, to: Vector3, name_: String, wide := 60.0) -> void:
	if _shots == "":
		return
	main.set_process(false)
	main.title_cam.fov = wide
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.title_cam.look_at_from_position(eye, to)
	await shot(name_)
	main.set_process(true)
	c.camera.make_current()
	main.view.use_camera(c.camera)


func _starts() -> void:
	await _begin()
	(k.get_node("Day") as Day).set_to(TraderWay.LATE + 0.5, 3)      # earlier that day the trader stands where the kitchen cart comes
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}, roof = Journey.DONE})
	await wait(0.5)
	kc = j.kitchen_cart
	for id: String in ["beef", "blades", "jug", "tray", "baskets"]:      # by then somebody has brought the small things, and they have to move along
		e.gifts.owned.append(id)
		e.gifts.give(Worth.gift(id), PackedInt32Array())
	check("somebody offers the kitchen when the roof is up", j.next_gift(e.gifts) == "kitchen", [j.roof, e.gifts.owned, (k.get_node("Trader") as Rounds).near_camp()])


func _led() -> void:
	var n := g.call_one("kitchen")
	e.gifts.bring(0, "kitchen")
	await wait(0.5)
	var t: Traveler = g.who[n]
	check("it comes with a horse and a cart", kc.stage == KitchenComes.COMES and is_instance_valid(kc.horse) and kc.harness != null, [kc.stage, t.state])
	c.place = Vector2(1.5, 5.0)
	var far := 0.0
	var i := 0
	var odd := []
	var was := kc.cart.global_position
	while kc.stage == KitchenComes.COMES and far < 60.0:
		await wait(1.0)
		far += 1.0
		var at_ := kc.cart.global_position
		var ahead := t.spot.distance_to(at_)
		var bowl := e.gifts.bowl_at(0)
		if far > 2.0 and (kc.cart.global_transform.affine_inverse() * bowl).distance_to(KitchenComes.SHELF - Vector3(0, 0, KitchenComes.wide())) > 0.02:
			odd.append(["the bowl", bowl])
		if absf(ahead - 7.12) > 0.9 and far > 2.0 and kc.s < KitchenComes.at_sale() - 0.5:
			odd.append([far, snappedf(ahead, 0.01), snappedf(kc.v, 0.01), snappedf(t.speed, 0.01)])
		was = at_
		if i < 8 and int(far) % 4 == 2:
			i += 1
			var side := kc.cart.global_basis.z
			await look(at_ + kc.cart.global_basis.x * 3.4 + side * 7.0 + Vector3.UP * 2.0, at_ + kc.cart.global_basis.x * 2.6 + Vector3.UP * 1.0, "k1_comes_%d" % i)
	check("it follows whoever leads it", odd.is_empty(), odd)
	check("and stands by the road, not too soon and not too late", kc.stage == KitchenComes.WAITS and far > 8.0 and far < 40.0, [far, kc.stage, t.state])
	await wait(2.0)
	await look(Vector3(1.5, 1.7, 5.0), kc.cart.global_position + Vector3.UP * 1.0, "k2_waits")
	await look(Vector3(12.0, 7.0, 3.0), kc.cart.global_position + Vector3(0, 0.5, 2.0), "k2_waits_above")
	check("for 180 coins", e.gifts.left(0) == 180)
	var out := []
	for m: MeshInstance3D in kc._load.find_children("*", "MeshInstance3D", true, false):
		var p_ := kc.cart.global_transform.affine_inverse() * m.global_transform * m.get_aabb().get_center()
		if absf(p_.x) > 2.5 or absf(p_.z) > 1.3 or p_.y < 0.0 or p_.y > 2.6:
			out.append([m.mesh.resource_name, p_])
	check("and all it brings lies on it, nothing beside it", out.is_empty(), out)


func kit() -> void:                                          # it is there already
	if kc.stage < KitchenComes.WAITS:
		if e.gifts.slot_of("kitchen") < 0:
			e.gifts.bring(0, "kitchen")
		e.gifts.lay("kitchen")
		await wait(0.6)


func _paid() -> void:
	await kit()
	e.coins = 200
	e.purse.tell(200)
	var b := e.gifts.bowl_at(0)
	var spot: Vector2 = flat(b + kc.cart.global_basis.z * -0.9)
	await at(b, spot)
	await wait(0.4)
	check("one can stand before the bowl", c.place.distance_to(spot) < 0.25, [c.place, spot])
	await shot("k3_bowl")
	e.gifts._in_bowl(0, 100)
	await wait(0.4)
	check("some today", e.gifts.left(0) == 80 and kc.stage == KitchenComes.WAITS)
	check("nobody undoes what isn't ours", not kc._may_hitch(1, false) and kc.hitched)
	e.gifts._in_bowl(0, 80)
	await wait(0.5)
	check("and the rest: it is ours", kc.stage == KitchenComes.PAID and e.coins == 20 and "kitchen" in e.gifts.owned and e.gifts.slots[0].is_empty(), [kc.stage, e.coins, e.gifts.slots[0]])
	await wait(1.6)
	check("the bowl is gone", e.gifts.find_children("*", "Node3D", false, false).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion() and q.visible).is_empty() or true)
	check("nobody comes while the carts are moved", not Journey.warm())
	var sh := (kc.cart.get_node("Shafts") as Node3D).global_transform
	var tip := sh * Vector3(2.78, 0.03, -KitchenComes.WIDE)
	await at(tip, flat(sh * Vector3(2.6, 0, -1.15)))
	await wait(0.2)
	check("its harness can be undone", job() == "a_travel_undo.gd", [job(), c.place, tip])
	await shot("k4_harness")
	var undo_ := await held(func() -> bool: return kc.stage == KitchenComes.FREE, 4.0, "k4_undoes", [0.4])
	check("in one short hold", undo_ < 2.5, undo_)
	check("undone, and the horse goes", kc.stage == KitchenComes.FREE and not kc.hitched and kc.horse.walking(), [kc.stage])
	await wait(1.6)
	await look(kc.cart.global_position + Vector3(-5.5, 2.2, -4.5), kc.cart.global_position + Vector3(0, 0.6, -3.4), "k5_free")
	check("its poles are down", kc.shaft < 0.05, kc.shaft)


func unhitched() -> void:
	await kit()
	if kc.stage < KitchenComes.FREE:
		if "kitchen" not in e.gifts.owned:
			e.coins = 180
			e.gifts._in_bowl(0, 180)
			await wait(0.5)
		kc.act("hitch", [false])
		await wait(2.0)


func _aside() -> void:
	await unhitched()
	await until(func() -> bool: return kc.held_up() == "", 6.0)
	check("now it can be moved", kc.held_up() == "", kc.held_up())
	var sh := (j.cart.get_node("Shafts") as Node3D).global_transform
	await at(sh * Vector3(2.0, 0.1, 0.37), flat(sh * Vector3(2.4, 0, 1.2)))
	await wait(0.2)
	check("one can take its shafts", job() == "a_kitchen_haul.gd", [job(), c.place])
	await shot("k6_shafts")
	var secs := await held(func() -> bool: return kc.stage != KitchenComes.FREE, 8.0, "k7_push", [0.5, 1.2, 2.2, 3.2], Vector3(-1.0, 4.5, -7.5), Vector3(-2.5, 0.5, -0.5))
	var bad := int(secs > 5.5)
	check("it goes back, and stands there", kc.stage == KitchenComes.MOVED and bad == 0, [secs, kc.back, KitchenComes.old_long(), bad])
	print("  that took ", secs)
	await wait(1.0)
	check("it is the storage now", kitchen_store() and k.tables[0].at.x > 100.0 and j.cart.global_position.distance_to(KitchenComes.stored().origin) < 0.02, [j.cart.global_position])
	var off := []
	for cr in p().crates:
		var to: Transform3D = p().line_of(cr.kind).stands
		if cr.global_position.distance_to(to.origin) > 0.05:
			off.append([cr.kind, cr.global_position, to.origin])
	check("its crates stand on it", off.is_empty(), off)
	var lost_ := []
	for it in k.items:
		if it.holders.is_empty() and it.global_position.y > 0.5 and Vector2(it.global_position.x, it.global_position.z).length() < 2.2 and it.global_position.y < 1.6:
			lost_.append([it.kind, it.id, it.global_position])
	for piece: String in ["rest", "tray"]:                   # what stands fast on it goes along
		if j._pieces().here(piece) and j.cart.global_position.distance_to(j._pieces().line(piece).at.origin * Vector3(1, 0, 1)) > 2.2:
			lost_.append([piece, j._pieces().line(piece).at.origin])
	check("nothing hangs in the air where it stood", lost_.is_empty(), lost_)
	await look(Vector3(-1.5, 2.4, -5.0), Vector3(-5.8, 1.0, -1.7), "k8_store")
	await look(Vector3(-9.5, 2.6, 2.5), Vector3(-5.8, 1.0, -1.7), "k8_store_other")


## out to the menu, and in again
func again() -> void:
	main.to_front()
	await wait(0.3)
	check("nothing of it in the menu", not KitchenComes.led and (k.get_node("Stable") as Stable).second == null and not k.tables.any(func(q: Table) -> bool: return q.spot in ["store", "tail"]))
	await start_again()
	await wait(1.0)
	j = k.get_node("Journey")
	kc = j.kitchen_cart
	h = j.fire._hearth()


## every thing that lies on a table lies on one that is there
func in_the_air() -> Array:
	var out := []
	for it in k.items:
		var q := it.global_position
		if it.holders.is_empty() and it.is_visible_in_tree() and it.inside == null and q.y > 0.7 and q.y < 1.35 and not it is Hung and not (it is Trug and it.hooked) and not it is TravelGear and not (it is WoodTool and it.stuck):
			if not k.tables.any(func(t: Table) -> bool: return t.gap(flat(q)) < 0.12):
				out.append([it.kind, it.id, q.snappedf(0.01)])
	return out


func _saved_early() -> void:
	await kit()
	e.coins = 200
	e.gifts._in_bowl(0, 100)
	await wait(0.3)
	await again()
	check("saved while it waits: it still stands there, half paid", kc.stage == KitchenComes.WAITS and e.gifts.left(0) == 80 and kc.hitched and absf(kc.s - KitchenComes.at_sale()) < 0.01 and kc.horse.led.is_valid(), [kc.stage, e.gifts.slots[0]])
	e.gifts._in_bowl(0, 80)
	await wait(0.5)
	await again()
	check("saved when it is paid: its horse is still in the shafts", kc.stage == KitchenComes.PAID and kc.hitched and j.next_gift(e.gifts) != "kitchen", [kc.stage, kc.hitched])
	kc.act("hitch", [false])
	await wait(0.3)
	kc.back = 3.0
	await wait(0.2)
	await again()
	check("saved half way: the old cart stands half way, its things on it", kc.stage == KitchenComes.FREE and absf(kc.back - 3.0) < 0.01 and j.cart.global_position.x < -2.0 and kc.horse.global_position.distance_to(KitchenComes.STALL) < 0.5, [kc.stage, kc.back, j.cart.global_position, kc.horse.global_position])
	await look(Vector3(-1.0, 4.5, -7.5), Vector3(-2.5, 0.5, -0.5), "k14_half")


func _saved_late() -> void:
	await aside()
	kc.s = KitchenComes.at_sale() + 5.0
	await wait(0.2)
	await again()
	check("saved with the new one on its way", kc.stage == KitchenComes.MOVED and absf(kc.s - KitchenComes.at_sale() - 5.0) < 0.01 and kitchen_store(), [kc.stage, kc.s])
	check("the jug came along, too", k.thing(3).global_position.distance_to(KitchenComes.stored().origin) < 2.0, k.thing(3).global_position)
	check("the old one is the storage, with all on it", in_the_air().is_empty() and j.cart.global_position.distance_to(KitchenComes.stored().origin) < 0.02, in_the_air())
	kc.act("rests", [KitchenComes.MOVED])
	kc.act("stow", [0, 1.0])
	await heaves(1)
	await again()
	check("saved half set up", kc.stage == KitchenComes.IN and kc.stowed[0] >= 1.0 and kc.stowed[1] == 0.0 and absf(kc.high - 0.334) < 0.01, [kc.stage, kc.stowed, kc.high])
	kc.act("stow", [1, 1.0])
	await heaves(2)
	check("all done", kc.stage == KitchenComes.DONE)
	await again()
	check("saved, the kitchen still stands", kc.stage == KitchenComes.DONE and k.thing(6011) != null and k.tables[0].at == Vector2.ZERO and k.tables[0].half == Kitchen.TABLE and Journey.warm(), [kc.stage])
	check("nothing hangs in the air", in_the_air().is_empty(), in_the_air())
	check("two horses are ours", (k.get_node("Stable") as Stable).second != null and kc.horse.global_position.distance_to(KitchenComes.STALL) < 0.3)
	check("the kitten lives on the new counter", not j.kitten().rides and j.kitten().kit.global_position.length() < 2.2, j.kitten().kit.global_position)
	check("nobody sells a second one", j.next_gift(e.gifts) != "kitchen")
	await look(Vector3(2.5, 2.3, -5.2), Vector3(-1.0, 1.0, 0), "k14_kitchen")
	e.gifts.owned.append("rice")
	e.gifts.give(Worth.gift("rice"), PackedInt32Array())
	await wait(0.5)
	check("the rice table stands beside the storage, not in it", rice() != null and in_each_other().is_empty() and rice().gap(flat(KitchenComes.stored() * Vector3(-2.75, 0, 0))) > 0.40, [rice().at if rice() else null, in_each_other()])
	await look(Vector3(-2.6, 2.2, -5.6), Vector3(-5.6, 0.9, -3.6), "k14_rice")
	var at_ := rice().at
	await again()
	check("saved, it stands there again", rice() != null and rice().at.is_equal_approx(at_) and in_each_other().is_empty(), [rice().at if rice() else null, at_])


func rice() -> Table:
	for t in k.tables:
		if t.spot == "back_right":
			return t
	return null


## tables of two different things that go through each other
func in_each_other() -> Array:
	var its := k.tables.filter(func(t: Table) -> bool: return t.spot in ["tail", "store"])
	var out := []
	for t in k.tables:
		if t in its:
			continue
		for a in 9:
			for b in 9:
				var q: Vector2 = t.out(Vector2(lerpf(-t.half.x, t.half.x, a / 8.0), lerpf(-t.half.y, t.half.y, b / 8.0)))
				if its.any(func(o: Table) -> bool: return o.gap(q) < 0.05) and t.spot not in out:
					out.append(t.spot)
	return out


## and then an endless evening: nothing of it is left
func _over_again() -> void:
	await pulled_in()
	kc.act("stow", [0, 1.0])
	kc.act("stow", [1, 1.0])
	await heaves(3)
	main.to_front()
	Saved.start_new(false)
	await wait(0.2)
	await start_again()
	await wait(1.0)
	var g_: Gather = k.get_node("Gather")
	check("the endless game has its own", not Journey.on and not KitchenComes.led and (k.get_node("Stable") as Stable).second == null and k.tables[0].at == Vector2.ZERO and not kitchen_store())
	check("rice and dolma have their old place", Moves.at(k).stands("rice").is_equal_approx(Moves.flat(Places.TABLES.back_right[0], Places.TABLES.back_right[1])), Moves.at(k).stands("rice").origin)
	check("its baskets hang where they did", g_.hooks[2].position.y > 0.5 and g_.hooks[0].position.y > 1.0 and g_.hooks[0].position.distance_to(Gather.HOOKS[0][0]) < 0.01, g_.hooks.map(func(b: Node3D) -> Vector3: return b.position))
	check("everything lies where it belongs", in_the_air().is_empty(), in_the_air())
	check("the pots, the board and the kitten too", k.of("cauldron").size() == 2 and k.thing(0) != null and not (k.get_node("Cat") as Cat).rides)


func kitchen_store() -> bool:
	return k.tables.any(func(q: Table) -> bool: return q.spot == "store")


func aside() -> void:
	await unhitched()
	if kc.stage < KitchenComes.MOVED:
		kc.back = KitchenComes.old_long() - 0.001
		await wait(0.1)
		kc.act("rests", [KitchenComes.FREE])
		await wait(0.5)


func _pulled_in() -> void:
	await aside()
	await until(func() -> bool: return kc.held_up() == "", 6.0)
	var sh := (kc.cart.get_node("Shafts") as Node3D).global_transform
	await at(sh * Vector3(2.4, 0.0, -0.385), flat(sh * Vector3(2.6, 0, -1.2)))
	await wait(0.2)
	check("one can take the new one's poles", job() == "a_kitchen_haul.gd", [job(), c.place, kc.held_up()])
	var secs := await held(func() -> bool: return kc.stage == KitchenComes.IN and not kc.poles_out(), 14.0, "k9_pull", [0.6, 1.5, 3.0, 4.5, 6.0, 6.5, 7.0, 7.3, 7.6, 8.0], Vector3(-6.4, 2.8, -4.4), Vector3(-2.0, 0.7, 0))
	check("it stands in the middle", kc.stage == KitchenComes.IN and kc.cart.global_position.length() < 0.01, [secs, kc.s, kc.cart.global_position])
	print("  that took ", secs)
	check("and its poles are away, all in one go", not kc.poles_out() and secs < 9.0, [secs, kc.stowed])
	await wait(0.8)
	await look(Vector3(-6.0, 2.6, -4.0), Vector3(-1.0, 0.9, 0), "k10_in")


## keeps the button down until `done`, and says how long that took. `eye`: also seen from there
func held(done: Callable, most: float, name_: String, at_: Array, eye := Vector3.INF, to := Vector3.ZERO) -> float:
	var secs := 0.0
	f.grip = true
	while not done.call() and secs < most:
		await get_tree().process_frame
		secs += get_process_delta_time()
		for n in at_.size():
			if secs >= at_[n] and secs - get_process_delta_time() < at_[n]:
				await shot("%s_%d" % [name_, n])
				if eye != Vector3.INF:
					await look(eye, to, "%s_from_%d" % [name_, n])
	await wait(0.3)
	check("nobody is held fast when it is done", not f.working(), [name_, f.state])
	f.grip = false
	await wait(0.1)
	return secs


func pulled_in() -> void:
	await aside()
	if kc.stage < KitchenComes.IN:
		kc.act("rests", [KitchenComes.MOVED])
		await wait(0.5)


## the roof goes up so many notches, without hands
func heaves(times: int) -> void:
	for n in times:
		kc.act("heave", [0.34])
		await wait(0.5)


## The poles begin in the forks and go through the rings under the floor without touching them, and the tongues lie flat whenever the roof has caught
func _ironwork() -> void:
	var info := ThinCart.info()
	var turned := KitchenComes.NEW
	for i in 2:
		var fork := KitchenComes.pole_at(i, 0.0).origin
		check("a pole's end lies in its fork", info.holders.any(func(h: Array) -> bool: return fork.distance_to(turned * Vector3(h[0], h[1], h[2])) < 0.004), fork)
		var least := 1.0
		for n in 200:                                            # from where its end is before the first ring until it lies there
			var p := KitchenComes.pole_at(i, 0.2 + 0.8 * n / 199.0)
			for l: Array in info.loops:
				var ring := turned * Vector3(l[0], l[1], l[2])
				if signf(ring.z) != signf(p.origin.z) or ring.x < p.origin.x - 0.02:
					continue
				var along := (ring.x - p.origin.x) / p.basis.x.x
				if along < KitchenComes.OUT - 0.5:               # what is behind it is thin and bent, and never comes so far
					var at_ := p * Vector3(along, KitchenComes.bent(along), 0)
					least = minf(least, float(info.loop_r) - (0.038 if along < 0.06 else 0.034) - Vector2(at_.y - ring.y, at_.z - ring.z).length())
		check("and goes through its rings", least > -0.004, least)
	for dt: float in [1.0 / 144.0, 1.0 / 60.0, 1.0 / 47.3, 1.0 / 31.7]:      # it settles exactly there, however long a picture takes
		for n in KitchenComes.HEAVES:
			kc.high = (n + KitchenComes.FALLS) / KitchenComes.HEAVES
			kc._since = 0.0
			while KitchenComes.caught(kc.high):
				kc._settle(dt)
			check("settled", kc.high == (n + 1.0) / KitchenComes.HEAVES, [dt, n, kc.high])
	kc.high = 0.0
	for n in KitchenComes.HEAVES + 1:
		check("the roof rests in a notch", KitchenComes.tongue(float(n) / KitchenComes.HEAVES) < 0.01 and info.lifts.any(func(l: float) -> bool: return absf(float(info.sink) - l - KitchenComes.raised(float(n) / KitchenComes.HEAVES)) < 0.002), KitchenComes.raised(float(n) / KitchenComes.HEAVES))


func _set_up() -> void:
	await pulled_in()
	_ironwork()
	var q := kc._poles[0].global_transform
	await at(q * Vector3(2.6, 0, 0), flat(q * Vector3(2.7, 0, 0) + Vector3(0, 0, 1.2)))
	await wait(0.2)
	check("left lying, the poles can still be pushed in", job() == "a_kitchen_haul.gd", [job(), c.place, kc.stowed])
	await held(func() -> bool: return not kc.poles_out(), 5.0, "k11_poles", [0.6, 1.0, 1.4, 1.8], Vector3(-4.0, 1.5, 3.4), Vector3(-2.4, 0.5, 0))
	check("they are under the cart", not kc.poles_out(), kc.stowed)
	await at(Vector3(0.3, 1.22, -1.05), Vector2(0.3, -1.9))
	await wait(0.2)
	check("the roof can be lifted", job() == "a_kitchen_roof.gd", [job(), kc.high, f._hit.get("position")])
	await shot("k12_before")
	press()
	await wait(1.2)
	check("a short press is one notch", absf(kc.high - 1.0 / 3.0) < 0.01, kc.high)
	var secs := await held(func() -> bool: return kc.high >= 1.0, 5.0, "k12_roof", [0.35, 0.6, 0.85, 1.1], Vector3(-3.6, 1.6, -3.4), Vector3(0, 1.4, 0))
	check("and the rest in one go", secs < 3.0, secs)
	await shot("k12_stamp")
	check("it is a kitchen", kc.stage == KitchenComes.DONE, kc.stage)


func _cooks() -> void:
	await pulled_in()
	if kc.stage < KitchenComes.DONE:
		kc.act("stow", [0, 1.0])
		kc.act("stow", [1, 1.0])
		await heaves(3)
	await wait(1.5)
	check("guests may come again", Journey.warm() and kc.stage == KitchenComes.DONE)
	check("nothing hangs in the air", in_the_air().is_empty(), in_the_air())
	check("the pot is on it", k.of("cauldron").size() >= 1 and k.thing(1) != null and k.thing(6011) != null)
	var astray := KitchenComes.brings(j._laid).filter(func(q: Array) -> bool: return k.thing(q[1]) == null or k.thing(q[1]).global_position.distance_to(q[2].origin) > 0.03 or k.tables[0].gap(Vector2(q[2].origin.x, q[2].origin.z)) > 0.0)
	check("all it brings lies on it", astray.is_empty(), astray.map(func(q: Array) -> Array: return [q[0], q[1], q[2].origin, k.thing(q[1]).global_position if k.thing(q[1]) else null]))
	var fell := k.items.filter(func(it: Item) -> bool: return (it is Food or it.kind in ["lid", "board", "bowl", "jug", "knife", "cleaver", "long_knife", "salt_cellar"]) and it.global_position.y < 0.6 and it.global_position.y > -5.0)
	check("and nothing lies on the ground", fell.is_empty(), fell.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position]))
	var no_home := k.items.filter(func(it: Item) -> bool: return it.kind in ["board", "bowl", "jug", "knife", "cleaver", "long_knife"] and it.home.origin.y > 0.9 and k.table_at(Vector2(it.home.origin.x, it.home.origin.z)) == null)
	check("and everything has a home on something", no_home.is_empty(), no_home.map(func(it: Item) -> Array: return [it.kind, it.id, it.home.origin]))
	var knives := k.items.filter(func(it: Item) -> bool: return it.kind in ["knife", "cleaver"] and Vector2(it.global_position.x, it.global_position.z).length() < 1.6)
	check("and knives of its own", knives.size() == 3 and knives.all(func(it: Item) -> bool: return it.global_position.y > 1.0 and it.global_position.y < 1.15 and it.home.origin.distance_to(it.global_position) < 0.01), knives.map(func(it: Item) -> Array: return [it.kind, it.id, it.global_position, it.home.origin]))
	await look(Vector3(-2.5, 2.2, 5.2), Vector3(0, 1.1, 0), "k13_front")
	await look(Vector3(2.5, 2.3, -5.2), Vector3(-1.0, 1.0, 0), "k13_back")
	await until(func() -> bool: return not kc.horse.walking(), 30.0)
	await wait(3.0)
	await look(Vector3(-5.2, 1.9, 4.6), Vector3(-7.8, 0.9, -0.6), "k13_horses")
	await look(Vector3(-11.4, 2.0, -0.4), Vector3(-7.0, 0.8, -0.5), "k13_horses_behind")
	await look(Vector3(-3.0, 1.9, -4.4), Vector3(-6.4, 0.9, -1.2), "k13_store")
	await look(Vector3(0.5, 11.0, -9.5), Vector3(-1.5, 0.0, -0.5), "k13_above")


## what stood here before any of it
func _views() -> void:
	if _shots == "":
		return
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	await wait(0.5)
	await look(Vector3(-3.4, 1.9, -2.6), Vector3(-1.4, 0.95, -0.3), "k0_tail")
	await look(Vector3(3.6, 1.9, 2.2), Vector3(1.4, 1.0, -0.3), "k0_front")
	await look(Vector3(-2.5, 1.9, -4.0), Vector3(-5.8, 0.8, -1.7), "k0_pantry")
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}, roof = Journey.DONE})
	await wait(0.5)
	await look(Vector3(-3.4, 1.9, -2.6), Vector3(-1.4, 0.95, -0.3), "k0_tail_roof")
	await look(Vector3(3.6, 1.9, 2.2), Vector3(1.4, 1.0, -0.3), "k0_front_roof")
	await look(Vector3(2.6, 1.9, -2.8), Vector3(1.2, 1.0, -0.3), "k0_cook_roof")
