extends "res://journey/tests/film.gd"
## The kitchen cart arrives, is paid, unharnessed and set up, through the cook's eyes:
##   godot --write-movie OUT.avi --fixed-fps 30 --resolution 1280x720 res://journey/tests/film_kitchen.tscn

var kc: KitchenComes
var tr: Travel


func tests() -> Array[Callable]:
	super()
	return [_film]


## walks there round what stands in the way: these corners first
func by(corners: Array, to: Vector2, look: Vector3) -> void:
	for p_: Vector2 in corners:
		await walk(p_, look)
	await walk(to, look)


func until_(ok: Callable, secs: float, look := Callable()) -> void:
	var t := 0.0
	while not ok.call() and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
		if look.is_valid():
			look_was = look_was.lerp(look.call(), 1.0 - exp(-get_process_delta_time() * 6.0))
			f.look_to(look_was)
	if not ok.call():
		print("NEVER ", t)


func one_click(what: String, then: float) -> void:
	if job() != what:
		print("NOT MEANT ", what, " but ", job(), " ", f._hit.get("position"), " ", c.place)
	f.grip = true
	await wait(0.05)
	f.grip = false
	await wait(then)


## what isn't in the film: the picture stands still meanwhile
func unseen(on: bool) -> void:
	RenderingServer.render_loop_enabled = not on


## a look at the ironwork from close by, seen from the cart. No cook sees it like that, so it is only for what one's own hands are far from
func close_by(eye: Vector3, to: Vector3, wide: float) -> void:
	main.set_process(false)
	main.hud.visible = false
	main.title_cam.fov = wide
	main.title_cam.make_current()
	main.view.use_camera(main.title_cam)
	main.title_cam.look_at_from_position(kc.cart.global_transform * eye, kc.cart.global_transform * to)


func own_eyes() -> void:
	main.hud.visible = true
	main.set_process(true)
	c.camera.make_current()
	main.view.use_camera(c.camera)


