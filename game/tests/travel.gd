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
	main.start()
	main.hud.visible = false
	k = main.kitchen
	c = k.my_cook()
	f = k.flat
	main.mouse.set_process(false)
	await frames(30)
	t = k.get_node("Travel")
	hour(16.0)
	var words := Array(OS.get_cmdline_user_args())
	words.erase("journey")
	if words[0] == "check":
		await check_all()
		print("TRAVEL %d wrong" % bad)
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
	var n := int(s * fps())
	for i in n:
		var d := p - c.head
		c.yaw = lerp_angle(c.yaw, atan2(-d.x, -d.z), minf(1.0, 4.0 / (n - i)))
		c.pitch = lerpf(c.pitch, atan2(d.y, Vector2(d.x, d.z).length()), minf(1.0, 4.0 / (n - i)))
		await get_tree().process_frame


## press, move the mouse so far in so many seconds, let go
func pull(way: Vector2, s: float, after := 0.0) -> void:
	f.grip = true
	await frames(2)
	if f._job == null or f.state != FlatHands.WORK:
		print("NOTHING to do here: state %d, hit %s" % [f.state, f._hit.get("collider")])
	var n := int(s * fps())
	for i in n:
		f.drag = way / n
		await get_tree().process_frame
	await secs(after)
	f.grip = false
	await frames(2)


func go_to(x: float, z: float, side := false) -> void:
	var p := t._pose * Vector3(x, 0, z)
	await walk([Vector2(p.x, p.z)])


func fold_up() -> void:
	await go_to(-3.6, 1.25)
	await see(t.poles.to_global(Vector3(0, 1.5, 0)))
	await pull(Vector2(-0.34, 0), 0.9, 3.4)
	await secs(1.0)


func set_up() -> void:
	await see(t.poles.to_global(Vector3(0, 1.1, 0)), 0.6)
	await pull(Vector2.ZERO, 1.55)


func wedge(down: bool) -> void:
	await go_to(-2.35, 1.0)
	await see(t._wedge_node.global_position)
	await pull(Vector2(0, -0.22 if down else 0.22), 0.45, 0.35)
	await secs(0.5)


func check_all() -> void:
	check("the horse is before the cart", t.horse != null and t.horse.position.distance_to(t._pose * Vector3(Travel.HORSE, 0, 0)) < 0.3)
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
	c.place = Vector2(7.0, -4.4)
	c.stride.feet = Clearing.high(c.place)
	t.act("rein", [1])
	await secs(0.5)
	check("it doesn't go while it is unpacked", t.v == 0.0 or t.wedged)
	t.gait = 0
	await secs(1.0)
	var from := Time.get_ticks_msec()
	await fold_up()
	check("the tripod lies on the cart", t.standing == 0 and t._lift == 0.0 and not t.hung, [t.standing, t._lift, t.spread, t.hung])
	await wedge(false)
	check("the wedge is out", not t.wedged)
	await go_to(1.1, -1.35)
	await see(t.cart.spot("Seat_1").origin)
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
	check("a pull: it walks again", absf(t.v - Travel.WALK) < 0.05, t.v)
	f.walk = Vector2(0, -1)
	await secs(0.3)
	f.walk = Vector2.ZERO
	check("hopped off while it rolls", t.seats.is_empty())
	await secs(2.5)
	check("it waits for me", t.v == 0.0, t.v)
	await go_to(1.1, -1.35)
	await see(t.cart.spot("Seat_1").origin)
	await pull(Vector2.ZERO, 0.1)
	await secs(1.0)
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
	while t.place == "camp" and n < 60 * 150:
		n += 1
		var h := Vector2(t.horse.position.x, t.horse.position.z)
		if absf(VillageLand.ahead(h)) < 0.3 and h.distance_to(g) < 2.5:
			open = minf(open, gate.open)
		await get_tree().process_frame
		if n % 600 == 0:
			print("   %.0f s: %.1f of %.1f m, %.2f m/s, horse %s" % [n / 60.0, t.s, t.way.long, t.v, t.horse.position])
	check("we are there", t.place == "meadow", "%.0f s" % (n / 60.0))
	check("the gate was open", open > 0.95, open)
	await secs(1.0)
	f.walk = Vector2(0, -1)
	await secs(0.2)
	f.walk = Vector2.ZERO
	check("down from the cart", t.seats.is_empty())
	await go_to(-1.0, -1.9)
	await wedge(true) if false else await _round_to_wedge()
	check("the wedge is under the wheel", t.wedged)
	await go_to(-0.9, 1.5)
	await see(t.poles.to_global(Vector3(0, 1.1, 0)))
	await pull(Vector2.ZERO, 1.5)
	await pull(Vector2(0.4, 0), 0.8, 1.0) if t.spread < 1.0 else await secs(0.1)
	await secs(2.0)
	check("the tripod stands and the pot hangs", t.standing == 1 and t.hung and t._pot_t == 1.0, [t.standing, t.spread, t.hung, t._pot_t])
	print("all of it: %.0f s of computing" % ((Time.get_ticks_msec() - from) / 1000.0))


func _round_to_wedge() -> void:
	await go_to(-2.5, -1.6)
	await wedge(true)
