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
	elif words[0] == "touch":
		await touch()
		print("TOUCH %d wrong" % bad)
	else:
		for w: String in words.slice(1):
			await call(w)
	get_tree().quit(1 if bad else 0)


func check(what: String, fine: bool, more: Variant = "") -> void:
	if not fine:
		bad += 1
	print("%s %s %s" % ["ok   " if fine else "WRONG", what, more])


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
		print("NOTHING to do here: state %d, hit %s at %s, seats %s, air %.3f, lift %s %s %s" % [f.state, f._hit.get("collider"), f._hit.get("position"), t.seats, c.air, f.cook.gets_out.is_valid(), [t.wedged, t.standing, t.spread, t.hung, t._lift, t.poles.open, t.poles.chain, t._pot_t, t.gait, f._t], [c.place, t._wedge_node.global_position, load("res://input/jobs/travel_wedge.gd").off(f, t._wedge_node.global_position), f.other().held, f.hand().held]])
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


func fold_up() -> void:
	var leg := t.poles._legs[2].global_transform * Vector3(0, 1.35, 0)
	await go_to(0.2, -3.9, leg)
	await see(leg)
	await pull(Vector2(-0.34, 0), 0.9, 4.6)
	await secs(1.0)


func set_up() -> void:
	await see(t.poles.to_global(Vector3(0, 1.1, 0)), 0.6)
	await pull(Vector2.ZERO, 3.3)


## with the cloth roof up: `roof` as a word more
func _roof() -> void:
	t.journey.roof = Journey.DONE
	t.journey.unpack(t.journey.pack())
	await frames(5)


func wedge(down: bool) -> void:
	await go_to(-1.75, -1.75, t._wedge_node.global_position)
	await see(t._wedge_node.global_position)
	await pull(Vector2(0, -0.22 if down else 0.22), 0.45, 0.35)
	await secs(0.5)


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
	c.place = Vector2(0.5, -2.6)
	c.stride.feet = Clearing.high(c.place)
	t.act("rein", [1])
	await secs(0.5)
	check("it doesn't go while it is unpacked", t.v == 0.0 or t.wedged)
	t.gait = 0
	await secs(1.0)
	var from := Time.get_ticks_msec()
	var pot := (k.get_node("Tripod") as Tripod).pot
	var brew := func() -> float: return (k.get_node("Liquids") as Liquids).brews[pot.id].amount()
	var soup: float = brew.call()
	var lay := {}
	for it in k.items:
		if Journey._aboard(it.global_position):
			lay[it] = (k.get_node("Journey") as Journey).cart.global_transform.affine_inverse() * it.global_transform
	await fold_up()
	check("the tripod lies on the cart", t.standing == 0 and t._lift == 0.0 and not t.hung, [t.standing, t._lift, t.spread, t.hung])
	await wedge(false)
	check("the wedge is out", not t.wedged)
	var m := 0
	while not t.harnessed() and m < 30 * fps():
		m += 1
		await get_tree().process_frame
	check("the horse has come to its shafts", t.harnessed(), "%.1f s, %s" % [m / fps(), t.horse.position])
	await go_to(1.95, -1.4, t.seat_at(0).origin)
	await see(t.seat_at(0).origin)
	await pull(Vector2.ZERO, 0.1)
	await secs(1.2)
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
	await go_to(1.95, -1.4, t.seat_at(0).origin)
	await see(t.seat_at(0).origin)
	await pull(Vector2.ZERO, 0.1)
	await secs(1.0)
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
	await _round_to_wedge()
	check("the wedge is under the wheel", t.wedged)
	await go_to(-0.2, -1.6)
	await see(t.poles.to_global(Vector3(0, 1.1, 0)))
	await pull(Vector2.ZERO, 3.3)
	await pull(Vector2(0.4, 0), 0.8, 1.0) if t.spread < 1.0 else await secs(0.1)
	await secs(2.0)
	check("the tripod stands and the pot hangs", t.standing == 1 and t.hung and t._pot_t == 1.0, [t.standing, t.spread, t.hung, t._pot_t])
	check("the pot hangs on the new hook, the soup still in it", absf(brew.call() - soup) < 0.06 * soup and Vector2(pot.global_position.x - t.spot().x, pot.global_position.z - t.spot().z).length() < 0.1, [soup, brew.call(), pot.global_position, t.spot()])
	print("all of it: %.0f s of computing" % ((Time.get_ticks_msec() - from) / 1000.0))


