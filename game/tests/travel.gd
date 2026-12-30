extends "res://tests/film_wade.gd"
## Travelling with the open cart: packs it by hand, rides to the meadow, unpacks there, and says what is wrong.
##   godot --headless --fixed-fps 60 res://tests/travel.tscn -- check journey
## and films it, one shot for each word: pack ride unpack outside bridge
##   godot --rendering-method gl_compatibility --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://tests/travel.tscn -- film pack ... journey

var t: Travel
var bad := 0


func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child.call_deferred(main)
	await frames(6)
	Saved.dir = "user://test_%d/" % OS.get_process_id()
	Saved.everything = false
	Saved.journey = true
	main.start()
	main.kitchen.get_node("Evening").begin()
	main.kitchen.get_node("Guests").coming = false
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	main.mouse.set_process(false)
	await frames(30)
	t = k.get_node("Travel")
	var j := k.get_node("Journey") as Journey
	j.fire.unpack({stones = 2, kindled = true, burns = true, poles = 1.0})      # the first evening is over
	await frames(10)
	if "roof" in OS.get_cmdline_user_args():
		await _roof()
	hour(16.0)
	var words := Array(OS.get_cmdline_user_args())
	words.erase("journey")
	words.erase("roof")
	if words[0] == "check":
		await check_all()
		print("TRAVEL %d wrong" % bad)
	elif words[0] == "watch":                                # how things and hands go, number by number: watch pack_poles
		var w := Node.new()
		add_child(w)
		_watch = true
		await call(words[1])
	elif words[0] == "there":                                # only the setting up at the other place
		_packed(t.way.long - Travel.HORSE - Travel.CLEAR - 0.3)
		await _on_seat(0)
		t.act("rein", [1])
		await secs(3.0)
		t.act("hop", [])
		await secs(0.3)
		await set_up()
		await secs(1.0)
		check("the pot hangs there", Vector2(t.pot.global_position.x - t.spot().x, t.pot.global_position.z - t.spot().z).length() < 0.1, [t.pot.global_position, t.spot()])
		print("TRAVEL %d wrong" % bad)
	elif words[0] == "touch":
		await touch()
		print("TOUCH %d wrong" % bad)
	elif words[0] == "heads":
		await heads()
		print("HEADS %d wrong" % bad)
	else:
		for w: String in words.slice(1):
			await call(w)
	get_tree().quit(1 if bad else 0)


func check(what: String, fine: bool, more: Variant = "") -> void:
	if not fine:
		bad += 1
	print("%s %s %s" % ["ok   " if fine else "WRONG", what, more])


var _watch := false


func _process(_dt: float) -> void:
	if not _watch or not f._job or f.state != FlatHands.WORK:
		return
	var back := t.cart.global_transform.affine_inverse()
	var line := "%s %s" % [f._job.title(), f._job.get("_what")]
	for h: Hand in [f.hand(), f.other()]:
		var a := back * h.shown
		var b := back * h.aim
		line += " | aim %s y %s -z %s" % [b.origin.snapped(Vector3.ONE * 0.01), b.basis.y.snapped(Vector3.ONE * 0.1), (-b.basis.z).snapped(Vector3.ONE * 0.1)]
		line += " | hand %s y %s -z %s" % [a.origin.snapped(Vector3.ONE * 0.01), a.basis.y.snapped(Vector3.ONE * 0.1), (-a.basis.z).snapped(Vector3.ONE * 0.1)]
	var it: Item = f._job.get("_it")
	if it:
		var g := back * it.global_transform
		line += " | %s y %s" % [g.origin.snapped(Vector3.ONE * 0.01), g.basis.y.snapped(Vector3.ONE * 0.01)]
	print(line)


func fps() -> float:
	return 1.0 / get_process_delta_time()


func secs(s: float) -> void:
	await frames(int(s * fps()))


## turns the head there softly
func see(p: Vector3, s := 0.7) -> void:
	var n := int(s * 1.4 * fps())
	var was := 0.0
	for i in n:
		var d := p - c.head
		var e := smoothstep(0.0, 1.0, (i + 1.0) / n)
		var part := (e - was) / maxf(1.0 - was, 0.0001)
		was = e
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.z), part)
		c.pitch = lerpf(c.pitch, atan2(d.y, Vector2(d.x, d.z).length()), part)
		await get_tree().process_frame


## press, move the mouse so far in so many seconds, let go
func pull(way: Vector2, s: float, after := 0.0) -> void:
	f.grip = true
	await frames(2)
	if f._job == null or f.state != FlatHands.WORK:
		print("NOTHING to do here: ", how(), " hit ", f._hit.get("collider"), " at ", f._hit.get("position"))
	var n := int(s * fps())
	for i in n:
		f.drag = way / n
		await get_tree().process_frame
	await secs(after)
	f.grip = false
	await frames(2)