func _film() -> void:
	await _start()
	kc = j.kitchen_cart
	tr = k.get_node("Travel")
	var day: Day = k.get_node("Day")
	unseen(true)
	j.unpack({fire = {stones = 2, kindled = true, glow = 1.0, blown = 1.0, burns = true, poles = 1.0}, roof = Journey.DONE})
	h.start()
	p().bring(["garlic", "potato", "parsley", "lemon", "tomato", "beetroot", "chili", "dill"])
	e.coins = 186
	e.purse.tell(186)
	day.set_to(15.2, 4)
	await wait(1.0)
	var n := g.call_one("kitchen")
	e.gifts.bring(0, "kitchen")
	await wait(0.3)
	var t: Traveler = g.who[n]
	c.place = Vector2(-1.2, 5.6)
	await until_(func() -> bool: return KitchenComes.at_sale() - kc.s < 9.5, 60.0)
	look_was = t.global_position + Vector3.UP
	f.look_to(look_was)
	await wait(0.4)
	unseen(false)
	mark("comes")
	await until_(func() -> bool: return kc.stage == KitchenComes.WAITS, 20.0, func() -> Vector3: return t.global_position.lerp(kc.cart.global_position, 0.35 + 0.35 * smoothstep(8.0, 0.0, KitchenComes.at_sale() - kc.s)) + Vector3.UP * 0.9)
	await wait(0.8)
	await go(Vector2(-0.6, 6.2), kc.cart.global_position + Vector3.UP * 0.9, 1.6)
	await wait(0.6)
	mark("jar")
	unseen(true)                                             # the cook fetches the jar with the coins
	var jar := e.purse.jar
	c.place = Vector2(jar.global_position.x, 1.35)
	await wait(0.2)
	f.look_to(jar.global_position + Vector3.UP * 0.08)
	await wait(0.2)
	await hold(0.05)
	await wait(0.8)
	print("JAR ", f.hand().held)
	var bowl := e.gifts.bowl_at(0)
	var out := (flat(bowl) - flat(kc.cart.global_position)).normalized()
	var before := flat(bowl) + out * 0.95
	c.place = before + out * 1.6
	look_was = bowl + Vector3.UP * 0.3
	f.look_to(look_was)
	await wait(0.6)
	unseen(false)
	mark("pays")
	await go(before, bowl + Vector3.UP * 0.05, 1.2)
	await wait(0.2)
	print("PAY ", job())
	f.grip = true
	await until_(func() -> bool: return kc.stage == KitchenComes.PAID, 14.0)
	f.grip = false
	await wait(1.2)
	mark("paid")
	unseen(true)
	c.place = Vector2(jar.home.origin.x, 1.35)
	f.look_to(jar.home.origin)
	await wait(0.4)
	await hold(0.05)
	await wait(0.8)
	print("JAR ", jar.holders)
	e._send_home()                                           # the traveler has eaten and gone on
	await wait(0.5)
	var sh := (kc.cart.get_node("Shafts") as Node3D).global_transform
	var tip := sh * Vector3(2.78, 0.03, -KitchenComes.WIDE)
	c.place = flat(sh * Vector3(3.4, 0, -2.4))
	look_was = sh * Vector3(3.0, 0.4, 0.0)
	f.look_to(look_was)
	await wait(0.5)
	unseen(false)
	mark("harness")
	await wait(0.5)
	await walk(flat(sh * Vector3(2.6, 0, -1.15)), tip)
	await wait(0.3)
	await one_click("a_travel_shafts.gd", 1.4)
	mark("free")
	await until_(func() -> bool: return false if kc.horse.walking() else true, 4.2, func() -> Vector3: return kc.horse.global_position + Vector3.UP * 1.0)
	await wait(0.2)
	mark("wedge")
	unseen(true)
	await until_(func() -> bool: return not kc.horse.walking(), 30.0)
	c.place = Vector2(-2.7, -2.2)
	look_was = tr.wedge.global_position
	f.look_to(look_was)
	await wait(0.4)
	unseen(false)
	mark("wedge goes")
	await walk(Vector2(-1.85, -1.65), tr.wedge.global_transform * TravelWedge.HANDLE[1])
	await wait(0.2)
	await hold(0.05)
	await wait(0.6)
	print("WEDGE ", f.hand().held, f.other().held)
	await go(c.place, tr.wedge_at("peg").origin, 0.5)
	await wait(0.2)
	await hold(0.05)
	await wait(0.8)
	await calm()
	print("PEG ", tr.wedge.where, " ", kc.held_up())
	mark("old cart")
	sh = (j.cart.get_node("Shafts") as Node3D).global_transform
	unseen(true)
	c.place = flat(sh * Vector3(3.9, 0, 2.0))
	look_was = sh * Vector3(1.0, 0.4, 0.2)
	f.look_to(look_was)
	await wait(0.4)
	unseen(false)
	mark("old cart goes")
	await walk(flat(sh * Vector3(2.4, 0, 1.2)), sh * Vector3(2.0, 0.1, 0.37))
	await wait(0.25)
	await one_click("a_kitchen_haul.gd", 0.5)
	await until_(func() -> bool: return kc.stage == KitchenComes.MOVED, 25.0)
	await wait(1.0)
	look_was = c.head - c.gaze().z * 2.0
	mark("stored")
	await go(c.place, kc.cart.global_position + Vector3.UP * 0.9, 1.2)
	unseen(true)
	sh = (kc.cart.get_node("Shafts") as Node3D).global_transform
	c.place = flat(sh * Vector3(3.6, 0, -2.6))
	look_was = sh * Vector3(1.4, 0.5, 0)
	f.look_to(look_was)
	await wait(0.4)
	unseen(false)
	mark("new cart")
	await walk(flat(sh * Vector3(2.6, 0, -1.2)), sh * Vector3(2.4, 0.0, -0.385))
	await wait(0.25)
	await one_click("a_kitchen_haul.gd", 0.5)
	await until_(func() -> bool: return kc.stage == KitchenComes.IN, 25.0)
	await wait(0.8)
	look_was = c.head - c.gaze().z * 2.0
	await go(c.place + Vector2(-0.9, 0.2), Vector3(-0.5, 0.9, 0), 1.0)
	for i in 2:
		mark("pole %d" % (i + 1))
		var q := kc._poles[i].global_transform
		var z := 1.0 if i else -1.0
		var there := flat(q * Vector3(2.7, 0, 0) + Vector3(0, 0, -z * 0.8))
		if i:                                                # (the way round to the other pole isn't in the film)
			unseen(true)
			c.place = there + Vector2(0.3, -z * 0.5)
			look_was = q * Vector3(1.8, 0.4, 0)
			f.look_to(look_was)
			await wait(0.4)
			unseen(false)
			mark("pole 2 now")
		await by([], there, q * Vector3(2.6, 0, 0))
		await wait(0.25)
		await one_click("a_kitchen_pole.gd", 0.2)
		if i:
			await until_(func() -> bool: return kc.stowed[i] >= 0.26, 8.0)
			mark("rings")
			close_by(Vector3(-1.95, 0.19, 0.02), Vector3(0.6, 0.27, 0.30), 42.0)
		await until_(func() -> bool: return kc.stowed[i] >= 1.0, 8.0)
		if i:
			await wait(0.5)
			mark("own eyes")
			own_eyes()
		await wait(0.3)
		await calm()
		look_was = c.head - c.gaze().z * 2.0
	mark("roof")
	unseen(true)
	c.place = Vector2(-0.9, -3.0)
	look_was = Vector3(0.2, 1.3, -0.6)
	f.look_to(look_was)
	await wait(0.5)
	unseen(false)
	mark("roof now")
	await wait(0.4)
	await by([], Vector2(0.3, -1.5), Vector3(0.3, 1.22, -1.05))
	for i in 3:
		await wait(0.25)
		f.look_to(Vector3(0.3, 1.22 + 0.29 * i, -1.05))
		await wait(0.2)
		await one_click("a_kitchen_roof.gd", 0.12)
		if i == 1:                                           # one of the four tongues at work
			mark("tongue")
			close_by(Vector3(1.13, 1.24, -0.34), Vector3(1.55, 1.12, -0.54), 42.0)
		await wait(1.4)
		if i == 1:
			mark("own eyes again")
			own_eyes()
		await calm()
	print("STAGE ", kc.stage, " ", kc.high, " ", kc.stowed)
	look_was = c.head - c.gaze().z * 2.0
	mark("stands")
	await go(Vector2(0.3, -2.3), Vector3(0.0, 1.2, 0.2), 1.0)
	await go(Vector2(1.6, -3.4), Vector3(-1.4, 1.1, 0.0), 1.8)
	await go(Vector2(1.6, -3.4), Vector3(-5.8, 1.1, -1.4), 1.8)
	await wait(1.0)
	mark("front")
	unseen(true)
	day.set_to(19.6, 4)
	c.place = Vector2(3.4, 6.6)
	look_was = Vector3(-0.8, 1.1, 0.0)
	f.look_to(look_was)
	await wait(2.5)
	unseen(false)
	mark("evening")
	await go(Vector2(0.4, 5.4), Vector3(-1.6, 1.1, 0.0), 3.4)
	await go(Vector2(-2.6, 5.0), Vector3(-5.0, 1.0, -0.6), 3.0)
	await wait(1.2)
	print("END ", Engine.get_process_frames())
