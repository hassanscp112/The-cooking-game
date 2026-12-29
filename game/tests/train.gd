extends "res://tests/travel.gd"
## The same with two carts: the open one in front, the food cart hooked on behind it, and the second horse beside the first.
##   godot --headless --fixed-fps 60 res://tests/train.tscn -- film whole journey       by hand from the camp to the meadow, and says what is wrong
##   ... -- film far journey          rides the whole way and measures how near the two carts come to each other and to what stands beside the road

var j: Journey
var kc: KitchenComes
var tr: Train


## The kitchen stands, and the first cart is the storage at its side
func both() -> void:
	j = k.get_node("Journey")
	var e := k.get_node("Evening") as Evening
	for id: String in ["roof", "kitchen"]:
		if id not in e.gifts.owned:
			e.gifts.owned.append(id)
	j._kept = true
	j.unpack(j.pack().merged({roof = Journey.DONE, stands = [1, 2, 3, 4, 5, 6], pulled = 1.0, kitchen = {stage = KitchenComes.DONE, high = 1.0, stowed = [1.0, 1.0], back = KitchenComes.old_long(), s = 99.0}}, true))
	j._kept = false
	kc = j.kitchen_cart
	await frames(20)
	tr = t.train


## the first cart packed and in its harness at `far`, the second horse too
func _both_packed(far: float) -> void:
	_packed(far)
	kc.high = 0.0
	tr.out = 1.0
	tr.bar = 1.0
	tr.tied = true
	await frames(2)
	tr._stands_here(true)
	if far > Train.WAITS - 0.2:
		tr.u = tr.behind(far)
		tr.hooked = true
	await frames(10)


func looks() -> void:
	var dir := OS.get_environment("OUT")
	await both()
	hour(15.0)
	c.place = Vector2(-1.0, -5.0)
	_outside()
	await secs(0.5)
	await shot_(dir + "/two_camp.png", Vector3(3.6, 5.2, 9.2), Vector3(-3.4, 0.4, 0.4))
	kc.high = 0.99
	await frames(4)
	await shot_(dir + "/two_apart.png", Vector3(-4.6, 2.2, -5.6), Vector3(0.0, 1.2, 0))
	kc.high = 0.0
	tr.out = 0.5
	await frames(30)
	await shot_(dir + "/two_low.png", Vector3(-4.6, 2.2, -5.6), Vector3(0.0, 1.0, 0))
	await shot_(dir + "/two_wedges.png", Vector3(3.0, 1.0, -1.6), Vector3(1.4, 0.3, 0))
	tr.out = 1.0
	await frames(5)
	await shot_(dir + "/two_wedges2.png", Vector3(3.0, 1.0, -1.6), Vector3(1.4, 0.4, 0))
	await _both_packed(2.6)
	tr.bar = 0.0
	tr.tied = false
	await frames(40)
	await shot_(dir + "/two_horses.png", Vector3(-1.4, 2.0, 4.4), Vector3(-5.2, 0.9, 1.6))
	await shot_(dir + "/two_bar0.png", Vector3(-3.5, 1.7, 0.6), Vector3(-5.0, 1.1, 1.7))
	tr._do_draw(1, 0.5)
	await frames(12)
	await shot_(dir + "/two_bar1.png", Vector3(-3.5, 1.7, 0.6), Vector3(-5.0, 1.1, 1.7))
	tr._do_tie(1, true)
	await frames(60)
	await shot_(dir + "/two_bar2.png", Vector3(-3.5, 1.5, -0.6), Vector3(-5.0, 0.8, 0.9))


func wedges() -> void:
	var dir := OS.get_environment("OUT")
	await both()
	hour(15.0)
	c.place = Vector2(-1.0, -5.0)
	_outside()
	kc.high = 0.99
	await frames(4)
	for i in 4:
		tr.out = [0.02, 0.45, 0.7, 1.0][i]
		await frames(3)
		await shot_(dir + "/wedge_%d.png" % i, Vector3(3.1, 0.75, 0.7), Vector3(1.4, 0.35, -0.35))


func looks2() -> void:
	var dir := OS.get_environment("OUT")
	await both()
	hour(15.0)
	c.place = Vector2(1.0, -5.0)
	_outside()
	for far: float in [13.7, 17.0, 24.0, 32.0]:
		await _both_packed(far)
		await secs(0.4)
		var a := t.cart.global_transform
		await shot_(dir + "/ride_%d.png" % int(far), a * Vector3(-3.0, 3.6, -7.5), a * Vector3(-1.5, 0.8, 0))
		if far == 13.7:
			await shot_(dir + "/ride_hook.png", a * Vector3(-3.2, 1.7, -2.0), a * Vector3(-2.6, 0.9, 0))
			await shot_(dir + "/ride_top.png", a * Vector3(-1.0, 13.0, 0.1), a * Vector3(-1.0, 0, 0))


## from here to there, in the world
func shot_(file: String, eye: Vector3, to: Vector3) -> void:
	var back := t._pose.affine_inverse()
	await _snap(file, back * eye, back * to)


