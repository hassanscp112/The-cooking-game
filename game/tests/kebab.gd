extends "res://tests/moving.gd"
## Kebab on the manqal:   godot --headless --fixed-fps 60 res://tests/kebab.tscn [-- _browning ...]
## (the hands and the walking come from tests/moving.gd)


func tests() -> Array[Callable]:
	var burgers := k.get_node_or_null("Burger") as Burgers       # it takes balls out of the basin: not here
	if burgers:
		k.vanish(burgers.plate)
		k.parts.erase(burgers)
		burgers.free()
	var tables: Array[Callable] = [_grill_times, _spearing_times]       # only printed when they are asked for
	var all: Array[Callable] = [_browning, _camp_heat, _soft_meat, _chopping, _onion, _kneading, _holding, _squashing, _grilling, _falling_off, _lighting, _laying_turning, _coal_and_fan, _friends_get_it, _spearing, _roasting, _pulling, _in_a_bread, _grabbing, _moved, _a_guest]
	return all + tables if OS.get_cmdline_user_args() else all


## seconds until a place is this brown
func _until(goal: float, heat: float, wet: float, sugar := 0.0) -> float:
	var b := 0.0
	var t := 0.0
	while b < goal and t < 300.0:
		wet = Browning.dry(wet, heat, 0.1)
		b = Browning.brown(b, heat, wet, 0.1, sugar)
		t += 0.1
	return t


func _browning() -> void:
	var good_ := _until(Browning.GOLDEN, 0.8, 0.0)
	var burnt := _until(Browning.BURNT, 0.8, 0.0)
	print("golden %.1f s, brown %.1f, dark %.1f, burnt %.1f; wet: brown %.1f; gentle 0.5: brown %.1f; full: burnt %.1f; sweet: burnt %.1f" % [good_, _until(Browning.BROWN, 0.8, 0.0), _until(Browning.DARK, 0.8, 0.0), burnt,
			_until(Browning.BROWN, 0.8, 1.0), _until(Browning.BROWN, 0.5, 1.0), _until(Browning.BURNT, 1.0, 0.0), _until(Browning.BURNT, 0.8, 0.0, 1.0)])
	check("golden comes well before burnt", good_ > 4.0 and burnt > good_ * 2.0, [good_, burnt])
	check("wet food browns later", _until(Browning.BROWN, 0.8, 1.0) > _until(Browning.BROWN, 0.8, 0.0) + 1.5)
	check("sweet food burns sooner", _until(Browning.BURNT, 0.8, 0.0, 1.0) < burnt * 0.5)
	check("a warm place does not brown", _until(Browning.GOLDEN, 0.29, 0.0) > 299.0)
	var b := PackedFloat32Array([0.0, 0.5, 1.2, 0.3])
	var w := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
	var h := PackedFloat32Array([0.8, 0.8, 0.9, 0.0])
	var one := Browning.brown(0.5, 0.8, 0.0, 0.25)
	var most := Browning.step(b, w, h, 0.25)
	check("many at once give the same as one by one", is_equal_approx(b[1], one) and is_equal_approx(w[0], Browning.dry(1.0, 0.8, 0.25)), [b, w, one])
	check("it says how much changed", most > 0.0 and is_equal_approx(b[3], 0.3) and b[2] <= Browning.COAL, [most, b])
	check("brown never goes back", b[1] > 0.5 and Browning.brown(0.5, 0.0, 1.0, 5.0) == 0.5)
	check("shares", is_equal_approx(Browning.share(PackedFloat32Array([0.0, 0.5, 0.9, 1.1]), 0.35, 1.0), 0.5))


func _camp_heat() -> void:
	var at := func(far: float, high: float, facing: Vector3) -> float: return Heat.camp(Clearing.FIRE + Vector3(far, high, 0), facing)
	print("camp fire, facing it: ", [[0.6, 0.3], [0.6, 0.8], [0.85, 0.3], [1.05, 0.3], [1.05, 0.8], [1.5, 0.3]].map(func(p: Array) -> float: return snappedf(at.call(p[0], p[1], Vector3.LEFT), 0.01)), " turned away ", snappedf(at.call(0.6, 0.3, Vector3.RIGHT), 0.01))
	check("nearer is hotter", at.call(0.6, 0.3, Vector3.LEFT) > at.call(1.05, 0.3, Vector3.LEFT) + 0.2)
	check("lower is hotter", at.call(0.8, 0.3, Vector3.LEFT) > at.call(0.8, 0.8, Vector3.LEFT) + 0.05)
	check("the far side gets little", at.call(0.6, 0.3, Vector3.RIGHT) < 0.1)
	check("nothing at the counter", Heat.camp(Vector3(0, 1.0, 0.4)) == 0.0)


# ------------------------------------------------------------ squeezing

func part() -> Manqal:
	return k.get_node("Manqal")


const SPREAD := [0, 2, 4, 6, 9, 11, 13, 15]        # eight irons from the gentle end to the hot one
const TOGETHER := [5, 6, 7, 8, 9, 10, 11, 12]      # and side by side, where a hand reaches them all


## stands before the manqal on the cooks' side, right in front of this place of the world, and looks at it
func at_manqal(look: Vector3, aside := 0.0) -> void:
	var m := part()
	var p := m.to_global(Vector3(clampf(m.to_local(look).x + aside, -0.6, 0.6), 0, -0.65))
	await stand(p.x, p.z, look)


## squeezes along the iron the way a player does: there and back over `from`..`to`, once in `round_` seconds
func knead(m: Meat, secs: float, from: float, to: float, round_: float) -> void:
	var n := int(secs / Meat.STEP)
	var was := (from + to) * 0.5
	var beat := 0.0
	var marked := false
	for i in n:
		var s := (from + to) * 0.5 + sin(TAU * i * Meat.STEP / round_) * (to - from) * 0.5
		beat += absf(s - was) / 0.052 + Meat.STEP / 0.62
		if beat >= 1.0:
			beat = fmod(beat, 1.0)
			marked = false
		var hard := smoothstep(0.05, 0.32, beat) * (1.0 - smoothstep(0.62, 0.92, beat))
		m.squeeze(s, hard, s - was)
		if beat > 0.4 and not marked:
			marked = true
			m.mark(s, 1.0)
		was = s


func _row(m: Meat) -> String:
	var t := ""
	for i in range(0, Meat.RINGS, 3):
		t += "%d " % roundi(m.a[i] / Meat.GOOD * 10.0)
	return t