## goes to this place, seen from the cart, round its corners, and looks at what it is about on the way
func go_to(x: float, z: float, at := Vector3.INF, more: Array = []) -> void:
	for w: Vector2 in more + [Vector2(x, z)]:
		var p := t._pose * Vector3(w.x, 0, w.y)
		var goal := Vector2(p.x, p.z)
		var n := 0
		while c.place.distance_to(goal) > (0.10 if w == Vector2(x, z) else 0.4) and n < 8 * fps():
			n += 1
			var d := goal - c.place
			var to := at if at != Vector3.INF else Vector3(p.x, c.head.y - 0.6, p.z)
			var e := to - c.head
			var k_ := 1.0 - exp(-4.5 * get_process_delta_time())
			if Vector2(e.x, e.z).length() > 0.5:
				c.yaw = lerp_angle(c.yaw, atan2(-e.x, -e.z), k_)
				c.pitch = lerpf(c.pitch, atan2(e.y, Vector2(e.x, e.z).length()), k_)
			var way := c.facing().inverse() * Vector3(d.x, 0, d.y)
			f.walk = Vector2(way.x, way.z).normalized() * clampf(d.length() * 2.0, 0.18, 0.62)
			await get_tree().process_frame
	f.walk = Vector2.ZERO


## where something is now, seen from the cart
func from_cart(p: Vector3) -> Vector3:
	return t._pose.affine_inverse() * p


## a click on what one looks at; waits until the hands have done it
func click(p: Vector3, s := 0.6, wait := 4.0) -> void:
	await see(p, s)
	await press(wait)


func press(wait := 4.0) -> void:
	f.grip = true
	await frames(3)
	f.grip = false
	var n := 0
	var idle := 0
	var last := []
	while n < wait * fps() and idle < 6:
		n += 1
		if OS.has_environment("TRACE"):
			var now := [f.state, f._job.title() if f._job else "", f._job.get("_what") if f._job else null, f._job.get("_where") if f._job else null, f._ending]
			if now != last:
				print("   %d %s %s" % [n, now, how()])
				last = now
		idle = idle + 1 if f.state in [FlatHands.FREE, FlatHands.CARRY] else 0
		await get_tree().process_frame


func how() -> Array:
	return [f.state, f.hand().held.kind if f.hand().held else "", f.other().held.kind if f.other().held else "", f._job.title() if f._job else "", poles_(), t.pot.where, t.wedge.where, t.shaft, t.hitched, t.reins, c.place]


func poles_() -> Array:
	return [t.poles.where, t.poles.spread, t.poles.open]


func has(it: Item) -> bool:
	return f.hand().held == it


## the pot: off the chain, round to the back of the cart, onto its hook
func pot_away() -> void:
	var to := t.pot.global_position + Vector3.UP * 0.62
	await go_to(0.75, -4.75, to)
	await click(to)
	check("the pot is in both hands", has(t.pot) and f.other().held == t.pot and t.pot.where == "", how())
	await secs(0.3)
	await go_to(-3.17, -0.15, Vector3.INF, [Vector2(-2.42, -3.0)])
	await click(t.pot_at("cart") * Vector3(0, 0.35, 0), 0.7)
	check("it hangs on the cart", t.pot.where == "cart" and f.hand().held == null, how())
	await secs(0.3)


func poles_away() -> void:
	var leg := t.spot() + Vector3(0, 1.30, 0)
	await go_to(0.0, -4.25, leg)
	leg = t.poles.global_transform * (FoldTripod.leg(0, 1.0) * Vector3(0, 1.2, 0))
	for i in 3:
		var q := t.poles.global_transform * (FoldTripod.leg(i, 1.0) * Vector3(0, 1.2, 0))
		if (q - c.head).normalized().dot(-c.gaze().z) > (leg - c.head).normalized().dot(-c.gaze().z):
			leg = q
	await click(leg)
	check("the poles are in both arms", has(t.poles) and f.other().held == t.poles, how())
	await secs(0.4)
	await go_to(0.05, -1.57)
	await click(t.poles_at("cart") * Vector3(0, 1.1, 0), 0.7)
	check("they lie on the cart", t.poles.where == "cart" and f.hand().held == null, how())
	await secs(0.3)


func wedge_away() -> void:
	await go_to(-1.85, -1.65, t.wedge.global_position)
	await click(t.wedge.global_transform * TravelWedge.HANDLE[1], 0.5)
	check("I have the wedge", has(t.wedge) and t.wedge.where == "", how())
	await secs(0.25)
	await click(t.wedge_at("peg").origin, 0.6)
	check("it hangs on its peg", t.wedge.where == "peg", how())


func harness_up() -> void:
	await go_to(3.82, 1.75, Vector3.INF, [Vector2(-3.17, -1.0), Vector2(-3.17, 1.4), Vector2(1.0, 2.0)] if from_cart(c.head).z < 0.0 else [])
	var n := 0
	while not t.ready_for_it() and n < 30 * fps():
		n += 1
		await get_tree().process_frame
	check("the horse stands before the shafts", t.ready_for_it(), "%.1f s, %s" % [n / fps(), t.horse.position])
	await click((t.cart.get_node("Shafts") as Node3D).global_transform * Vector3(2.5, 0, 0.36), 0.6)
	check("it is in its harness", t.hitched and t.harness.done > 0.9, how())
	await secs(0.2)
	await click(t.harness.coil(), 0.5)
	check("the reins lie on the bench", t.reins, how())
	await secs(0.5)


func get_on() -> void:
	await go_to(2.62, 1.45, t.seat_at(0).origin)
	await click(t.seat_at(0).origin)
	await secs(0.8)


func pack_up() -> void:
	await pot_away()
	await poles_away()
	await wedge_away()
	await harness_up()


