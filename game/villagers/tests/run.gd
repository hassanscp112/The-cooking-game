extends Node
## Checks the people of the village without a screen:
##   godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- grocery        or butcher, gear: behind a plain counter, everything a shop can tell them
##   godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- morning        or afternoon, rest, evening: a day in the village (needs game/village/)
##   godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- far            nobody near, then somebody comes
##   godot --headless --fixed-fps 30 --path game res://villagers/tests/run.tscn -- comes          the children, whenever in a round a friend comes

const Show := preload("res://villagers/tests/show.gd")
var good := 0
var bad := 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	for what in OS.get_cmdline_user_args():
		if what in ["grocery", "butcher", "gear"]:
			await keepers(what)
		elif what == "far":
			await far()
		elif what == "comes":
			await comes()
		else:
			await day(what)
	print("%d good, %d bad" % [good, bad])
	get_tree().quit(1 if bad else 0)


func ok(yes: bool, what: String) -> void:
	if yes:
		good += 1
	else:
		bad += 1
	print("  %s %s" % ["ok " if yes else "BAD", what])


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


# ------------------------------------------------------------ the shopkeepers

func keepers(which: String) -> void:
	var main := Main.new()
	get_tree().root.add_child.call_deferred(main)
	await wait(0.3)
	main.start()
	var g: Guests = main.kitchen.get_node_or_null("Guests")
	if g:
		g.crowd.on = false
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.set_process(false)
	main.title_cam.look_at_from_position(Vector3(0, 1.6, 12.4), Vector3(0, 1.2, 9.0))
	var shop := Show.plain_shop(which, Vector3(0, 0, 9.4))
	main.kitchen.add_child(shop)
	await get_tree().process_frame
	await _one(Keeper.for_shop(which, shop, main.kitchen), which, main.kitchen)


func _one(k: Keeper, which: String, kitchen: Kitchen) -> void:
	print(which)
	var said := {}
	var began := [0.0]
	for s: String in ["nodded", "gave"]:
		k.connect(s, func() -> void: said[s] = k.beat - began[0])
	k.down.connect(func(id: String) -> void: said["down " + id] = k.beat - began[0])
	k.lowers.connect(func(_id: String, _secs: float) -> void: said["pulls"] = k.beat - began[0])
	await wait(12.0)                                                     # in the middle of its habit
	var me := kitchen.my_cook()
	me.place = Vector2(0, 10.2)
	var tells := func(what: String, args := []) -> void:
		said.clear()
		began[0] = k.beat
		k.callv(what, args)
	tells.call("came_in", [me])
	await wait(4.5)
	ok(said.get("nodded", 99.0) < 4.0, "nods when somebody comes in (after %.1f s)" % said.get("nodded", 99.0))
	tells.call("weighs")
	await wait(1.0)
	ok(Vector2(k.lean.x, 0).x > 0.2, "leans over the balance")
	await wait(1.5)
	tells.call("coin")
	await wait(0.4)
	tells.call("paid")
	var near := 9.0
	for f in 45:
		await get_tree().process_frame
		for s in 2:
			near = minf(near, (k.global_transform * k.hands[s].now.origin).distance_to(k.coins))
	ok(near < 0.24, "its hand is in the bowl (%.2f m)" % near)
	ok(said.get("gave", 99.0) <= 1.0, "gives within a second (%.2f s)" % said.get("gave", 99.0))
	await _calms(k, "paid", 9.0)
	tells.call("short")
	await wait(1.0)
	ok(k.face.shown == "unsure", "too little: it looks unsure")
	await _calms(k, "short", 5.0)
	for i in 3:
		tells.call("coin")
		await wait(0.12)
	await wait(0.9)
	ok(k.face.shown != "unsure", "coins fall: it waits for more")
	await wait(1.0)
	ok(k.face.shown == "unsure", "no more come: it looks unsure")
	await _calms(k, "too few coins", 5.0)
	tells.call("back")
	await _calms(k, "back", 4.0)
	tells.call("paid")
	k.lets_down("manqal")
	await _calms(k, "lets_down", 8.0)
	ok(said.has("down manqal") and absf(said.get("down manqal", 0.0) - said.get("pulls", 9.0) - Keeper.PULLING) < 0.15, "the station comes down in %.1f s" % (said.get("down manqal", 0.0) - said.get("pulls", 9.0)))
	# everything at once and in every order
	var luck := RandomNumberGenerator.new()
	luck.seed = 5
	for n in 40:
		var what: String = ["came_in", "weighs", "coin", "paid", "short", "back", "lets_down", "shut", "open"][luck.randi() % 9]
		k.callv(what, [me] if what == "came_in" else ["pan"] if what == "lets_down" else [])
		await wait(luck.randf_range(0.03, 1.0))
	k.open()
	await _calms(k, "forty calls at random", 60.0)
	ok(k.spot.distance_to(Vector3(k.home.x, 0, k.home.z)) < 0.9, "and stands behind its counter (%.2f m)" % k.spot.distance_to(Vector3(k.home.x, 0, k.home.z)))
	k.shut()
	await wait(5.0)
	ok(k.asleep, "sleeps when the shop is shut")
	k.came_in(me)
	k.open()
	await wait(3.0)
	ok(not k.asleep, "and is awake when it opens")
	me.place = Vector2(0, 30)
	await wait(25.0)
	ok(k._inside.is_empty() and not k._busy, "back to its habit when everybody has gone")
	var t := k.puppet.hand[0].origin + k.puppet.hand[1].origin
	ok(t.is_finite(), "its hands are where hands are")


