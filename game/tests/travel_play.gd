extends "res://tests/pan_play.gd"
## pan_play.gd with a word more for travelling, for ride_two.sh:
##   deed WHAT ARGS...     does it as if by hand: deed rein 1, deed sit 0, deed hop, deed hitch true, deed reins true, deed open 1.0
##   hold WHAT [PART]      pack, harness, set_up or home, with real hands: looks there and holds the button until it is done, or so far
##   lay poles cart        as if by hand: the poles or the pot. lay poles stand sets them up at the best place there is
##   steer X,Z X,Z ...     the driver, by the keys only: left, right or nothing, past these places, and then no key at all.  steer fast X,Z ...: at a gallop
##   place X Z DX DZ       everybody: the cart stands packed and harnessed there, and looks there
##   push PART             rolls the cart home so far, 1: until it is there
##   horse                 waits until it stands before the cart
##   ahead METRES          the host only: the cart is so far already
##   burning              the first evening is over: the fire burns, the tripod stands, and nobody comes to eat
##   burning roof kitchen  the same with both carts: the food cart stands, the open one is the storage beside it
##   train sink HIGH, train wedge OUT, train draw, train grab [behind|side], train pulled METRES, train waits, train second    the food cart, see travel/train.gd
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
		"train":
			await _train(t, w)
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
			print("TRAVEL ", JSON.stringify({at = w[1], s = snappedf(t.s, 0.001), v = snappedf(t.v, 0.01), gait = t.gait, place = t.place, poles = t.poles.where, pot = t.pot.where, hitched = t.hitched, reins = t.reins, shaft = snappedf(t.shaft, 0.01), roof = t.journey.roofed() if t.journey else false,
				open = snappedf(t.poles.open, 0.01), held = [t.poles, t.pot].map(func(it: Item) -> int: return it.holders.size()), camp = [snappedf(t.spot().x, 0.01), snappedf(t.spot().z, 0.01)],
				cart = [snappedf(t.cart.global_position.x, 0.001), snappedf(t.cart.global_position.y, 0.001), snappedf(t.cart.global_position.z, 0.001)], rolls = [t.rolls.on, t.rolls.who, snappedf(t.rolls.l, 0.01), snappedf(t.rolls.v, 0.01)], home = t.home(), horse = [snappedf(t.horse.position.x, 0.01), snappedf(t.horse.position.z, 0.01)], cooks = cooks, things = things, train = _of_train(t), clock = Time.get_unix_time_from_system()}))
		"hold":                                                  # hold pack|harness|set_up|home [PART]: looks there and holds the button until it is done, or so far
			await _hold(t, w[1], float(w[2]) if w.size() > 2 else 1.0)
		"lay":                                                   # lay poles cart: at once, as if by hand
			var it := _gear(t, w[1])
			t.act("means", [w[2] == "cart"])
			t.act("lay", [it.id, w[2], 0.0, Vector2(t._free_place().x, t._free_place().y) if w[2] == "stand" and not t.home() and t._free_place().is_finite() else Vector2.INF])
		"steer":
			await _steer(t, Array(w.slice(1)).filter(func(x: String) -> bool: return x != "fast").map(func(x: String) -> Vector2: return Vector2(float(x.get_slice(",", 0)), float(x.get_slice(",", 1)))), "fast" in w)
		"place":
			while t.poles == null or t.way == null:
				await main.get_tree().process_frame
			t.poles.lay("cart")
			t.pot.hang("cart")
			t._ever = true
			t.s = 40.0
			t.way = TravelWay.straight(Vector2(float(w[1]), float(w[2])), Vector2(float(w[3]), float(w[4])), 38.0, Travel.HORSE + 3.0, 40.0)
			t.coach.way = null
			t._changed()
			t._harness(true)
			t.harness.jump()
		"push":
			var r := t.rolls
			while not r.on and r.path == null:
				await main.get_tree().process_frame
			if not r.on:
				r.act("let_out", r.path.tell())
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


