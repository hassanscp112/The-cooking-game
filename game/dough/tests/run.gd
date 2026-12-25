extends Node
## Flour, dough, bread and noodles, the way a player does it:   godot --headless --fixed-fps 60 res://dough/tests/run.tscn
## Only some of them:   ... run.tscn -- _kneads _rolls        What the busy bits cost:   ... run.tscn -- _cost

var main := Main.new()
var k: Kitchen
var f: FlatHands
var bakery: Bakery
var bad := 0
var good := 0


func _ready() -> void:
	get_tree().root.add_child.call_deferred(main)
	await wait(0.2)
	k = main.kitchen
	main.start()
	f = k.flat
	bakery = k.get_node("Bakery")
	await wait(0.8)
	var only := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a != "-v")
	for t: Callable in tests():
		if only and String(t.get_method()) not in only:
			continue
		print("-- ", t.get_method())
		await t.call()
		f.grip = false
		f.walk = Vector2.ZERO
		await wait(0.6)
		if f.hand().held:
			k.release(f.other()) if f.other().held else null
			k.release(f.hand())
		k.tidy()
		dough().fresh()
		await wait(0.8)
	print("%d checks fine, %d wrong" % [good, bad])
	get_tree().quit(1 if bad else 0)


func tests() -> Array[Callable]:
	return [_kneads, _any_way, _rolls, _folds_a_sheet, _by_finger, _wild, _late, _cost]


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool, more: Variant = "") -> void:
	good += int(ok)
	bad += int(not ok)
	print("%s %s  %s" % ["fine  " if ok else "WRONG ", what, more])


func thing(kind: String) -> Item:
	for it in k.items:
		if it.kind == kind:
			return it
	return null


func dough() -> Dough:
	return k.thing(Bakery.PIN + 1)


func stand() -> void:
	var c := k.my_cook()
	c.place = Places.stand("end_left")
	c.yaw = c.table_yaw()
	f.look = Vector2.ZERO
	await wait(0.2)


func look(p: Vector3) -> void:
	for i in 14:                                          # the head bends while it turns
		f.look_to(p)
		await get_tree().process_frame