func set_up() -> void:
	await go_to(-2.0, -1.65, t.wedge.global_position, [Vector2(3.32, -2.0), Vector2(0, -2.0)])
	await click(t.wedge.global_position, 0.5)
	check("I have the wedge again", has(t.wedge), how())
	await click(t.wedge_at("wheel").origin + Vector3.UP * 0.1, 0.6)
	check("it is under the wheel", t.wedged(), how())
	await poles_there()
	await pot_there()


func poles_there() -> void:
	await go_to(0.05, -1.57, t.poles.global_transform * Vector3(0, 1.1, 0))
	await click(t.poles.global_transform * Vector3(0, 1.1, 0), 0.5)
	check("I have the poles again", has(t.poles) and f.other().held == t.poles, how())
	await secs(0.3)
	await go_to(0.0, -4.1)
	await click(t.spot() + Vector3.UP * 1.0, 0.6)
	check("the tripod stands", t.stands(), how())


func pot_there(from := Vector2(-3.17, -0.15)) -> void:
	await go_to(from.x, from.y, Vector3.INF, [Vector2(-2.42, -3.0)])
	await click(t.pot.global_transform * Vector3(0, 0.5, 0), 0.6)
	check("I have the pot again", has(t.pot), how())
	await secs(0.3)
	await go_to(0.3, -4.3, Vector3.INF, [Vector2(-2.42, -3.0)])
	await click(t.spot() + Vector3.UP * 0.75, 0.7)
	check("it hangs on its chain", t.pot.where == "chain", how())


## with the cloth roof up: `roof` as a word more
func _roof() -> void:
	t.journey.unpack(t.journey.pack().merged({roof = Journey.DONE, stands = [1, 2, 3, 4, 5, 6], pulled = 1.0}, true))
	await frames(5)


func check_all() -> void:
	check("at home in the camp, the horse at its place", t.horse != null and t.home() and not t.harnessed())
	var worst := INF
	var at := 0.0
	for i in int(t.way.long * 2):
		var s := i * 0.5
		var p := t.way.at(s)
		for q: Vector2 in [p, p + t.way.dir(s).orthogonal() * 0.8, p - t.way.dir(s).orthogonal() * 0.8]:
			var r := Clearing.room_at(q)
			var o := Clearing.room_for(q, Clearing.high(q)).distance_to(q)
			if r - o < worst:
				worst = r - o
				at = s
	check("its way is free", worst > -0.05, "least %.2f at %.1f m %s of %.1f" % [worst, at, t.way.at(at), t.way.long])
	c.place = Vector2(0.9, -3.4)
	c.stride.feet = Clearing.high(c.place)
	t.act("rein", [1])
	await secs(0.5)
	check("it doesn't go while it is unpacked", t.v == 0.0 and t.gait == 0)
	var from := Time.get_ticks_msec()
	var pot := (k.get_node("Tripod") as Tripod).pot
	var brew := func() -> float: return (k.get_node("Liquids") as Liquids).brews[pot.id].amount()
	var soup: float = brew.call()
	var lay := {}
	for it in k.items:
		if Journey._aboard(it.global_position):
			lay[it] = (k.get_node("Journey") as Journey).cart.global_transform.affine_inverse() * it.global_transform
	await pack_up()
	check("all is on the cart", t.loaded() and t.ready_to_go(), how())
	await get_on()
	check("I sit on the bench", t.seats.get(1, -1) == 0, t.seats)
	await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN)
	await pull(Vector2(0, -0.1), 0.2)
	await secs(3.0)
	check("one flick: it walks", absf(t.v - Travel.WALK) < 0.05, t.v)
	await pull(Vector2(0, -0.1), 0.2)
	await secs(4.0)
	check("two: it trots", absf(t.v - Travel.TROT) < 0.05, t.v)
	await pull(Vector2(0, 0.15), 0.3)
	await secs(2.0)
	check("a pull: it walks again", absf(t.v - Travel.WALK) < 0.08, t.v)
	f.walk = Vector2(0, -1)
	await secs(0.3)
	f.walk = Vector2.ZERO
	check("hopped off while it rolls", t.seats.is_empty())
	await secs(2.5)
	check("it waits for me", t.v == 0.0, t.v)
	await get_on()
	await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN)
	await pull(Vector2(0, -0.1), 0.2)
	await secs(0.5)
	await pull(Vector2(0, -0.1), 0.2)
	var n := 0
	var open := 1.0
	var gate: Gate = null
	for x in main.find_children("*", "Clearing", true, false):
		gate = (x as Clearing).gates.East
	var g := Vector2(VillageLand.info().gate[0], VillageLand.info().gate[2])
	var slip := 0.0
	var was := []
	while t.place == "camp" and n < 60 * (150 if t.gait else 1):
		n += 1
		var h := Vector2(t.horse.position.x, t.horse.position.z)
		if absf(VillageLand.ahead(h)) < 0.3 and h.distance_to(g) < 2.5:
			open = minf(open, gate.open)
		await get_tree().process_frame
		if n % 600 == 0:
			print("   %.0f s: %.1f of %.1f m, %.2f m/s, horse %s" % [n / 60.0, t.s, t.way.long, t.v, t.horse.position])
	check("we are there", t.place == "meadow", "%.0f s" % (n / 60.0))
	check("the gate was open", open > 0.95, open)
	var worst_thing := ["", 0.0]
	for it: Item in lay:
		var d: float = (t.cart.global_transform * (lay[it] as Transform3D)).origin.distance_to(it.global_position)
		if d > worst_thing[1]:
			worst_thing = [it.kind, d]
	check("everything on the cart has come along", worst_thing[1] < 0.03, [lay.size(), worst_thing])
	check("its ladle too", Journey._aboard(OpenCart.PARKED * t.cart.global_transform.affine_inverse() * k.thing(5).global_position), k.thing(5).global_position)
	await secs(1.0)
	f.walk = Vector2(0, -1)
	await secs(0.2)
	f.walk = Vector2.ZERO
	check("down from the cart", t.seats.is_empty())
	await set_up()
	await secs(1.0)
	check("the pot hangs on the new hook, the soup still in it", absf(brew.call() - soup) < 0.06 * soup and Vector2(pot.global_position.x - t.spot().x, pot.global_position.z - t.spot().z).length() < 0.1, [soup, brew.call(), pot.global_position, t.spot()])
	print("all of it: %.0f s of computing" % ((Time.get_ticks_msec() - from) / 1000.0))


