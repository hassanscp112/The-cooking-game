extends "res://tests/hands_sheet.gd"
## The motions of the dough, looked at and measured like every tool (see hands_sheet.gd). Most of them are done with empty hands.
##   godot res://dough/tests/hands.tscn -- OUT_DIR|check [knead pull mix roll cut join cover bread_turn bread_carry ...]

const ALL := ["knead", "pull", "mix", "roll", "cut", "join", "cover", "bread_turn", "bread_carry", "sheet_carry", "stretch", "chop", "toss", "rope", "ball", "wind", "twirl", "stand", "spin", "pinch", "loaf", "tips", "score", "bun_open", "bread_slice"]


func _ready() -> void:
	process_priority = 100
	bare = true
	var a := OS.get_cmdline_user_args()
	out = a[0]
	check = out == "check"
	if not check:
		DirAccess.make_dir_recursive_absolute(out)
	main = Main.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().create_timer(0.3).timeout
	RenderingServer.render_loop_enabled = false
	main.start()
	await get_tree().create_timer(1.0).timeout
	var some := Array(a.slice(1))
	trace = "trace" in some
	some.erase("trace")
	for what: String in (some if some else ALL):
		await _motion(what)
	if check:
		print("HANDS CHECKED: %d faults" % _faults)
	get_tree().quit(mini(_faults, 100))


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _thing(kind: String) -> Item:
	for it in main.kitchen.items:
		if it.kind == kind and it.inside == null:
			return it
	return null


