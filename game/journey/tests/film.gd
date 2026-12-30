extends "res://journey/tests/roof.gd"
## The first fire and the first roof as a film, through the cook's eyes. FILM=fire or FILM=roof in the environment:
##   FILM=fire godot --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://journey/tests/film.tscn


func tests() -> Array[Callable]:
	super()
	return [_fire_film if OS.get_environment("FILM") == "fire" else _roof_film]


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


## beside this place, where nothing stands between: pot and stool are not in the picture
func clear(p: Vector2, off: Vector2) -> Vector2:
	var pot := Vector2(j.fire.global_position.x + CampFire.STANDS.x, j.fire.global_position.z + CampFire.STANDS.z)
	for i in 24:
		var q := p + off.rotated(0.13 * ceilf(i * 0.5) * (1 if i % 2 else -1))
		var free := q.distance_to(pot) > 0.62 and (p.distance_to(pot) > 1.0 or Geometry2D.get_closest_point_to_segment(pot, q, p).distance_to(pot) > 0.45)
		for b in k.blocks:
			free = free and Vector2(b.x, b.y).distance_to(q) > b.z + 0.42
		if free and k.table_gap(q) > 0.40:
			return q
	return p + off


## to the nearest one of these, and one click takes it
func pick(kind: String) -> void:
	var it: FirePiece = null
	var far := 99.0
	for o in j.fire.pieces(kind):
		var d := Vector2(o.global_position.x, o.global_position.z).distance_to(c.place)
		if o.holders.is_empty() and d < far:
			far = d
			it = o
	var o := it.global_transform * it.shapes_middle()
	await walk(clear(Vector2(o.x, o.z), (c.place - Vector2(o.x, o.z)).normalized() * 0.85), o)
	await wait(0.10)
	await hold(0.05)
	await wait(0.35)
	await calm()
	if it.holders.is_empty():
		print("NOT TAKEN ", it.kind, " ", f._hit.get("collider"), " ", job(), " ", o, c.place, f._hit.get("position"), f._hit.get("collider").global_position if f._hit else "")


## to the gap that is nearest, and one click lays it there
func put_in() -> void:
	var what := (f.hand().held as FirePiece).what()
	var i := j.fire.gap(what, Vector3(c.place.x, 0, c.place.y), c.place)
	var o := j.fire.to_global(j.fire.slot_place(i).origin)
	var out := (Vector2(o.x, o.z) if what == "stone" else c.place) - Vector2(j.fire.global_position.x, j.fire.global_position.z)
	await walk(clear(Vector2(j.fire.global_position.x, j.fire.global_position.z), out.normalized() * 1.62), o)
	await wait(0.10)
	await hold(0.05)
	await wait(0.75)
	await calm()


func mark(what: String) -> void:
	print("MARK ", what, " ", Engine.get_process_frames())


func _fire_film() -> void:
	await _start()
	var fire := j.fire.global_position
	c.place = Vector2(0.4, -1.5)
	look_was = Vector3(0, 0.8, -6.5)
	await go(Vector2(0.9, -2.2), fire + Vector3.UP * 0.35, 2.4)
	await wait(0.3)
	mark("stones")
	for i in CampFire.STONES:
		await pick("stone")
		await put_in()
		if i in [2, CampFire.STONES - 2]:
			mark("stone %d" % (i + 1))
	await go(c.place, fire, 0.5)
	await wait(0.8)
	mark("leaves")
	await pick("leaf")
	await put_in()
	await pick("leaf")
	await pick("leaf")
	await put_in()
	await put_in()
	mark("wood")
	await pick("stick")
	await pick("stick")
	await put_in()
	await put_in()
	await pick("stick")
	await pick("log")
	await put_in()
	await put_in()
	mark("logs")
	await pick("log")
	await pick("log")
	await put_in()
	await put_in()
	await pick("log")
	await put_in()
	mark("flints")
	await pick("flint")
	await pick("flint")
	await walk(Vector2(0.1, -4.35), fire + Vector3.UP * 0.1)
	await wait(0.3)
	f.grip = true
	await wait(0.4)
	var n := 0
	while j.fire.glow < 1.0 and n < 30:
		await drag(Vector2(0.17 if n % 2 == 0 else -0.17, 0), 0.16)
		await wait(0.14)
		n += 1
	f.grip = false
	print("ALL THERE ", j.fire.complete(), " GLOWS ", j.fire.glow)
	mark("glows")
	await go(Vector2(0.35, -4.15), fire + Vector3.UP * 0.25, 1.4)
	await wait(6.5)
	mark("burns")
	print("END ", Engine.get_process_frames())