## Drives through the village at every hour of the day and measures how near anybody comes to horse and cart:  -- film folk journey (headless).
## FROM=7 TO=19 the hours, GAIT=1 at a walk, OFF=1 as if nobody waited, SAYS=1 what somebody did who came too near
func folk() -> void:
	if OS.has_environment("OFF"):
		Neighbour.lets_by = Callable()
	var from := int(OS.get_environment("FROM")) if OS.has_environment("FROM") else 7
	var to := int(OS.get_environment("TO")) if OS.has_environment("TO") else 19
	var gait := int(OS.get_environment("GAIT")) if OS.has_environment("GAIT") else 2
	for at in range(from, to):
		hour(at)
		t.place = "camp"
		await _rides_from(78.0)
		await _on_seat(0)
		t.gait = gait
		var least := {}
		var n := 0
		var stood := 0
		while t.place == "camp" and n < 60 * 150:
			n += 1
			await get_tree().process_frame
			stood += int(t.v < 0.05)
			for o in Villager.everybody:
				if not o.visible or not o.is_inside_tree():
					continue
				for w: Array in _rolls():
					var q: Vector3 = (w[1] as Transform3D).affine_inverse() * o.global_position
					var r: Rect2 = w[2]
					var p := Vector2(q.x, q.z)
					var far := p.distance_to(p.clamp(r.position, r.end)) if not r.has_point(p) else -minf(minf(p.x - r.position.x, r.end.x - p.x), minf(p.y - r.position.y, r.end.y - p.y))
					var name_ := "%s %s" % [o.kind, w[0]]
					if far < least.get(name_, [1.0])[0]:
						least[name_] = [snappedf(far, 0.01), snappedf(t.s, 0.1), p.snapped(Vector2.ONE * 0.01), snappedf(o.speed, 0.01)]
					if far < 0.18 and OS.has_environment("SAYS") and n % 15 == 0:
						print("   %s %.2f at %s, cart %.1f m %.1f m/s, it %.2f m/s, waited %.1f" % [name_, far, p.snapped(Vector2.ONE * 0.01), t.s, t.v, o.speed, o.get("_stood") if o is Neighbour else -1.0])
		for w: String in least:
			check("%02d:00 %s" % [at, w], least[w][0] > 0.18, least[w])
		check("%02d:00 there" % at, t.place == "meadow", "%.0f s, stood %.0f s" % [n / 60.0, stood / 60.0])
		t._do_hop(1)
		await secs(0.5)


func _rides_from(far: float) -> void:
	_packed(far)


## metres a second squared: the hardest place is the village bridge
func _bump() -> float:
	return 2.0


func _first_far() -> float:
	return 3.6


func _horses() -> Array[Horse]:
	return [t.horse]


func _pair_too() -> void:
	pass


## `v`: a point of a horse or its blanket at rest, `w`: where it is now
func _flank(_bones: Skeleton3D, _what: String, _v: Vector3, _w: Vector3) -> void:
	pass


## what of mine rolls there, and how much room each takes on the ground: name, where, from above
func _rolls() -> Array:
	return [["cart", t.cart.global_transform, Rect2(-OpenCart.HALF.x - 0.35, -OpenCart.HALF.y - 0.05, OpenCart.HALF.x * 2.0 + 0.9, OpenCart.HALF.y * 2.0 + 0.1)], ["horse", t.horse.global_transform, Rect2(-0.32, -1.15, 0.64, 2.3)]]