func _soft_meat() -> void:
	var m := Meat.new()
	m.put(Mix.new({lamb = 130.0, tail_fat = 35.0}, 1.0, 1.0), 0.22)
	check("a handful weighs what it weighed", absf(m.grams() - 165.0) < 0.1, m.grams())
	print("ball      ", _row(m))
	check("a ball only stuck on is loose and uneven", m.hold() < 0.1 and m.even() < 0.75, [m.hold(), m.even()])
	for secs: float in [1.0, 2.0, 3.0, 4.0]:
		knead(m, 1.0, 0.12, 0.33, 1.6)
		print("after %.0f s  " % secs, _row(m), " even %.2f hold %.2f long %.0f mm" % [m.even(), m.hold(), (m.span().y - m.span().x) * 1000])
	check("squeezing loses nothing", absf(m.grams() - 165.0) < 0.1, m.grams())
	check("four seconds make a good one", m.even() > 0.6 and m.hold() > 0.8 and m.span().y - m.span().x > 0.13, [m.even(), m.hold(), m.span()])
	var t := m.thick((m.span().x + m.span().y) * 0.5)
	check("it is flat, thick and as wide as three fingers", t.x > t.y * 1.8 and t.x > 0.024 and t.x < 0.034, t)
	knead(m, 20.0, 0.06, 0.38, 2.0)
	print("too long  ", _row(m), " even %.2f hold %.2f long %.0f mm" % [m.even(), m.hold(), (m.span().y - m.span().x) * 1000])
	check("on and on: still nothing lost, nothing thinner than nothing", absf(m.grams() - 165.0) < 0.2 and Array(m.a).all(func(x: float) -> bool: return x >= 0.0 and is_finite(x)), m.grams())
	var one := Meat.new()
	one.put(Mix.new({lamb = 330.0}, 1.0, 1.0), 0.22)
	knead(one, 2.0, 0.20, 0.24, 2.0)
	print("one place ", _row(one), " even %.2f hold %.2f" % [one.even(), one.hold()])
	check("only squeezed in the middle: two lumps beside a thin place", one.even() < m.even())
	var w := m.pack()
	var o := Meat.new()
	o.unpack(bytes_to_var(var_to_bytes(w)))
	check("a friend who comes late gets the same", is_equal_approx(o.grams(), m.grams()) and absf(o.dent[100] - m.dent[100]) < 0.0001 and is_equal_approx(o.mix.share("lamb"), m.mix.share("lamb")), var_to_bytes(w).size())
	var us := Time.get_ticks_usec()
	for i in 100:
		m.squeeze(0.2, 0.8, 0.002)
	var a := Time.get_ticks_usec()
	for i in 100:
		m._draw_shape()
	print("cost: a step %.3f ms, a new shape %.3f ms" % [(a - us) / 100000.0, (Time.get_ticks_usec() - a) / 100000.0])
	for x: Meat in [m, one, o]:
		x.free()


## in front of the butcher's block, the back to the cart
func at_block() -> void:
	var p := part().butcher.out(Vector2(0.0, 0.62))
	await stand(p.x, p.y, part().butcher.place(Vector2.ZERO).origin)


func _squashing() -> void:
	var sk := thing("skewer", 1) as Skewer
	var bowl := thing("basin") as Basin
	bowl.fill_with(Manqal.first_mix())
	await at_manqal(sk.global_transform * Vector3(0, 0, -0.1))
	await click()
	await wait(0.9)
	sk = f.hand().held as Skewer                              # they lie close together, one of them
	check("takes a skewer", sk != null)
	var had := bowl.mix.grams()
	await at_block()
	f.look_to(bowl.global_position + Vector3.UP * 0.02)
	await wait(0.1)
	check("the bowl says squash", f.job == "squash", f.job)
	f.grip = true
	await wait(0.9)
	check("a handful is on the iron", sk.meat.grams() > 150.0 and absf(had - bowl.mix.grams() - sk.meat.grams()) < 0.5, [had, bowl.mix.grams(), sk.meat.grams()])
	for i in 6:
		for n in 40:
			f.drag += Vector2(0.34 / 40.0 * (1 if i % 2 else -1) * (0.5 if i == 0 else 1.0), 0)
			await get_tree().process_frame
	print("by hand   ", _row(sk.meat), " even %.2f hold %.2f" % [sk.meat.even(), sk.meat.hold()])
	check("by hand it gets even and firm", sk.meat.even() > 0.65 and sk.meat.hold() > 0.7, [sk.meat.even(), sk.meat.hold()])
	f.grip = false
	await wait(1.0)
	check("and it stays in the hand", f.hand().held == sk and f.state == FlatHands.CARRY, f.state)
	check("the left hand has nothing left in it", f.other().get_children().filter(func(n: Node) -> bool: return n is Meat).is_empty())
	await at_block()
	f.look_to(bowl.global_position + Vector3.UP * 0.02)
	await click()
	await wait(2.0)
	check("a click brings a second handful, too", sk.meat.grams() > 290.0, sk.meat.grams())


# ------------------------------------------------------------ on the coals

## lets the coals and the meat go on for `secs`, turned over every `turns` seconds (0: never), fanned every `fans` seconds
func grill(secs: float, turns := 8.0, fans := 0.0) -> void:
	var m := part()
	m.irons.seat()
	for n in int(secs * 4.0):
		if turns > 0.0 and n % int(turns * 4.0) == int(turns * 4.0) - 1:
			m.turn((1 << Manqal.PLACES) - 1, 1.0)
			for o: Dictionary in m.slots:
				o.roll = o.goal
			m._hold_skewers(0.0)
			m.irons.seat()
		if fans > 0.0 and n % int(fans * 4.0) == 0:
			for x in [-0.6, -0.4, -0.2, 0.0, 0.2, 0.4, 0.6]:
				m.blow(x, 0.6)
		m.coals.step(0.1)
		m.coals.step(0.15)
		m._cook(0.25)
		m.coals._flying(0.25)


func full(n: int, mix: Mix = null, where := SPREAD) -> Array:
	var out := []
	for i in Manqal.SKEWERS - Butcher.RACK:                    # the others out of the way
		var o := part().slot_of(Manqal.iron(i))
		if o >= 0:
			part().slots[o].id = -1
	for i in n:
		var s: Skewer = k.thing(Manqal.iron(i))
		s.meat.made((mix if mix else Manqal.first_mix()).copy().take(300.0), 300.0)
		part()._lay(s.id, where[i], 0.0)
		out.append(s)
	for i in range(n, Manqal.SKEWERS - Butcher.RACK):
		part()._lay(Manqal.iron(i), part().free_slot(Manqal.slot_x(where[i % 8])), 0.0)
	return out


func _table(what: String, turns: float, fans: float, times: Array) -> void:
	part().coals.settled()
	var s := full(8)
	var t := 0.0
	print(what)
	for till: float in times:
		grill(till - t, turns, fans)
		t = till
		var row := []
		for i: int in [0, 3, 7]:
			var j: Dictionary = s[i].meat.judge()
			row.append("done %.2f brown %.2f golden %.2f burnt %.2f raw %.2f" % [j.done, j.brown, j.golden, j.burnt, j.raw])
		print("  %3d s | " % t, " | ".join(row))


func _grill_times() -> void:
	_table("turned every 8 s", 8.0, 0.0, [15.0, 30.0, 45.0, 60.0, 75.0, 90.0, 120.0])
	_table("turned every 8 s, fanned", 8.0, 1.5, [15.0, 30.0, 45.0, 60.0, 90.0])
	_table("never turned", 0.0, 0.0, [10.0, 20.0, 30.0, 45.0])


