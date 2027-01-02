extends "res://tests/hands_sheet.gd"
## A wrap in the hand, however it came there: taken off a table open or rolled up, filled while it is held, drawn over a skewer, passed over.
## Each time a fist has to be round its lower end, across the arm. `anyhow` takes SEED=3 STEPS=120 before the command.
##   godot --headless --fixed-fps 60 res://tests/wraps_held.tscn -- check [WAY]
##   godot res://tests/wraps_held.tscn -- OUT_DIR [WAY]          with pictures

const STANDS := "pgo manqal -0.90 -0.66"
var w: Wraps
var m: Manqal
var k: Kitchen
var f: FlatHands
var _iron := 0


func _ready() -> void:
	process_priority = 100
	var a := OS.get_cmdline_user_args()
	out = a[0]
	check = out == "check"
	bare = true
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.mouse.set_process(false)
	await _say_all("start; hour 12; wait 1.0")
	k = main.kitchen
	f = k.flat
	m = k.get_node("Manqal")
	w = m.wraps
	for n in ["Cats", "Cat"]:                                   # one of them likes to lie right where the bread does
		if k.has_node(n):
			k.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
			for o: CollisionObject3D in k.get_node(n).find_children("*", "CollisionObject3D", true, false):
				o.collision_layer = 0
	await _say_all("coals settled; kebab 7 50; " + STANDS)
	for way: String in ["laid_on", "open", "rolled", "filled", "handful", "over_the_iron", "passed", "bitten", "put_down", "more_in", "anyhow"]:
		if a.size() < 2 or way in a:
			await call("_" + way)
	print("WRAPS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _say_all(s: String) -> void:
	for c in s.split(";"):
		await _do(c.strip_edges())


func _bread(turn: float, at := Vector3(0, 0.03, -0.03)) -> Flatbread:
	return k.make("flatbread", k.new_id(), Transform3D(Basis(Vector3.UP, turn), m.board.global_transform * at))


## a roasted one from an iron, on this bread or loose
func _kebab(on: Item, turn := 0.0) -> void:
	_iron = (_iron + 1) % 7
	if (k.thing(Manqal.iron(_iron)) as Skewer).meat.bare():
		await _do("kebab 7 50")
	var s: Skewer = k.thing(Manqal.iron(_iron))
	var was := s.global_transform
	s.global_transform = Transform3D(Basis(Vector3.UP, turn), on.global_position + Vector3.UP * 0.03) * Transform3D(Basis(), Vector3(0, 0, (s.meat.span().x + s.meat.span().y) * 0.5))
	w.take_off(s, on)
	s.global_transform = was


func _aim(at: Vector3) -> void:
	await _do("to %.3f %.3f %.3f 0.3" % [at.x, at.y, at.z])
	await _do("wait 0.3")


func _away() -> void:
	for h in k.my_cook().hands:
		if h.held:
			var b := h.held
			k.release(h)
			k.vanish(b)
	for kind: String in ["flatbread", "kebab", "shavings"]:
		for it in k.of(kind).duplicate():
			if it.global_position.distance_to(m.board.global_position) < 0.5 or it.inside:
				k.vanish(it)
	await _say_all(STANDS + "; wait 0.4")


func _laid_on() -> void:
	for i in 8:
		var b := _bread(i * 0.785)
		await _do("wait 0.3")
		await _kebab(b, i * 0.785)
		var meat := w.fill_of(b).things()[0]                    # it only lies there, nobody has closed the bread round it
		w.fills.erase(b.id)
		w.shuts.erase(b.id)
		meat.inside = null
		meat.afloat = false
		meat.by_spoon = false
		meat.settle()
		await _do("wait 0.5")
		await _take("laid on %d" % i, b, Vector3(0.05, 0, 0))


func _open() -> void:
	for i in 8:
		var b := _bread(i * 0.785)
		await _do("wait 0.3")
		await _kebab(b, i * 0.785)
		await _do("wait 0.5")
		await _take("open %d" % i, b, Vector3(0, 0, [-0.10, 0.0, 0.10][i % 3]))


func _rolled() -> void:
	for i in 8:
		var b := _bread(i * 0.785)
		await _do("wait 0.3")
		if i % 2:
			await _kebab(b, i * 0.785)
		else:
			k.vanish(b)
			var p := m.board.global_transform * Vector3(0, 0.03, -0.03)
			await _do("stuffed %.3f %.3f %.3f %.1f 2" % [p.x, p.y, p.z, i * 0.785])
			b = k.items[-1]
		await _do("wait 0.5")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _say_all("down; wait 0.05; drag 0 -0.5 0.2; wait 1.2; up; wait 0.9")
		await _take("rolled %d" % i, b, Vector3(0, 0.03, [-0.05, 0.0, 0.05][i % 3]))


func _take(what: String, b: Flatbread, on: Vector3) -> void:
	await _aim(b.global_transform * on)
	_begin(what)                                               # and no jump on the way
	await _say_all("click; wait 1.5")
	_done()
	await _judge(what)
	await _away()


## at the pan
func _filled() -> void:
	var s := (k.get_node("Shawarma") as Shawarma).seats[1]
	for i in (1 if OS.has_environment("ONE") else 6):
		await _do("panful 1 420 chicken")
		var at := s.pan.global_position
		var side := Vector2.from_angle(PI + i * 0.3) * 0.75
		await _say_all("go %.3f %.3f" % [at.x + side.x, at.z + side.y])
		var b := _bread(0.0)
		k.grab(f.hand(), b, b.easy_grip(f.hand().side, Vector3.ZERO, Vector3.BACK))
		await _aim(at + Vector3.UP * 0.04)
		if i < 4:                                              # the free hand scoops, and from these two places it bends a little more than others may
			_begin("filled %d" % i)
		await _say_all("down; wait %.2f; up; wait 1.5" % [0.1, 0.4, 0.8, 1.6, 2.4, 3.0][i])
		if i < 4:
			_done()
		await _judge("filled %d" % i)
		await _away()


## bread in the one hand, meat in the other
func _handful() -> void:
	var sh := k.get_node("Shawarma") as Shawarma
	for i in 4:
		await _do("panful 1 420")
		var b := _bread(0.0)
		var one := sh.scoop_up(sh.seats[1], sh.seats[1].pan.global_position)
		var h := k.my_cook().hands[i % 2]
		var o := k.my_cook().hands[1 - i % 2]
		k.grab(h, b, b.easy_grip(h.side, Vector3.ZERO, Vector3.BACK))
		k.grab(o, one, one.easy_grip(o.side, Vector3.ZERO, Vector3.BACK))
		await _say_all("go %.3f %.3f; wait 0.6; look_down; wait 0.4; down; wait %.1f; up; wait 1.5" % [sh.seats[1].pan.global_position.x + 1.6, sh.seats[1].pan.global_position.z + 1.2, 1.0 + 0.4 * i])
		await _judge("handful %d" % i)
		await _away()


func _over_the_iron() -> void:
	for i in 8:
		await _do("kebab 7 50")
		var b := _bread(0.0)
		var h := k.my_cook().hands[i % 2]
		k.grab(h, b, b.easy_grip(h.side, Vector3([0.0, 0.12, -0.12, 0.0][i / 2], 0, [0.16, 0.0, 0.0, -0.16][i / 2]), Vector3.BACK))
		await _do("wait 0.5")
		var full := range(Manqal.PLACES).filter(func(n: int) -> bool: return m.slots[n].id >= 0 and not (k.thing(m.slots[n].id) as Skewer).bare())
		var at := m.place_of(full[full.size() / 2]) * Vector3(0, 0, -0.1)
		var feet := m.global_transform * Vector3((m.global_transform.affine_inverse() * at).x, 0, 0.68 if i < 4 else -0.68)
		await _do("go %.3f %.3f" % [feet.x, feet.z])
		await _aim(at)
		if f.job != "grab":
			print("FAULT over the iron %d: no grab there, but %s" % [i, f.job])
			_faults += 1
			await _away()
			continue
		_begin("over the iron %d" % i)
		await _say_all("down; wait 0.8; drag 0 0.5 0.5; wait 0.5; up; wait 1.5" if i % 4 < 2 else "click; wait 3.0")
		_done()
		await _judge("over the iron %d" % i)
		await _away()


func _passed() -> void:
	for i in 4:
		var b := _bread(0.3)
		await _do("wait 0.3")
		await _kebab(b, 0.3)
		await _do("wait 0.5")
		if i % 2:
			await _aim(b.global_position + Vector3.UP * 0.01)
			await _say_all("down; wait 0.05; drag 0 -0.5 0.2; wait 1.2; up; wait 0.9")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _say_all("click; wait 0.9; swap; wait 0.9")
		await _judge("passed %d" % i)
		if f.hand().held:
			await _say_all("swap; wait 0.9")
			await _judge("passed back %d" % i)
		await _away()


## one bite, and another. The hand goes along the wrap for that, and back
func _bitten() -> void:
	for i in 6:
		var b := _bread(0.3)
		await _do("wait 0.3")
		await _kebab(b, 0.3)
		await _do("wait 0.5")
		if i % 2:
			await _aim(b.global_position + Vector3.UP * 0.01)
			await _say_all("down; wait 0.05; drag 0 -0.5 0.2; wait 1.2; up; wait 0.9")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _say_all("click; wait 0.9; look_up; wait 0.5; down; wait %.1f; up; wait 0.6" % [0.3, 0.3, 0.9, 0.9, 1.9, 1.9][i])
		await _judge("bitten %d" % i)
		await _away()


## on the ground and on the table, and taken again from any side
func _put_down() -> void:
	for i in 8:
		var b := _bread(0.3)
		await _do("wait 0.3")
		await _kebab(b, 0.3)
		await _do("wait 0.5")
		if i % 2:
			await _aim(b.global_position + Vector3.UP * 0.01)
			await _say_all("down; wait 0.05; drag 0 -0.5 0.2; wait 1.2; up; wait 0.9")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _do("click")
		await _do("wait 0.9")
		if i < 4:
			await _say_all("go 6.5 3.0; wait 0.4")
			await _aim(Vector3(6.5, 0.02, 3.0) + k.my_cook().facing() * Vector3(0.1, 0, -0.7))
		else:
			await _aim(m.board.global_transform * Vector3(0, 0.03, -0.03))
		await _do("click")
		await _do("wait 1.0")
		if not b.holders.is_empty():
			print("FAULT put down %d: still in the hand, job %s" % [i, f.job])
			_faults += 1
		b.global_basis = Basis(Vector3.UP, i * 0.785) * b.global_basis
		await _do("wait 0.4")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _do("click")
		await _judge("put down %d" % i)
		await _away()


## a kebab in its bread, open or rolled up, and then to the pan for shaved meat too
func _more_in() -> void:
	var s := (k.get_node("Shawarma") as Shawarma).seats[1]
	for i in 4:
		await _do("panful 1 420 chicken")
		var b := _bread(0.3)
		await _do("wait 0.3")
		await _kebab(b, 0.3)
		await _do("wait 0.5")
		if i % 2:
			await _aim(b.global_position + Vector3.UP * 0.01)
			await _say_all("down; wait 0.05; drag 0 -0.5 0.2; wait 1.2; up; wait 0.9")
		await _aim(b.global_position + Vector3.UP * 0.01)
		await _say_all("click; wait 0.9")
		var at := s.pan.global_position
		var side := Vector2.from_angle(PI + [0.0, 0.9][i / 2]) * 0.75
		await _say_all("go %.3f %.3f" % [at.x + side.x, at.z + side.y])
		await _aim(at + Vector3.UP * 0.04)
		print("   at the pan: job %s" % f.job)
		if f.job == "fill":
			await _say_all("down; wait 0.1; up; wait 1.5")
			await _judge("more in %d" % i)
		await _away()


## somebody who tries everything with breads, meat, board, pan, bowls and both hands, always the same way for the same number
func _anyhow() -> void:
	var s := (k.get_node("Shawarma") as Shawarma).seats[1]
	var seed_ := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 1
	seed(seed_)
	var b: Flatbread = null
	var told: Array[String] = []
	for i in int(OS.get_environment("STEPS")) if OS.has_environment("STEPS") else 120:
		if b == null or not is_instance_valid(b) or b.is_queued_for_deletion() or k.thing(b.id) != b or b.eaten > 0.6:
			await _away()
			b = _bread(randf() * TAU)
			told = ["new"]
			await _do("wait 0.3")
			if randf() < 0.6:
				await _kebab(b, randf() * TAU)
				told.append("kebab in it")
			await _do("wait 0.4")
			if s.pile.grams < 100.0:
				await _do("panful 1 420 chicken")
			if k.thing(Manqal.iron(3)) == null:
				return
			if (k.thing(Manqal.iron(3)) as Skewer).meat.bare():
				await _do("kebab 7 50")
		var held := not b.holders.is_empty()
		var on := b.global_transform * Vector3(0, 0.02, randf_range(-0.12, 0.12))
		var what: String = (["pan", "iron", "board", "ground", "swap", "eat", "look", "bowl", "turn", "board"] if held else ["take", "take", "roll", "roll", "take roll"]).pick_random()
		told.append(what)
		match what:
			"take":
				await _near(on)
				await _do("click")
			"roll":
				await _near(on)
				await _say_all("down; wait 0.05; drag 0 %.2f %.2f; wait %.2f; up; wait %.2f" % [randf_range(-0.5, -0.1), randf_range(0.1, 0.5), randf_range(0.0, 0.8), randf_range(0.0, 0.9)])
			"take roll":
				await _near(on)
				await _say_all("click; wait %.2f; down; wait 0.1; up" % randf_range(0.0, 0.3))
			"pan":
				await _near(s.pan.global_position + Vector3.UP * 0.04)
				await _say_all("down; wait %.2f; up" % randf_range(0.05, 1.2))
			"iron":
				await _near(m.place_of(m.slot_of(Manqal.iron(3)) if m.slot_of(Manqal.iron(3)) >= 0 else 3) * Vector3(0, 0, -0.1))
				await _say_all("down; wait 0.4; drag 0 0.4 0.4; up; wait 0.6")
			"board":
				await _near(m.board.global_transform * Vector3(0.0, 0.03, -0.03))
				await _say_all("down; wait %.2f; up" % randf_range(0.05, 0.6))
			"ground":
				await _near(Vector3(6.5, 0.02, 3.0))
				await _do("click")
			"bowl":
				for it in k.items:
					if it.kind in ["pickle_bowl", "amba_bowl"] and randf() < 0.6:
						await _near(it.global_position + Vector3.UP * 0.03)
						await _do("click")
						break
			"turn":
				f.look_to(k.my_cook().head + Basis(Vector3.UP, randf() * TAU) * Vector3(0, -randf(), -1))
			"swap":
				await _do("swap")
			"eat":
				await _say_all("look_up; wait 0.3; down; wait %.2f; up" % randf_range(0.1, 1.2))
			"look":
				await _do("look_up")
		await _do("wait %.2f" % [0.1, 0.5, 1.6].pick_random())
		if is_instance_valid(b) and not b.holders.is_empty() and w.has_food(b) and f.state == FlatHands.CARRY:
			await _do("wait 1.3")
			if is_instance_valid(b) and not b.holders.is_empty() and w.has_food(b) and f.state == FlatHands.CARRY:
				var had := _faults
				await _judge("anyhow %d" % i, 1, had > 12)
				if _faults > had:
					print("   after ", told.slice(-6))


func _near(p: Vector3) -> void:
	var way := Vector2.from_angle(randf() * TAU) * randf_range(0.55, 0.8)
	if p.distance_to(m.board.global_position) < 0.6 or p.distance_to(m.global_position) < 1.2 and p.y > 0.3:
		await _do(STANDS)
		if p.distance_to(m.board.global_position) >= 0.6:
			var feet := m.global_transform * Vector3((m.global_transform.affine_inverse() * p).x, 0, 0.68)
			await _do("go %.3f %.3f" % [feet.x, feet.z])
	else:
		await _do("go %.3f %.3f" % [p.x + way.x, p.z + way.y])
	await _aim(p)


func _judge(what: String, times := 2, still := false) -> void:
	await _do("wait 1.2")
	for up in times:
		if up:
			await _say_all("look_up; wait 1.0")
		var h: Hand = null
		for o in k.my_cook().hands:
			if o.held is Flatbread:
				h = o
		if h == null or not w.has_food(h.held):
			print("FAULT %s: no filled bread in a hand, but %s, job %s" % [what, k.my_cook().hands.map(func(o: Hand) -> Item: return o.held), f.job])
			_faults += 1
			return
		var b := h.held as Flatbread
		var g: Dictionary = b.card.grips[0]
		var on := b.drawn().affine_inverse() * (h.shown * Fingers.hollow(float(g.get("r", 0.03))))
		var low: float = minf(b.tube.z if b.tube.x > 0.8 else b.half.y, INF)
		var off := on.distance_to(Geometry3D.get_closest_point_to_segment(on, g.bar, g.to)) if g.has("bar") else INF
		var arm := rad_to_deg((h.shown.basis.z).angle_to(b.drawn().basis.z))
		arm = minf(arm, 180.0 - arm)
		var bad := h._bar.is_empty() or off > 0.02 or arm < 50.0
		print("%s %s%s, %s: fist at %.3f of %.3f .. %.3f, %.3f off its handle, bar %s, across the hand by %.0f deg, shut %.2f" % ["FAULT" if bad else "  ok", what, " looking up" if up else "", "right" if h.side > 0 else "left", on.z, -b.tube.y if b.tube.x > 0.8 else -b.half.y, low, off, not h._bar.is_empty(), arm, b.roll.w])
		_faults += int(bad)
		if not check and not still:
			await HandShots.take(main, out.path_join("%s-%d.png" % [what.replace(" ", "-"), up + 1]), ["eyes", "left", "right"], h.number)


func _do(c: String) -> void:
	if c == "look_up":
		f.look_to(k.my_cook().head + k.my_cook().facing() * Vector3(0, -0.15, -3))
		return
	if c == "look_down":
		f.look_to(k.my_cook().head + k.my_cook().facing() * Vector3(0, -0.9, -0.5))
		return
	await super(c)