func _motion(what: String) -> void:
	var k := main.kitchen
	var c := k.my_cook()
	var f := k.flat
	var spot := Places.on_table("end_left", 0.00, -0.08)
	var press := true
	var secs := 1.8
	var move := "fro"
	var on: Item = _thing("dough")
	c.place = Places.stand("end_left")
	match what:
		"knead":
			on.global_position = spot
		"pull":
			on.global_position = spot
			spot += Vector3(-0.02, 0.0, 0.07)
			move = "out"
		"mix":
			var b := _thing("trough")
			on.global_position = Places.on_table("end_left", -0.51, 0.14)
			on = b
			spot = b.global_position
			k.get_node("Bakery").batch(b).put({flour = 500.0, water = 300.0}, 0.0, 0.0, 0.06)
			move = "round"
		"roll", "cut", "join", "cover":
			on.global_position = spot
			var tool := {roll = "pin", cut = "knife", join = "dough", cover = "cloth"}
			if what == "join":
				var bit: Dough = sheet(k, Places.on_table("end_left", -0.43, -0.16, 1.2), 60.0, 0.03)
				f._start_take(bit)
			else:
				var t := _thing(tool[what])
				if t == null:
					print("HANDS no ", tool[what], " ", k.items.map(func(i: Item) -> String: return i.kind))
					return
				f._start_take(t)
			c.yaw = c.table_yaw()
			await _wait(1.4)
		"bread_turn":
			var plate := _thing("iron_plate")
			k.get_node("Frying").irons[plate.id].heat = 0.8
			_thing("smasher").global_position = Vector3(0.2, 1.02, 0.3)
			c.place = Vector2(0.84, -1.12)
			spot = plate.global_position + Vector3(-0.02, 0.012, 0.0)
			sheet(k, spot, 110.0, 0.12)
			await _wait(4.0)
			move = "up"
			secs = 0.5
		"bread_carry":
			await _wait(0.1)
			on = k.thing(k.get_node("Bakery").breads.pile.ids[0])
			c.place = Vector2(-1.1, -1.12)
			spot = on.global_position
			press = false
		"chop", "toss":
			_thing("dough").global_position = Places.on_table("end_left", 0.39, 0.20)
			for i in k.items.duplicate():
				if i is Ribbons or i is Dough and i.id != Bakery.PIN + 1:
					k.vanish(i)
			var d: Dough = sheet(k, spot, 400.0, 0.16)
			for i in 2:
				d.take_edge(Vector2(1, 0))                   # away from the cook, as a cook does it
				for n in 20:
					d.fold_to(d.fold_most() * n / 19.0)
					await get_tree().process_frame
				d.let_edge()
				await _wait(0.8)
			spot = d.global_position
			on = d
			if what == "chop":
				f._start_take(_thing("knife"))
				await _wait(1.4)
				move = "side"
				secs = 3.0
			else:
				var all: NoodleCuts = NoodleCuts.at(k)
				var s := all.begin(d, 1.0)
				while s.left_over() > 0.001:
					all.slice(s, minf(s.now_at() + 0.005, s.to))
				all.finish(s)
				on = s
				spot = s.global_transform * s.shapes_middle()
				secs = 1.2
		"rope", "ball":
			on.global_position = Places.on_table("end_left", 0.49, 0.20)
			on = k.get_node("Bakery").sticks.rope(spot, 110.0, 0.24 if what == "rope" else 0.07, 90)
			spot = on.global_position
			move = "fro" if what == "rope" else "round"
		"loaf", "tips", "score":
			on.global_position = Places.on_table("end_left", 0.55, 0.40)
			on = k.get_node("Bakery").sticks.rope(spot, 130.0 if what == "tips" else 420.0, 0.12 if what == "tips" else 0.22, 90)
			on.sat = 1.0
			on.fit()
			on.look()
			spot = on.global_transform * on.shapes_middle()
			move = "fro"
			if what == "tips":
				spot += Vector3(0, 0, on.form.long * 0.42)
				move = "right"
				secs = 0.6
			elif what == "score":
				on.scored(ShapedDough.score("slant", 4).slice(0, 2))
				spot = on.global_transform * Vector3(-0.02, on.form.half.y * 1.8, -0.6 * on.form.half.x)
				f._start_take(_thing("knife"))
				await _wait(1.4)
				move = "fro"
				secs = 0.35
		"bun_open", "bread_slice":
			on.global_position = Places.on_table("end_left", 0.55, 0.40)
			on = k.get_node("Bakery").loaves.ready_made(spot, 90.0 if what == "bun_open" else 420.0, 0.05 if what == "bun_open" else 0.22, 0.9, 1.0, 0.45, 90.0)
			await _wait(0.3)
			f._start_take(_thing("knife"))
			await _wait(1.4)
			spot = on.global_transform * Vector3(0, on.build.half.y * 2.0, 0)
			if what == "bun_open":
				spot = on.global_position + Vector3(-on.build.half.x * 0.93, 0.0, 0.0)
				move = "saw"
				secs = 0.65
			else:
				move = "side"
		"wind", "twirl", "stand", "spin":
			on.global_position = Places.on_table("end_left", 0.49, 0.20)
			var st: Sticks = k.get_node("Bakery").sticks
			var b := k.thing(st.jar.ids[0]) as BreadStick
			f.look_to(b.global_position)
			f._start_take(b)
			await _wait(1.4)
			if what == "wind":
				on = st.rope(spot, 110.0, 0.42, 90)
				spot += Vector3(0, 0.0, 0.17)
				move = "side"
				secs = 0.5
			else:
				st.wound(b, 110.0, 0.42)
				c.place = OnTable.by("fire", Vector2(0.12, 3.05))
				spot = Clearing.FIRE + Vector3.UP * 0.28
				move = "side"
				if what != "twirl":
					spot = st.place_by_fire(OnTable.beside("fire", Vector3(-0.45, 0, 3.5))).origin
					c.yaw = 0.0
					spot.y = 0.0
				if what == "spin":
					k.release(f.hand())
					st.plant(b, st.place_by_fire(spot))
					await _wait(0.6)
					spot = b.global_transform * Vector3(0, 0, -0.10) - Vector3.UP * 0.02
				elif what == "stand":
					secs = 0.3
		"pinch":
			on.global_position = Places.on_table("end_left", 0.49, 0.20)
			var pot := _thing("pot")
			c.place = Vector2(-0.05, -1.1)
			spot = pot.global_position + Vector3.UP * 0.08
			(k.get_node("Liquids") as Liquids).brews[pot.id] = Brew.new({broth = 2300.0}, 96.0)
			f._start_take(k.get_node("Bakery").sticks.rope(Vector3(-0.33, 1.02, -0.52), 200.0, 0.075))
			await _wait(1.2)
			secs = 1.7
		"stretch":
			_thing("dough").global_position = Places.on_table("end_left", 0.39, 0.20)
			f._start_take(sheet(k, spot, 230.0, 0.10))
			await _wait(1.2)
			spot = Vector3(9.0, 1.9, -0.42)
			move = "round"
		"sheet_carry":
			on = sheet(k, spot + Vector3(0, 0.01, 0.1), 160.0, 0.14)
			_thing("dough").global_position = Places.on_table("end_left", 0.39, 0.20)
			spot = on.global_position
			press = false
	c.yaw = 0.0 if what in ["twirl", "stand", "spin"] else c.table_yaw()
	c.lean_to = Vector3.INF
	await _wait(0.5)
	for i in 24:
		f.look_to(spot + Vector3.UP * 0.02)
		await get_tree().process_frame
	print("HANDS %s job %s over %s held %s" % [what, f.job, f.over.kind if f.over else "-", f.hand().held.kind if f.hand().held else "-"])
	_begin(what)
	f.grip = true
	if press:
		await _drive(move, secs)
	else:
		await _wait(0.06)
		f.grip = false
		await _wait(0.8)
		f.walk = Vector2(0.6, 0)
		await _wait(0.5)
		f.walk = Vector2.ZERO
		await _wait(0.4)
	if not check:
		await HandShots.take(main, out.path_join(what + ".png"))
		_say(what, "")
		await _drive(move, 0.3)
		await HandShots.take(main, out.path_join(what + "-2.png"))
		_say(what, "2")
	if what == "stretch":
		print("HANDS the sheet is %.3f wide and %.4f thick, whirls %.1f" % [f.hand().held.radius, f.hand().held.tall, f.hand().held.whirl])
		await _drive(move, 6.0)
		print("HANDS the sheet is %.3f wide and %.4f thick, whirls %.1f" % [f.hand().held.radius, f.hand().held.tall, f.hand().held.whirl])
		if not check:
			await HandShots.take(main, out.path_join(what + "-3.png"))
			await _wait(1.8)
			await HandShots.take(main, out.path_join(what + "-4.png"))
	f.grip = false
	await _wait(0.9)
	_done()
	f._let_go_left()
	if f.hand().held:
		var it := f.hand().held
		k.release(f.hand())
		it.global_position = Places.on_table("end_left", 0.48, 0.10, 1)
	f._go(FlatHands.FREE)
	await _wait(0.4)


func _drive(move: String, secs: float) -> void:
	if move not in ["right", "saw"]:
		await super(move, secs)
		return
	var f := main.kitchen.flat
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		f.drag += Vector2(0.16 if move == "right" else 1.0 * cos(t * 12.0), 0) * dt