func _grilling() -> void:
	var m := part()
	m.coals.settled()
	var s := full(8)
	var had: float = s[5].meat.grams()
	grill(62.0)
	var j: Dictionary = s[5].meat.judge()
	check("a minute with turning makes a good one", j.done > 0.95 and j.done < 1.3 and j.golden > 0.5 and j.burnt < 0.05 and j.raw == 0.0, j)
	check("the gentle end is slower", s[0].meat.judge().brown < j.brown - 0.1, s[0].meat.judge().brown)
	check("it gets smaller and loses nothing", s[5].meat.grams() > had - 0.5, s[5].meat.grams())
	grill(60.0)
	j = s[7].meat.judge()
	check("two minutes at the hot end burn it", j.burnt > 0.4, j)
	check("and dry it out", j.done > 1.35, j.done)
	# fire that is too hot: black outside, raw inside
	m.coals.settled()
	for i in m.coals.cells:
		m.coals.hot[i] = 1.0
		m.coals.wild[i] = 1.0
	s = full(8)
	for i in 5:
		m.coals.wild.fill(1.0)
		grill(5.0, 0.0)
	j = s[7].meat.judge()
	print("in open flames, 25 s: ", j)
	check("open flames make it dark while it is still raw inside", j.golden + j.burnt > 0.2 and j.done < 1.0, j)


func _falling_off() -> void:
	var m := part()
	m.coals.settled()
	var s := full(8)
	grill(21.0, 0.0)
	var low := 0.0
	for h in s[4].meat.hang:
		low = maxf(low, h)
	check("not turned for 21 s, it hangs down but holds", low > 0.002 and s[4].meat.grams() > 280.0, low)
	grill(9.0, 4.0)
	var now := 0.0
	for h in s[4].meat.hang:
		now = maxf(now, h)
	check("turned over, it settles back", now < low * 0.6, [low, now])
	s = full(8)
	grill(40.0, 0.0)
	var left := 0
	for x: Skewer in s:
		left += int(x.meat.grams() > 200.0)
	check("never turned, it falls into the coals", left < 8, left)
	await wait(12.0)
	check("and what fell burns away", m._falling.is_empty(), m._falling.size())
	# meat nobody kneaded
	var wet := Manqal.first_mix()
	wet.worked = 0.0
	wet.mixed = 0.3
	s = full(8, wet)
	m.coals.settled()
	grill(24.0, 8.0)
	left = 0
	for x: Skewer in s:
		left += int(x.meat.grams() > 200.0)
	check("meat nobody kneaded does not hold, even turned", left < 6, left)


## the stick out of the camp fire lights the coals, and the glow creeps on
func _lighting() -> void:
	var m := part()
	m.coals.empty()
	var b: Item = k.thing(Manqal.FIRST + Manqal.BRAND)
	check("it lies in the camp fire", b.global_position.distance_to(Clearing.FIRE) < 0.8 and b.shelved)
	var foot := Vector2(b.global_position.x, b.global_position.z)
	foot += (foot - Vector2(Clearing.FIRE.x, Clearing.FIRE.z)).normalized() * 0.65
	await stand(foot.x, foot.y, b.global_position)
	await click()
	await wait(0.8)
	check("takes it out", f.hand().held == b and b.burns())
	await at_manqal(m.global_position + Vector3.UP * 0.1)
	f.grip = true
	await wait(1.5)
	check("nothing burns without charcoal", m.coals.glow == 0.0)
	f.grip = false
	await wait(0.5)
	m.tip(0.0, 0.0, 1.0)
	m.tip(-0.2, 0.0, 1.0)
	m.tip(0.2, 0.0, 1.0)
	await at_manqal(m.global_position + Vector3.UP * 0.1)
	check("the stick says light", f.job == "light", f.job)
	f.grip = true
	var t := 0.0
	while t < 6.0 and not Array(m.coals.hot).any(func(h: float) -> bool: return h >= 0.3):
		await wait(0.25)
		t += 0.25
	print("caught after %.1f s" % t)
	check("held to it for a moment, it catches", t < 4.0, t)
	f.grip = false
	await wait(0.4)
	var lit := func() -> int:
		var n := 0
		for h in m.coals.hot:
			n += int(h >= 0.3)
		return n
	var calm := Coals.new(2, Manqal.BED)
	calm.unpack(m.coals.pack())
	var at: int = lit.call()
	for i in 200:
		calm.step(0.1)
		if i % 8 == 0:
			for x in [-0.2, 0.0, 0.2]:
				m.coals.blow(x, 0.6)
		m.coals.step(0.1)
	var slow := 0
	for h in calm.hot:
		slow += int(h >= 0.3)
	print("lit at first %d, 20 s later %d, fanned %d of %d" % [at, slow, lit.call(), m.coals.cells])
	check("the glow creeps on by itself", slow > at + 4)
	check("and faster when somebody fans", lit.call() > slow * 1.3, lit.call())
	await stand(-0.25, -1.12, Vector3(-0.25, 1.0, -0.64))
	await click()
	await wait(3.0)
	check("put down, it goes back into the fire", b.shelved and b.global_position.distance_to(Clearing.FIRE) < 0.8, b.global_position)
	calm.free()


func _laying_turning() -> void:
	var m := part()
	m.coals.settled()
	full(3, null, TOGETHER)
	var s: Skewer = k.thing(Manqal.iron(1))
	var at := m.slot_of(s.id)
	await at_manqal(m.place_of(at) * Vector3(0, 0, -0.1))
	check("a hand on it says turn", f.job == "turn", f.job)
	await click()
	await wait(0.8)
	check("a click takes the skewer", f.hand().held == s and m.slot_of(s.id) < 0, m.slots[at].id)
	await at_manqal(m.place_of(at) * Vector3(0, 0, -0.15))
	check("with it in the hand it says lay", f.job == "lay", f.job)
	await click()
	await wait(1.0)
	check("and it lies in the notch again", f.hand().held == null and m.slot_of(s.id) == at and s.global_position.distance_to(m.place_of(at).origin) < 0.02, [m.slot_of(s.id), s.global_position])
	# one swipe turns all it passes
	var was := []
	for x: Dictionary in m.slots:
		was.append(x.goal)
	await at_manqal(m.place_of(at - 2) * Vector3(0, 0, 0.05))
	f.grip = true
	await wait(0.15)
	for n in 50:
		f.drag += Vector2(-0.80 / 50.0, 0)
		await get_tree().process_frame
	await wait(0.4)
	f.grip = false
	await wait(0.4)
	var over := 0
	for i in Manqal.PLACES:
		over += int(absf(angle_difference(m.slots[i].goal, was[i])) > 2.0)
	check("one swipe turns them all over", over == m.slots.filter(func(x: Dictionary) -> bool: return x.id >= 0).size() and over >= 5, over)
	check("nobody took one", f.hand().held == null)
	var g: float = m.slots[at + 1].goal
	await at_manqal(m.place_of(at + 1) * Vector3(0, 0, 0.05))
	f.grip = true
	await wait(0.6)
	check("friends see this hand at work, though it is empty", f.busy(f.hand()) and not f.busy(f.other()))
	await wait(0.2)
	f.grip = false
	await wait(0.4)
	check("held still, only this one turns", absf(angle_difference(m.slots[at + 1].goal, g)) > 2.0 and f.hand().held == null)


