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


func _fire_film() -> void:
	await _start()
	var fire := j.fire.global_position
	c.place = Vector2(1.6, -10.6)
	await go(Vector2(1.5, -10.4), Vector3(0, 0.5, -4.5), 2.2)
	await go(Vector2(2.2, -8.60), heap("stones"), 1.2)
	await hold(0.05)
	await wait(1.5)
	await go(Vector2(0.4, -6.85), fire, 1.3)
	await wait(0.2)
	await hold(0.05)
	await wait(1.7)
	var p := j.fire.to_global(j.fire.ring_place(CampFire.LAST).origin)
	var out := (p - fire).normalized()
	await go(Vector2(p.x + out.x * 0.85, p.z + out.z * 0.85), p, 1.0)
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0, -0.6), 0.6)
	f.grip = false
	await wait(0.4)
	await go(Vector2(-3.7, -6.75), heap("kindling"), 1.6)
	await hold(0.05)
	await wait(1.6)
	await go(Vector2(-0.5, -6.80), fire, 1.4)
	await wait(0.2)
	await hold(0.05)
	await wait(1.9)
	await go(Vector2(0.1, -6.50), fire + Vector3.UP * 0.1, 0.7)
	f.grip = true
	await wait(0.4)
	var n := 0
	while j.fire.glow < 1.0 and n < 30:
		await drag(Vector2(0.17 if n % 2 == 0 else -0.17, 0), 0.16)
		n += 1
	await wait(2.6)
	f.grip = false
	await wait(1.6)
	var b := j.fire._bundle.global_position
	await go(Vector2(b.x + 0.2, b.z - 1.15), b, 1.2)
	await wait(0.2)
	f.grip = true
	await wait(0.3)
	await drag(Vector2(1.0, 0), 1.3)
	f.grip = false
	await wait(1.4)
	await go(Vector2(1.7, -8.6), fire + Vector3.UP * 0.8, 1.6)
	await wait(2.0)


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
	await go(Vector2(2.2, -5.2), Vector3(0.6, 0.8, -0.4), 2.5)
	await go(Vector2(1.6, -8.0), Vector3(0, 0.8, -5.2), 2.2)
	await wait(1.5)
	e.gifts.bring(0, "roof")
	var b := e.gifts.spot(0).origin
	c.place = Vector2(b.x - 0.3, b.z - 1.9)
	look_was = b + Vector3.UP * 0.4
	await go(Vector2(b.x, b.z - 1.15), e.gifts.spot(0) * Vector3(0, 0.12, 0), 2.6)
	await wait(0.6)
	for n in 12:
		e.gifts._in_bowl(0, 5)
		await wait(0.13)
	await wait(2.0)
	day.set_to(23.0, 2)
	c.place = Vector2(3.4, -6.2)
	look_was = Vector3(0.4, 1.2, -0.4)
	await go(Vector2(3.2, -6.0), Vector3(0.4, 1.3, -0.4), 2.6)
	day.set_to(7.6, 3)
	await wait(0.3)
	await go(Vector2(1.0, -3.9), Vector3(0.3, 1.3, -1.0), 2.2)
	await go(Vector2(0.2, -2.3), Vector3(0.2, 1.5, -1.15), 1.2)
	f.grip = true
	await wait(0.3)
	await drag(Vector2(0, 0.95), 1.3)
	f.grip = false
	await wait(0.8)
	await go(Vector2(0.0, -3.6), Vector3(0.2, 1.3, 0), 1.4)
	day.set_to(16.8, 5)
	c.place = Vector2(3.9, -9.8)
	look_was = Vector3(0, 1.3, -3.0)
	await go(Vector2(3.4, -9.4), Vector3(0, 1.3, -3.2), 4.0)
