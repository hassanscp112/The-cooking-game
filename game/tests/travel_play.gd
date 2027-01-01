extends "res://tests/pan_play.gd"
## pan_play.gd with a word more for travelling, for ride_two.sh and travel_train.sh:
##   deed WHAT ARGS...     does it as if by hand: deed rein 1, deed sit 0, deed hop, deed hitch true, deed reins true, deed open 1.0
##   hold WHAT [PART]      pack, harness, set_up or home, with real hands: looks there and holds the button until it is done, or so far
##                         with both carts also down and up (the straw roof), pair (two horses), kitchen (to the hook, or home from it)
##   hold sign             turns the sign on the cart over, by hand
##   tries WHAT SECONDS    the same as hold, for so long, and it may come to nothing
##   sees NAME             one line about what this cook would take hold of at a leg of the tripod and at the cutting board, and about the outlines
##   gas SECONDS           the driver holds the key for going on so long, and no other
##   lay poles cart        as if by hand: the poles or the pot. lay poles stand sets them up at the best place there is
##   steer X,Z X,Z ...     the driver, by the keys only: left, right or nothing, past these places, and then no key at all.  steer fast X,Z ...: at a gallop
##   place X Z DX DZ [2]   everybody: the cart stands packed and harnessed there, and looks there. 2: with the food cart on its hook
##   push PART             rolls the cart home so far, 1: until it is there
##   horse                 waits until it stands before the cart
##   ahead METRES          the host only: the cart is so far already
##   burning              the first evening is over: the fire burns, the tripod stands, and nobody comes to eat
##   burning roof kitchen  the same with both carts: the food cart stands, the open one is the storage beside it
##   folk NAME             one line about the travelers that are there
##   travel NAME           one line about all of it, to compare the players