func _coal_and_fan() -> void:
	var m := part()
	m.coals.empty()
	var b: Item = k.thing(Manqal.FIRST + Manqal.CHARCOAL)
	await at_manqal(b.global_position + Vector3.UP * 0.1)
	await click()
	await wait(0.8)
	check("takes the charcoal", f.hand().held == b)
	await at_manqal(m.to_global(Vector3(0.6, 0.1, 0)))
	check("it says tip", f.job == "coal", f.job)
	f.grip = true
	await wait(0.8)
	for n in 140:
		f.drag += Vector2(0.80 / 140.0, 0)
		await get_tree().process_frame
	f.grip = false
	await wait(0.6)
	var sum := 0.0
	for a in m.coals.amount:
		sum += a / m.coals.cells
	check("one swipe fills most of it", sum > 0.4, sum)
	k.release(f.hand())
	k.go_home(b)
	await wait(0.5)
	m.coals.settled()
	var a := m.coals.hot[m.coals.cell(0.0, 0.0)]
	var fan: Item = k.thing(Manqal.FIRST + Manqal.FAN)
	await at_manqal(fan.global_transform * Vector3(0.1, 0, -0.2))
	await click()
	await wait(0.8)
	check("takes the fan", f.hand().held == fan)
	await at_manqal(m.to_global(Vector3(0.0, 0.1, 0)))
	check("it says fan", f.job == "fan", f.job)
	f.grip = true
	await wait(0.4)
	for n in 120:
		f.drag += Vector2(0, 0.04 * (1 if n / 8 % 2 else -1))
		await get_tree().process_frame
	var b2 := m.coals.hot[m.coals.cell(0.0, 0.0)]
	check("two seconds of fanning make it glow", b2 > a + 0.08, [a, b2])
	f.grip = false
	await wait(0.4)
	fan.boss = k.me()
	k.release(f.hand())
	k.go_home(fan)
	await wait(0.5)
	check("the fan hangs at its post again", fan.shelved or fan.global_position.distance_to(fan.home.origin) < 0.05, fan.global_position)


func _friends_get_it() -> void:
	var m := part()
	m.coals.settled()
	full(2)
	grill(30.0)
	var w: Array = bytes_to_var(var_to_bytes(m.pack()))
	var n := Coals.new(2, Manqal.BED)
	n.unpack(w[0])
	check("a late friend gets the coals", absf(n.hot[20] - m.coals.hot[20]) < 0.01 and w[1].size() == Manqal.PLACES)
	n.free()
	var a: Meat = k.thing(Manqal.iron(0)).meat
	var b := Meat.new()
	b.unpack(bytes_to_var(var_to_bytes(a.pack())))
	b.done.fill(0.0)
	b.unpack_fire(bytes_to_var(var_to_bytes(a.pack_fire())))
	check("and how far the meat is", absf(b.judge().done - a.judge().done) < 0.02 and absf(b.judge().brown - a.judge().brown) < 0.02, [a.judge().done, b.judge().done])
	print("told: coals %d bytes, meat %d bytes" % [w[0].size(), var_to_bytes(a.pack_fire()).size()])
	b.free()
	var t := Time.get_ticks_usec()
	full(8)
	for i in 40:
		m._cook(0.25)
	var u := Time.get_ticks_usec()
	for i in 100:
		m.coals.step(0.1)
	print("cost: cooking 8 skewers %.2f ms (4 a second), a coal step %.2f ms (10 a second)" % [(u - t) / 40000.0, (Time.get_ticks_usec() - u) / 100000.0])


# ------------------------------------------------------------ pieces on the iron

## a food cut all over into cubes this big. They lie in rows round this place of the block, the smallest ones left out
func cubes(kind: String, step: float, at: Vector2, most := 99) -> Array[Food]:
	var b := part().butcher
	var bits: Array[Food] = [k.make(kind, k.new_id(), b.place(at))]
	var cuts := k.get_node("Cuts")
	for n: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var more := true
		while more:
			more = false
			for it: Food in bits.duplicate():
				var r := it.lump.along(n)
				if r.y - r.x > step * 1.5:
					var o: Food = cuts._split(it, n, r.x + step, k.new_id(), true, 1)
					if o:
						bits.append(o)
						more = true
	bits.sort_custom(func(x: Food, y: Food) -> bool: return x.volume() > y.volume())
	while bits.size() > most:
		k.vanish(bits.pop_back())
	for i in bits.size():
		var low := 0.0
		for q in bits[i]._pts:
			low = minf(low, q.y)
		bits[i].global_transform = b.place(at + Vector2((i % 4 - 1.5) * 0.045, int(i / 4.0) * 0.045)) * Transform3D(Basis(), Vector3(0, 0.001 - low, 0))
		bits[i].reset_physics_interpolation()
	return bits


## a skewer in the hand, held on the first of eight cubes: they go on one after the other
func _spearing() -> void:
	var irons := part().irons
	var bowl := thing("basin")
	k.vanish(bowl) if bowl else null
	var bits := cubes("lamb", 0.036, Vector2(-0.02, 0.05), 8)
	await wait(0.3)
	var lying := bits.filter(func(b: Food) -> bool: return b.global_position.y > 0.8).size()
	check("eight cubes lie on the block", lying == 8, lying)
	var sk := k.thing(Manqal.iron(Manqal.SKEWERS - 1)) as Skewer
	check("three skewers wait on the rack over the block", sk.shelved and part().slots.filter(func(o: Dictionary) -> bool: return o.id >= 0).size() == Manqal.SKEWERS - 3)
	await at_block()
	f.look_to(sk.global_transform * Vector3(0, 0, -0.1))
	await click()
	await wait(0.8)
	sk = f.hand().held as Skewer
	check("one is taken off the rack", sk != null)
	f.look_to(bits[0].global_position)
	await wait(0.15)
	check("a cube says spear", f.job == "spear", f.job)
	f.grip = true
	var t := 0.0
	while sk.pieces.all.size() < 8 and t < 8.0:
		await wait(0.1)
		t += 0.1
	f.grip = false
	await wait(0.6)
	print("speared %d cubes in %.1f s, %.0f mm of the iron" % [sk.pieces.all.size(), t, (sk.end() - Meat.START) * 1000.0])
	check("holding the button puts them all on", sk.pieces.all.size() == 8 and t < 5.0, [sk.pieces.all.size(), t])
	var far := 0.0
	var order: Array[float] = []
	for it: Food in sk.pieces.things():
		var p := sk.to_local(it.global_transform * it.heart())
		far = maxf(far, Vector2(p.x, p.y).length())
		order.append(-p.z)
	var row := order.duplicate()
	row.sort()
	check("each sits right on the iron, one behind the other", far < 0.004 and row == order, [far, order])
	check("none sits past the tip", order[-1] < Skewer.TIP, order)
	check("no meat goes on over them", sk.room() == 0.0)
	# late friend: the same pieces in the same places
	var b := Skewer.new()
	b.meat.free()
	b.meat = Meat.new()
	b.pieces.unpack(bytes_to_var(sk.pack())[1])
	check("a late friend hears of all eight", b.pieces.all.size() == 8 and b.pieces.all[3].seat.is_equal_approx(sk.pieces.all[3].seat))
	b.meat.free()
	b.free()
	# a long thing never sits across: that would make a plus sign
	var c: Food = k.make("chili", k.new_id(), part().butcher.place(Vector2(-0.1, 0.0), 90.0))
	var o := k.thing(Manqal.iron(0)) as Skewer
	var seat := irons.seat_on(o, c)
	check("a chili goes on lengthwise", seat and absf((seat[0].basis * Vector3(0, 0, 1)).z) > 0.9, seat)
	k.vanish(c)
	# full
	var many := 0
	for i in 6:
		var m: Food = k.make("tomato", k.new_id(), part().butcher.place(Vector2(-0.1, 0.0)))
		many += int(irons.thread(o, m))
	check("four or five tomatoes fill an iron", many in [4, 5], many)


