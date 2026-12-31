extends "res://tests/travel.gd"
## The same with two carts: the open one in front, the food cart hooked on behind it, and the two horses left and right of the pole.
##   godot --headless --fixed-fps 60 res://tests/train.tscn -- film whole journey       by hand from the camp to the meadow, and says what is wrong
##   ... -- film far journey          rides the whole way and measures how near the two carts come to each other and to what stands beside the road

var j: Journey
var kc: KitchenComes
var tr: Train


func _init() -> void:
	Train.built = true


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
	for n: Node3D in j.signs():                              # slate, book, rail and lamps hang on the food cart, not in the air
		if absf(n.global_position.x) > 1.8 or absf(n.global_position.z) > 1.0:
			check("it hangs on the food cart", false, [n.name, n.global_position])


## the first cart packed and in its harness at `far`, the second horse too
func _both_packed(far: float) -> void:
	_packed(far)
	kc.high = 0.0
	tr.out = 1.0
	tr.pole = 1.0
	tr.bars.assign([1.0, 1.0])
	tr.tied = true
	tr.reins = true
	tr.strap = true
	tr.hung = true
	tr.lift = 1.0
	if far > Train.WAITS - 0.2:                              # at once, or the first cart is held where it waits for the second
		tr._make()
		tr._find_way()
		tr.u = tr.behind(far)
		tr.hooked = true
	tr._stands_here(true)
	t.harness.jump()
	if tr.couple:
		tr.couple.jump()
	t.v = 0.0
	await frames(12)
	if absf(t.s - far) > 0.1:
		check("the first cart is where the test wants it", false, [t.s, far])


## -- film folk journey : the same with two carts and two horses
func _rides_from(far: float) -> void:
	if tr == null:
		await both()
	await _both_packed(far)


func _bump() -> float:
	return 2.2                                              # 1.96 to 2.01 at the bridge from run to run


func _first_far() -> float:
	return 14.5


func _horses() -> Array[Horse]:
	return [t.horse, tr.horse()]


var _strap := [INF, 0.0]                                    # shortest and longest the way between the two rings was, metres
var _under := [0.0, 0.0]                                    # and how long the rope is drawn, round the end of the pole
var _side := [INF]
var _middle := [0.0, 0.0, 0.0, 0.0]                                   # how far the middle of all horses is from the middle of the cart's pole

func _pair_too() -> void:
	var far := tr.couple.ring(0).distance_to(tr.couple.ring(1))
	_strap = [minf(_strap[0], far), maxf(_strap[1], far)]
	var off := absf((tr.couple.shafts().affine_inverse() * ((t.horse.global_position + tr.horse().global_position) * 0.5)).z)
	_middle[2] += off
	_middle[3] += 1.0
	if off > _middle[0]:
		_middle[0] = off
		_middle[1] = t.s
	var p: PackedVector3Array = tr.couple.line
	var long := 0.0
	for i in p.size() - 1:
		long += p[i].distance_to(p[i + 1])
	if long > _under[0]:
		_under = [long, t.s, tr.couple.shafts().affine_inverse() * tr.couple.middle()]


## do the ropes a horse pulls with run through its flanks?
func _flank(bones: Skeleton3D, what: String, v: Vector3, w: Vector3) -> void:
	for one in tr.traces:
		if one.horse().bones.bones != bones:
			continue
		var back := one.horse().global_transform.affine_inverse()
		var q := back * w
		for p: PackedVector3Array in one.lines:
			for i in Traces.PIECES:
				var a := back * p[i]
				var b := back * p[i + 1]
				if a.x * q.x < 0.0 or q.z < a.z or q.z > b.z:
					continue
				var on := a.lerp(b, (q.z - a.z) / maxf(0.001, b.z - a.z))
				var room := absf(on.x) - absf(q.x) - 0.011
				if absf(on.y - q.y) < 0.02 and room < _side[0]:
					_side = [room, t.s, one.n, what, v]


## -- touch journey : the reins on both horses, the pole between them, and the rope that ties the two together
func touch() -> void:
	await super()
	check("the rope between the horses is long enough everywhere", _strap[1] < Couple.LONG - 0.10 and _strap[0] > 0.3, _strap)
	check("the middle of the two horses is always the middle of the cart", _middle[0] < 0.08 and _middle[2] / _middle[3] < 0.02, "at most %.3f m at %.1f m, usually %.3f" % [_middle[0], _middle[1], _middle[2] / _middle[3]])
	for of in [1, 2, 3]:
		var sum := 0.0
		for i in of:
			sum += Train.side(i, of)
		check("with %d horses too" % of, absf(sum) < 0.001, sum)
	check("and never drawn longer than it is", _under[0] < Couple.LONG + 0.03, _under)
	check("the ropes of the bars lie beside the horses, not in them", _side[0] > -0.004, _side)