## to a piece of the roof that lies there, and one click takes it with both hands. `from`: where one stands for that
func take_part(kind: String) -> void:
	var it: RoofPart = null
	for o in j.parts():
		if o.kind == kind and (it == null or o.global_position.y > it.global_position.y):
			it = o
	var out := Journey.roof_stands()
	var m := out * Vector3(0.58, 0.05, 0.90) if it.hoop() else it.global_transform * it.shapes_middle()
	await walk(flat(out * (Vector3(1.38, 0, 0.85) if it.hoop() else Vector3(0.1, 0, -1.25))), m)
	await wait(0.12)
	await hold(0.05)
	await wait(0.55)
	await calm()
	if it.holders.is_empty():
		print("NOT TAKEN ", kind, " ", f.over, " ", job(), " ", f._hit.get("position"), m)


func put_part(p: Vector3, from: Vector2) -> void:
	await walk(from, p)
	await wait(0.25)
	if job() != "journey_roof.gd":
		print("NOWHERE ", job(), " ", f._hit.get("position"), p)
	await hold(0.05)
	await wait(1.5)
	await calm()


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
	var tr := k.get_node("Travel")
	for deed: Array in [["lay", tr.poles.id, "stand", 0.0], ["open", 1.0], ["lay", tr.pot.id, "chain", 0.0]]:
		if tr.poles.id and j.fire.poles < 1.0 or deed[0] != "open" and not j.fire.up:
			tr.act(deed[0], deed.slice(1))
			await wait(0.3)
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
	await wait(0.15)
	await go(flat(out * Vector3(0.3, 0, -1.7)), out * Vector3(0, 0.5, 0.5), 0.5)
	await wait(1.6)
	for i in 4:
		mark("hoop %d" % (i + 1))
		await take_part("roof_hoop")
		var x := JourneyRoof.HOOPS[3 - i]
		await put_part(Vector3(x, 1.5, 0.42), Vector2(x - 0.1, 1.42))
	mark("cloth")
	await take_part("roof_cloth")
	await put_part(Vector3(0.0, 1.5, 0.42), Vector2(0.0, 1.38))
	await go(Vector2(0.0, 1.05), Vector3(0.0, 2.05, 0.45), 0.5)
	await wait(0.2)
	f.grip = true
	await wait(0.2)
	await drag(Vector2(0, 0.24), 0.8)
	await wait(0.15)
	await drag(Vector2(0, 0.60), 1.3)
	f.grip = false
	await wait(0.6)
	mark("shelf")
	await take_part("roof_shelf")
	await put_part(Vector3(JourneyRoof.RACK.x + 0.09, 1.1, 0.6), Vector2(JourneyRoof.RACK.x, 1.65))
	await wait(0.3)
	mark("crates")
	while j.ground:
		var o: Vector3 = p().crate(j.ground.keys()[0]).position
		await walk(Vector2(o.x + 0.1, o.z + 1.0), o)
		await wait(0.2)
		await hold(0.5)
		await wait(1.7)
		await calm()
	mark("done")
	await go(Vector2(-2.0, 3.4), Vector3(-0.3, 1.5, 0), 1.2)
	await go(Vector2(1.6, 4.4), Vector3(-0.3, 1.4, 0), 2.6)
	await wait(1.2)
	for hour: Array in [["morning", 9.2, 6], ["night", 22.3, 6]]:       # the cloth from near by: dry in the sun, and in the light of the fire
		RenderingServer.render_loop_enabled = false
		day.set_to(hour[1], hour[2])
		Linen.soak(0.0)
		c.place = Vector2(2.9, 3.6)
		look_was = Vector3(0.2, 1.7, 0.0)
		await go(c.place, look_was, 0.3)
		await wait(4.0)
		RenderingServer.render_loop_enabled = true
		mark(hour[0])
		await go(Vector2(1.7, 1.75), Vector3(0.6, 2.05, 0.2), 2.4)
		await go(Vector2(0.4, 1.6), Vector3(-0.7, 2.1, 0.1), 1.8)
		await wait(0.4)
		RenderingServer.render_loop_enabled = false
		c.place = Vector2(-0.9, -1.75)
		await go(c.place, Vector3(-0.2, 2.2, -0.3), 0.2)
		RenderingServer.render_loop_enabled = true
		mark(hour[0] + " inside")
		await go(Vector2(0.5, -1.65), Vector3(-0.1, 2.3, 0.0), 2.4)
		await go(Vector2(0.5, -1.65), Vector3(0.0, 1.3, 0.6), 1.2)
		await wait(0.5)
	print("END ", Engine.get_process_frames())
