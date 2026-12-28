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


## to the first thing one could take, seen from outside
func first_piece() -> void:
	var o: Vector3 = CampFire.scatter()[j.fire.near(Vector3(c.place.x, 0, c.place.y), 20.0)].at.origin
	var away := (c.place - Vector2(o.x, o.z)).normalized()
	await go(Vector2(o.x, o.z) + away * 0.95, o, 0.9)
	await wait(0.15)
	await hold(0.05)
	await wait(0.45)


func to_fire(from: Vector2) -> void:
	look_was = Vector3(f.cook.head) + -f.cook.facing().z * 3.0
	await go(from, j.fire.global_position + Vector3.UP * 0.1, 0.9)
	await wait(0.25)
	await hold(0.05)


func _fire_film() -> void:
	await _start()
	var fire := j.fire.global_position
	c.place = Vector2(0.4, -1.5)
	look_was = Vector3(0, 0.8, -6.5)
	await go(Vector2(0.9, -2.2), fire + Vector3.UP * 0.35, 3.0)
	await wait(0.5)
	await first_piece()
	await lap()
	await wait(0.3)
	await to_fire(c.place.move_toward(Vector2(fire.x, fire.z), c.place.distance_to(Vector2(fire.x, fire.z)) - 1.75))
	await wait(1.9)
	await first_piece()
	await lap()
	await wait(0.3)
	await to_fire(c.place.move_toward(Vector2(fire.x, fire.z), c.place.distance_to(Vector2(fire.x, fire.z)) - 1.75))
	await wait(2.0)
	look_was = fire
	await go(Vector2(0.1, -6.75), fire + Vector3.UP * 0.1, 0.6)
	f.grip = true
	await wait(0.4)
	var n := 0
	while j.fire.glow < 1.0 and n < 30:
		await drag(Vector2(0.17 if n % 2 == 0 else -0.17, 0), 0.16)
		await wait(0.10)
		n += 1
	f.grip = false
	await go(Vector2(0.5, -7.7), fire + Vector3.UP * 0.4, 1.1)
	await wait(2.6)
	var b := j.fire._bundle.global_position
	await go(Vector2(b.x + 0.2, b.z - 1.15), b, 1.0)
	await wait(0.2)
	f.grip = true
	await wait(0.3)
	await drag(Vector2(1.0, 0), 1.3)
	f.grip = false
	await wait(1.2)
	await go(Vector2(1.9, -9.0), fire + Vector3.UP * 0.7, 1.6)
	await wait(2.0)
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