func _rolls() -> Array:
	var a := super()
	var half := KitchenComes.wide() + 0.05
	a.append(["food cart", kc.cart.global_transform, Rect2(-2.05, -half, 4.1, half * 2.0)])
	a.append(["rope and shafts", kc.cart.global_transform, Rect2(2.05, -0.4, 1.3, 0.8)])
	a.append(["second horse", tr.horse().global_transform, Rect2(-0.32, -1.15, 0.64, 2.3)])
	return a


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
	tr.bars[1] = 0.0
	tr.tied = false
	await frames(40)
	await shot_(dir + "/two_horses.png", Vector3(-1.4, 2.0, 4.4), Vector3(-5.2, 0.9, 1.6))
	await shot_(dir + "/two_bar0.png", Vector3(-3.5, 1.7, 0.6), Vector3(-5.0, 1.1, 1.7))
	tr._do_draw(1, 1, 0.5)
	await frames(12)
	await shot_(dir + "/two_bar1.png", Vector3(-3.5, 1.7, 0.6), Vector3(-5.0, 1.1, 1.7))
	tr._do_tie(1, 1, true)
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
	for far: float in [Train.WAITS, 17.0, 24.0, 32.0]:
		await _both_packed(far)
		await secs(0.4)
		var a := t.cart.global_transform
		await shot_(dir + "/ride_%d.png" % int(far), a * Vector3(-3.0, 3.6, -7.5), a * Vector3(-1.5, 0.8, 0))
		if far == Train.WAITS:
			await shot_(dir + "/ride_hook.png", a * Vector3(-3.2, 1.7, -2.0), a * Vector3(-2.6, 0.9, 0))
			await shot_(dir + "/ride_top.png", a * Vector3(-1.0, 13.0, 0.1), a * Vector3(-1.0, 0, 0))


## from here to there, in the world
func shot_(file: String, eye: Vector3, to: Vector3) -> void:
	var back := t._pose.affine_inverse()
	await _snap(file, back * eye, back * to)


## -- film pair journey, OUT=folder: the two horses from near by, with their reins
func pair() -> void:
	var dir := OS.get_environment("OUT")
	await both()
	hour(14.0)
	c.place = Vector2(-1.0, -5.0)
	_outside()
	await _both_packed(float(OS.get_environment("AT")) if OS.has_environment("AT") else 2.6)
	await secs(1.0)
	var m: Vector3 = (t.horse.position + tr.horse().position) * 0.5
	var fwd := -t.horse.global_basis.z
	var left := -t.horse.global_basis.x
	for w: Array in [["front", fwd * 2.3 + Vector3.UP * 1.65, fwd * 0.4 + Vector3.UP * 1.25], ["slot", fwd * 1.75 + Vector3.UP * 1.6, fwd * 0.45 + Vector3.UP * 1.3], ["top", fwd * -0.4 + Vector3.UP * 4.2, fwd * -0.35 + Vector3.UP],
			["bench", fwd * -3.4 + Vector3.UP * 2.2, fwd * 0.3 + Vector3.UP * 1.35], ["left", left * 1.7 + fwd * 0.45 + Vector3.UP * 1.6, left * 0.4 + fwd * 0.45 + Vector3.UP * 1.3], ["behind", left * 1.9 + fwd * -1.9 + Vector3.UP * 2.1, fwd * -0.5 + Vector3.UP * 1.2]]:
		await shot_("%s/pair_%s.png" % [dir, w[0]], m + (w[1] as Vector3), m + (w[2] as Vector3))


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
	return [how(), "high %.2f out %.2f pole %.2f bars %s tied %s hung %s hooked %s u %.2f s %.2f second %s pulls %s" % [kc.high, tr.out, tr.pole, tr.bars, tr.tied, tr.hung, tr.hooked, tr.u, t.s, tr.second_ready(), tr.pulls]]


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
		var p := at_kc(Vector3(0.3, 1.33 + 0.87 * kc.high, side * 1.03))
		if i == 0:
			var me := at_kc(Vector3(0.3, 0, side * 1.6))
			await to_(me.x, me.z, p, [flat_(at_kc(Vector3(3.0, 0, side * 2.7)))] if up else [])      # not with the head against the straw
		var was := kc.high
		await click(p, 0.4)
		check("the roof goes %s by a notch" % ("up" if up else "down"), absf(absf(kc.high - was) - 1.0 / 3.0) < 0.01, state())
		await secs(0.15)


var _in_straw := 0
var _straw_at := []


func _no_straw() -> void:
	var p := kc.cart.global_transform.affine_inverse() * c.camera.global_position
	var up := p.y - KitchenComes.raised(kc.high) - 1.52       # over the edge it goes in like a tent, measured on assets/cart/thin_parts.glb
	var far := Vector2(2.34, 1.13) if up < 0.02 else Vector2(2.32, 1.12) - Vector2(2.9, 2.25) * minf(up, 0.2)
	if absf(p.x) < far.x and absf(p.z) < far.y and up > -0.42 and up < 0.8:
		_in_straw += 1
		_straw_at = [p.snapped(Vector3.ONE * 0.01), f._job.title() if f._job else "", f.walk]