## Rides the whole way at a trot and measures on the real shapes, as they are bent in that moment: do the reins go into the horse, do the shafts,
## how far apart are horse and cart where they are tied, and how hard is the seat thrown about:  -- touch journey
func touch() -> void:
	var h := t.harness
	var skins := []
	for m: MeshInstance3D in t.horse.bones.bones.find_children("*", "MeshInstance3D", true, false):
		if String(m.name) in ["Blanket", "Horse"]:
			var a := m.mesh.surface_get_arrays(0)
			skins.append([m, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_BONES], a[Mesh.ARRAY_WEIGHTS]])
	var deep := [0.0]
	var side := [INF]
	var tie := [0.0]
	var hand := [0.0]
	var seat := PackedVector3Array()
	var hard := 0.0
	var sum := 0.0
	var turned := 0.0
	_packed(3.6)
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
			var far := tip.distance_to(ring)
			if far > tie[0]:
				tie = [far, t.s]
			var gap := h.points()[i][Harness.HEAD + Harness.BACK].distance_to(t.rein_end(1.0 if i else -1.0))
			if gap > hand[0]:
				hand = [gap, t.s]
		if n % 45:
			continue
		var out := shafts.global_transform.affine_inverse()
		for sk: Array in skins:
			var m: MeshInstance3D = sk[0]
			var bones: Array[Transform3D] = []
			for b in m.skin.get_bind_count():
				var id := m.skin.get_bind_bone(b)
				if id < 0:
					id = t.horse.bones.bones.find_bone(m.skin.get_bind_name(b))
				bones.append(t.horse.bones.bones.global_transform * t.horse.bones.bones.get_bone_global_pose(id) * m.skin.get_bind_pose(b))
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
				var room := 0.36 - 0.034 - absf(l.z)
				if absf(l.y) < 0.06 and room < side[0]:
					side = [room, t.s, m.name, v]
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
	check("the seat is not thrown about", hard < 2.0, "at most %.2f m/s2 at %.1f m, usual %.2f, %d pictures" % [hard, turned, sqrt(sum / seat.size()), n])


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
				if q[n].y < 1.9:
					continue
				for o: Array in solid:
					var back := (o[0] as Node3D).global_transform.affine_inverse()
					var hit: Dictionary = (o[1] as TriangleMesh).intersect_ray(back * (w - Vector3.UP * 0.5), (back.basis * Vector3.UP).normalized())
					if hit:
						var gap: float = ((o[0] as Node3D).global_transform * (hit.position as Vector3)).y - w.y
						if gap < worst[0]:
							worst = [gap, t.s, o[0].name, q[n], r.name]
	check("the roof fits under everything", worst[0] > 0.02, worst)


func _round_to_wedge() -> void:
	await wedge(true)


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
	t.wedged = false
	t.standing = 0
	t._fold = 1.0
	t.harness.jump(true)
	t.spread = 0.0
	t.hung = false
	t._wedge = 0.0
	t._lift = 0.0
	t._pot_t = 0.0
	t.poles.open = 0.0
	t.poles.chain = 0.0
	t.s = at
	if t.harnessed():
		t.horse.led = Callable()
	t._harness()


func _on_seat(n: int) -> void:
	t._do_sit(1, n)
	c.yaw = t.seat_at(n).basis.get_euler().y
	c.pitch = -0.12
	await secs(1.0)


## out of the cook's own eyes: folding up the tripod, the wedge, up onto the bench
func pack() -> void:
	await put(0.8, -2.6, Vector2(0, -5.5), -0.1)
	roll(true)
	await secs(0.5)
	await fold_up()
	await wedge(false)
	await go_to(1.95, -1.4, t.seat_at(0).origin)
	await see(t.seat_at(0).origin)
	await pull(Vector2.ZERO, 0.1)
	await secs(1.2)
	await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN * 0.8)
	await pull(Vector2(0, -0.1), 0.25)
	await secs(3.0)
	roll(false)


func ride() -> void:
	_packed(28.0)
	await _on_seat(0)
	t.gait = 2
	t.v = Travel.TROT
	roll(true)
	await secs(4.0)
	await see(c.head + t.cart.global_basis.x * 3.0 + t.cart.global_basis.z * 4.0, 1.2)
	await secs(1.5)
	await see(c.head + t.cart.global_basis.x * 4.0 + Vector3.DOWN * 0.6, 1.2)
	await secs(3.0)
	roll(false)


## the last metres, then the kitchen is set up on the meadow
func unpack() -> void:
	_packed(t.way.long - 14.0)
	await _on_seat(0)
	t.gait = 2
	t.v = Travel.TROT
	roll(true)
	while t.place == "camp":
		await get_tree().process_frame
	await secs(0.8)
	f.walk = Vector2(0, -1)
	await secs(0.2)
	f.walk = Vector2.ZERO
	await _round_to_wedge()
	await go_to(-0.2, -1.6)
	await see(t.poles.to_global(Vector3(0, 1.1, 0)))
	await pull(Vector2.ZERO, 3.3)
	await pull(Vector2(0.4, 0), 0.9, 1.2)
	await secs(2.2)
	roll(false)


## the whole train from the side, with four cooks on it
func outside() -> void:
	hour(17.6)
	_packed(118.0)
	await _train([Vector3(1.5, 1.7, -6.5), Vector3(5.5, 1.5, -5.5)], 9.0)


## the harness from beside and behind, while it goes from a walk to a trot
func close() -> void:
	hour(16.5)
	_packed(115.0)
	await _train([Vector3(6.0, 1.5, -3.0), Vector3(1.8, 2.6, -2.4)], 7.0, 3.4)


func bridge() -> void:
	_packed(70.0)
	await _train([Vector3(7.5, 1.9, -2.2), Vector3(7.0, 1.7, 2.0)], 7.0)


func _train(eyes: Array, long: float, mid := 1.4) -> void:
	for n in 3:
		var o := k.add_cook(70 + n, n + 1, "")
		o.place = c.place
		t._do_sit(70 + n, n)
		o.yaw = t.seat_at(n).basis.get_euler().y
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
		for who in [70, 71, 72]:
			var o: Cook = k.cooks[who]
			o.yaw = t.seat_at(t.seats[who]).basis.get_euler().y + 0.4 * sin(i * 0.02 + who)
		var flat := Basis(Vector3.UP, atan2(-t._pose.basis.x.z, t._pose.basis.x.x))
		var to := p + flat * (eyes[0] as Vector3).lerp(eyes[1], e)
		eye = to if eye == Vector3.INF else eye.lerp(to, 0.12)
		cam.look_at_from_position(eye, p + Vector3.UP * 0.9)
		await get_tree().process_frame
	roll(false)
	for who in [70, 71, 72]:
		k.drop_cook(who)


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
	for n in 4:
		k.add_cook(70 + n, n + 1, "")
		k.cooks[70 + n].place = c.place
		t._do_sit(70 + n, n)
		k.cooks[70 + n].yaw = t.seat_at(n).basis.get_euler().y
	await secs(1.5)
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
