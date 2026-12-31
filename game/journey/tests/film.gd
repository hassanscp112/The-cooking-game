extends "res://journey/tests/roof.gd"
## The first fire and the first roof as a film, through the cook's eyes, as a player does it: walk, click, hold. FILM=fire or FILM=roof in the environment:
##   FILM=fire godot --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://journey/tests/film.tscn


func tests() -> Array[Callable]:
	super()
	return [{fire = _fire_film, spark = _spark_film}.get(OS.get_environment("FILM"), _roof_film)]


## walks there and looks at something on the way
func go(to: Vector2, look: Vector3, secs := 1.0) -> void:
	var from := c.place
	var was := look_was
	look_was = look
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / secs)
		c.place = from.lerp(to, k)
		f.look_to(was.lerp(look, smoothstep(0.0, 1.0, minf(1.0, t / secs * 1.25))))


var look_was := Vector3(0, 0.6, -5.5)


func _start() -> void:
	main.to_front()
	Saved.start_new(false, true)
	await wait(0.2)
	await start_again()
	j = k.get_node("Journey")
	h = j.fire._hearth()
	g.crowd.on = false
	print("FILM ", Engine.get_process_frames())


## walks there as a cook does: round the fire, never through it, and looks where it goes
func walk(to: Vector2, look: Vector3) -> void:
	var mid := Vector2(j.fire.global_position.x, j.fire.global_position.z)
	var a := c.place - mid
	var b := to - mid
	var turn := a.angle_to(b)
	var round_ := Geometry2D.get_closest_point_to_segment(mid, c.place, to).distance_to(mid) < 1.15
	var way := absf(turn) * (a.length() + b.length()) * 0.5 if round_ else a.distance_to(b)
	var turned := Vector2(look.x - to.x, look.z - to.y).angle_to(Vector2(look_was.x - c.place.x, look_was.z - c.place.y))
	var secs := clampf(maxf(way / 2.7, absf(turned) / 3.0), 0.40, 3.0)
	var was := look_was
	look_was = look
	var from := c.place
	var t := 0.0
	while t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		f._after = Vector3.INF                               # who walks stands up straight
		var q := smoothstep(0.0, 1.0, t / secs)
		c.place = mid + a.rotated(turn * q).normalized() * lerpf(a.length(), b.length(), q) if round_ else from.lerp(to, q)
		f.look_to(was.lerp(look, smoothstep(0.0, 1.0, minf(1.0, t / secs * 1.2))))


func mark(what: String) -> void:
	print("MARK ", what, " ", Engine.get_process_frames())


## to the nearest stack, or to the wood, and one click takes it
func pick(wood := false) -> void:
	var it := j.fire.near(Vector3(c.place.x, 0, c.place.y), 20.0, wood)
	var o := it.global_transform * it.shapes_middle()
	var way := Vector2(o.x, o.z)
	await walk(way + (c.place - way).normalized() * 0.95, o)
	await wait(0.08)
	await hold(0.05)
	await wait(0.45)
	if it.holders.is_empty():
		print("NOT TAKEN ", it.kind, " ", job(), " ", o, c.place, f._hit.get("position"))


## holds the button until it is done, and lets go
func keep(done: Callable, most: float, then := 0.35) -> void:
	await wait(0.12)
	print("HOLD ", job(), " ", Engine.get_process_frames())
	f.grip = true
	var t := 0.0
	while not done.call() and t < most:
		await get_tree().process_frame
		t += get_process_delta_time()
	await wait(0.10)
	f.grip = false
	print("HELD %.2f %s" % [t, "" if done.call() else "NEVER"])
	await wait(then)
	look_was = c.head - c.gaze().z * 2.0


func _fire_film() -> void:
	await _start()
	var fire := j.fire.global_position
	c.place = Vector2(0.4, -1.3)
	look_was = Vector3(-0.6, 0.9, -7.0)
	await wait(0.4)
	mark("start")
	await go(Vector2(0.7, -2.0), fire + Vector3.UP * 0.25, 2.2)
	await wait(0.4)
	while j.fire.missing("stone") > 0:
		mark("stones %d" % j.fire.missing("stone"))
		await pick()
		await walk(c.place + (flat(fire) - c.place).normalized() * 0.4, fire + Vector3.UP * 0.1)
		await keep(func() -> bool: return f.hand().held == null, 6.0)
	mark("wood")
	await pick(true)
	await walk(c.place + (flat(fire) - c.place).normalized() * 0.4, fire + Vector3.UP * 0.1)
	await keep(func() -> bool: return j.fire.missing("log") == 0, 8.0)
	mark("spark")
	await walk(Vector2(-0.6, -4.1), fire + Vector3.UP * 0.1)
	await keep(func() -> bool: return j.fire.glow >= 1.0, 6.0)
	mark("glows")
	await go(Vector2(0.2, -3.7), fire + Vector3.UP * 0.35, 1.6)
	await wait(3.6)
	mark("tripod")
	await go(Vector2(0.2, -3.7), fire + Vector3.UP * 1.0, 0.5)
	await keep(func() -> bool: return j.fire.up, 12.0, 0.6)
	await go(Vector2(0.2, -3.0), fire + Vector3.UP * 0.7, 1.4)
	await wait(2.6)
	mark("burns")
	print("END ", Engine.get_process_frames())