func wedges_() -> void:
	var me := at_kc(Vector3(-2.95, 0, 0.0))
	var goes := tr.out < 0.5
	await to_(me.x, me.z, tr.ring_at(1.0), [flat_(at_kc(Vector3(-2.8, 0, -1.7)))])
	_in_straw = 0
	get_tree().process_frame.connect(_no_straw)
	await click((tr.ring_at(-1.0) + tr.ring_at(1.0)) * 0.5 if goes else tr.ring_at(1.0), 0.5, 5.0)
	await secs(0.8)
	get_tree().process_frame.disconnect(_no_straw)
	check("the head never comes into the straw", _in_straw == 0, [_in_straw, _straw_at])
	check("both wedges are %s" % ("hung up" if goes else "under the wheels"), tr.out == (1.0 if goes else 0.0), state())


## all that belongs to the two horses, alone and by hand
func the_pair() -> void:
	await the_pole()
	for n in [1, 0]:
		await one_bar(n)
	for n in [0, 1]:
		await one_rein(n)
	check("one can't drive yet", not t.ready_to_go(), state())
	await the_rope()


func on_shaft(x: float, side: float) -> Vector3:
	return (t.cart.get_node("Shafts/Shaft_r" if side > 0.0 else "Shafts/Shaft_l") as Node3D).global_transform * Vector3(x, 0.05, 0)


func the_pole() -> void:
	var me := t._pose * Vector3(OpenCart.HALF.x + 3.9, 0, 0.25)
	var aside := t._pose * Vector3(OpenCart.HALF.x + 2.2, 0, -1.9)
	await to_(aside.x, aside.z, t._pose * Vector3(OpenCart.HALF.x + 5.2, 1.0, 0.0))      # beside the pole, eyes on where they come to stand
	print("   %.1f s until both stand there" % await wait_until(func() -> bool: return tr._here and t.harnessed(), 40.0))
	await to_(me.x, me.z, on_shaft(2.9, 0.0), [flat_(t._pose * Vector3(OpenCart.HALF.x + 3.7, 0, -1.1))])
	check("the two wait before the cart", tr._here and t.harnessed() and tr._gap == Train.AHEAD and t._gap == Train.AHEAD, [tr._gap, t._gap])
	await click(on_shaft(2.8, 1.0), 0.6)
	check("the shafts are one pole", tr.pole >= 1.0, state())
	await secs(0.3)
	check("nobody steps on me", tr._gap == Train.AHEAD and t._gap == Train.AHEAD, [tr._gap, t._gap])


func one_bar(n: int) -> void:
	var one := tr.traces[n]
	var out := one.outer()
	if tr._gap > 0.0:                                        # out of their way, round the end of the pole
		await to_((t._pose * Vector3(4.6, 0, 2.1 * out)).x, (t._pose * Vector3(4.6, 0, 2.1 * out)).z, t._pose * Vector3(OpenCart.HALF.x + 3.0, 1.1, Train.PAIR * out), [flat_(t._pose * Vector3(OpenCart.HALF.x + 3.7, 0, 1.2 * out))])
		print("   %.1f s until both stand beside the pole" % await wait_until(func() -> bool: return tr.second_ready() and t.ready_for_it(), 30.0))
	check("they stand left and right of it", tr.second_ready() and t.ready_for_it() and tr._gap == 0.0, state())
	var me := one.bar_at(0.0).origin + tr.horse_of(n).global_basis.x * out * 0.95
	await to_(me.x, me.z, one.grip(0.0))
	await click(one.grip(0.0), 0.5, 6.0)
	check("the bar of horse %d is at the cart" % n, tr.fast(n), state())


func one_rein(n: int) -> void:
	var out := tr.traces[n].outer()
	var side := t.harness.coil(n) + tr.horse_of(n).global_basis.x * out * 0.95
	var round_ := []
	if from_cart(c.head).z * out < 0.0:                      # it is the other side: round their heads
		for z: float in [-1.6, 1.6]:
			round_.append(flat_(t._pose * Vector3(6.6, 0, z * out)))
	await to_(side.x, side.z, t.harness.coil(n), round_)
	await click(t.harness.coil(n), 0.6)
	check("the rein of horse %d lies on the bench" % n, tr.reins if n else t.reins, how())


func the_rope() -> void:
	var fwd := -tr.horse().global_basis.z
	var mid := tr.couple.middle()
	var side := signf(from_cart(c.head).z)
	var me := mid + fwd * 1.35
	await to_(me.x, me.z, mid, [flat_(mid + fwd * 1.5 + tr.horse().global_basis.x * side * 1.35)])
	await click(tr.couple.end(), 0.6, 8.0)
	check("the two horses are tied together", tr.strap and tr.couple.tied >= 1.0, state())
	check("the pole hangs between them", tr.hung and t.harness.done > 0.5, state())


func up_and_off() -> void:
	var at := from_cart(c.head)
	var front := at.x > 4.2                                  # from before the horses' heads: round the first one
	var side := 1.0 if front or tr.hooked and at.x < 0.0 else signf(at.z)      # one gets up behind the horse, before the wheel. From the hook one goes round the open side
	var me := t._pose * Vector3(2.62 if side > 0.0 else 2.1, 0, 1.45 * side)
	var round_ := []
	if front:
		round_ = [flat_(t._pose * Vector3(at.x + 0.7, 0, 0.9)), flat_(t._pose * Vector3(at.x, 0, 1.8)), flat_(t._pose * Vector3(4.0, 0, 1.75))]
	elif at.x < 0.0:
		round_ = [flat_(t._pose * Vector3(-3.0, 0, 1.2 * side)), flat_(t._pose * Vector3(-2.2, 0, 1.75 * side)), flat_(t._pose * Vector3(1.4, 0, 1.75 * side))]
	await to_(me.x, me.z, t.seat_at(0).origin, round_)
	await click(t.seat_at(0).origin)
	await secs(0.8)
	check("I sit on the bench", t.seats.get(1, -1) == 0, t.seats)
	await see((t.horse.position + tr.horse().position) * 0.5 + Vector3.UP * 0.9)
	await pull(Vector2(0, -0.1), 0.2)