func drag(by: Vector2, s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		f.drag += by * dt / s


func click() -> void:
	f.grip = true
	for i in 4:
		await get_tree().process_frame
	f.grip = false
	await get_tree().process_frame


func sound(d: Dough) -> bool:
	for i in Dough.N:
		if not (is_finite(d.x[i]) and is_finite(d.z[i]) and is_finite(d.h[i])) or d.h[i] <= 0.0 or d.h[i] > 0.16:
			return false
	return true


## how round it is: its narrowest to its widest
func round_(d: Dough) -> float:
	var a := 9.0
	var b := 0.0
	for i in 18:
		var u := Vector2.from_angle(PI * i / 18.0)
		var w := d.far_out(u) + d.far_out(-u)
		a = minf(a, w)
		b = maxf(b, w)
	return a / b


## the steepest jump of the skin from one picture to the next while something is done
var _jump := 0.0
var _seen := PackedFloat32Array()


func _process(_dt: float) -> void:
	if k == null or dough() == null:
		return
	var d := dough()
	var now := _outline(d)
	if _seen.size() == now.size():
		for i in now.size():
			var by := absf(now[i] - _seen[i])
			if by > 0.03 and _jump < 5.0 and "-v" in OS.get_cmdline_user_args():
				print("jump ", by, " towards ", i * 30, " bend ", d.bend, " state ", f._job.get("_state") if f._job else -1, " spring ", d._spring)
			_jump = maxf(_jump, by)
	_seen = now


## how far it reaches in twelve directions, in the world, as it is drawn
func _outline(d: Dough) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(12)
	out.fill(-9.0)
	for i in Dough.N:
		var p := Vector3(d.x[i], d.h[i], d.z[i])
		if d.bend and d.x[i] * d.bend.way.x + d.z[i] * d.bend.way.y > d.bend.far - d.bend.by * 0.5:
			p = d._bent(p.x, p.z, p.y, p.y)
		p = d.global_transform * p
		for j in 12:
			var u := Vector2.from_angle(TAU * j / 12.0)
			out[j] = maxf(out[j], p.x * u.x + p.z * u.y)
	return out


func _kneads() -> void:
	await stand()
	var d := dough()
	var much := d.amount()
	await look(d.global_position + Vector3.UP * 0.03)
	check("an empty hand kneads", f.job == "knead", f.job)
	f.grip = true
	await wait(0.4)
	_jump = 0.0
	for i in 10:
		await drag(Vector2(0.02, -0.26), 0.30)
		await drag(Vector2(-0.02, 0.24), 0.34)
		await wait(0.05)
		if i == 2:
			check("three folds: on its way", d.kneaded > 0.12 and d.kneaded < 0.5, d.kneaded)
	check("the shape never jumps", _jump < 0.035, _jump)
	f.grip = false
	await wait(1.8)
	check("ten folds: smooth", d.kneaded > 0.6, d.kneaded)
	check("a round lump", round_(d) > 0.84 and d.radius < 0.125 and d.tall > 0.036, [round_(d), d.radius, d.tall])
	check("no dough lost", absf(d.amount() / much - 1.0) < 0.002, d.amount() / much)
	check("sound", sound(d))
	await look(d.global_position + Vector3.UP * 0.03)
	await click()
	await wait(0.6)
	check("a click takes it up", f.hand().held == d, f.job)


## the player may move any way he likes
func _any_way() -> void:
	await stand()
	var d := dough()
	for a: float in [0.0, 0.8, 1.6, 2.4, 3.1, 4.0, 5.0]:
		await look(d.global_position + Vector3.UP * 0.03)
		var was := d.kneaded
		var u := Vector2.from_angle(a)
		f.grip = true
		await wait(0.35)
		await drag(u * 0.26, 0.35)
		await drag(-u * 0.26, 0.40)
		f.grip = false
		await wait(0.9)
		check("folds when pushed towards %.1f" % a, d.kneaded > was + 0.03 and sound(d), d.kneaded - was)
	check("it is still on the table, by the cook", bakery.table.gap(Vector2(d.global_position.x, d.global_position.z)) == 0.0 and d.global_position.distance_to(Places.on_table("end_left", -0.30, -0.08)) < 0.25, d.global_position)


func _take_pin() -> void:
	await look(thing("pin").global_position)
	await click()
	await wait(0.6)
	check("the pin is in both hands", f.hand().held == thing("pin") and f.other().held == thing("pin"), [f.hand().held, f.other().held])


## how far it reaches over the edge of its table
func _over(d: Dough) -> float:
	var out := 0.0
	for i in Dough.N:
		var p := d.global_transform * Vector3(d.x[i], 0, d.z[i])
		out = maxf(out, bakery.table.gap(Vector2(p.x, p.z)))
	return out


func _rolls() -> void:
	await stand()
	await _take_pin()
	var d := dough()
	var much := d.amount()
	await look(d.global_position + Vector3.UP * 0.03)
	check("a pin over dough rolls", f.job == "roll", f.job)
	f.grip = true
	await wait(0.4)
	_jump = 0.0
	await drag(Vector2(0, -0.2), 0.25)
	for i in 2:                                           # the table is not deep: more, and it is a thin sheet from edge to edge already
		await drag(Vector2(0, 0.44), 0.4)
		await drag(Vector2(0, -0.44), 0.4)
	var long := d.far_out(Vector2.UP) + d.far_out(Vector2.DOWN)
	var wide := d.far_out(Vector2.LEFT) + d.far_out(Vector2.RIGHT)
	check("it gets long", long > 0.36 and long > wide * 1.5, [long, wide])
	await drag(Vector2(0.25, 0.2), 0.3)
	for i in 5:
		await drag(Vector2(-0.45, 0), 0.4)
		await drag(Vector2(0.45, 0), 0.4)
	check("and none of it hangs over the edge", _over(d) < 0.002, _over(d))
	check("and wide when you go to the side", d.far_out(Vector2.LEFT) + d.far_out(Vector2.RIGHT) > wide * 1.35, d.far_out(Vector2.LEFT) + d.far_out(Vector2.RIGHT))
	check("the shape never jumps", _jump < 0.035, _jump)
	f.grip = false
	await wait(0.8)
	var thick := d.amount() / _floor(d)
	check("a sheet now", thick < 0.013 and thick > 0.002, thick)
	check("no dough lost", absf(d.amount() / much - 1.0) < 0.002, d.amount() / much)
	check("sound", sound(d))


func _floor(d: Dough) -> float:
	var a := 0.0
	for q in d._areas():
		a += q
	return a


## a sheet is taken by its edge and folded, like a cloth
func _folds_a_sheet() -> void:
	await stand()
	var d := dough()
	for i in 16:
		for z in 9:
			var at := lerpf(-0.14, 0.14, z / 8.0) * (1 if i % 2 else -1)
			d.roll(Vector2(-0.2, at), Vector2(0.2, at), 0.004, Vector2(0, 0.035 * (1 if i % 2 else -1)), 0.021)
			d.roll(Vector2(at, 0.2), Vector2(at, -0.2), 0.004, Vector2(0.035 * (1 if i % 2 else -1), 0), 0.021)
	await wait(1.0)
	var flat := _floor(d)
	d.take_edge(Vector2(0, -1))
	_jump = 0.0
	for i in 40:
		d.fold_to(d.fold_most() * i / 40.0)
		await get_tree().process_frame
	d.let_edge()
	await wait(0.6)
	check("folded in half it covers about half", _floor(d) < flat * 0.68, _floor(d) / flat)
	check("without a jump", _jump < 0.035, _jump)
	check("sound", sound(d))


func _by_finger() -> void:
	await stand()
	var d := dough()
	main.hud.touch = true
	await look(d.global_position + Vector3.UP * 0.03)
	var size := Vector2(get_window().size)
	var at := k.my_cook().camera.unproject_position(d.global_position + Vector3.UP * 0.04) / Vector2(main.view.view.size)
	var tap := func(p: Vector2, down: bool) -> void:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.position = p * size
		e.pressed = down
		Input.parse_input_event(e)
	tap.call(at, true)
	await wait(0.5)
	check("a finger that stays on the dough kneads", f.state == FlatHands.WORK and f.job == "knead", [f.state, f.job])
	var p := at
	for i in 4:
		for way: float in [-0.26, 0.26]:
			for n in 20:
				var e := InputEventScreenDrag.new()
				e.index = 0
				e.relative = Vector2(0, way / 20.0) * size.y
				p += Vector2(0, way / 20.0)
				e.position = p * size
				Input.parse_input_event(e)
				await get_tree().process_frame
		await wait(0.1)
	tap.call(p, false)
	await wait(0.8)
	check("and folds it", d.kneaded > 0.15, d.kneaded)
	check("then the hand is free", f.state == FlatHands.FREE, f.state)
	main.hud.touch = false


## a child with ten fingers can't break it
func _wild() -> void:
	var d := dough()
	var much := d.amount()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 500:
		match rng.randi() % 5:
			0, 1:
				d.press([[rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, 0.04), 0.036, rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03)]])
			2:
				var a := rng.randf() * TAU
				var u := Vector2.from_angle(a) * 0.23
				var o := Vector2(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.1, 0.1))
				d.roll(o - u, o + u, rng.randf_range(0.0, 0.02), u.orthogonal() * rng.randf_range(-0.3, 0.3), 0.021)
			3:
				if d.bend.is_empty():
					d.take_edge(Vector2.from_angle(rng.randf() * TAU))
					d.fold_to(rng.randf_range(0.0, 0.3))
				d.let_edge()
				d.spin(rng.randf_range(-1.5, 1.5))
			4:
				if i % 10 == 4:
					await get_tree().physics_frame
		if "-v" in OS.get_cmdline_user_args() and i % 25 == 0:
			var hi := 0.0
			for q in d.h:
				hi = maxf(hi, q)
			print(i, " wide ", snappedf(d.far_out(Vector2.UP) + d.far_out(Vector2.DOWN), 0.001), " x ", snappedf(d.far_out(Vector2.LEFT) + d.far_out(Vector2.RIGHT), 0.001), " floor ", snappedf(_floor(d), 0.0001), " highest ", snappedf(hi, 0.001), " tall ", snappedf(d.tall, 0.001))
	for i in 12:
		await wait(0.2)
		if "-v" in OS.get_cmdline_user_args():
			print("then wide ", snappedf(d.far_out(Vector2.UP) + d.far_out(Vector2.DOWN), 0.001), " floor ", snappedf(_floor(d), 0.0001), " tall ", snappedf(d.tall, 0.001), " calm ", d._calm, " spring ", d._spring, " mid ", Vector2(d.x[0], d.z[0]), " in ", d.lies())
	check("nothing breaks it", sound(d) and absf(d.amount() / much - 1.0) < 0.004, d.amount() / much)
	check("and it stays on the table", d.radius < 0.5 and d.global_position.y > 0.87, [d.radius, d.global_position])