## only the spark, for whoever changes how it is struck
func _spark_film() -> void:
	await _start()
	j.unpack({fire = {stones = 2, kindled = true}})
	var fire := j.fire.global_position
	c.place = Vector2(-0.8, -3.6)
	await wait(0.6)
	await walk(Vector2(-0.6, -4.1), fire + Vector3.UP * 0.1)
	await keep(func() -> bool: return j.fire.glow >= 1.0, 6.0)
	await go(Vector2(0.2, -3.7), fire + Vector3.UP * 0.35, 1.6)
	await wait(12.0)


## tripod and pot stand over the fire already
func _pot_up() -> void:
	var tr := k.get_node("Travel") as Travel
	for deed: Array in [["lay", tr.poles.id, "stand", 0.0, Vector2.INF], ["open", 1.0], ["lay", tr.pot.id, "chain", 0.0, Vector2.INF]]:
		if not j.fire.up:
			tr.act(deed[0], deed.slice(1))
			await wait(0.6)


## to a piece of the roof, and one click takes it with both hands
func take_part(kind: String, from: Vector2, at_: Vector3) -> void:
	await walk(from, at_)
	await wait(0.08)
	await hold(0.05)
	await wait(0.55)
	print("TAKEN ", f.hand().held, " ", job())


func _roof_film() -> void:
	await _start()
	var day: Day = k.get_node("Day")
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	h.start()
	p().bring(["garlic", "potato", "parsley", "lemon", "tomato", "beetroot", "chili", "dill"])
	e.coins = 64
	e.purse.tell(64)
	day.set_to(16.6, 2)
	look_was = Vector3(0.4, 0.9, 1.0)
	c.place = Vector2(-1.4, 4.4)
	await go(Vector2(-1.9, 3.7), Vector3(-0.2, 0.95, 0.0), 2.4)      # an open cart in the rain
	await wait(0.5)
	await _pot_up()
	e.gifts.bring(0, "roof")                                 # somebody comes down the road with it
	g.call_one("roof")
	await wait(0.1)
	var t: Traveler = g.who.values()[0]
	var out := e.gifts.stands("roof")
	mark("cut")
	RenderingServer.render_loop_enabled = false              # meanwhile the cook fetches the jar with the coins, and the long way isn't in the film
	var jar := e.purse.jar
	c.place = Vector2(jar.global_position.x, 1.35)
	await wait(0.2)
	f.look_to(jar.global_position + Vector3.UP * 0.08)
	await wait(0.2)
	await hold(0.05)
	await wait(0.8)
	print("JAR ", f.hand().held)
	while t.global_position.distance_to(out.origin) > 6.0:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	mark("comes")
	c.place = Vector2(-2.0, 0.95)
	var secs := 0.0
	while e.gifts.slots[0].how == "comes" and secs < 15.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
		look_was = t.global_position + Vector3.UP * 0.85
		f.look_to(look_was)
	await wait(1.0)
	mark("pays")
	await walk(flat(out * Vector3(0.25, 0, -1.55)), out * Vector3(0.1, 0.45, -0.2))
	await go(c.place, e.gifts.bowl_at(0) + Vector3.UP * 0.05, 0.5)
	await wait(0.2)
	print("PAY ", job())
	f.grip = true
	var n := 0
	while e.gifts.left(0) > 0 and n < 200:
		await get_tree().process_frame
		n += 1
	f.grip = false
	await wait(0.7)
	mark("paid")
	await walk(Vector2(jar.home.origin.x, 1.35), jar.home.origin)
	await hold(0.05)
	await wait(0.6)
	print("JAR ", jar.holders, " ", jar.global_position, " ", jar.home.origin)
	mark("rope")
	await walk(flat(out * Vector3(0, 0, -1.25)), out * Vector3(0, 0.40, -0.35))
	await wait(0.2)
	await hold(0.05)                                         # the rope
	await wait(0.9)
	var hood: RoofPart = null
	for q in j.parts():
		if q.hoop():
			hood = q
	var leg := hood.global_transform * Vector3(0, 0.75, JourneyRoof.BENT)
	mark("roof")
	await take_part("roof_hood", flat(leg + (hood.global_transform.basis * Vector3(0.3, 0, 1.0)).normalized() * 0.85), leg)
	await walk(Vector2(-2.3, 2.1), Vector3(-0.8, 1.2, 0.0))
	mark("pull")
	await keep(func() -> bool: return j.covered(), 8.0, 0.8)
	mark("shelf")
	var sh: RoofPart = j.parts()[0]
	var m := sh.global_transform * sh.shapes_middle()
	await take_part("roof_shelf", flat(m) + (c.place - flat(m)).normalized() * 0.95, m)
	await walk(Vector2(JourneyRoof.RACK.x + 0.1, 1.9), Vector3(JourneyRoof.RACK.x + 0.2, 1.02, 0.25))
	await keep(func() -> bool: return j.shelved(), 4.0, 0.7)
	mark("done")
	await go(Vector2(-2.0, 3.4), Vector3(-0.3, 1.95, 0), 1.2)
	await go(Vector2(1.6, 4.4), Vector3(-0.3, 1.85, 0), 2.6)
	await wait(1.2)
	print("END ", Engine.get_process_frames())