func hop() -> void:
	f.walk = Vector2(0, -1)
	await secs(0.25)
	f.walk = Vector2.ZERO
	await secs(0.6)


func pull_it() -> void:
	var me := at_kc(Vector3(2.9, 0, 0.95))
	var p := at_kc(Vector3(Train.TIP.x, Train.TIP.y - 0.05, 0))
	await to_(me.x, me.z, p)
	await see(p, 0.5)
	_crossed = {}
	get_tree().process_frame.connect(_no_cross)
	await press(25.0)
	get_tree().process_frame.disconnect(_no_cross)
	check("the food cart hangs on the first one", tr.hooked, state())
	check("the two ropes never lie across each other", _crossed.is_empty(), _crossed)


var _crossed := {}


## the two halves of the pulling rope, as whoever pulls it sees them and from above
func _no_cross() -> void:
	if tr._wound > 0.02 or tr.hooked:
		return
	var at := kc.cart.global_transform
	var a := at * Vector3(Train.TIP.x, Train.TIP.y, -Train.TIP.z)
	var b := at * Train.TIP
	var m: Array = [at * (tr._apex[0] as Vector3), at * (tr._apex[1] as Vector3)]
	var flat := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z)
	var view := Transform3D(c.gaze(), c.head)
	var seen := func(p: Vector3) -> Vector2:
		var q := view.affine_inverse() * p
		return Vector2(q.x, q.y) / maxf(0.05, -q.z)
	for way: Array in [["above", flat], ["eyes", seen]]:
		var f: Callable = way[1]
		var x: Variant = Geometry2D.segment_intersects_segment(f.call(a), f.call(m[0]), f.call(b), f.call(m[1]))
		if x != null and (f.call(m[0]) as Vector2).distance_to(x) > 0.02:
			var n: Array = _crossed.get(way[0], [0, "%.2f to go" % (tr.goal() - tr.u), 0.0])
			_crossed[way[0]] = [n[0] + 1, n[1], maxf(n[2], (f.call(m[0]) as Vector2).distance_to(x))]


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
	_in_straw = 0
	get_tree().process_frame.connect(_no_straw)
	await the_pair()
	check("and never on the way to the horses", _in_straw == 0, [_in_straw, _straw_at])
	print("== horses ", time.call(), " ", state())
	await up_and_off()
	print("   %.1f s" % await wait_until(func() -> bool: return t.s > Train.WAITS - 0.1 and t.v < 0.01, 25.0))
	check("the first cart waits for the second", absf(t.s - Train.WAITS) < 0.12 and t.v < 0.02, state())
	await hop()
	await pull_it()
	print("== hooked ", time.call(), " ", state())
	await up_and_off()
	get_tree().process_frame.disconnect(_no_straw)
	check("and never on the way to the bench either", _in_straw == 0, [_in_straw, _straw_at])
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
	await pot_there(Vector2(-3.05, -0.72))                   # from beside the rope, nobody goes through it
	var me2 := kc.cart.global_transform.affine_inverse() * Vector3(c.place.x, 0, c.place.y)
	print("   beside the rope: ", me2)


# ------------------------------------------------------------ how near everything comes to everything on the way

const CELL := 0.08

## points on every triangle of these meshes that is at `ok(point in the world)`, not further apart than `each`
func _points(m: MeshInstance3D, each: float, to: Transform3D, ok := Callable()) -> PackedVector3Array:
	var all := PackedVector3Array()
	if m.mesh == null:
		return all
	for i in m.mesh.get_surface_count():
		var a := m.mesh.surface_get_arrays(i)
		_spread(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(), to, each, ok, all)
	return all


func _spread(v: PackedVector3Array, ix: PackedInt32Array, to: Transform3D, each: float, ok: Callable, all: PackedVector3Array) -> void:
	var many := ix.size() if ix else v.size()
	for q in range(0, many, 3):
		var a := to * v[ix[q] if ix else q]
		var b := to * v[ix[q + 1] if ix else q + 1]
		var c_ := to * v[ix[q + 2] if ix else q + 2]
		if ok.is_valid() and not ok.call((a + b + c_) / 3.0) and not ok.call(a) and not ok.call(b) and not ok.call(c_):
			continue
		var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c_), c_.distance_to(a))) / each), 1, 40)
		for i in n + 1:
			for k_ in n + 1 - i:
				all.append(a + (b - a) * (i / float(n)) + (c_ - a) * (k_ / float(n)))


