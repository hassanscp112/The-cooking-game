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


func _roof_film() -> void:
	await _start()
	var day: Day = k.get_node("Day")
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}})
	h.start()
	p().bring(["garlic", "potato", "parsley", "lemon", "tomato", "beetroot", "chili"])
	e.coins = 64
	e.purse.tell(64)
	day.set_to(16.6, 2)
	look_was = Vector3(0.4, 0.9, -1.0)
	c.place = Vector2(2.6, -5.0)
	await go(Vector2(2.0, -4.2), Vector3(0.4, 0.9, -0.2), 2.6)
	await wait(0.8)
	e.gifts.bring(0, "roof")                                 # somebody comes down the road with it
	g.call_one("roof")
	await wait(0.1)
	var t: Traveler = g.who.values()[0]
	var at_ := e.gifts.spot(0).origin
	print("CUT FROM ", Engine.get_process_frames())
	while t.global_position.distance_to(at_) > 5.5:
		RenderingServer.render_loop_enabled = false          # the long way there isn't in the film
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	print("CUT TO ", Engine.get_process_frames())
	c.place = Vector2(at_.x + 1.9, at_.z - 2.3)
	var secs := 0.0
	while e.gifts.slots[0].how == "comes" and secs < 15.0:
		await get_tree().process_frame
		secs += get_process_delta_time()
		look_was = t.global_position + Vector3.UP * 0.95
		f.look_to(look_was)
	await wait(1.0)
	var m := e.gifts.spot(0) * Vector3(0, 0.25, 0)
	await go(Vector2(m.x + 0.2, m.z - 1.6), m + Vector3.UP * 0.2, 1.1)
	for n in 12:
		e.gifts._in_bowl(0, 5)
		await wait(0.12)
	await wait(0.9)
	await go(Vector2(m.x, m.z - 1.1), m, 0.6)
	await wait(0.2)
	await hold(0.05)                                         # the rope
	await wait(1.1)
	await go(Vector2(m.x, m.z - 1.0), e.gifts.spot(0) * Vector3(0, 0.15, 0), 0.4)
	await wait(0.2)
	await hold(0.05)
	await wait(0.9)
	await go(Vector2(-3.6, 5.0), Vector3(0, 1.3, 0), 1.9)
	await wait(0.6)
	await go(Vector2(-0.3, 2.3), Vector3(0, 1.4, 0), 1.5)
	await go(Vector2(0.0, 1.45), Vector3(0.1, 1.05, 0.1), 0.6)
	await wait(0.3)
	await hold(0.05)
	await wait(0.35)
	await go(Vector2(0.4, 3.3), Vector3(0, 1.6, 0), 0.6)
	await wait(2.6)
	await go(Vector2(3.3, 0.6), Vector3(0, 1.7, -0.2), 0.9)
	await go(Vector2(2.9, -2.6), Vector3(0, 1.7, -0.2), 0.9)
	await go(Vector2(0.1, -1.9), Vector3(0.1, 2.1, -0.75), 0.9)
	await wait(0.3)
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0, 0.95), 1.6)
	f.grip = false
	await wait(0.6)
	await go(Vector2(0.4, -4.3), Vector3(0.0, 1.5, 0), 1.2)
	await wait(1.0)
	await go(Vector2(3.4, -5.4), Vector3(-0.3, 1.2, -0.6), 2.2)
	await wait(1.5)
	print("END ", Engine.get_process_frames())