## over good coals, turned every 8 seconds
func _roasting() -> void:
	var m := part()
	m.coals.settled()
	var ms := Morsels.at(k)
	var sk := k.thing(Manqal.iron(3)) as Skewer
	var two := k.thing(Manqal.iron(4)) as Skewer
	m._lay(sk.id, m.free_slot(0.15), 0.0)
	m._lay(two.id, m.free_slot(0.25), 0.0)
	for it in cubes("lamb", 0.036, Vector2.ZERO, 6):
		m.irons.thread(sk, it)
	for i in 3:
		m.irons.thread(two, k.make("tomato", k.new_id(), m.butcher.place(Vector2.ZERO)) as Food)
	await wait(0.3)
	var it := sk.pieces.things()[2]
	var t := two.pieces.things()[1]
	grill(75.0)
	print("lamb after 75 s: done %.2f %s, tomato %.2f %s" % [ms.of(it).done, m.irons.sear(it).brown, ms.of(t).done, m.irons.sear(t).brown])
	check("a cube of lamb is done after about as long as a kebab", ms.of(it).done > 0.85 and ms.of(it).done < 1.2, ms.of(it).done)
	check("it is brown on both sides and not burnt", m.irons.sear(it).brown[1] > 0.35 and m.irons.sear(it).brown[4] > 0.35 and ms.of(it).black < 0.1, m.irons.sear(it).brown)
	check("a tomato has burst by then", m.irons.sear(t).popped, ms.of(t).done)
	check("and is hot", ms.of(t).heat(ms.now) > 60.0, ms.of(t).heat(ms.now))
	var w: Array = bytes_to_var(var_to_bytes(m.irons.pack()))
	check("a late friend hears how brown each one is", w[0].size() >= 9 and w[1].size() == w[0].size() * 12, [w[0].size(), w[1].size()])
	grill(100.0)
	await wait(0.6)
	check("far too long, and the tomatoes slide off", two.pieces.empty(), two.pieces.all.size())
	check("lamb stays on", sk.pieces.all.size() == 6, sk.pieces.all.size())
	check("but it is black", ms.of(it).black > 0.3, [ms.of(it).black, m.irons.sear(it).brown])
	var low := t.global_position.y if is_instance_valid(t) else 0.0
	check("a tomato that fell lies in the coals", low < m.global_position.y + 0.2, low)


## in one long pull: the hand is held down and goes this way, seen by the player
func pull(way: Vector2, secs := 0.7) -> void:
	f.grip = true
	await wait(0.55)
	for n in int(secs * 60.0):
		f.drag += way / (secs * 60.0)
		await get_tree().process_frame
	f.grip = false
	await wait(0.7)


## a skewer with done meat, in the hand
func done_one(i := 3) -> Skewer:
	part().coals.settled()
	full(5, null, TOGETHER)
	grill(50.0)
	var s := k.thing(Manqal.iron(i)) as Skewer
	await at_manqal(part().place_of(part().slot_of(s.id)) * Vector3(0, 0, -0.1))
	await click()
	await wait(0.8)
	return f.hand().held as Skewer


## out of the hand, back in its notch
func aside(sk: Skewer, i := 3) -> void:
	k._unhold(k.me(), 0)
	part()._lay(sk.id, TOGETHER[i], 0.0)


## a place on the manqal's own board, where nothing else lies: the sumac stands behind it
func on_board(up: float) -> Transform3D:
	return part().board.global_transform * Transform3D(Basis(), Vector3(0.02, up, -0.03))


## A skewer in the hand over a plate or the board: the meat stays there, the iron comes out
func _pulling() -> void:
	var w := part().wraps
	var plate: Item = k.make("plate", k.new_id(), on_board(0.002))
	var sk := await done_one()
	check("a skewer with done meat is in the hand", sk != null and sk.meat.judge().done > 0.7)
	if sk == null:
		return
	var g := sk.meat.grams()
	var done: float = sk.meat.judge().done
	await at_manqal(plate.global_position)
	check("over a plate it says pull", f.job == "pull", f.job)
	await pull(Vector2(0.55, 0))
	var kebab := thing("kebab") as Kebab
	check("the meat lies on the plate without its iron", kebab != null and sk.bare() and f.hand().held == sk)
	if kebab == null:
		return
	check("all of it, as done as it was", absf(kebab.meat.grams() - g) < 0.5 and absf(kebab.meat.judge().done - done) < 0.05, [kebab.meat.grams(), g, kebab.meat.judge().done, done])
	var p := kebab.global_position - plate.global_position
	check("in the middle of it", Vector2(p.x, p.z).length() < 0.05 and p.y > 0.0 and p.y < 0.06, p)
	# a traveler eats it with its fingers, bit by bit
	plate.fill([kebab])
	w.eaten_from(plate, 0.4)
	var bit := w.handful(plate)
	var cut: Vector2 = (bit.get_child(0) as Meat).paint.get_shader_parameter("bitten") if bit else Vector2.ZERO
	var all := kebab.meat.span()
	check("the fingers take a bit off the end that is left", bit != null and absf(cut.y - lerpf(all.y, all.x, 0.4)) < 0.002 and cut.y - cut.x > 0.02 and cut.y - cut.x < 0.04, [cut, all])
	if bit:
		bit.free()
	w.eaten_from(plate, 1.0)
	check("and then the plate is empty", w.handful(plate) == null and not kebab.meat.visible)
	w.eaten_from(plate, 0.0)
	plate.empty_out()
	var e := w.eats(kebab)
	check("whoever eats it learns what it is", e.what == "kebab" and e.bites.size() > 0 and e.bites[0].heat > 35.0, e)
	# late friend
	var b := Kebab.new()
	b.kind = "kebab"
	b._dress()
	b.unpack(kebab.pack())
	check("a late friend sees the same meat", absf(b.meat.grams() - g) < 0.5 and absf(b.long - kebab.long) < 0.001, [b.meat.grams(), b.long])
	b.free()
	# raw
	sk.meat.made(Manqal.first_mix().copy().take(300.0), 300.0)
	await stand(0.0, -1.15, thing("board").global_position)
	check("raw meat isn't pulled off on the board", f.job != "pull", f.job)
	aside(sk)
	k.vanish(plate)