## what it looks like from the side and from above: how far it reaches to both sides, and up, in every cell of 8 cm
func _shape(meshes: Array, back: Transform3D) -> Dictionary:
	var side := {}
	var up_ := {}
	for m: MeshInstance3D in meshes:
		if not m.is_visible_in_tree():
			continue
		for p in _points(m, 0.05, back * m.global_transform):
			var a := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
			var z: Vector2 = side.get(a, Vector2(INF, -INF))
			side[a] = Vector2(minf(z.x, p.z), maxf(z.y, p.z))
			var b := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
			up_[b] = maxf(up_.get(b, -INF), p.y)
	return {side = side, up = up_}


## how far this point is beside it, or over it; less than nothing: it is in it
func _room(shape: Dictionary, p: Vector3) -> float:
	var z: Variant = shape.side.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)))
	if z == null:
		var top: Variant = shape.up.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)))
		return p.y - top if top != null and p.y > top else INF
	return maxf(z.x - p.z, p.z - z.y)


func far() -> void:
	await both()
	await _both_packed(Train.WAITS)
	await _on_seat(0)
	await secs(0.5)
	var by := {}                                             # metre of the way -> [[name, points]]
	_beside_road(by)
	var shafts := t.cart.get_node("Shafts") as Node3D
	var arms := _shape(shafts.find_children("*", "MeshInstance3D", true, false), shafts.global_transform.affine_inverse())
	var first := _shape(t.cart.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return not shafts.is_ancestor_of(m)) + t.journey.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return t.journey._roof and t.journey._roof.is_ancestor_of(m)), t.cart.global_transform.affine_inverse())
	var second := _shape(kc.cart.find_children("*", "MeshInstance3D", true, false), kc.cart.global_transform.affine_inverse())
	var tail := PackedVector3Array()                         # the back of the first cart, with all that hangs there
	var whose: Array[String] = []
	for m: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.skin or kc.cart.is_ancestor_of(m) or tr.is_ancestor_of(m) or c.is_ancestor_of(m):
			continue
		var back := t.cart.global_transform.affine_inverse() * m.global_transform
		var box := back * m.mesh.get_aabb() if m.mesh else AABB(Vector3(99, 0, 0), Vector3.ZERO)
		if box.position.x < -1.2 and box.end.x > -3.2 and box.size.length() < 6.0 and absf(box.get_center().z) < 1.3 and box.end.y > 0.1:
			for p in _points(m, 0.04, back):
				if p.x < -1.2 and p.x > -3.4 and p.y > 0.15:
					tail.append(p)
					whose.append("%s/%s" % [m.get_parent().name, m.name])
	print("   %d points at the back of the first cart" % tail.size())
	var least := {}
	var says := func(what: String, room: float, who: String, where_ := Vector3.INF) -> void:
		var key := "%s | %s" % [what, who]
		if room < 0.30 and (not least.has(key) or room < least[key][0]):
			least[key] = [snappedf(room, 0.001), snappedf(t.s, 0.1), where_.snapped(Vector3.ONE * 0.01), snappedf(where_.y - Clearing.high(Vector2(where_.x, where_.z)), 0.01) if where_ != Vector3.INF else 0.0]
	var strain := [0.0, 0.0]
	var chain := [INF, 0.0]
	var chain_most := [0.0, 0.0]
	var bends := [0.0, 0.0]
	t.act("rein", [1])
	await secs(1.0)
	t.act("rein", [2])
	var n := 0
	var last := -1.0
	var again := false
	while t.place == "camp" and n < 60 * 130:
		n += 1
		await get_tree().process_frame
		var tie := tr.couple.pole_end().distance_to(tr.couple.middle())      # and how far the rope has to reach
		if tie > strain[0]:
			strain = [tie, t.s]
		var links := tr.traces[1].on_collar(Harness.RING).distance_to(tr.traces[1].grip(-0.285))
		if links < chain[0]:
			chain = [links, t.s]
		if links > chain_most[0]:
			chain_most = [links, t.s]
		if t.s > 62.0 and not again:                             # the village is only there when one comes near
			again = true
			_beside_road(by)
		if t.s - last < 0.25:
			continue
		last = t.s
		var a := t.cart.global_transform.affine_inverse()
		var b := kc.cart.global_transform.affine_inverse()
		var to := b * t.cart.global_transform
		if absf(rad_to_deg(to.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.UP))) > bends[0]:
			bends = [absf(rad_to_deg(to.basis.x.signed_angle_to(Vector3.RIGHT, Vector3.UP))), t.s]
		for i in tail.size():
			var q := to * tail[i]
			if q.x < 2.7 and _room(second, q) < 0.0:
				says.call("food cart in", _room(second, q), whose[i], tail[i])
			for w: float in [0.05, 0.10, 0.15, 0.20] if q.x < 3.0 else []:      # and how much nearer it could be
				if _room(second, q - Vector3(w, 0, 0)) < 0.0:
					says.call("food cart behind", w, whose[i], tail[i])
					break
		for m in range(int(t.s) - 9, int(t.s) + 7):
			if not by.has(m):
				continue
			for o: Node in by[m]:
				for p: Vector3 in by[m][o]:
					if (a * p).y < 0.22:
						continue
					says.call("its shafts", _room(arms, shafts.global_transform.affine_inverse() * p), _path(o), p)
					says.call("first cart", _room(first, a * p), _path(o), p)
					says.call("food cart", _room(second, b * p), _path(o), p)
					for h: Array in [["first horse", t.horse], ["second horse", tr.horse()]]:
						var q: Vector3 = (h[1] as Node3D).global_transform.affine_inverse() * p
						if absf(q.z) < 1.15 and q.y > 0.05 and q.y < 2.3 - 0.8 * float(q.z > -0.3):
							says.call(h[0], absf(q.x) - 0.33, _path(o), p)
	for key: String in least:
		check(key, least[key][0] > 0.02, least[key])
	print("   collar to pole at most %s, rope of the left one %s to %s, the two carts turn %s" % [strain, chain, chain_most, bends])
	check("we are there", t.place == "meadow", t.s)
	print("FAR %d wrong" % bad)