## a friend who comes late gets the same dough
func _late() -> void:
	await _rolls()
	var d := dough()
	var other := Dough.new()
	other.setup("dough", 1, d.home, k)
	other.unpack(d.pack())
	var far := 0.0
	for i in Dough.N:
		far = maxf(far, maxf(absf(other.h[i] - d.h[i]), Vector2(other.x[i] - d.x[i], other.z[i] - d.z[i]).length()))
	check("a late friend gets the same sheet", far < 0.002, far)
	check("small enough to send", d.pack().size() < 6000, d.pack().size())
	other.free()


## thousandths of a second. A slow phone takes 6 to 10 times as long, and has 16 for a picture
func _cost() -> void:
	var d := dough()
	var out := {}
	var time := func(what: String, times: int, what_: Callable) -> void:
		var t := Time.get_ticks_usec()
		for i in times:
			what_.call()
		out[what] = snappedf((Time.get_ticks_usec() - t) / 1000.0 / times, 0.01)
	var pts := []
	for i in 7:
		pts.append([0.01 * i - 0.03, 0.01, 0.02, 0.03 if i < 3 else 0.0125, 0.002, 0.001])
	time.call("press", 40, func() -> void: d.press(pts))
	time.call("roll", 40, func() -> void: d.roll(Vector2(-0.2, 0), Vector2(0.2, 0), 0.02, Vector2(0, 0.01), 0.021))
	time.call("press, one point", 40, func() -> void: d.press([pts[0]]))
	time.call("level", 40, func() -> void: d._level(0.05))
	time.call("round up", 40, func() -> void: d._round_up(0.1))
	time.call("even", 40, func() -> void: d._even(0.1))
	time.call("areas", 40, func() -> void: d._areas())
	time.call("table", 40, func() -> void: d._stay_on_table())
	time.call("draw", 40, func() -> void: d._draw())
	time.call("read", 20, func() -> void: d._read_grid())
	d._read_grid()
	time.call("new net", 20, func() -> void: d._net_over(Vector2(0, 1), 0.06))
	d.fresh()
	d.take_edge(Vector2(0, 1))
	d.fold_to(0.08)
	time.call("draw bent", 40, func() -> void: d._draw())
	print("COST ", out)
	check("one press is quick enough for the phone", out["press"] < 2.0, out["press"])