func _hold(t: Travel, what: String, much: float) -> void:
	var f := main.kitchen.flat
	var c := main.kitchen.my_cook()
	var tick := main.get_tree().process_frame
	var file := {pack = "a_travel_pack.gd", harness = "a_travel_harness.gd", set_up = "a_travel_set_up.gd", home = "a_travel_home.gd"}[what] as String
	var n := 0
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
			"set_up":
				p = t.spot() + Vector3.UP if t.poles.where != "stand" else t.spot() + Vector3.UP * 0.6
			"home":
				p = t.base() * Vector3(0, 0.8, 0)
		var d := p - c.head
		c.yaw = atan2(-d.x, -d.z)
		c.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		await tick
	if n >= 900:
		print("STUCK: no ", what, ", but ", f._job.get_script().resource_path if f._job else "nothing", " at ", c.place, " ", f._job.why_not() if f._job is EasyJob else "")
		return
	f.grip = true
	n = 0
	while n < 1500 and f._job is EasyJob and f._job.part() < much - 0.0001:
		n += 1
		await tick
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
	return {out = snappedf(w.out, 0.01), pole = snappedf(w.pole, 0.01), bars = w.bars.map(func(b: float) -> float: return snappedf(b, 0.01)), tied = w.tied, reins = w.reins, strap = w.strap, hung = w.hung, hooked = w.hooked, high = snappedf(w.high, 0.001), here = w.here, u = snappedf(w.u, 0.001), v = snappedf(w.v, 0.01), pulls = w.pulls.values(),
		cart = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)], horse = [snappedf(h.x, 0.01), snappedf(h.z, 0.01)]}


func _train(t: Travel, w: PackedStringArray) -> void:
	var tr := t.train
	var tick := main.get_tree().process_frame
	match w[1]:
		"sink":                                                  # several of us may have it at once
			var to := float(w[2])
			var way := signf(to - tr.cart().high)
			while (to - tr.cart().high) * way > 0.004:
				if not KitchenComes.caught(tr.cart().high) or way < 0.0:
					tr.act("sink", [0.012 * way])
				await main.get_tree().create_timer(0.03).timeout
			await main.get_tree().create_timer(1.2).timeout
		"leave":
			tr.act("grab", [false])
		"wedge":
			tr.act("wedge", [0.5])
			await main.get_tree().create_timer(0.3).timeout
			tr.act("wedge", [float(w[2])])
		"pole":
			while not (tr._here and t.harnessed()):
				await tick
			for k in 3:
				tr.act("join", [(k + 1) / 3.0])
				await main.get_tree().create_timer(0.2).timeout
		"bar":                                                   # that of this horse
			var n := int(w[2])
			while not tr.in_place(n):
				await tick
			tr.act("draw", [n, 0.5])
			await main.get_tree().create_timer(0.3).timeout
			tr.act("draw", [n, 1.0])
			tr.act("tie", [n, true])
			await main.get_tree().create_timer(0.3).timeout
		"rein":
			tr.act("coil", [true])
			await main.get_tree().create_timer(0.3).timeout
			tr.act("reins", [])
		"tie":
			tr.act("take_strap", [true])
			await main.get_tree().create_timer(0.3).timeout
			tr.act("strap", [])
			await main.get_tree().create_timer(0.3).timeout
			tr.act("hang", [0.5])
			await main.get_tree().create_timer(0.2).timeout
			tr.act("hang", [1.0])
		"second":
			while not tr.second_ready():
				await tick
		"waits":
			while t.s < Train.WAITS - 0.02 or t.v > 0.01:
				await tick
		"grab":
			var at := tr.cart().cart.global_transform
			var p: Vector3 = at * (Vector3(3.6, 0, 0) if w.size() < 3 else Vector3(-2.6, 0, 0))
			main.kitchen.my_cook().place = Vector2(p.x, p.z)
			await main.get_tree().create_timer(0.3).timeout
			tr.act("grab", [true])
		"pulled":
			while tr.u - tr._from < float(w[2]):
				await tick
		"near":
			while not tr.arrived():
				await tick
		_:
			tr.act(w[1], Array(w.slice(2)).map(func(x: String) -> Variant: return str_to_var(x)))


func _gear(t: Travel, what: String) -> Item:
	return {poles = t.poles, pot = t.pot}[what]