func _path(n: Node) -> String:
	var up_ := str(main.get_path_to(n)).split("/")
	return "/".join(up_.slice(maxi(0, up_.size() - 3)))


func _on_a_cart(p: Vector3) -> bool:
	for a: Transform3D in [t.cart.global_transform, kc.cart.global_transform]:
		var q := a.affine_inverse() * p
		if absf(q.x) < 3.2 and absf(q.z) < 1.3 and q.y > 0.15 and q.y < 2.8:
			return true
	return p.is_zero_approx()


func _beside_road(by: Dictionary) -> void:
	by.clear()
	# what stands beside the road and over it
	var near := {}
	for i in int(t.way.long * 2.0) + 2:
		var p := t.way.at(minf(i * 0.5, t.way.long))
		for x in range(-6, 7):
			for z in range(-6, 7):
				var cell := Vector2i(roundi(p.x * 2.0) + x, roundi(p.y * 2.0) + z)
				if Vector2(cell).distance_to(p * 2.0) < 5.0 and not near.has(cell):
					near[cell] = i * 0.5
	var ok := func(p: Vector3) -> bool:
		if not near.has(Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))):
			return false
		var y := p.y - Clearing.high(Vector2(p.x, p.z))
		return y > 0.22 and y < 2.7
	var mine: Array[Node] = [t.journey, t, t.horse, tr.horse(), t.cart, kc.cart, tr, k.get_node("Stable")]
	for n in main.find_children("*", "GeometryInstance3D", true, false):
		var o := n as GeometryInstance3D
		if not o.is_visible_in_tree() or mine.any(func(x: Node) -> bool: return x == o or x.is_ancestor_of(o)):
			continue
		if o is MeshInstance3D and (o as MeshInstance3D).mesh is QuadMesh or String(o.name).begins_with("Low_") or String(o.name).begins_with("Gate_"):
			continue                                             # light round a lantern, the land from far away, and the leaves that swing open
		var up_ := o.get_parent()
		var moves := false
		while up_ and up_ != main:
			moves = moves or up_.name == "Kitchen" and _on_a_cart(o.global_position) or up_ is Item or up_ is Cook or up_ is Skeleton3D
			up_ = up_.get_parent()
		if moves or o is GPUParticles3D or o is CPUParticles3D:
			continue
		var all := PackedVector3Array()
		if o is MeshInstance3D and (o as MeshInstance3D).skin == null:
			all = _points(o, 0.10, o.global_transform, ok)
		elif o is MultiMeshInstance3D and (o as MultiMeshInstance3D).multimesh and (o as MultiMeshInstance3D).multimesh.mesh:
			var mm := (o as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				var at := o.global_transform * mm.get_instance_transform(i)
				var box := at * mm.mesh.get_aabb()
				var hits := false
				for x in range(int(box.position.x * 2.0), int(box.end.x * 2.0) + 2):
					for z in range(int(box.position.z * 2.0), int(box.end.z * 2.0) + 2):
						hits = hits or near.has(Vector2i(x, z))
				if hits:
					for q in mm.mesh.get_surface_count():
						var a := mm.mesh.surface_get_arrays(q)
						_spread(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(), at, 0.10, ok, all)
		for p in all:
			if ok.call(p):
				var m := int(near[Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))])
				if not by.has(m):
					by[m] = {}
				if not by[m].has(o):
					by[m][o] = PackedVector3Array()
				by[m][o].append(p)



# ------------------------------------------------------------ films, out of the cook's own eyes

func _loaded() -> void:
	await both()
	t.pot.hang("cart")
	t.poles.lay("cart")
	t.poles.open = 0.0
	t.wedge.lay("peg")
	t._ever = true
	await frames(5)


func _low() -> void:
	kc.high = 0.0
	tr.out = 1.0


func f_pack() -> void:
	await both()
	await put(-1.3, -4.4, Vector2(0, -5.5), -0.1)
	roll(true)
	await both_pots()
	await both_poles()
	await both_wedge()
	roll(false)


func f_roof() -> void:
	await _loaded()
	await put(-1.6, 2.6, Vector2(0, 0), -0.05)
	roll(true)
	await secs(0.4)
	await roof_(false, -1.0)
	await wedges_()
	await secs(0.4)
	roll(false)


