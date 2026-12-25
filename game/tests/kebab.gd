extends "res://tests/moving.gd"
## Kebab on the manqal:   godot --headless --fixed-fps 60 res://tests/kebab.tscn [-- _browning ...]
## (the hands and the walking come from tests/moving.gd)


func tests() -> Array[Callable]:
	return [_browning, _camp_heat, _soft_meat, _squashing]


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
	check("four seconds make a good one", m.even() > 0.6 and m.hold() > 0.8 and m.span().y - m.span().x > 0.155, [m.even(), m.hold(), m.span()])
	var t := m.thick((m.span().x + m.span().y) * 0.5)
	check("it is flat and as wide as three fingers", t.x > t.y * 1.4 and t.x > 0.017 and t.x < 0.028, t)
	knead(m, 20.0, 0.06, 0.38, 2.0)
	print("too long  ", _row(m), " even %.2f hold %.2f long %.0f mm" % [m.even(), m.hold(), (m.span().y - m.span().x) * 1000])
	check("on and on: still nothing lost, nothing thinner than nothing", absf(m.grams() - 165.0) < 0.2 and Array(m.a).all(func(x: float) -> bool: return x >= 0.0 and is_finite(x)), m.grams())
	var one := Meat.new()
	one.put(Mix.new({lamb = 165.0}, 1.0, 1.0), 0.22)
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


func _squashing() -> void:
	var sk := thing("skewer", 1) as Skewer
	var bowl := thing("basin") as Basin
	await take(sk)
	sk = f.hand().held as Skewer                              # they lie close together, one of them
	check("takes a skewer", sk != null)
	var had := bowl.mix.grams()
	await stand(0.35, -1.1, bowl.global_position)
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
	await stand(0.35, -1.1, bowl.global_position + Vector3.UP * 0.02)
	await click()
	await wait(2.0)
	check("a click brings a second handful, too", sk.meat.grams() > 290.0, sk.meat.grams())