## Rides the whole way at a trot and measures on the real shapes, as they are bent in that moment: do the reins go into the horse, do the shafts,
## how far apart are horse and cart where they are tied, and how hard is the seat thrown about:  -- touch journey
func touch() -> void:
	var h := t.harness
	await _rides_from(_first_far())
	var skins := []
	for o in _horses():
		for m: MeshInstance3D in o.bones.bones.find_children("*", "MeshInstance3D", true, false):
			if String(m.name) in ["Blanket", "Horse"]:
				var a := m.mesh.surface_get_arrays(0)
				skins.append([m, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS], o.bones.bones])
	var deep := [0.0]
	var side := [INF]
	var tie := [0.0]
	var hand := [0.0]
	var seat := PackedVector3Array()
	var hard := 0.0
	var sum := 0.0
	var turned := 0.0
	await _on_seat(0)
	t.act("rein", [1])
	await secs(1.5)
	t.act("rein", [2])
	var n := 0
	while t.place == "camp" and n < 100 * fps():
		await get_tree().process_frame
		n += 1
		if n % 300 == 120:
			t.act("rein", [1] if n % 600 == 120 else [2])       # now and then a flick
		seat.append(t.seat_at(0).origin)
		if seat.size() > 4:
			var acc := (seat[-1] - seat[-3] * 2.0 + seat[-5]) * fps() * fps() / 4.0
			if absf(acc.y) > hard:
				hard = absf(acc.y)
				turned = t.s
			if OS.has_environment("JOLTS") and absf(acc.y) > 1.6:
				print("   jolt %.2f at %.2f m, tilt %s" % [acc.y, t.s, t._tilt.speed])
			sum += acc.y * acc.y
		var shafts := t.cart.get_node("Shafts") as Node3D
		for i in 2:
			var tip := shafts.global_transform * (OpenCart.TIP * Vector3(1, 1, 1 if i else -1))
			var ring := h.on_collar(Harness.RING * Vector3(1 if i else -1, 1, 1))
			var far := tip.distance_to(ring) if _horses().size() == 1 else 0.0      # two have no loops: see _pair_too
			if far > tie[0]:
				tie = [far, t.s]
			var gap := h.points()[i][Harness.HEAD + Harness.BACK].distance_to(t.rein_end(1.0 if i else -1.0))
			if gap > hand[0]:
				hand = [gap, t.s]
		_pair_too()
		if n % 45:
			continue
		var out := shafts.global_transform.affine_inverse()
		for sk: Array in skins:
			var m: MeshInstance3D = sk[0]
			var bones: Array[Transform3D] = []
			for b in m.skin.get_bind_count():
				var id := m.skin.get_bind_bone(b)
				if id < 0:
					id = (sk[4] as Skeleton3D).find_bone(m.skin.get_bind_name(b))
				bones.append((sk[4] as Skeleton3D).global_transform * (sk[4] as Skeleton3D).get_bone_global_pose(id) * m.skin.get_bind_pose(b))
			var per: int = sk[2].size() / sk[1].size()
			for q in sk[1].size():
				var v: Vector3 = sk[1][q]
				if v.z < -0.36 or v.z > 0.68 or v.y < 0.85:
					continue
				var w := Vector3.ZERO
				for b in per:
					var much: float = sk[3][q * per + b]
					if much > 0.0:
						w += bones[sk[2][q * per + b]] * v * much
				var l := out * w
				var room := 0.36 - 0.034 - absf(l.z) if _horses().size() == 1 else absf(l.z) - OpenCart.JOINED - 0.034      # one goes between them, two beside the pole
				_flank(sk[4], m.name, v, w)
				if absf(l.y) < 0.06 and room < side[0]:
					side = [room, t.s, m.name, v, l]
				for r: PackedVector3Array in h.points():
					for k in range(Harness.HEAD + 1, Harness.HEAD + Harness.BACK - 1):
						var p := Geometry3D.get_closest_point_to_segment(w, r[k], r[k + 1])
						var d := w - p
						if Vector2(d.x, d.z).length() < 0.012 and d.y + Harness.THIN * 0.5 > deep[0] and d.y < 0.2:
							deep = [d.y + Harness.THIN * 0.5, t.s, m.name, v]
	check("the reins never go into its back", deep[0] < 0.006, deep)
	check("nor the shafts into its sides", side[0] > 0.01, side)
	check("the loops hold: from ring to shaft it is never further than they are long", tie[0] < 0.34, tie)
	check("the reins end in the hands", hand[0] < 0.05, hand)
	check("the seat is not thrown about", hard < _bump(), "at most %.2f m/s2 at %.1f m, usual %.2f, %d pictures" % [hard, turned, sqrt(sum / seat.size()), n])


## how much room is over the cloth roof under everything the road passes: `under roof` instead of check
func under() -> void:
	var p := t.way.at(84.0)
	_packed(84.0)
	await secs(0.5)
	var solid: Array = []
	for m: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.skin or t.journey.is_ancestor_of(m) or t.is_ancestor_of(m):
			continue
		if not ["Bridge", "Things", "House", "Gate"].any(func(w: String) -> bool: return String(m.name).begins_with(w)):
			continue
		var box := m.global_transform * m.mesh.get_aabb()
		if box.end.y > Clearing.high(p) + 1.5 and box.position.x < 110 and box.end.x > 60 and box.size.y > 0.2:
			solid.append([m, m.mesh.generate_triangle_mesh()])
	print("   %d shapes near the bridge" % solid.size())
	var roof := t.journey._roof
	var worst := [INF]
	for i in 100:
		t.s = 80.0 + i * 0.3
		await get_tree().process_frame
		for r: MeshInstance3D in roof.find_children("*", "MeshInstance3D", true, false):
			if r.mesh == null or not r.is_visible_in_tree():
				continue
			var q := r.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			for n in range(0, q.size(), 7):
				var w := r.global_transform * q[n]
				if (roof.global_transform.affine_inverse() * w).y < 1.9:
					continue
				for o: Array in solid:
					var back := (o[0] as Node3D).global_transform.affine_inverse()
					var hit: Dictionary = (o[1] as TriangleMesh).intersect_ray(back * (w - Vector3.UP * 0.5), (back.basis * Vector3.UP).normalized())
					if hit:
						var gap: float = ((o[0] as Node3D).global_transform * (hit.position as Vector3)).y - w.y
						if gap < worst[0]:
							worst = [gap, t.s, o[0].name, q[n], r.name]
	check("the roof fits under everything", worst[0] > 0.02 and worst[0] < INF, worst)      # INF: there is no roof on it, or no bridge