func f_horses() -> void:
	await _loaded()
	_low()
	await put(-3.6, 1.5, Vector2(-5.8, 3.5), -0.1)
	await wait_until(func() -> bool: return tr._here and t._calls == 1 and not t.harnessed() and t.horse.position.z > 3.0, 60.0)      # the last steps of the first one
	roll(true)
	await the_pair()
	await up_and_off()
	await secs(2.5)
	roll(false)


## -- film horses journey : only the part with the two horses
func horses() -> void:
	await _loaded()
	_low()
	await put(-3.6, 1.5, Vector2(-5.8, 3.5), -0.1)
	await the_pair()
	check("one can drive now", t.ready_to_go(), state())


## only how both reins are thrown to the bench: `film f_reins journey`
func f_reins() -> void:
	await _loaded()
	await _both_packed(2.6)
	tr.reins = false
	tr.strap = false
	tr.hung = false
	tr.lift = 0.0
	t.harness.jump()
	var side := t.harness.coil(1) - tr.horse().global_basis.x * 0.95
	await put(side.x - 0.4, side.z + 0.8, Vector2(tr.horse().position.x, tr.horse().position.z), -0.1)
	roll(true)
	await to_(side.x, side.z, t.harness.coil(1))
	await click(t.harness.coil(1), 0.6)
	check("its rein lies on the bench", tr.reins, how())
	await secs(0.6)
	roll(false)


func f_haul() -> void:
	await _loaded()
	await _both_packed(Train.WAITS)
	tr.hooked = false
	tr.u = tr._from
	await _on_seat(0)
	roll(true)
	await see(at_kc(Vector3(1.5, 0.5, 0)), 0.8)
	await hop()
	await pull_it()
	await secs(0.3)
	await up_and_off()
	await secs(1.5)
	roll(false)


## from outside, with friends on it: past these places
func f_out() -> void:
	await _loaded()
	_outside()
	for w: Array in [[24.0, 45.0, -3.0, 1.9, 9.0, false], [58.0, 6.0, 2.0, 2.1, 7.0, true], [94.0, 119.0, 3.6, 3.0, 11.0, false]]:      # from, the camera's place on the way (or before the horses), beside it, height, seconds
		await _both_packed(w[0])
		await _on_seat(0)
		_friends()
		t.act("rein", [1])
		await secs(1.0)
		t.act("rein", [2])
		await secs(1.5)
		roll(true)
		var until := Engine.get_process_frames() + int(w[4] * fps())
		while Engine.get_process_frames() < until:
			var s: float = t.s + Travel.HORSE + w[1] if w[5] else w[1]
			var d := t.way.dir(s)
			var p := t.way.at(s) + Vector2(-d.y, d.x) * (w[2] as float)
			cam.global_position = Vector3(p.x, Clearing.high(p) + w[3], p.y)
			var to := t._pose * Vector3(-1.0, 1.0, 0)
			if (to - cam.global_position).length() < 6.0:                 # they are here: one looks after them more slowly
				to = kc.cart.global_position + Vector3.UP
			var aim := cam.global_transform.looking_at(to).basis.orthonormalized()
			cam.global_basis = aim if w[5] or Engine.get_process_frames() >= until - int(w[4] * fps()) + 2 and cam.global_basis.z.dot(aim.z) < 0.2 else Basis(cam.global_basis.get_rotation_quaternion().slerp(aim.get_rotation_quaternion(), 0.08))
			await get_tree().process_frame
		roll(false)
		_drop_friends()


## from straight ahead: the two have to be left and right of the middle
func f_front() -> void:
	await _loaded()
	await _both_packed(87.0)
	await _train(FRONT, 5.0, 1.0)


## from the bench: the two horses, and a look back at what follows
func f_drive() -> void:
	await _loaded()
	await _both_packed(60.0)
	await _on_seat(0)
	_friends()
	t.act("rein", [1])
	await secs(1.0)
	t.act("rein", [2])
	await secs(1.5)
	roll(true)
	await secs(3.5)
	for look: Array in [[true, 4.6], [false, 3.4]]:
		var from := [c.yaw, c.pitch]
		for i in int(look[1] * fps()):
			var d: Vector3 = (kc.cart.global_position + Vector3.UP if look[0] else t._pose * Vector3(9.0, 1.2, 0)) - c.head
			var e := smoothstep(0.0, 1.3, i / fps())
			var by := wrapf(atan2(-d.x, -d.z) - from[0], 0.0, TAU) if look[0] else wrapf(atan2(-d.x, -d.z) - from[0], -TAU, 0.0)      # over the same shoulder and back
			c.yaw = from[0] + by * e
			c.pitch = lerpf(from[1], atan2(d.y, Vector2(d.x, d.z).length()), e)
			await get_tree().process_frame
	roll(false)


func f_there() -> void:
	await _loaded()
	await _both_packed(t.way.long - Travel.HORSE - Travel.CLEAR - 0.3)
	await _on_seat(0)
	t.act("rein", [1])
	await secs(3.0)
	roll(true)
	await hop()
	await there()
	await go_to(5.2, -5.4, t._pose * Vector3(-2.0, 0.8, 0))
	await see(t._pose * Vector3(-2.5, 1.0, 0), 1.0)
	await secs(1.0)
	roll(false)