func _do(line: String) -> void:
	var w := line.split(" ", false)
	if w.is_empty():
		return
	var t: Travel = main.kitchen.get_node_or_null("Travel")
	match w[0]:
		"deed":
			t.act(w[1], Array(w.slice(2)).map(func(x: String) -> Variant: return str_to_var(x)))
		"burning":
			main.kitchen.get_node("Guests").coming = false
			(main.kitchen.get_node("Journey") as Journey).fire.unpack({stones = 2, kindled = true, burns = true, poles = 1.0})
			if w.size() > 1:                                     # burning roof: and the cloth roof is there
				var j := main.kitchen.get_node("Journey") as Journey
				j.roof = Journey.DONE
				if "kitchen" in w:
					var e := main.kitchen.get_node("Evening") as Evening
					e.gifts.owned.append_array(["roof", "kitchen"].filter(func(id: String) -> bool: return id not in e.gifts.owned))
					j._kept = true
					j.unpack(j.pack().merged({stands = [1, 2, 3, 4, 5, 6], pulled = 1.0, kitchen = {stage = KitchenComes.DONE, high = 1.0, stowed = [1.0, 1.0], back = KitchenComes.old_long(), s = 99.0}}, true))
					j._kept = false
				j.unpack(j.pack())
		"folk":                                                 # who is there and what they do, to compare the players
			var g := main.kitchen.get_node("Guests") as Guests
			var e := main.kitchen.get_node("Evening") as Evening
			var all := {}
			for n: int in g.who:
				all[n] = [g.who[n].kind, "off" if Guests.is_off(g.who[n]) else g.who[n].state, snappedf(g.who[n].spot.x, 0.01), snappedf(g.who[n].spot.z, 0.01), e.papers.has(n)]
			print("FOLK ", JSON.stringify({at = w[1], who = all, eats = not t.nobody_eats(), coins = e.coins, warm = Journey.warm()}))
		"gas":
			main.kitchen.flat.walk = Vector2(0, -1)
			await main.get_tree().create_timer(float(w[1])).timeout
			main.kitchen.flat.walk = Vector2.ZERO
			while absf(t.v) > 0.01:
				await main.get_tree().process_frame
		"horse":                                                 # it has to walk over first
			while not t.ready_for_it():
				await main.get_tree().process_frame
		"ahead":
			t.s = float(w[1])
		"travel":
			var cooks := {}
			for c: Cook in main.kitchen.cooks.values():
				cooks[c.seat] = [t.seats.get(c.peer, -1), snappedf(c.head.x, 0.001), snappedf(c.head.y, 0.001), snappedf(c.head.z, 0.001)]
			var things := {}
			for id: int in [0, 3, 5, 6]:                         # board, jug, ladle, bowl
				var it: Item = main.kitchen.thing(id)
				things[str(id)] = [snappedf(it.global_position.x, 0.001), snappedf(it.global_position.y, 0.001), snappedf(it.global_position.z, 0.001)] if it else []
			for it: Item in [t.poles, t.pot]:
				things[it.kind] = [snappedf(it.global_position.x, 0.001), snappedf(it.global_position.y, 0.001), snappedf(it.global_position.z, 0.001)]
			print("TRAVEL ", JSON.stringify({at = w[1], holds = t.holds_us(), s = snappedf(t.s, 0.001), v = snappedf(t.v, 0.01), gait = t.gait, packing = t.packing, sign = snappedf(t.board._a, 0.01), place = t.place, poles = t.poles.where, pot = t.pot.where, hitched = t.hitched, reins = t.reins, shaft = snappedf(t.shaft, 0.01), roof = t.journey.roofed() if t.journey else false,
				open = snappedf(t.poles.open, 0.01), held = [t.poles, t.pot].map(func(it: Item) -> int: return it.holders.size()), kitten = _of_kitten(t), camp = [snappedf(t.spot().x, 0.01), snappedf(t.spot().z, 0.01)],
				cart = [snappedf(t.cart.global_position.x, 0.001), snappedf(t.cart.global_position.y, 0.001), snappedf(t.cart.global_position.z, 0.001)], rolls = [t.rolls.on, t.rolls.who, snappedf(t.rolls.l, 0.01), snappedf(t.rolls.v, 0.01)], home = t.home(), horse = [snappedf(t.horse.position.x, 0.01), snappedf(t.horse.position.z, 0.01)], cooks = cooks, things = things, train = _of_train(t), clock = Time.get_unix_time_from_system()}))
		"hold":                                                  # hold pack|harness|set_up|home [PART]: looks there and holds the button until it is done, or so far
			await _hold(t, w[1], float(w[2]) if w.size() > 2 else 1.0)
		"tries":
			await _hold(t, w[1], 1.0, float(w[2]))
		"sees":
			var f := main.kitchen.flat
			var c := main.kitchen.my_cook()
			var at := {}
			for what: String in ["leg", "board"]:
				var it: Item = t.poles if what == "leg" else main.kitchen.thing(0)
				var p := it.global_transform * (FoldTripod.leg(0, 1.0) * Vector3(0, 1.2, 0) if what == "leg" else Vector3.UP * 0.02)
				c.place = Vector2(p.x, p.z) + (Vector2(0.9, 1.9) if what == "leg" else Vector2(-1.3, 0.5)).rotated([0.0, 0.5, -0.5, 1.0][c.seat])      # each cook has a place of their own, or they shove each other away
				for i in 12:
					var d := p - c.head
					c.yaw = atan2(-d.x, -d.z)
					c.pitch = atan2(d.y, Vector2(d.x, d.z).length())
					await main.get_tree().process_frame
				at[what] = f._job.get_script().resource_path.get_file() if f._job is EasyJob else f.job
				print("LOOK ", w[1], " ", what, " ", f.job, " ", f._hit.get("collider"), " ", c.head.distance_to(p), " at ", c.place, " ", it.global_position)
			print("SEES ", JSON.stringify({at = w[1], hands = f.state, hit = str(f._hit.get("collider")), place = str(c.place), leg = at.leg, board = at.board, lines = t._outlines.values().filter(func(m: Node3D) -> bool: return m.is_visible_in_tree()).size()}))
		"lay":                                                   # lay poles cart: at once, as if by hand
			var it := _gear(t, w[1])
			t.act("means", [w[2] == "cart"])
			if t.packing != (w[2] == "cart"):
				t.act("sign", [w[2] == "cart"])
			t.act("lay", [it.id, w[2], 0.0, Vector2(t._free_place().x, t._free_place().y) if w[2] == "stand" and not t.home() and t._free_place().is_finite() else Vector2.INF])
		"steer":
			await _steer(t, Array(w.slice(1)).filter(func(x: String) -> bool: return x != "fast").map(func(x: String) -> Vector2: return Vector2(float(x.get_slice(",", 0)), float(x.get_slice(",", 1)))), "fast" in w)
		"place":
			while t.poles == null or t.way == null:
				await main.get_tree().process_frame
			t.poles.lay("cart")
			t.pot.hang("cart")
			t._ever = true
			t.packing = true
			t.board.jump(true)
			t.s = 40.0
			t.way = TravelWay.straight(Vector2(float(w[1]), float(w[2])), Vector2(float(w[3]), float(w[4])), 38.0, Travel.HORSE + 3.0, 40.0)
			t.coach.way = null
			t._changed()
			t._harness(true)
			if w.size() > 5:
				_both(t)
			t.harness.jump()
		"push":
			var r := t.rolls
			while not r.on and r.plan == null:
				await main.get_tree().process_frame
			if not r.on:
				r.act("let_out", r.plan.tell())
			while not r.on:
				await main.get_tree().process_frame
			r.act("take", [true])
			while r.who != main.kitchen.me():
				await main.get_tree().process_frame
			while r.on and r.l < r.path.long() * float(w[1]) - 0.004:
				r.pull()
				await main.get_tree().process_frame
			if r.on:
				r.act("rolled", [r.path.long() if float(w[1]) >= 1.0 else r.l])
		_:
			await super(line)