func _in_a_bread() -> void:
	if not Cards.all.has("flatbread"):
		print("(no flatbread in this kitchen: left out)")
		return
	var m := part()
	var w := m.wraps
	var ms := Morsels.at(k)
	var bread: Item = k.make("flatbread", k.new_id(), on_board(0.004))
	var sk := await done_one()
	if sk == null:
		check("a skewer in the hand", false)
		return
	await at_manqal(bread.global_position)
	check("over a bread it says pull", f.job == "pull", f.job)
	await pull(Vector2(0.55, 0))
	check("the kebab lies in the bread", w.fill_of(bread) != null and w.fill_of(bread).things().size() == 1 and sk.bare())
	var kebab := thing("kebab") as Kebab
	if kebab == null:
		return
	check("the bread lies half open", w.shut_of(bread) > 0.2 and w.shut_of(bread) < 0.6, w.shut_of(bread))
	aside(sk)
	await wait(0.3)
	# sumac, and an onion over it
	var onion := cubes("onion", 0.022, Vector2.ZERO, 8)
	for i in onion.size():
		onion[i].global_transform = bread.global_transform * Transform3D(Basis(), Vector3((i % 2) * 0.03 - 0.015, 0.05, -0.08 + int(i / 2.0) * 0.045))
		onion[i].reset_physics_interpolation()
	await wait(0.5)
	var at := onion[0].global_transform * onion[0].heart()
	check("onion takes sumac", m.strewn(onion[0], "sumac", 0.0, at) and m.strewn(onion[0], "sumac", 0.6, at))
	await wait(0.4)
	check("it tastes of it and shows it", ms.of(onion[0]).tastes.get("sour", 0.0) > 0.0 and m.dusting.on.has(onion[0].id), [ms.of(onion[0]).tastes, m.dusting.on])
	check("so do the pieces close by", m.dusting.on.size() >= 2, m.dusting.on.size())
	await at_manqal(kebab.global_transform * Vector3(0, 0, kebab.long * 0.38))      # beside the bits of onion: on one of them the hand would take that
	check("an empty hand on it says fold", f.job == "fold", f.job)
	f.grip = true
	await wait(0.1)
	for n in 40:
		f.drag += Vector2(0, -0.5 / 40.0)
		await get_tree().process_frame
	await wait(0.3)
	f.grip = false
	await wait(0.6)
	var fill := w.fill_of(bread)
	check("it is folded shut round the meat and the onion", w.folded(bread) and fill.things().size() >= 8, [w.shut_of(bread), fill.things().size()])
	var high := 0.0
	var off := 0.0
	for e in fill.all:
		var box := Wraps.Pile._flat(e.it, e.seat)
		high = maxf(high, box.end.y)
		off = maxf(off, absf(box.get_center().z))
	check("nothing towers over the bread or sticks out of it", high < 0.09 and off < 0.14, [high, off])
	if bread is Flatbread:
		var br := bread as Flatbread
		check("it is rolled up all round and nothing stays behind", br.tube.x == 1.0 and onion.all(func(i: Item) -> bool: return i.inside == bread), [br.tube, onion.filter(func(i: Item) -> bool: return i.inside != bread).size()])
		check("it lies across, its open end to the left", (f.cook.facing().inverse() * bread.global_basis.z).x > 0.95 and bread.global_basis.y.y > 0.95, bread.global_basis)
		var tip := br.drawn().affine_inverse() * kebab.global_transform * Vector3(0, 0, kebab.long * 0.5)
		var end := br.drawn().affine_inverse() * kebab.global_transform * Vector3(0, 0, -kebab.long * 0.5)
		tip = tip if tip.z < end.z else end
		check("the meat looks out a little at the open end", -tip.z > br.tube.y and -tip.z < br.tube.y + 0.05, [tip, br.tube])
	await wait(0.2)
	await click()
	await wait(0.8)
	check("a click takes the bread", f.hand().held == bread, f.hand().held)
	await stand(-0.6, -1.3, Vector3(-0.6, 1.0, -0.4))
	await wait(0.3)
	var seat := bread.global_transform.affine_inverse() * kebab.global_transform
	check("everything in it goes along", kebab.inside == bread and seat.origin.length() < 0.10, seat.origin)
	check("it stays shut", w.folded(bread), w.shut_of(bread))
	var d := Dish.of(k, bread)
	check("it is judged as one dish, with its onion", d.get("what", "") == "kebab" and d.kinds.has("onion") and d.right > 0.5, d)
	check("somebody who has ordered a kebab with onion in a bread gets just that", Orders.compare(d, Orders.order("kebab_bread")).missing.is_empty() and Orders.off(Orders.compare(d, Orders.order("kebab_bread"))) < 2, [Orders.compare(d, Orders.order("kebab_bread")), d.seen])
	# late friend
	var had: Dictionary = bytes_to_var(var_to_bytes(w.pack()))
	check("a late friend hears what lies in it", had.size() == 1 and had[bread.id][1] == 1.0 and had[bread.id][4] == 1.0)
	# eaten
	if bread.has_method("eaten_to"):
		bread.call("eaten_to", 0.5)
	w.eaten_from(bread, 0.5)
	var left: Vector2 = kebab.meat.paint.get_shader_parameter("bitten")
	var span := kebab.meat.span()
	check("half eaten, half of the meat is gone", absf((minf(left.y, span.y) - maxf(left.x, span.x)) / kebab.long - 0.5) < 0.15, [left, span])
	var many := k.items.size()
	k.vanish(bread)
	await wait(0.3)
	check("and when it is eaten nothing is left behind", not is_instance_valid(kebab) and k.items.size() <= many - 9, [many, k.items.size()])


func _grabbing() -> void:
	if not Cards.all.has("flatbread"):
		return
	var m := part()
	var w := m.wraps
	var bread: Item = k.make("flatbread", k.new_id(), on_board(0.004))
	m.coals.settled()
	full(5, null, TOGETHER)
	grill(50.0)
	await at_manqal(bread.global_position)
	await click()
	await wait(0.8)
	check("the bread is in the hand", f.hand().held == bread)
	var s := k.thing(Manqal.iron(3)) as Skewer
	var at := m.slot_of(s.id)
	await at_manqal(m.place_of(at) * Vector3(0, 0, -0.1))
	check("over a skewer it says grab", f.job == "grab", f.job)
	await pull(Vector2(0, 0.55))
	await wait(0.5)
	check("the meat is in the bread and the iron lies bare in its notch", s.bare() and m.slot_of(s.id) == at and w.fill_of(bread) != null and w.fill_of(bread).things().size() == 1, [s.bare(), m.slot_of(s.id)])
	check("the bread is still in the hand", f.hand().held == bread)
	check("the left hand has let go", f.other().held == null)
	check("the iron is where it was", s.global_position.distance_to(m.place_of(at).origin) < 0.03, s.global_position)