## how fast the head turns while pulling, degrees a second
func turns() -> void:
	await _loaded()
	await _both_packed(Train.WAITS)
	tr.hooked = false
	tr.u = tr._from
	await hop() if c.sits.is_valid() else await secs(0.1)
	var last := [c.yaw, c.pitch]
	var most := {}
	var look := func() -> void:
		var by := absf(angle_difference(last[0], c.yaw)) * 60.0
		var k := snappedf(tr.goal() - tr.u, 0.5)
		most[k] = maxf(most.get(k, 0.0), rad_to_deg(by))
		last[0] = c.yaw
	get_tree().process_frame.connect(look)
	await pull_it()
	get_tree().process_frame.disconnect(look)
	print("TURNS ", most)


## what goes up and down with the roof, and what lies on the counter: does anything float beside the cart?
func rides() -> void:
	await _loaded()
	await _both_packed(40.0)
	for r: Array in tr._signs + tr._rides:
		print("RIDES %s %s %s" % [(r[0] as Node).name if r[0].get_script() == null else (r[0].get_script() as Script).resource_path.get_file() + " " + str(r[0].name), (r[1] as Transform3D).origin.snappedf(0.01), KitchenComes.NEW.affine_inverse() * (r[1] as Transform3D).origin])




## is there room for the travelers' two bundles beside the lane?
func bundles() -> void:
	await _loaded()
	var g: Dictionary = Places.GROUND.gifts
	for off: Vector2 in [Vector2.ZERO, Vector2(-1.8, 0), Vector2(-2.2, 0), Vector2(-2.4, 0.3), Vector2(-2.4, -0.6), Vector2(-2.2, -1.2), Vector2(-2.6, 0)]:
		var p: Vector2 = g.at + off
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(2.5, 1.2, 1.2)
		q.shape = b
		q.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(g.turn)), Vector3(p.x, Clearing.high(p) + 0.75, p.y))
		var hits: Array = k.get_world_3d().direct_space_state.intersect_shape(q, 8).map(func(h: Dictionary) -> String: return str(h.collider.name) + " " + str(h.collider.get_parent().name))
		var near := 9.0
		for i in 400:                                          # how near its corners come to the middle of the lane
			for c_: Vector2 in [Vector2(1.15, 0.5), Vector2(-1.15, 0.5), Vector2(1.15, -0.5), Vector2(-1.15, -0.5), Vector2(0, 0.5), Vector2(0, -0.5)]:
				var w := q.transform * Vector3(c_.x, 0, c_.y)
				near = minf(near, t.way.at(i * 0.1).distance_to(Vector2(w.x, w.z)))
		var ground := []
		for c_: Vector2 in [Vector2(1.15, 0.5), Vector2(-1.15, 0.5), Vector2(1.15, -0.5), Vector2(-1.15, -0.5)]:
			var w := q.transform * Vector3(c_.x, 0, c_.y)
			ground.append(snappedf(Clearing.high(Vector2(w.x, w.z)), 0.01))
		print("BUNDLES %s at %s: %s, %.2f m from the lane's middle, ground %s" % [off, p, hits, near, ground])


## -- film undo journey : it is all taken off again, by hand, and both horses go home
func undo() -> void:
	await _loaded()
	_low()
	await put(-3.6, 1.5, Vector2(-5.8, 3.5), -0.1)
	await the_pair()
	t.poles.lay("")                                          # something isn't on the cart any more: now it can be undone
	await frames(4)
	for n in [0, 1]:
		var one := tr.traces[n]
		var out := one.outer()
		var me := one.bar_at(1.0).origin + tr.horse_of(n).global_basis.x * out * 0.95
		var round_ := [flat_(t._pose * Vector3(6.6, 0, 1.6 * out)), flat_(t._pose * Vector3(4.4, 0, 1.6 * out))]
		if n == 1:
			round_ = [flat_(t._pose * Vector3(4.4, 0, 1.6)), flat_(t._pose * Vector3(6.6, 0, 1.6)), flat_(t._pose * Vector3(6.6, 0, -1.6)), flat_(t._pose * Vector3(4.4, 0, -1.6))]
		await to_(me.x, me.z, one.grip(0.0), round_)
		await click(one.grip(0.0), 0.5, 6.0)
		check("the bar of horse %d is off the cart" % n, not tr.fast(n), state())
	check("they are not tied together any more", not tr.strap and not tr.hung and not t.reins and not tr.reins, state())
	t.pot.hang("chain")
	t.wedge.lay("wheel")
	print("   %.1f s until both are home" % await wait_until(func() -> bool: return not tr._here and not t.harnessed() and tr._calls == 0 and t._calls == 0, 60.0))
	check("both are home", t.horse.position.distance_to(Places.at("horse").origin) < 0.2 and tr.horse().position.distance_to(Train.STALL) < 0.2, [t.horse.position, tr.horse().position])
	await secs(1.0)
	check("the pole lies on the ground", t.harness.up == 0.0 and tr.lift == 0.0, [t.harness.up, tr.lift])
	print("UNDO %d wrong" % bad)