## Does everybody who sits on the side have room under the cloth roof, whoever sits where? `heads roof` instead of check
func heads() -> void:
	_packed(t.way.long * 0.3)
	await secs(0.5)
	for first in 4:
		for n in range(1, 4):
			var o := k.add_cook(70 + n, (first + n) % 4, "")
			o.place = c.place
			t._do_sit(70 + n, n)
			o.yaw = t.seat_at(n).basis.get_euler().y
		await secs(1.6)
		for n in range(1, 4):
			var most := [-INF]
			var tall := -INF
			var back := t.cart.global_transform.affine_inverse()
			for p in _worn(k.cooks[70 + n]):
				var q := back * p
				tall = maxf(tall, q.y)
				if q.y < 1.86 or absf(q.x) > JourneyRoof.LONG:
					continue
				for i in 40:                                 # along the arch, from the hem to the top
					var a := RoofCloth.smooth(q.x, i / 80.0)
					var b := RoofCloth.smooth(q.x, (i + 1) / 80.0)
					if q.y >= a.y and q.y < b.y and q.z + RoofCloth.MID - lerpf(a.z, b.z, inverse_lerp(a.y, b.y, q.y)) > most[0]:
						most = [q.z + RoofCloth.MID - lerpf(a.z, b.z, inverse_lerp(a.y, b.y, q.y)), q]
			check("cook %d on seat %d is under the cloth" % [(first + n) % 4, n], most[0] < -0.01, [most, "as high as %.2f" % tall])
			var worn := _worn(k.cooks[70 + n])
			for it: Item in k.items:                         # and nothing that lies on the cart sticks in anybody
				if not it.is_visible_in_tree() or it.global_position.distance_to(t.seat_at(n).origin) > 0.8:
					continue
				var deep := 0.0
				for m: MeshInstance3D in it.find_children("*", "MeshInstance3D", true, false):
					if m.mesh == null or not m.is_visible_in_tree():
						continue
					var box := m.mesh.get_aabb()
					var to := m.global_transform.affine_inverse()
					for p in worn:
						var q := to * p
						if box.has_point(q):
							var d := (q - box.get_center()).abs()
							deep = maxf(deep, minf(box.size.x * 0.5 - d.x, box.size.z * 0.5 - d.z))
				check("%s is clear of cook %d on seat %d" % [it.kind, (first + n) % 4, n], deep < 0.012, deep)
		_drop_friends()
		await secs(0.2)


## every corner of what a cook wears, as it is right now, in the world
func _worn(o: Cook) -> PackedVector3Array:
	var all := PackedVector3Array()
	for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var bones: Array[Transform3D] = []
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		if m.skin and sk:
			for b in m.skin.get_bind_count():
				var id := m.skin.get_bind_bone(b)
				bones.append(sk.global_transform * sk.get_bone_global_pose(id if id >= 0 else sk.find_bone(m.skin.get_bind_name(b))) * m.skin.get_bind_pose(b))
		for f in m.mesh.get_surface_count():
			var a := m.mesh.surface_get_arrays(f)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if bones.is_empty():
				all.append_array(m.global_transform * at)
				continue
			var per: int = a[Mesh.ARRAY_BONES].size() / at.size()
			for q in at.size():
				var w := Vector3.ZERO
				for b in per:
					var much: float = a[Mesh.ARRAY_WEIGHTS][q * per + b]
					if much > 0.0:
						w += bones[a[Mesh.ARRAY_BONES][q * per + b]] * at[q] * much
				all.append(w)
	return all


# ------------------------------------------------------------ films

var cam: Camera3D


## from outside: the player's own picture rests, a friend's body stands in for the cook
func _outside() -> void:
	cam = main.title_cam
	main.set_process(false)
	cam.make_current()
	main.view.use_camera(cam)
	cam.fov = 52


func _packed(at: float) -> void:
	t.poles.lay("cart")
	t.poles.open = 0.0
	t.pot.hang("cart")
	t.wedge.lay("peg")
	t._ever = true
	t.hitched = true
	t.reins = true
	t.shaft = 1.0
	t.s = at
	t._harness(true)
	t.harness.jump()


func _on_seat(n: int) -> void:
	t._do_sit(1, n)
	c.yaw = t.seat_at(n).basis.get_euler().y
	c.pitch = -0.12
	await secs(1.0)


## out of the cook's own eyes, everything from the pot to the first metres on the road; and the same in four pieces, for looking at one of them
func pack() -> void:
	await put(1.3, -3.6, Vector2(0, -5.5), -0.1)
	roll(true)
	await secs(0.5)
	await pack_up()
	await get_on()
	await _off()
	roll(false)