func _calms(k: Keeper, after: String, secs: float) -> void:
	var t := 0.0
	while k._busy and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
	ok(not k._busy, "%s: done after %.1f s" % [after, t])


# ------------------------------------------------------------ nobody near: they stand still, but are where the clock says as soon as somebody comes

func far() -> void:
	var eyes := Camera3D.new()
	add_child(eyes)
	eyes.current = true
	eyes.global_position = Vector3(0, 0, -300)
	Day.number = 2
	Day.hour = 12.0
	var t := Time.get_ticks_usec()
	var v := _moves_in()
	var c := v.get_children().filter(func(n: Node) -> bool: return n is Carrier)[0] as Carrier
	print("  moved in after %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	t = Time.get_ticks_usec()
	Lanes.way(c.home, c.door)
	print("  the lanes were ready %.0f ms later: %s" % [(Time.get_ticks_usec() - t) / 1000.0, Lanes._net.region])
	print("  the trips for water take %s s" % [c.trips.map(func(x: float) -> int: return int(x))])
	for round_ in 6:
		for i in 3 * 20:
			await get_tree().process_frame
			Day.hour += Day.pace_at(Day.hour) * get_process_delta_time()
		ok(not c.visible, "nobody sees the carrier from so far away")
		var was := c.spot
		eyes.global_position = was + Vector3(0, 6, 20)
		for i in 4:
			await get_tree().process_frame
		ok(c.visible and c.spot.distance_to(was) < 2.5, "somebody comes: there it is, %.1f m from where it was thought to be" % c.spot.distance_to(was))
		eyes.global_position = Vector3(0, 0, -300)
		var kids := v.chase.both
		var w := v.chase.now()
		var at := v.chase.at(v.chase.half() * w.x + minf(w.y * Chase.SPEED, v.chase.half()))
		ok(kids[0].spot.distance_to(at) < 4.5 and kids[1].spot.distance_to(at) < 4.5, "the children, too (%.1f and %.1f m)" % [kids[0].spot.distance_to(at), kids[1].spot.distance_to(at)])
		Day.hour += 0.31


# ------------------------------------------------------------ the others, one day long

const LAND := "res://village/village_land.gd"

func _moves_in() -> Villagers:
	var v := Villagers.new()
	add_child(v)
	v._moves_in(load(LAND).info())
	return v


## the clock is set to a moment somewhere in a round, as for a friend who comes: they go on from there, together, and are where the clock says
func comes() -> void:
	if not ResourceLoader.exists(LAND):
		print("  there is no village here")
		return
	Day.number = 2
	Day.hour = 9.7
	var c: Chase = _moves_in().chase
	await wait(1.0)
	var long := (c.runs() + Chase.PAUSE) * 2.0
	var hour := long * Day.pace_at(10.0)                                 # both halves, in hours
	for i in 14:
		Day.hour = 10.0 + hour * i / 14.0
		var from := c.now().y
		var worst := 0.0
		var off := 0.0
		var t := 0.0
		while t < 24.0:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			t += dt
			Day.hour += dt * Day.pace_at(Day.hour)
			if t > 1.0:
				worst = maxf(worst, c.both[0].spot.distance_to(c.both[1].spot))
			var w := c.now()
			if t > 2.0 and w.y > 3.0:
				off = maxf(off, c.both[posmod(int(w.x), 2)].spot.distance_to(c.at(c.half() * w.x + minf(w.y * Chase.SPEED, c.half()))))
		ok(worst < 3.5 and off < 2.6 and c.playing, "somebody comes %.1f s into a round: at most %.1f m between them, %.1f m off the clock" % [from, worst, off])


const PARTS := {morning = [5.6, 10.0], afternoon = [11.8, 14.6], rest = [15.7, 18.9], evening = [17.4, 21.2]}

func day(part: String) -> void:
	if not ResourceLoader.exists(LAND):
		print("  there is no village here")
		return
	Day.number = int(OS.get_environment("DAY")) if OS.has_environment("DAY") else 2          # another day: they meet somewhere else
	Day.hour = PARTS[part][0]
	var land: GDScript = load(LAND)
	var v := _moves_in()
	var late: Villagers = null
	var late_came := false
	var who := v.get_children().filter(func(n: Node) -> bool: return n is Neighbour) + v.chase.both
	var worst := {}
	var at := {}
	var out := {}
	var in_ := {}
	var dips := 0
	var full := false
	var sneezes := 0
	var heap := 1.25
	var farthest := 0.0
	var apart := {}
	var fetched := {}
	var still := {}
	var touch := {}
	var f := 0
	var sat := 0.0
	while Day.hour < PARTS[part][1]:
		await get_tree().process_frame
		f += 1
		Day.hour += Day.pace_at(Day.hour) * get_process_delta_time()
		for n: Neighbour in who:
			if not n.inside and not out.has(n.kind):
				out[n.kind] = Day.hour
			if n.inside and out.has(n.kind) and not in_.has(n.kind):
				in_[n.kind] = Day.hour
			if n.inside or f % 5:
				continue
			var room: float = land.room_at(Vector2(n.spot.x, n.spot.z))
			if n.sitting == 0.0 and room < worst.get(n.kind, 9.0):
				worst[n.kind] = room
				at[n.kind] = "%.1f %.1f at %.2f" % [n.spot.x, n.spot.z, Day.hour]
			still[n.kind] = 0 if n.spot.distance_to(fetched.get(n.kind, Vector3.INF)) > 0.3 else still.get(n.kind, 0) + 1
			if still[n.kind] == 0:
				fetched[n.kind] = n.spot
			apart[n.kind] = maxi(apart.get(n.kind, 0), still[n.kind])
			for o: Neighbour in who:
				if o == n or o.inside or n is Chase.Kid and o is Chase.Kid:
					continue
				var near := n.spot.distance_to(o.spot)
				if near < 0.42 and near < touch.get(n.kind + " " + o.kind, [9.0])[0]:
					touch[n.kind + " " + o.kind] = [near, "%.1f %.1f at %.2f" % [n.spot.x, n.spot.z, Day.hour]]
		if OS.has_environment("KIDS") and f % 60 == 0:
			var w2 := v.chase.now()
			print("KID %.2f half %d %.1fs of %.1f, playing %s, hoop %s by %s" % [Day.hour, w2.x, w2.y, v.chase.runs(), v.chase.playing, v.chase.how, v.chase.by.kind if v.chase.by else "-"], v.chase.both.map(func(k: Neighbour) -> String: return " %s %.1f,%.1f %.1f m/s waits %s" % [k.kind, k.spot.x, k.spot.z, k.speed, k.waits]))
		for n: Neighbour in who:
			if n is Carrier:
				if n._full > 0.9 and not full:
					dips += 1
				full = n._full > 0.9
			elif n is Raker:
				if n.sitting >= 1.0 and n.spot.distance_to(Vector3(n.bench.x, 0, n.bench.z)) < 0.2:
					sat += get_process_delta_time()
				var h: float = n.things.heap.at.basis.get_scale().y
				if h < 0.8 and heap > 0.8:
					sneezes += 1
				heap = h
		if v.chase.both[0].visible and not v.chase.both[0].inside and Day.hour > maxf(9.0, PARTS[part][0] + 0.45) and Day.hour < 18.0:
			var w := v.chase.now()
			if w.y > 4.0 and w.y < v.chase.runs() - 1.0:
				var k: Neighbour = v.chase.both[posmod(int(w.x), 2)]
				var off := k.spot.distance_to(v.chase.at(v.chase.half() * w.x + w.y * Chase.SPEED))
				if off > farthest:
					farthest = off
					at.hoop = "%s %s at %.2f, %.1f s in, %.1f m/s" % [k.kind, v.chase.how, Day.hour, w.y, k.speed]
		if not late_came and part == "afternoon" and Day.hour > 12.3:
			late = _moves_in()
			late_came = true
		if late and Day.hour > 13.6 and f % 10 == 0:
			var b := late.chase.both[0]
			ok(b.spot.distance_to(v.chase.both[0].spot) < 3.0, "who comes later sees the children at the same place (%.1f m)" % b.spot.distance_to(v.chase.both[0].spot))
			var c := late.get_children().filter(func(n: Node) -> bool: return n is Carrier)[0] as Carrier
			var c0 := v.get_children().filter(func(n: Node) -> bool: return n is Carrier)[0] as Carrier
			ok(c.spot.distance_to(c0.spot) < 14.0, "and the carrier nearly (%.1f m)" % c.spot.distance_to(c0.spot))
			late.queue_free()
			late = null
	print(part)
	if part == "evening":                                                # nobody vanishes at the door while one looks at it
		var eyes := Camera3D.new()
		eyes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(eyes)
		eyes.make_current()
		for n: Neighbour in who:
			var foot := Vector3(n.door.x, n._ground(n.door), n.door.z)
			var from := foot + Vector3(0, 1.6, 0) - Body.dir(n.door_yaw) * 4.0
			eyes.look_at_from_position(from, foot + Vector3(0, 0.9, 0))
			var looks := n._unseen(n.door)
			eyes.look_at_from_position(from, from - Body.dir(n.door_yaw))
			ok(not looks and n._unseen(n.door), "%s waits at the door until one looks away" % n.kind)
		eyes.queue_free()
	if part == "rest":
		ok(sat > 80.0, "the raker sat %.0f s on the bench with the view" % sat)
	for n: Neighbour in who:
		if part == "morning":
			ok(out.get(n.kind, 99.0) < 7.9, "%s comes out at %.1f" % [n.kind, out.get(n.kind, 99.0)])
		if part == "evening":
			ok(in_.get(n.kind, 99.0) < 20.9, "%s is at home at %.1f" % [n.kind, in_.get(n.kind, 99.0)])
		ok(worst.get(n.kind, 9.0) > 0.05, "%s has at least %.2f m of room (%s)" % [n.kind, worst.get(n.kind, 9.0), at.get(n.kind)])
		ok(n is Knitter or n is Raker or apart.get(n.kind, 0) / 6.0 < 60.0, "%s never stands longer than %.0f s" % [n.kind, apart.get(n.kind, 0) / 6.0])
	ok(touch.is_empty(), "nobody walks through anybody %s" % [touch if touch else ""])
	var hours: float = PARTS[part][1] - PARTS[part][0]
	ok(dips >= (1 if part != "evening" else 0), "%d buckets of water" % dips)
	ok(sneezes >= (1 if part in ["morning", "afternoon"] else 0), "%d heaps of leaves in %.1f hours" % [sneezes, hours])
	ok(farthest < 2.5, "the hoop is where the clock says (%.2f m off, %s)" % [farthest, at.get("hoop")])