## The whole station goes somewhere else, as when a player moves it
func _moved() -> void:
	var m := part()
	full(3)
	m.coals.settled()
	var was := Places.at("manqal")
	var fan: Item = k.thing(Manqal.FIRST + Manqal.FAN)
	var sumac: Item = k.thing(Manqal.FIRST + Manqal.SUMAC)
	var coal: Item = k.thing(Manqal.FIRST + Manqal.CHARCOAL)
	var bread: Item = k.make("flatbread", k.new_id(), on_board(0.004)) if Cards.all.has("flatbread") else null
	await wait(0.8)
	var on := m.on_it()
	check("what lies loose on it", sumac in on and coal in on and (bread == null or bread in on) and not fan in on and on.all(func(it: Item) -> bool: return not it is Skewer), on)
	var old := m.global_transform
	var blocks := k.blocks.size()
	var hot := old * Vector3(0.3, 0.2, 0)
	check("hot over the coals", m.heat_at(hot) > 0.3, m.heat_at(hot))
	for n in 40:                                              # pushed round to somewhere else, a little in every frame
		var before := m.transform
		m.stand_at(Transform3D(was.basis * Basis(Vector3.UP, 0.9 * (n + 1) / 40.0), was.origin + Vector3(-0.5, 0.0, 0.4) * (n + 1) / 40.0))
		var way := m.transform * before.affine_inverse()
		for it: Item in on:                                    # whoever pushes takes these along
			it.global_transform = way * it.global_transform
			it.linear_velocity = Vector3.ZERO
		await get_tree().process_frame
	await wait(0.5)
	check("the irons lie in their notches", range(3).all(func(i: int) -> bool: return k.thing(Manqal.iron(i)).global_position.distance_to(m.place_of(m.slot_of(Manqal.iron(i))).origin) < 0.01))
	check("the fan hangs on its hook", fan.global_position.distance_to(m.global_transform * Manqal.HOOK) < 0.01, m.to_local(fan.global_position))
	check("the sumac stands on the board", absf(sumac.global_position.y - m.board.top) < 0.02 and m.board.gap(Vector2(sumac.global_position.x, sumac.global_position.z)) == 0.0, m.to_local(sumac.global_position))
	check("and belongs there", sumac.home.origin.distance_to(sumac.global_position) < 0.03, sumac.home.origin)
	check("the charcoal is on the shelf", absf(m.to_local(coal.global_position).y - Manqal.SHELF) < 0.03, m.to_local(coal.global_position))
	var end := old * Vector3(0.75, 0.2, 0)                     # where it doesn't stand any more: the end it moved away from
	if end.distance_to(m.global_position) < (old * Vector3(-0.75, 0.2, 0)).distance_to(m.global_position):
		end = old * Vector3(-0.75, 0.2, 0)
	check("the heat went with it", m.heat_at(m.global_transform * Vector3(0.3, 0.2, 0)) > 0.3 and m.heat_at(end) == 0.0, m.heat_at(end))
	check("nobody walks through it, and nothing stays behind", k.blocks.size() == blocks and k.tables.count(m.board) == 1, [k.blocks.size(), blocks])
	await at_manqal(m.place_of(m.slot_of(Manqal.iron(1))) * Vector3(0, 0, -0.1))
	check("one works at it as before", f.job == "turn", f.job)
	m.stand_at(was)
	for it: Item in on:
		k.go_home(it)
	if bread:
		k.vanish(bread)


func _spearing_times() -> void:
	var m := part()
	m.coals.settled()
	var irons := m.irons
	var on := []
	var n := 2
	for w in [["tomato", 0.0], ["lamb", 0.036], ["tail_fat", 0.030], ["onion", 0.034], ["chili", 0.0], ["tomato", 0.033]]:
		var sk: Skewer = k.thing(Manqal.iron(n))
		m._lay(sk.id, n, 0.0)
		n += 1
		var its: Array[Food] = []
		if w[1] > 0.0:
			its = cubes(w[0], w[1], Vector2.ZERO, 5)
		else:
			for i in 3:
				its.append(k.make(w[0], k.new_id(), m.butcher.place(Vector2.ZERO)))
		for it in its:
			irons.thread(sk, it)
		on.append(sk)
	var ms := Morsels.at(k)
	await wait(0.2)
	for i in 6:
		grill(15.0, 7.5)
		for sk: Skewer in on:
			var row := []
			for it in sk.pieces.things().slice(0, 2):
				var a := irons.sear(it)
				row.append("%.2f [%s]" % [ms.of(it).done, " ".join(Array(a.brown).map(func(x: float) -> String: return "%.1f" % x))])
			print("%3d s " % (i * 15 + 15), sk.pieces.things()[0].kind if sk.pieces.things() else "-", "  ", "  ".join(row.slice(0, 3)))


# ------------------------------------------------------------ making the meat

func mince_of(what: Dictionary) -> Mince:
	var b := part().butcher
	var p: Mince = k.make("mince", k.new_id(), b.place(Vector2(-0.15, 0.05)))
	p.shelve(true)
	for kind: String in what:
		p.add(Mix.of(kind, what[kind]), Vector2(0.02, 0.0))
	p.redraw()
	return p


## a slab of lamb and one of tail fat under the knife, until it is mince
func _chopping() -> void:
	var b := part().butcher
	var knife := k.thing(Manqal.FIRST + Manqal.KNIFE)
	for kind: String in ["lamb", "tail_fat"]:
		var it := thing(kind)
		check("a crate has %s" % kind, it != null)
		var cu := k.get_node("Cuts")
		var other: Food = cu._split(it, Vector3.BACK, 0.0, k.new_id(), true, 1)
		var at := b.place(Vector2(-0.15, 0.15 if kind == "lamb" else 0.02))
		for o: Food in [it, other]:
			o.shelve(false)
			o.inside = null
			o.global_transform = at.translated(Vector3(0.045 * (1 if o == it else -1), 0.045, 0))
			o.linear_velocity = Vector3.ZERO
			o.reset_physics_interpolation()
	await wait(0.6)
	await pick(knife)
	check("has the knife of the block", f.hand().held == knife)
	await at_block()
	f.look_to(b.place(Vector2(-0.15, 0.12)).origin)
	await wait(0.4)
	check("the block says chop", f.job == "chop", f.job)
	f.grip = true
	var secs := 0.0
	while secs < 16.0 and k.items.any(func(o: Item) -> bool: return o is Food and b.choppable(o)):
		await get_tree().process_frame
		secs += 1.0 / 60.0
	f.grip = false
	await wait(0.6)
	var piles := k.items.filter(func(o: Item) -> bool: return o is Mince)
	check("one heap of mince", piles.size() == 1, piles.size())
	var m: Mix = piles[0].mix
	print("chopped in %.1f s: %s fine %.2f mixed %.2f, left over %d" % [secs, m.parts, m.fine, m.mixed, k.items.filter(func(o: Item) -> bool: return o is Food and b.choppable(o)).size()])
	for o in k.items:
		if o is Food and b.choppable(o):
			print("  left: %s %.1f cm3 at %s" % [o.kind, o.volume() * 1e6, (b.place(Vector2.ZERO).affine_inverse() * o.global_position).snappedf(0.001)])
	check("both are in it", m.parts.get("lamb", 0.0) > 600.0 and m.parts.get("tail_fat", 0.0) > 280.0, m.parts)
	check("nothing fell off the block", not k.items.any(func(o: Item) -> bool: return o is Food and o.kind in ["lamb", "tail_fat"] and o.cuts > 0 and o.global_position.y < 0.7))
	check("and it is fine by now, but the fat still lies beside the lamb", m.fine > 0.4 and m.mixed > 0.2 and m.mixed < 0.9, [m.fine, m.mixed])


func pick(it: Item) -> void:
	await at_block()
	f.look_to(it.global_position + Vector3.UP * 0.02)
	await wait(0.4)
	await click()
	await wait(0.8)


func _onion() -> void:
	var p := mince_of({onion = 140.0})
	var water: float = p.mix.parts.onion_water
	await pick(p)
	check("two hands take the heap", f.hand().held == p)
	var bowl := thing("water_bowl")
	await at_block()
	f.look_to(bowl.global_position + Vector3.UP * 0.03)
	await wait(0.4)
	check("over the bowl it says squeeze", f.job == "squeeze", f.job)
	f.grip = true
	await wait(2.2)
	f.grip = false
	await wait(0.5)
	var left: float = p.mix.parts.get("onion_water", 0.0)
	check("most of the juice is out", left < water * 0.2, [water, left])
	check("the onion is still there", absf(p.mix.parts.onion - 140.0 * (1.0 - Mix.JUICE)) < 0.1, p.mix.parts)