func _off() -> void:
	await secs(0.5)                                          # until it really sits, or it looks past the horse
	await see(t.seat_at(0).origin + t.cart.global_basis.x * 5.0 + Vector3.UP * 0.1)
	await pull(Vector2(0, -0.1), 0.25)
	await secs(3.0)


## what is on the cart already
func _has(what: String) -> void:
	if "p" in what:
		t.pot.hang("cart")
	if "t" in what:
		t.poles.lay("cart")
		t.poles.open = 0.0
	if "w" in what:
		t.wedge.lay("peg")
	await frames(5)


func pack_pot() -> void:
	await put(1.3, -3.6, Vector2(0, -5.5), -0.1)
	roll(true)
	await pot_away()
	roll(false)


func pack_poles() -> void:
	await _has("p")
	await put(-2.6, -2.6, Vector2(0, -5.5), -0.1)
	roll(true)
	await poles_away()
	roll(false)


func pack_wedge() -> void:
	await _has("pt")
	await put(-0.3, -1.6, Vector2(-1.3, 0), -0.5)
	roll(true)
	await wedge_away()
	roll(false)


func pack_horse() -> void:
	await _has("ptw")
	await put(0.5, 1.9, Vector2(3, 1), -0.2)
	while not t.harnessed():
		await get_tree().process_frame
	roll(true)
	await harness_up()
	await get_on()
	await _off()
	roll(false)


## three friends on the side of the cart
func _friends(from := 1) -> void:
	for n in range(from, 4):
		var o := k.add_cook(70 + n, n, "")
		o.place = c.place
		t._do_sit(70 + n, n)
		o.yaw = t.seat_at(n).basis.get_euler().y


func _drop_friends() -> void:
	for who: int in k.cooks.keys():
		if who >= 70:
			k.drop_cook(who)


## through the village's bridge with the reins in the hands, and a look over the shoulder at the friends
func ride() -> void:
	_packed(t.way.long * 0.42)
	_friends()
	await _on_seat(0)
	t.gait = 2
	t.v = Travel.TROT
	await secs(1.2)                                          # until the hands have the reins
	roll(true)
	await secs(6.0)
	await turn(-2.35, -0.10, 1.1)
	await secs(1.8)
	await turn(2.35, 0.10, 1.1)
	await secs(2.0)
	roll(false)
	_drop_friends()


## turns the head so far, whatever the cart does meanwhile
func turn(yaw: float, pitch: float, s: float) -> void:
	var n := int(s * fps())
	var was := 0.0
	for i in n:
		var e := smoothstep(0.0, 1.0, (i + 1.0) / n)
		c.yaw += yaw * (e - was)
		c.pitch += pitch * (e - was)
		was = e
		await get_tree().process_frame


## the last metres, then the kitchen is set up on the meadow
func unpack() -> void:
	_packed(t.way.long - 16.5)
	await _on_seat(0)
	t.gait = 2
	t.v = Travel.TROT
	await secs(1.2)                                          # until the hands have the reins
	roll(true)
	while t.place == "camp":
		await get_tree().process_frame
	await secs(0.8)
	f.walk = Vector2(0, -1)
	await secs(0.2)
	f.walk = Vector2.ZERO
	await set_up()
	await secs(2.2)
	roll(false)


func there_poles() -> void:
	_packed(t.way.long - Travel.HORSE - Travel.CLEAR)
	t.place = "meadow"
	t.wedge.lay("wheel")
	await secs(0.5)
	var p := t._pose * Vector3(0.05, 0, -1.6)
	c.stride = Stride.new()
	c.place = Vector2(p.x, p.z)
	c.stride.feet = Clearing.high(c.place)
	await see(t.poles.global_position)
	roll(true)
	await poles_there()
	await pot_there()
	roll(false)


## the whole train from the side, with four cooks on it
func outside() -> void:
	hour(17.6)
	_packed(118.0)
	await _train([Vector3(1.5, 1.8, -7.4), Vector3(5.5, 1.5, -6.2)], 9.0, 1.8)


## the harness from beside and behind, while it goes from a walk to a trot
func close() -> void:
	hour(16.5)
	_packed(115.0)
	await _train([Vector3(4.4, 1.5, 3.8), Vector3(0.6, 2.2, 5.6)], 8.0, 2.0)


## from straight ahead: the horse has to be in the middle before the cart
func front() -> void:
	hour(16.5)
	_packed(87.0)                                             # a straight piece of the road
	await _train(FRONT, 5.0, 1.0)


func bridge() -> void:
	_packed(70.0)
	await _train([Vector3(7.5, 1.9, -2.2), Vector3(7.0, 1.7, 2.0)], 7.0)


const FRONT := [Vector3(9.0, 2.1, 0), Vector3(7.4, 1.9, 0)]