func _hold(t: Travel, what: String, much: float, secs := 0.0) -> void:
	var f := main.kitchen.flat
	var c := main.kitchen.my_cook()
	var tick := main.get_tree().process_frame
	var file := {pack = "a_travel_pack.gd", harness = "a_travel_harness.gd", set_up = "a_travel_set_up.gd", home = "a_travel_home.gd", down = "a_travel_roof.gd", up = "a_travel_roof.gd", pair = "a_travel_pair.gd", kitchen = "a_travel_kitchen.gd", sign = "a_sign.gd"}[what] as String
	var tr := t.train
	var n := 0
	while f.state == FlatHands.WORK:                          # still letting go of what was before
		await tick
	var road := what in ["pack", "harness", "down", "pair"] or what == "kitchen" and not tr.hooked and not tr.roll.homeward()      # the sign on the cart, sign.gd
	var says := t.packing
	if says != road and what != "sign":
		t.act("sign", [road])
		await tick
	while n < 900 and not (f._job is EasyJob and f._job.get_script().resource_path.ends_with(file) and f._job.why_not() == ""):
		n += 1
		var p: Vector3
		match what:
			"pack":
				p = t.poles.global_transform * (FoldTripod.leg(n / 40 % 3, 1.0) * Vector3(0, 1.2, 0)) if t.poles.where == "stand" else t.poles.global_transform * Vector3(0, 1.1, 0)
				if c.place.distance_to(Vector2(p.x, p.z)) > 1.9:
					c.place = c.place.move_toward(Vector2(p.x, p.z), 0.05)
			"harness":
				var side := signf((t._pose.affine_inverse() * c.head).z)
				p = (t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(1.6, 0, 0.36 * side)
				var stands := t._pose * Vector3(OpenCart.HALF.x + 1.6, 0, 1.5 * side)
				c.place = c.place.move_toward(Vector2(stands.x, stands.z), 0.05)
			"sign":
				p = t.board.global_position
				var before := t.cart.global_transform * (CampSign.AT + Vector3(-0.2, 0, -1.2))
				c.place = c.place.move_toward(Vector2(before.x, before.z), 0.05)
			"set_up":
				p = t.spot() + Vector3.UP if t.poles.where != "stand" else t.spot() + Vector3.UP * 0.6
			"home":
				p = t.base() * Vector3(0, 0.8, 0)
			"down", "up":
				var z := signf(c.place.y)
				c.place = c.place.move_toward(Vector2(clampf(c.place.x, -1.3, 1.3), 1.9 * z), 0.05)
				p = Vector3(clampf(c.place.x, -1.3, 1.3), 1.35 + KitchenComes.raised(tr.cart().high), 1.03 * z)
			"pair":                                              # one from each side
				var side_ := -1.0 if c.seat % 2 else 1.0
				var by := t._pose * Vector3(OpenCart.HALF.x + 1.6, 0, 2.1 * side_)
				c.place = c.place.move_toward(Vector2(by.x, by.z), 0.05)
				p = t.cart.on_shaft(1.6, side_)
			"kitchen":
				p = tr.roll.here() * Vector3(1.2, 0.7, 0)
		var d := p - c.head
		c.yaw = atan2(-d.x, -d.z)
		c.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await tick
	if n >= 900:
		print("STUCK: no ", what, ", but ", f._job.get_script().resource_path if f._job else "nothing", " at ", c.place, " ", f._job.why_not() if f._job is EasyJob else "")
		return
	f.grip = true
	n = 0
	var done := func() -> bool: return f._job.part() >= much - 0.0001
	match what:
		"down", "up":
			done = func() -> bool: return tr.cart().high == float(what == "up")
		"sign":
			done = func() -> bool: return t.packing != says
		"pair":
			done = t.ready_to_go
		"kitchen":
			var out_ := tr.roll.goal() > 0
			done = func() -> bool: return tr.roll.on and tr.roll.l >= tr.roll.path.long() * much if much < 1.0 else tr.hooked if out_ else not tr.rolled()
	if secs > 0.0:
		await main.get_tree().create_timer(secs).timeout
		f.grip = false
		await tick
		return
	while n < 1500 and f._job is EasyJob and not done.call():
		n += 1
		await tick
	if n >= 1500 or not f._job is EasyJob:
		print("STUCK: ", what, " after ", n, " pictures at ", c.place, ", job ", f._job, " ", f._job.why_not() if f._job is EasyJob else "", " what ", f._job.get("_what") if f._job else null, " do ", f._job.get("_do") if f._job else null, " spot ", f._job.spot() if f._job is EasyJob else null, " stands ", f._job.stands() if f._job is EasyJob else null, " at work ", tr.at_work, " me ", main.kitchen.me(), " free ", tr._free, " piece ", range(4).map(func(k: int) -> float: return tr.piece(k)) if tr.two() else [])
	f.grip = false
	await tick


func _steer(t: Travel, points: Array, fast: bool) -> void:
	var f := main.kitchen.flat
	var slow := 0
	while points and slow < 240:
		var h := t.way.at(t.s + Travel.HORSE)
		var to: Vector2 = points[0]
		if h.distance_to(to) < 3.0:
			points.pop_front()
			continue
		var off := t.way.dir(t.s + Travel.HORSE).angle_to(to - h)
		f.walk = Vector2(0.0 if absf(off) < 0.09 else signf(off), -1)
		f.sprint = fast
		await main.get_tree().process_frame
		slow = slow + 1 if absf(t.v) < 0.1 else 0
	if points:
		print("STUCK at ", t._pose.origin, " before ", points[0], " ", t.holds_us())
	f.walk = Vector2.ZERO
	f.sprint = false


func _of_train(t: Travel) -> Dictionary:
	if not t.train.two():
		return {}
	var w := t.train.pack()
	var at := t.train.cart().cart.global_position
	var h := t.train.horse().position
	var r := t.train.roll
	return {pole = snappedf(w.pole, 0.01), bars = w.bars.map(func(b: float) -> float: return snappedf(b, 0.01)), tied = w.tied, reins = w.reins, strap = w.strap, hung = w.hung, hooked = w.hooked, high = snappedf(w.high, 0.001), here = w.here, back = w.back, u = snappedf(t.train.u, 0.001), v = snappedf(t.train.v, 0.01),
		rolls = [r.on, r.who, snappedf(r.l, 0.01), snappedf(r.v, 0.01)], cart = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], horse = [snappedf(h.x, 0.01), snappedf(h.z, 0.01)]}


## where it sits while its counter is on the road, else nothing: at home it goes where it likes
func _of_kitten(t: Travel) -> Array:
	var cat := t.journey.kitten() if t.journey else null
	if cat == null or not cat.rides:
		return []
	var p := cat.kit.global_position
	return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)]


## both carts are packed, their horses harnessed, and the food cart hangs on its hook: as if they had come a long way
func _both(t: Travel) -> void:
	var r := t.train
	r.cart().high = 0.0
	r._sinks = false
	r.pole = 1.0
	r._beside = 1.0
	r._free = true
	r.tied = true
	r.reins = true
	r.bars.assign([1.0, 1.0])
	t.shaft = 0.0
	r._make()
	r._stands_here(true)
	r._do_hook(1)
	r.strap = true
	r.hung = true
	r.lift = 1.0
	r.hooked_at = t.s - 5.0
	r._mix = 0.0
	r._fresh = false
	r.couple.jump()


func _gear(t: Travel, what: String) -> Item:
	return {poles = t.poles, pot = t.pot}[what]