func _kneading() -> void:
	var b := part().butcher
	var basin := thing("basin") as Basin
	check("the basin is empty at first", basin.mix.grams() < 1.0, basin.mix.grams())
	var p := mince_of({lamb = 600.0, tail_fat = 160.0})
	p.mix.fine = 0.5
	await pick(p)
	await at_block()
	f.look_to(basin.global_position + Vector3.UP * 0.02)
	await wait(0.4)
	await click()
	await wait(1.0)
	check("it falls into the basin", basin.mix.grams() > 755.0 and k.thing(p.id) == null if is_instance_valid(p) else basin.mix.grams() > 755.0, basin.mix.grams())
	var o := mince_of({onion = 90.0, parsley = 25.0})
	o.mix.parts.erase("onion_water")
	await pick(o)
	await at_block()
	f.look_to(basin.global_position + Vector3.UP * 0.04)
	await wait(0.4)
	await click()
	await wait(1.0)
	check("onion and parsley too", basin.mix.parts.get("parsley", 0.0) > 20.0, basin.mix.parts)
	check("they are strewn over it, not mixed", basin.mix.mixed < 0.9 and basin.mix.sticky() < 0.4, [basin.mix.mixed, basin.mix.sticky()])
	b.strew(basin, "salt", 7.0)
	check("salt stays in the meat", is_equal_approx(basin.mix.parts["~salt"], 7.0), basin.mix.parts)
	await at_block()
	f.look_to(basin.global_position + Vector3.UP * 0.04)
	await wait(0.4)
	check("empty hands knead", f.job == "knead", f.job)
	var secs := 0.0
	f.grip = true
	await wait(0.52)                                          # the left one only comes when it isn't just a click
	check("both hands are in it", f.cook.hands.all(func(h: Hand) -> bool: return h.aim.origin.distance_to(basin.global_position) < 0.16) and basin.mound._deep[0] > 0.003 and basin.mound._deep[2] > 0.003, basin.mound._deep)
	var folds := 0
	var folding := false
	while secs < 25.0 and basin.mix.worked < 0.95:           # away and back, as one does it
		f.drag += Vector2(0, (-0.12 if fmod(secs, 1.1) < 0.45 else 0.12 if fmod(secs, 1.1) < 0.9 else 0.0) / 0.45 / 60.0)
		await get_tree().process_frame
		secs += 1.0 / 60.0
		if basin.mound.folding() and not folding:
			folds += 1
		folding = basin.mound.folding()
	check("its edge is laid over again and again", folds >= 3, folds)
	print("kneaded in %.1f s: mixed %.2f sticky %.2f, highest %.0f mm" % [secs, basin.mix.mixed, basin.mix.sticky(), basin.mound.peak() * 1e3])
	check("in %.0f s it is smooth and sticky" % secs, secs > 3.5 and secs < 14.0 and basin.mix.sticky() > 0.85, [secs, basin.mix.sticky()])
	f.grip = false
	await wait(0.6)
	check("nothing got lost", absf(basin.mix.grams() - 760.0 - 90.0 * (1.0 - Mix.JUICE) - 25.0) < 1.0, basin.mix.grams())
	await click()
	await wait(1.0)
	check("a short press takes the basin", f.hand().held == basin, f.hand().held)


## loose meat doesn't hold: wet onions, no kneading, big lumps
func _holding() -> void:
	var good := Manqal.first_mix()
	var wet := good.copy()
	wet.parts.onion_water = 90.0
	var loose := good.copy()
	loose.worked = 0.0
	var lumps := good.copy()
	lumps.fine = 0.0
	print("sticky: good %.2f wet %.2f loose %.2f lumps %.2f" % [good.sticky(), wet.sticky(), loose.sticky(), lumps.sticky()])
	check("kneaded meat holds best", good.sticky() > 0.85 and wet.sticky() < 0.6 and loose.sticky() < 0.35 and lumps.sticky() < good.sticky())
	var p := mince_of({lamb = 200.0, onion = 40.0})
	var bytes := p.pack()
	var o: Mince = k.make("mince", k.new_id(), p.global_transform)
	o.unpack(bytes)
	check("a late friend gets the same heap", absf(o.mound.volume() - p.mound.volume()) < 1e-7 and absf(o.mix.grams() - p.mix.grams()) < 0.01 and absf(o.mound.peak() - p.mound.peak()) < 0.002 and bytes.size() < 1600, bytes.size())


## a closed bread with a kebab in it on the counter, and somebody comes for it
func _a_guest() -> void:
	if not Cards.all.has("flatbread") or not FileAccess.get_file_as_string("res://travelers/ware.gd").contains("eaten_from"):
		print("(no flatbread in this kitchen, or its travelers can't eat it yet: left out)")
		return
	var w := part().wraps
	var guests: Node = k.get_node("Guests")
	guests.coming = false
	var bread: Item = k.make("flatbread", k.new_id(), Transform3D(Basis(), Vector3(0.5, Kitchen.TOP + 0.008, Places.front("bowls"))))
	var from := Meat.new()
	add_child(from)
	from.made(Manqal.first_mix().copy().take(300.0), 240.0)
	from.done.fill(1.0)
	from.brown.fill(0.5)
	var kebab := k.make("kebab", k.new_id(), Transform3D(Basis(), bread.global_position + Vector3(0, 0.02, 0))) as Kebab
	kebab.becomes(from.pack())
	from.queue_free()
	await wait(0.9)
	check("what lies on a bread over there belongs to it", w.fill_of(bread) != null and kebab.inside == bread)
	var ids := [bread.id, kebab.id]
	var who: Traveler = guests.who[guests.call_one()]
	var secs := 0.0
	while not who._holding and secs < 50.0:
		await wait(0.25)
		secs += 0.25
		for t2: Traveler in guests.who.values():            # some come in a group, and it may be a friend of theirs who fetches it
			if t2._holding and t2.bowl == bread:
				who = t2
	check("a traveler takes the bread", who._holding and who.bowl == bread, [who.kind, who.state])
	if not who._holding:
		return
	await wait(1.0)
	check("and closes it", w.shut_of(bread) > 0.85, w.shut_of(bread))
	var span := kebab.meat.span()
	var faces := {}
	var mouth := func() -> float: return (bread.global_transform * Vector3(0, 0.02, -Wraps.LONG)).distance_to(who.global_transform * who.puppet.joint("head"))
	var hand := func() -> float: return (bread.global_transform * Vector3(0, 0.02, Wraps.LONG)).distance_to(who.global_transform * who.puppet.joint("head"))
	var bitten := 0
	var last := span.y
	secs = 0.0
	while who.state != "leaving" and secs < 100.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
		faces[who.face.shown] = true
		if is_instance_valid(bread) and is_instance_valid(kebab) and bread.has_method("edge") and kebab.meat.end() < last - 0.004:
			last = kebab.meat.end()
			bitten += 1
			if bitten == 2:
				check("the bitten end is the one at the mouth", mouth.call() < hand.call() - 0.10, [mouth.call(), hand.call()])
	check("bites the meat together with the bread", bitten >= 3, bitten)
	check("likes it", faces.has("delighted") or faces.has("pleased"), faces)
	check("nothing of it is left", ids.all(func(id: int) -> bool: return k.thing(id) == null), ids.map(func(id: int) -> Item: return k.thing(id)))