func where() -> void:
	await both()
	print("cart pose ", t._pose.origin, " x ", t._pose.basis.x, " parked ", OpenCart.PARKED.origin, OpenCart.PARKED.basis.x)
	print("pot ", t.pot.global_position, " ", t.pot.where, " poles ", t.poles.where, " spot ", t.spot(), " wedge ", t.wedge.where, " ", t.wedge.global_position)
	for w: Array in [["pot hook", t.pot_at("cart").origin], ["poles on cart", t.poles_at("cart") * Vector3(0, 1.1, 0)], ["peg", t.wedge_at("peg").origin], ["bench", t.seat_at(0).origin], ["shaft", (t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(2.5, 0, 0.36)]]:
		print(w[0], " ", w[1])
	print("horses ", t.horse.position, " ", tr.horse().position, " may ", t.may_pack(), " cook ", c.place)
	for b in k.blocks:
		print("block ", b)
	for x in k.tables:
		print("table ", x.at, " ", x.get("half"))
	for i in 8:
		print("way ", i * 2, " ", t.way.at(i * 2.0), " second ", tr.way.at(tr._from + i * 2.0) if tr.way else null)


## goes to this place in the world, round these corners
func to_(x: float, z: float, look := Vector3.INF, more: Array = []) -> void:
	var there := []
	for w: Vector2 in more + [Vector2(x, z)]:
		var p := t._pose.affine_inverse() * Vector3(w.x, t._pose.origin.y, w.y)
		there.append(Vector2(p.x, p.z))
	var last: Vector2 = there.pop_back()
	await go_to(last.x, last.y, look, there)


## the test ends with the first thing that is wrong: everything after that would only be wrong because of it
func check(what: String, fine: bool, more: Variant = "") -> void:
	super(what, fine, more)
	if not fine and not OS.has_environment("ON"):
		print("TRAIN %d wrong" % bad)
		get_tree().quit(1)
		await get_tree().create_timer(1000.0).timeout


func flat_(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## a place seen from the food cart
func at_kc(p: Vector3) -> Vector3:
	return kc.cart.global_transform * p


func state() -> Array:
	return [how(), "high %.2f out %.2f bar %.2f tied %s hooked %s u %.2f s %.2f second %s pulls %s" % [kc.high, tr.out, tr.bar, tr.tied, tr.hooked, tr.u, t.s, tr.second_ready(), tr.pulls]]


func wait_until(ok: Callable, most: float) -> float:
	var n := 0
	while not ok.call() and n < most * fps():
		n += 1
		await get_tree().process_frame
	return n / fps()


func both_pots() -> void:
	var up := t.pot.global_position + Vector3.UP * 0.62
	await to_(-1.15, -5.45, up)
	await click(up)
	check("the pot is in both hands", has(t.pot) and t.pot.where == "", how())
	var hook := t.pot_at("cart").origin
	await to_(hook.x + 0.15, hook.z - 0.85)
	await click(t.pot_at("cart") * Vector3(0, 0.35, 0), 0.7)
	check("it hangs on the storage", t.pot.where == "cart", how())


func both_poles() -> void:
	await to_(-1.6, -5.0, t.spot() + Vector3.UP * 1.3)
	var leg := t.poles.global_transform * (FoldTripod.leg(0, 1.0) * Vector3(0, 1.2, 0))
	for i in 3:
		var q := t.poles.global_transform * (FoldTripod.leg(i, 1.0) * Vector3(0, 1.2, 0))
		if (q - c.head).normalized().dot(-c.gaze().z) > (leg - c.head).normalized().dot(-c.gaze().z):
			leg = q
	await click(leg)
	check("the poles are in both arms", has(t.poles), how())
	var a := t.poles_at("cart") * Vector3(0, 1.1, 0)
	var side := t._pose * Vector3(0.05, 0, -1.57)
	if from_cart(a).z > 0.0:
		side = t._pose * Vector3(0.05, 0, 1.57)
	await to_(side.x, side.z)
	await click(a, 0.7)
	check("they lie on the storage", t.poles.where == "cart", how())


func both_wedge() -> void:
	if t.wedge.where == "peg":
		return
	await to_(-4.1, -3.3, t.wedge.global_position)
	await click(t.wedge.global_transform * TravelWedge.HANDLE[1], 0.5)
	check("I have the wedge", has(t.wedge), how())
	await click(t.wedge_at("peg").origin, 0.6)
	check("it hangs on its peg", t.wedge.where == "peg", how())


## the straw roof, notch by notch, from this side of the food cart
func roof_(up: bool, side := -1.0) -> void:
	for i in 3:
		var p := at_kc(Vector3(0.3, 1.24 + 0.87 * kc.high, side * 1.07))
		if i == 0:
			var me := at_kc(Vector3(0.3, 0, side * 1.6))
			await to_(me.x, me.z, p)
		var was := kc.high
		await click(p, 0.4)
		check("the roof goes %s by a notch" % ("up" if up else "down"), absf(absf(kc.high - was) - 1.0 / 3.0) < 0.01, state())
		await secs(0.15)


func wedges_() -> void:
	var me := at_kc(Vector3(-2.5, 0, 0.0))
	var goes := tr.out < 0.5
	await to_(me.x, me.z, tr.ring_at(1.0), [flat_(at_kc(Vector3(-2.5, 0, -1.7)))])
	await click((tr.ring_at(-1.0) + tr.ring_at(1.0)) * 0.5 if goes else tr.ring_at(1.0), 0.5, 5.0)
	check("both wedges are %s" % ("hung up" if goes else "under the wheels"), tr.out == (1.0 if goes else 0.0), state())


func second_horse() -> void:
	print("   %.1f s until it stands there" % await wait_until(tr.second_ready, 40.0))
	check("the second horse stands beside the first", tr.second_ready(), state())
	var g := tr.traces.grip(0.0)
	var me := tr.traces.bar_at(0.0).origin - tr.horse().global_basis.x * 0.95
	await to_(me.x, me.z, g)
	await click(tr.traces.grip(0.0), 0.5, 6.0)
	check("its bar is in the chain", tr.tied, state())


func first_horse() -> void:
	var sh := (t.cart.get_node("Shafts") as Node3D).global_transform
	var me := sh * Vector3(2.4, 0, -1.45)
	await to_(me.x, me.z, sh * Vector3(2.5, 0.4, -0.36))
	print("   %.1f s until it stands there" % await wait_until(t.ready_for_it, 40.0))
	check("the first horse stands before the shafts", t.ready_for_it(), state())
	await click((t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(2.5, 0, -0.36), 0.6)
	check("it is in its harness", t.hitched and t.harness.done > 0.9, how())
	await secs(0.2)
	await click(t.harness.coil(), 0.5)
	check("the reins lie on the bench", t.reins, how())


func up_and_off() -> void:
	var side := signf(from_cart(c.head).z)
	var me := t._pose * Vector3(2.62 if side > 0.0 else 2.1, 0, 1.45 * side)
	await to_(me.x, me.z, t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	check("I sit on the bench", t.seats.get(1, -1) == 0, t.seats)
	await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN)
	await pull(Vector2(0, -0.1), 0.2)


func hop() -> void:
	f.walk = Vector2(0, -1)
	await secs(0.25)
	f.walk = Vector2.ZERO
	await secs(0.6)


func pull_it() -> void:
	var me := at_kc(Vector3(2.75, 0, -1.0))
	var p := at_kc(Vector3(Train.TIP.x, Train.TIP.y - 0.05, 0))
	await to_(me.x, me.z, p)
	await see(p, 0.5)
	await press(25.0)
	check("the food cart hangs on the first one", tr.hooked, state())


## all of it by hand, alone
func whole() -> void:
	await both()
	c.place = Vector2(-1.3, -4.6)
	c.stride.feet = Clearing.high(c.place)
	var from := Engine.get_process_frames()
	var time := func() -> String: return "%.0f s" % ((Engine.get_process_frames() - from) / 60.0)
	await both_pots()
	await both_poles()
	await both_wedge()
	print("== loaded ", time.call(), " ", state())
	await roof_(false)
	await wedges_()
	print("== food cart ready ", time.call(), " ", state())
	await first_horse()
	await second_horse()
	print("== horses ", time.call(), " ", state())
	await up_and_off()
	print("   %.1f s" % await wait_until(func() -> bool: return t.s > Train.WAITS - 0.1 and t.v < 0.01, 25.0))
	check("the first cart waits for the second", absf(t.s - Train.WAITS) < 0.12 and t.v < 0.02, state())
	await hop()
	await pull_it()
	print("== hooked ", time.call(), " ", state())
	await up_and_off()
	await secs(1.0)
	await pull(Vector2(0, -0.1), 0.2)
	await drive()
	print("== there ", time.call(), " ", state())
	await hop()
	await there()
	print("== all of it ", time.call(), " ", state())


## to the end of the way, and what comes near what
func drive() -> void:
	var n := 0
	while t.place == "camp" and n < 60 * 200:
		n += 1
		await get_tree().process_frame
		if n % 900 == 0:
			print("   %.0f s: %.1f of %.1f m, %.2f m/s" % [n / 60.0, t.s, t.way.long, t.v])
	check("both are there", t.place == "meadow" and tr.hooked, state())


func there() -> void:
	await roof_(true)
	await wedges_()
	check("the food cart stands", kc.high >= 1.0 and tr.out == 0.0, state())
	var w := t.wedge.global_position
	var me := t._pose * Vector3(-2.0, 0, -1.65)
	await to_(me.x, me.z, w, [flat_(t._pose * Vector3(-2.9, 0, -1.9))])
	await click(t.wedge.global_position, 0.5)
	check("I have the wedge again", has(t.wedge), how())
	await click(t.wedge_at("wheel").origin + Vector3.UP * 0.1, 0.6)
	check("it is under the wheel", t.wedged(), how())
	await poles_there()
	await pot_there()