func _train(eyes: Array, long: float, mid := 1.4) -> void:
	_friends(0)
	c.place = Vector2(-12, 6)
	_outside()
	t.gait = 2
	t.v = Travel.TROT
	t.act("rein", [2])
	var n := int(long * fps())
	await secs(1.0)
	roll(true)
	var eye := Vector3.INF
	for i in n:
		var e := smoothstep(0.0, 1.0, float(i) / n)
		var p := t._pose.origin + t.cart.global_basis.x * mid
		for who in [70, 71, 72, 73]:
			var o: Cook = k.cooks[who]
			o.yaw = t.seat_at(t.seats[who]).basis.get_euler().y + 0.4 * sin(i * 0.02 + who)
		var flat := Basis(Vector3.UP, atan2(-t._pose.basis.x.z, t._pose.basis.x.x))
		var to := p + flat * (eyes[0] as Vector3).lerp(eyes[1], e)
		eye = to if eye == Vector3.INF else eye.lerp(to, 0.12)
		cam.look_at_from_position(eye, p + Vector3.UP * 0.9)
		await get_tree().process_frame
	roll(false)
	_drop_friends()


## single pictures from outside, for looking closely: pictures DIR is where OUT says
func pictures() -> void:
	var dir := OS.get_environment("OUT")
	hour(16.0)
	c.place = Vector2(-12, 6)
	_outside()
	await secs(0.5)
	await _snap(dir + "/camp.png", Vector3(-3.6, 2.2, -4.2), Vector3(0.4, 0.8, 0))
	await _snap(dir + "/wedge.png", Vector3(-2.6, 0.9, -2.2), Vector3(-1.2, 0.5, -0.5))
	await _snap(dir + "/front.png", Vector3(5.6, 1.9, 3.6), Vector3(1.4, 0.9, 0))
	_packed(t.way.long - 5.85)
	t.place = "meadow"
	await secs(0.5)
	await _snap(dir + "/poles1.png", Vector3(-1.75, 1.15, -1.45), Vector3(-1.25, 0.85, -0.8))
	await _snap(dir + "/poles2.png", Vector3(0.4, 1.7, -2.6), Vector3(-0.3, 0.8, -0.7))
	await _snap(dir + "/poles3.png", Vector3(-1.35, 1.6, -1.15), Vector3(-1.2, 0.85, -0.85))
	await _snap(dir + "/feet_front.png", Vector3(2.0, 1.4, -1.7), Vector3(1.2, 0.9, -0.7))
	t.poles.lay("cart", 1.0)                                 # and the other way round
	await secs(0.4)
	await _snap(dir + "/feet_back.png", Vector3(-1.9, 1.3, -1.6), Vector3(-1.1, 0.88, -0.75))
	t.poles.lay("cart", 0.0)
	for n in 4:
		k.add_cook(70 + n, n + 1, "")
		k.cooks[70 + n].place = c.place
		t._do_sit(70 + n, n)
		k.cooks[70 + n].yaw = t.seat_at(n).basis.get_euler().y
	await secs(1.5)
	for n in range(1, 4):                                    # their heads under the hem of the cloth roof
		var at: Vector3 = Travel.SEAT[n][0]
		await _snap(dir + "/hem%d.png" % n, at + Vector3(0.95, 0.95, 0.75), at + Vector3(0, 0.75, 0.05))
	await _snap(dir + "/knees.png", Vector3(0.6, 1.25, 2.4), Vector3(0.1, 1.15, 0.5))
	await _snap(dir + "/backs.png", Vector3(0.2, 1.75, -1.5), Vector3(0.1, 1.15, 0.3))
	await _snap(dir + "/seated.png", Vector3(3.4, 2.1, -3.4), Vector3(0.9, 1.2, 0))
	await _snap(dir + "/back.png", Vector3(-4.6, 1.8, -2.4), Vector3(-0.6, 1.0, 0))
	await _snap(dir + "/far.png", Vector3(1.0, 2.2, 8.5), Vector3(0.8, 1.0, 0))


## the harness from close by while it trots, on a straight piece and in a bend; then out of the driver's own eyes
func harness() -> void:
	var dir := OS.get_environment("OUT")
	for shot: Array in [["bend", 8.5], ["straight", 60.0]]:
		_packed(shot[1])
		await _on_seat(0)
		t.gait = 2
		t.v = 2.0
		await secs(1.1)
		var now := t.s
		_outside()
		var i := 0
		for eye: Array in [[Vector3(4.6, 1.5, -2.6), Vector3(4.2, 1.1, 0)], [Vector3(4.4, 1.5, 2.6), Vector3(4.1, 1.1, 0)], [Vector3(3.2, 2.7, -1.2), Vector3(4.3, 1.2, 0)], [Vector3(6.6, 1.5, -1.3), Vector3(4.6, 1.2, 0)]]:
			await _snap(dir + "/%s%d.png" % [shot[0], i], eye[0], eye[1])
			i += 1
		print(shot[0], " ", now, " ", t.s, " ", t.gait)
		print(t.harness._reins.visible, t.harness.up, " ", t.harness.thrown, " ", t.harness.points().map(func(p: PackedVector3Array) -> Array: return [p[0], p[5], p[27]]), t.horse.position)
		main.set_process(true)
		c.camera.make_current()
		main.view.use_camera(c.camera)
		await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN * 1.0, 0.4)
		await _snap(dir + "/%s_own.png" % shot[0], Vector3.INF, Vector3.ZERO)
		f.walk = Vector2(0, -1)
		await secs(0.2)
		f.walk = Vector2.ZERO


func _snap(file: String, from: Vector3, to: Vector3) -> void:
	await frames(3)
	if from != Vector3.INF:
		cam.look_at_from_position(t._pose * from, t._pose * to)
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	RenderingServer.render_loop_enabled = false
